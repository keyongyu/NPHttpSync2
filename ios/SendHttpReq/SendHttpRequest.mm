//
//  SendHttpRequest.mm
//  NPSync
//
//  Created by Yu Keyong on 24/12/25.
//
#include "SendHttpRequest.h"
#import <Foundation/Foundation.h>
#import "URLSessionManager.h"
#include <string>
int NPSync_SendHttpRequest(SendHttpReqCB&& cb,
                           const std::string& reqId,
                           const std::string& method,
                           const std::string& url,
                           const std::string& header,
                           const std::string& content,
                           const std::string& fileToBeSaved,
                           double timeout ,
                           void* blob, size_t blob_len)
{
  NSMutableArray *myArray = [NSMutableArray arrayWithCapacity:7];
  [myArray addObject:@(reqId.c_str())];
  [myArray addObject:@(method.c_str())];
  [myArray addObject:@(url.c_str())];
  [myArray addObject:@(header.c_str())];
  [myArray addObject:@(content.c_str())];
  [myArray addObject:@(fileToBeSaved.c_str())];
  [myArray addObject:@(timeout)];

  return [[URLSessionManager sharedInstance] sendHttpRequest:std::move(cb)
        paramArray:myArray  blob:blob blob_len:blob_len];
}
