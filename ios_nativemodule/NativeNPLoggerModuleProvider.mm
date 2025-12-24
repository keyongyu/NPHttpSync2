//
//  NativeNPLoggerModuleProvider.m
//  NPSync
//
//  Created by Yu Keyong on 23/12/25.
//

#import "NativeNPLoggerModuleProvider.h"
#import <ReactCommon/CallInvoker.h>
#import <ReactCommon/TurboModule.h>
#import "NativeNPSyncModule.h"

@implementation NativeNPLoggerModuleProvider

- (std::shared_ptr<facebook::react::TurboModule>)getTurboModule:
    (const facebook::react::ObjCTurboModule::InitParams &)params
{
  return std::make_shared<facebook::react::NativeNPLoggerModule>(params.jsInvoker);
}
@end
