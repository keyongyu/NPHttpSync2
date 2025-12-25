//
//  NativeNPSyncModuleProvider.m
//  NPSync
//
//  Created by Yu Keyong on 23/12/25.
//

#import "NativeNPSyncModuleProvider.h"
#import <ReactCommon/CallInvoker.h>
#import <ReactCommon/TurboModule.h>
#import "NativeNPSyncModule.h"

@implementation NativeNPSyncModuleProvider

- (std::shared_ptr<facebook::react::TurboModule>)getTurboModule:
    (const facebook::react::ObjCTurboModule::InitParams &)params
{
  return std::make_shared<facebook::react::NativeNPSyncModule>(params.jsInvoker);
}
@end
