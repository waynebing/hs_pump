#import "CgmSdkBridgeChannel.h"
#import "BLEManager.h"
#import <Flutter/Flutter.h>

@implementation CgmSdkBridgeChannel

+ (NSString *)methodChannelName {
    return @"com.hesi.care/cgm_sdk_bridge";
}

- (instancetype)initWithMessenger:(NSObject<FlutterBinaryMessenger> *)messenger {
    self = [super init];
    if (self) {
        FlutterMethodChannel *channel = [FlutterMethodChannel
            methodChannelWithName:[CgmSdkBridgeChannel methodChannelName]
                  binaryMessenger:messenger];
        [channel setMethodCallHandler:^(FlutterMethodCall *call, FlutterResult result) {
            if ([call.method isEqualToString:@"correctGlucose"]) {
                NSDictionary *params = [call.arguments isKindOfClass:[NSDictionary class]] ? call.arguments : @{};
                [[BLEManager shared] handleCorrectGluDataWithAdr:params[@"macAddress"]
                                                originalValues:params[@"originalValues"]
                                            prevOriginalValues:params[@"prevOriginalValues"]
                                                prevGlucoseVal:params[@"prevGlucoseVal"]
                                                           mK2:params[@"mK2"]
                                                        preIndex:params[@"preIndex"]
                                                        addition:params[@"addition"]
                                                          result:result];
                return;
            }
            result(FlutterMethodNotImplemented);
        }];
    }
    return self;
}

@end
