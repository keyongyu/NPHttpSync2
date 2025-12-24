#include <string>
#import "URLSessionManager.h"

@interface NPUrlTask : NSObject {
@public
    int m_iReceivedBytes;
    int m_iReceivingTotal;
    int m_iSendingTotal;
    bool m_bReceiveInFile;
    NSString *rcvFilePath;
    SendHttpReqCB* mCB;
}

@property (nonatomic,strong) NSString* strID;
@property (nonatomic,strong) NSURLSessionTask *myUrlTask;
@property (nonatomic,strong) NSMutableData *resultData;

- (id) initWithID:(NSString *)ID task:(NSURLSessionTask*)task cb:(SendHttpReqCB&&)cb;
@end

@implementation NPUrlTask

- (id) initWithID:(NSString *)ID task:(NSURLSessionTask*)task cb:(SendHttpReqCB&&)cb {
    self = [super init];
    if(self) {
        self.strID = ID;
        self.myUrlTask = task;
        self.resultData = Nil;
        mCB = new SendHttpReqCB(std::move(cb));
    }
    return self;
}

- (void) dealloc {
    //NSLog(@"dealloc NPUrlTask %@\n",self.strID);

    [self.myUrlTask cancel];
   
    self.myUrlTask=Nil;
    self.resultData=Nil;
    self.strID=Nil;
  if(mCB){
    delete mCB;
    mCB=nullptr;
  }
}

@end


@interface URLSessionManager ()

@property (nonatomic,strong) NSURLSession *session;
//@property (nonatomic,strong) NSURLSessionDataTask *finderTask;
//@property (nonatomic,strong) NSMutableData *finderData;
@property (nonatomic,strong) NSMutableArray *urlTasks;
@end

@implementation URLSessionManager

+(URLSessionManager *) sharedInstance
{
    static URLSessionManager *_sharedInstance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        _sharedInstance = [[URLSessionManager alloc] init];
        _sharedInstance->_session = Nil;
    });
    
    return _sharedInstance;
}

- (NSURLSession *)createSession
{
//    static NSURLSession *session = nil;
    if (self.session == nil) {
        NSURLSessionConfiguration* myConfig = [NSURLSessionConfiguration defaultSessionConfiguration];
        //NSURLSessionConfiguration* myConfig = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        //NSURLSessionConfiguration* myConfig = [NSURLSessionConfiguration backgroundSessionConfigurationWithIdentifier:@"NPEngine"];
        //myConfig.timeoutIntervalForResource = 60; // timeout in 60 seconds
        //myConfig.TLSMaximumSupportedProtocol = kTLSProtocol12;
        self.session = [NSURLSession sessionWithConfiguration:myConfig
                                                delegate:self
                                           delegateQueue:[NSOperationQueue mainQueue]];
        _urlTasks = [[NSMutableArray alloc] init];
    }
    return self.session;
}


- (NPUrlTask*) findTaskByDataTask:(NSURLSessionTask*)task {

    for (NPUrlTask* myTask in _urlTasks) {
        if (myTask.myUrlTask == task)
            return myTask;
    }
    return Nil;
}

std::shared_ptr<folly::dynamic> convertNSDictToFollyDynamic(NSDictionary* input){
  
  auto obj = std::make_shared<folly::dynamic>(folly::dynamic::object());
  for (NSString *key in input) {
      id value = input[key];
      obj->insert([key UTF8String], convertNSObjectToFollyDynamic(value));
  }
  return obj;
}

