#import "BlePlatformChannel.h"
#import "BleGattEngine.h"

@interface BlePlatformChannel () <FlutterStreamHandler>
@property (nonatomic, strong) FlutterEventSink eventSink;
@end

@implementation BlePlatformChannel

+ (NSString *)methodChannelName {
    return @"com.hesi.care/ble_platform";
}

+ (NSString *)eventChannelName {
    return @"com.hesi.care/ble_platform_events";
}

- (instancetype)initWithMessenger:(NSObject<FlutterBinaryMessenger> *)messenger {
    self = [super init];
    if (self) {
        FlutterMethodChannel *method = [FlutterMethodChannel
            methodChannelWithName:[BlePlatformChannel methodChannelName]
                  binaryMessenger:messenger];
        FlutterEventChannel *event = [FlutterEventChannel
            eventChannelWithName:[BlePlatformChannel eventChannelName]
                 binaryMessenger:messenger];
        __weak typeof(self) weakSelf = self;
        [[BleGattEngine shared] setEventSink:^(NSDictionary *event) {
            if (weakSelf.eventSink) {
                weakSelf.eventSink(event);
            }
        }];
        [method setMethodCallHandler:^(FlutterMethodCall *call, FlutterResult result) {
            [weakSelf handleMethodCall:call result:result];
        }];
        [event setStreamHandler:self];
    }
    return self;
}

- (void)handleMethodCall:(FlutterMethodCall *)call result:(FlutterResult)result {
    BleGattEngine *engine = [BleGattEngine shared];
    NSDictionary *args = [call.arguments isKindOfClass:[NSDictionary class]] ? call.arguments : @{};
    if ([call.method isEqualToString:@"startScan"]) {
        NSArray *serviceUuids = args[@"serviceUuids"];
        result(@([engine startScan:[serviceUuids isKindOfClass:[NSArray class]] ? serviceUuids : @[]]));
    } else if ([call.method isEqualToString:@"stopScan"]) {
        result(@([engine stopScan]));
    } else if ([call.method isEqualToString:@"connect"]) {
        NSNumber *autoEnableNotify = args[@"autoEnableNotify"];
        result(@([engine connectWithSessionId:args[@"sessionId"] ?: @""
                                    deviceKind:args[@"deviceKind"] ?: @""
                                           mac:args[@"mac"] ?: @""
                                   serviceUuid:args[@"serviceUuid"] ?: @""
                                    notifyUuid:args[@"notifyUuid"] ?: @""
                                     writeUuid:args[@"writeUuid"] ?: @""
                               autoEnableNotify:autoEnableNotify ? autoEnableNotify.boolValue : YES]));
    } else if ([call.method isEqualToString:@"disconnect"]) {
        result(@([engine disconnectSessionId:args[@"sessionId"] ?: @""]));
    } else if ([call.method isEqualToString:@"isSessionReady"]) {
        result(@([engine isSessionReady:args[@"sessionId"] ?: @""]));
    } else if ([call.method isEqualToString:@"requestMtu"]) {
        NSNumber *mtu = args[@"mtu"];
        result(@([engine requestMtu:args[@"sessionId"] ?: @""
                                mtu:mtu ? mtu.integerValue : 247]));
    } else if ([call.method isEqualToString:@"writeCharacteristic"]) {
        result(@([engine writeCharacteristicForSession:args[@"sessionId"] ?: @""
                                           serviceUuid:args[@"serviceUuid"] ?: @""
                                    characteristicUuid:args[@"characteristicUuid"] ?: @""
                                            payloadHex:args[@"payloadHex"] ?: @""
                                             requestId:args[@"requestId"] ?: @""]));
    } else if ([call.method isEqualToString:@"enableNotify"]) {
        result(@([engine enableNotifyForSession:args[@"sessionId"] ?: @""
                                    serviceUuid:args[@"serviceUuid"] ?: @""
                             characteristicUuid:args[@"characteristicUuid"] ?: @""]));
    } else if ([call.method isEqualToString:@"readCharacteristic"]) {
        result(@([engine readCharacteristicForSession:args[@"sessionId"] ?: @""
                                           serviceUuid:args[@"serviceUuid"] ?: @""
                                    characteristicUuid:args[@"characteristicUuid"] ?: @""]));
    } else {
        result(FlutterMethodNotImplemented);
    }
}

#pragma mark - FlutterStreamHandler

- (FlutterError *)onListenWithArguments:(id)arguments eventSink:(FlutterEventSink)events {
    self.eventSink = events;
    return nil;
}

- (FlutterError *)onCancelWithArguments:(id)arguments {
    self.eventSink = nil;
    return nil;
}

@end
