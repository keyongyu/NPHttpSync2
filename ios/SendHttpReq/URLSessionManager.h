#import <Foundation/Foundation.h>
#include <react/bridging/Bridging.h>
#include "SendHttpRequest.h"
NS_ASSUME_NONNULL_BEGIN
@interface URLSessionManager : NSObject <NSURLSessionDelegate, NSURLSessionTaskDelegate, NSURLSessionDataDelegate> {
@private
//  facebook::react::AsyncCallback<facebook::jsi::Value> mCB;
}

+(URLSessionManager *)sharedInstance;
-(int)sendHttpRequest:(SendHttpReqCB&&)cb paramArray:(NSMutableArray *)paramArray  blob:(void*)blob blob_len:(size_t)blob_len;
//-(void)setAsyncCallback:(facebook::react::AsyncCallback<facebook::jsi::Value>&&) cb;
@end
NS_ASSUME_NONNULL_END