folly::dynamic convertNSObjectToFollyDynamic(id input) {
    if (input == nil) {
        return folly::dynamic(nullptr);
    }
    
    // Handle String/NSString
    if ([input isKindOfClass:[NSString class]]) {
        return folly::dynamic([input UTF8String]);
    }
    
    // Handle Number/NSNumber (must check before Dictionary/Array for booleans/numbers)
    if ([input isKindOfClass:[NSNumber class]]) {
        NSNumber *num = (NSNumber *)input;
        if (strcmp([num objCType], @encode(BOOL)) == 0) {
            return folly::dynamic([num boolValue]);
        } else if (strcmp([num objCType], @encode(int)) == 0 ||
                   strcmp([num objCType], @encode(long)) == 0 ||
                   strcmp([num objCType], @encode(long long)) == 0) {
            return folly::dynamic([num longLongValue]);
        } else {
            return folly::dynamic([num doubleValue]);
        }
    }
    
    // Handle Dictionary/NSDictionary
    if ([input isKindOfClass:[NSDictionary class]]) {
        folly::dynamic obj = folly::dynamic::object();
        for (NSString *key in input) {
            id value = input[key];
            // Recursively convert nested values
            obj.insert([key UTF8String], convertNSObjectToFollyDynamic(value));
        }
        return obj;
    }
    
    // Handle Array/NSArray
    if ([input isKindOfClass:[NSArray class]]) {
        folly::dynamic arr = folly::dynamic::array();
        for (id value in input) {
            // Recursively convert array elements
            arr.push_back(convertNSObjectToFollyDynamic(value));
        }
        return arr;
    }
    
    // Handle NSNull
    if ([input isKindOfClass:[NSNull class]]) {
        return folly::dynamic(nullptr);
    }

    // Fallback for unsupported types, perhaps return null or throw an error
    return folly::dynamic(nullptr);
}
static void SendHttpStatusEvent(SendHttpReqCB& cb,  NSString* strID, bool bSending, int iDone, int iTotal)
{
  
  NSDictionary *dict = @{
      //@"req_id": [NSString stringWithUTF8String:strID],
      @"req_id": strID,
      @"type": @(bSending?"SENDING":"RECEIVING"),
      @"total": @(iTotal),
      @"done": @(iDone)
  };
  cb.call(convertNSDictToFollyDynamic(dict));
  
//  cb.callback_->~SyncCallback()
//  jsi::Object result = jsi::Object(runtime);
//  for (NSString *k in value) {
//    result.setProperty(runtime, convertNSStringToJSIString(runtime, k), convertObjCObjectToJSIValue(runtime, value[k]));
//  }
//  return result;
}
static void SendHttpHeaderReadyEvent(SendHttpReqCB& cb, NSString* strID, int iRspCode, NSMutableDictionary* pHeaderFields)
{
  NSDictionary *dict = @{
      @"req_id": strID,
      @"type": @"HEADER_READY",
      @"rsp_code": @(iRspCode),
      @"rsp_header": pHeaderFields
  };
  cb.call(convertNSDictToFollyDynamic(dict));

}

static void SendHttpResultEvent(SendHttpReqCB& cb, NSString* strID, int iRspCode,
                                NSMutableDictionary* pHeaderFields, NSString* strData, bool bDataInFile)
{
  NSDictionary *dict = @{
      @"req_id": strID,
      @"type": @"RESULT_RSP",
      @"rsp_code": @(iRspCode),
      @"rsp_header": pHeaderFields,
      @"rsp_data": strData
  };
  cb.call(convertNSDictToFollyDynamic(dict));

}

static void SendHttpFailedEvent(SendHttpReqCB& cb, NSString* strID, int iErrorCode, const char*  pszReason)
{
  NSDictionary *dict = @{
      @"req_id": strID,
      @"type": @"RESULT_ERR",
      @"error_code": @(iErrorCode),
      @"error_desc": @(pszReason)
  };
  cb.call(convertNSDictToFollyDynamic(dict));
}

- (void)URLSession:(NSURLSession *)session
              task:(NSURLSessionTask *)task
   didSendBodyData:(int64_t)bytesSent
    totalBytesSent:(int64_t)totalBytesSent
totalBytesExpectedToSend:(int64_t)totalBytesExpectedToSend {

    NPUrlTask* myTask = [self findTaskByDataTask:task];
    if (myTask != Nil) {
        SendHttpStatusEvent(* (myTask->mCB), myTask.strID, true, (int)totalBytesSent, (int)totalBytesExpectedToSend);
        //NSLog(@"HttpRequest task:%@ sending %llu/%llu", myTask.strID, totalBytesSent, totalBytesExpectedToSend);
    }
}

- (void)URLSession:(NSURLSession *)session
              task:(NSURLSessionTask *)task
willPerformHTTPRedirection:(NSHTTPURLResponse *)redirectResponse
        newRequest:(NSURLRequest *)request
 completionHandler:(void (^)(NSURLRequest *))completionHandler {
    
    NSURLRequest *newRequest = request;
    if (redirectResponse) {
        newRequest = nil; // Don't continue the redirect request
    }
    
    completionHandler(newRequest);
}

