//
//  SendHttpRequest.h
//  NPSync
//
//  Created by Yu Keyong on 24/12/25.
//
#include <react/bridging/Bridging.h>
#include <folly/dynamic.h>
#include <memory>
#include <functional>
using SendHttpReqCB=std::function<void (std::shared_ptr<folly::dynamic>)> ;
extern int NPSync_SendHttpRequest(SendHttpReqCB&& cb,
                                  const std::string& reqId,
                                  const std::string& method,
                                  const std::string& url,
                                  const std::string& header,
                                  const std::string& content,
                                  const std::string& fileToBeSaved,
                                  double timeout ,
                                  void* blob, size_t blob_len);