- (void)URLSession:(NSURLSession *)session
          dataTask:(NSURLSessionDataTask *)dataTask
    didReceiveData:(NSData *)data{
    NPUrlTask* myTask = [self findTaskByDataTask:dataTask];
    if (myTask != Nil) {
        
        if (myTask.resultData == Nil) {
            NSDictionary *allHeaders = ((NSHTTPURLResponse*)[dataTask response]).allHeaderFields;
            // Convert the name of header items to lower case
            NSMutableDictionary *headerFields = [[NSMutableDictionary alloc] init];
            for (NSString* key in allHeaders){
                [headerFields setValue:allHeaders[key] forKey:key.lowercaseString];
            }
            
            NSString *strLen = [headerFields objectForKey:@"content-length"];
            if(!myTask->m_bReceiveInFile)
                myTask->m_iReceivedBytes = 0;
            myTask->m_iReceivingTotal = [strLen intValue] ;
            //NSString* headers = [NSString stringWithFormat:@"%@", headerFields];
            //NSLog(@"response header -- %@", headers);
            if (myTask->m_bReceiveInFile) {
                NSRange n = [myTask->rcvFilePath rangeOfString:@"|"] ;
                if (n.location == NSNotFound)
                    myTask.resultData = (NSMutableData*)myTask->rcvFilePath;
                else
                    myTask.resultData = (NSMutableData*)([myTask->rcvFilePath substringFromIndex:NSMaxRange(n)]);
            }
            else
                myTask.resultData = [[NSMutableData alloc] init];
            
            
//            NSError *error;
//            NSData *jsonData = [NSJSONSerialization dataWithJSONObject:headerFields
//                                                              options:NSJSONWritingPrettyPrinted error:&error];
//            NSString *jsonString = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
            SendHttpHeaderReadyEvent(*myTask->mCB, myTask.strID,
                                                    (int)((NSHTTPURLResponse*)[dataTask response]).statusCode,
                                     headerFields);
        }
        if (myTask->m_bReceiveInFile){
            NSHTTPURLResponse* urlResponse = (NSHTTPURLResponse*)[dataTask response];
            if( urlResponse.statusCode != 200 ) {
                //Follow up android rule
                NSMutableDictionary *headerFields = [NSMutableDictionary dictionaryWithDictionary:urlResponse.allHeaderFields];
                NSURL* rspURL = [dataTask response].URL;
                NSString* baseURL = [[rspURL.scheme stringByAppendingString:@"://"] stringByAppendingString:rspURL.host];
                [headerFields setValue:baseURL forKey:@"request_base_uri"];
//                NSData *jsonData = [NSJSONSerialization dataWithJSONObject:headerFields
//                                                                   options:NSJSONWritingPrettyPrinted
//                                                                     error:nil];
//                NSString *headers = [[NSString alloc] initWithBytes:[jsonData bytes]
//                                                            length:[jsonData length]
//                                                            encoding:NSUTF8StringEncoding];
//                
                NSString *errorContent = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
                SendHttpResultEvent(*myTask->mCB, myTask.strID, (int)urlResponse.statusCode,
                                    headerFields, errorContent, false);
            }else{
                std::string filePath;
                filePath = ((NSString*)myTask.resultData).UTF8String;
                FILE *fpOut = (FILE *)fopen(filePath.c_str(), myTask->m_iReceivedBytes == 0? "wb" : "ab");
                if (fpOut) {
                    fwrite([data bytes], 1, data.length,fpOut);
                    fclose(fpOut);
                    myTask->m_iReceivedBytes += data.length;
                }
                else {
                    [dataTask cancel];
                    std::string errMsg = "Open file failed, cannot save data to file: ";
                    errMsg += filePath;
                    SendHttpFailedEvent(*myTask->mCB, myTask.strID, (int)NSURLErrorCannotCreateFile, errMsg.c_str());
                }
            }
        }
        else {
            // Append the received data to session data task
            [myTask.resultData appendData:data];
            myTask->m_iReceivedBytes += data.length;
        }
        SendHttpStatusEvent(*myTask->mCB,myTask.strID, false, myTask->m_iReceivedBytes, myTask->m_iReceivingTotal);
    }
}

- (void)URLSession:(NSURLSession *)session
              task:(NSURLSessionTask *)task
didCompleteWithError:(NSError *)error{
    //NSLog(@"%s",__func__);

    NPUrlTask* myTask = [self findTaskByDataTask:(NSURLSessionDataTask*)task];
    if (myTask != Nil) {
        //NSInteger statusCode = [(NSHTTPURLResponse*)[task response] statusCode];
        if (error == Nil){//} && ((myTask.resultData != Nil && myTask->m_iReceivedBytes > 0) || (statusCode >= 300 && statusCode < 400) || statusCode == 200)) {
            NSDictionary *allHeaders = ((NSHTTPURLResponse*)[task response]).allHeaderFields;
            // Convert the name of header items to lower case
            NSMutableDictionary *headerFields = [[NSMutableDictionary alloc] init];
            for (NSString* key in allHeaders){
                [headerFields setValue:allHeaders[key] forKey:key.lowercaseString];
            }
            NSURL* rspURL = [task response].URL;
            NSString* baseURL = [[rspURL.scheme stringByAppendingString:@"://"] stringByAppendingString:rspURL.host];
            [headerFields setValue:baseURL forKey:@"request_base_uri"];
            if (myTask->m_bReceiveInFile) {
                NSString *tmpFileName = myTask->rcvFilePath;
                NSRange n = [tmpFileName rangeOfString:@"|"] ;
                if (n.location != NSNotFound)
                    tmpFileName = [tmpFileName substringToIndex:n.location];
                SendHttpResultEvent(*myTask->mCB,myTask.strID,
                      (int)(((NSHTTPURLResponse*)[task response]).statusCode),
                       headerFields,
                       tmpFileName, true);
            }
            else {
                //NSString* newStr = [[NSString alloc] initWithData:myTask.resultData encoding:NSUTF8StringEncoding];
                NSStringEncoding rspBodyEncoding  = NSUTF8StringEncoding;
                NSString *strContentType = [headerFields objectForKey:@"content-type"];
                if(strContentType){
                   const char* pConentType=strContentType.UTF8String;
                   if(pConentType && *pConentType){
                       const char* pcharset = strstr(pConentType, "charset=");
                       if(pcharset){
                           pcharset +=strlen("charset=");
                           if(strcmp(pcharset,"ISO-8859-1")==0)
                               rspBodyEncoding = NSISOLatin1StringEncoding;
                       }
                   }
                }
                NSString* newStr = @"";
                if (myTask.resultData != Nil && myTask->m_iReceivedBytes > 0){
                    newStr = [[NSString alloc] initWithData:myTask.resultData encoding:rspBodyEncoding];
                }
                SendHttpResultEvent(*myTask->mCB,myTask.strID,
                              (int)((NSHTTPURLResponse*)[task response]).statusCode,
                              headerFields,
                              newStr == Nil ? @"" : newStr, false);
            }
        }
        else {
            if(error.code==-1001) //timeout}
                SendHttpFailedEvent(*myTask->mCB,myTask.strID, -1001, "Time out");
            else
                SendHttpFailedEvent(*myTask->mCB,myTask.strID, (int)error.code, error.localizedDescription.UTF8String);
        }
        NSLog(@"myTask state= %ld\n", myTask.myUrlTask.state);
        [self.urlTasks removeObject:myTask];
    }
}



- (int) sendHttpRequest:(SendHttpReqCB&&)cb
                    paramArray:(NSMutableArray *)paramArray
                    blob:(void*)blob
                    blob_len:(size_t)blob_len
{

    if (paramArray.count < 3)
        return 0;
    NSString* strRequestID = [paramArray objectAtIndex:0];
    //the network issue is not programmer coding error, such issue should be treated as connection/timeout error
//    NetworkStatus status = [Reachability2.sharedInstance currentReachabilityStatus];
//    if (status == NetworkStatusNotReachable) {
//        return -1;//means no network.
//        
//        //no callback if no network ...
//        
//        
//        //HttpReqManager::SendHttpFailedEvent(strRequestID.UTF8String, -1002, "No network connection");
//        //return true to let API enter a loop to consume the HttpFailEvent,
//        //thus the callback will be invoked if a callback is specified
//        //or return error object if no callback specified
//        //return true;
//    }
    
    
    NSString* strHTTPMethod = [paramArray objectAtIndex:1];
    NSString* strURL = [paramArray objectAtIndex:2];
    NSString* strHeaderPairs = Nil;
    NSString* strContent = Nil;
    NSString* receiveInFile = Nil;
    bool bReceiveInfile = false;
    if (paramArray.count > 3)
        strHeaderPairs = [paramArray objectAtIndex:3];
    if (paramArray.count > 4  && blob==nullptr && blob_len == 0)
        strContent = [paramArray objectAtIndex:4];
    
    if (paramArray.count > 5) {
        receiveInFile = [paramArray objectAtIndex:5];
        if (receiveInFile.length > 0)
            bReceiveInfile = true;
    }

    double iTimeOut = 100.0;
    if (paramArray.count > 6) {
        iTimeOut = [[paramArray objectAtIndex:6] doubleValue];
        if (iTimeOut <= 0)
            iTimeOut = 100.0;
    }

    //NSString *encodedUrl = [strURL stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    NSString *encodedUrl = [strURL stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
    NSURL *dataURL = [NSURL URLWithString:encodedUrl];
    NSMutableURLRequest *theRequest = [NSMutableURLRequest requestWithURL:dataURL];
    theRequest.timeoutInterval= iTimeOut;
    [theRequest setHTTPMethod:strHTTPMethod];
    
    int offset = 0;
    if (strHeaderPairs != Nil && strHeaderPairs.length > 0) {
        NSArray *headerItems = [strHeaderPairs componentsSeparatedByString:@"\n"];
        for (NSString* item in headerItems){
            NSRange index = [item rangeOfString:@":"];
            if (index.length > 0) {
                NSString *key = [item substringToIndex:index.location];
                NSString *value = [item substringFromIndex:index.location + 1];
                
                if( [key compare:@"npoffset"] == NSOrderedSame ){ //to support resuming download
                    offset = [value intValue];
                }
                [theRequest addValue:value forHTTPHeaderField:key];
            }
        }
    }

    [self createSession];
    NSURLSessionTask *task = Nil;
    if (blob==nullptr && blob_len == 0){
        if ([strContent hasPrefix:@"FILE:"]) {
            NSString *datFileName = [strContent substringFromIndex:5];
            if (![[NSFileManager defaultManager] fileExistsAtPath:datFileName]){
                //NSLog(@"HttpRequest could not send non-existed file:%@", datFileName);
//                g_pEngine->GetAppLog()->LogFormatMessage(LOG_WARNING, "SendHttpRequest: cannot send non-existed file:%s",datFileName.UTF8String);
                NSLog(@"SendHttpRequest: cannot send non-existed file:%s",datFileName.UTF8String);
                return 0;
            }
            NSURL *tmpPath = [NSURL fileURLWithPath:datFileName];
            NSString *msgLength = [NSString stringWithFormat:@"%llu",
                                   [[[NSFileManager defaultManager] attributesOfItemAtPath:tmpPath.path error:NULL] fileSize]];
            [theRequest setValue: msgLength forHTTPHeaderField:@"Content-Length"];
            task = [self.session uploadTaskWithRequest:theRequest fromFile:tmpPath];
        }
        else{
            if (strContent.length > 0){
                NSString *msgLength = [NSString stringWithFormat:@" %d",(int) [strContent length]];
                [theRequest setValue: msgLength forHTTPHeaderField:@"Content-Length"];
                [theRequest setHTTPBody: [strContent dataUsingEncoding:NSUTF8StringEncoding]];
            }
            task = [self.session dataTaskWithRequest:theRequest];
        }
    }else{
        NSLog(@"create blob task NPUrlTask %@",strRequestID);
        NSString *msgLength = [NSString stringWithFormat:@" %d",(int) blob_len];
        [theRequest setValue: msgLength forHTTPHeaderField:@"Content-Length"];
        //NSData * blobData= [NSData dataWithBytesNoCopy:blob length:blob_len freeWhenDone:NO];
        //NSData * blobData= [NSData dataWithBytesNoCopy:blob length:blob_len freeWhenDone:YES];
        NSData * blobData = [NSData dataWithBytes:blob length:blob_len];
        [theRequest setHTTPBody: blobData];
        task = [self.session dataTaskWithRequest:theRequest];
    }
    if (task != Nil) {
        //auto cnt = task.retainCount;
      NPUrlTask *myTask = [[NPUrlTask alloc] initWithID:strRequestID task:task cb:std::move(cb)];
        myTask->m_bReceiveInFile = bReceiveInfile;
        if( bReceiveInfile && offset ){
            myTask->m_iReceivedBytes = offset;
        }
        myTask->rcvFilePath = receiveInFile;
        //auto cnt2 = task.retainCount;
        
        [self.urlTasks addObject:myTask];
        [task resume];
    }
    else {
        //NSLog(@"HttpRequest could not create the request task.\n");
        return 0;
    }
    return 1;
}

@end
