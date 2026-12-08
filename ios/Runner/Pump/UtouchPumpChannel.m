//
//  UtouchPumpChannel.m
//  Runner
//

#import "UtouchPumpChannel.h"
#import "UtouchPumpSessionManager.h"

static NSString *const kTag = @"UtouchPumpChannel";

NSString *const UtouchPumpMethodChannelName = @"com.hesi.care/utouch_pump";
NSString *const UtouchPumpEventChannelName = @"com.hesi.care/utouch_pump_events";

@interface UtouchPumpChannel () <FlutterStreamHandler>
@property (nonatomic, weak) FlutterViewController *controller;
@property (nonatomic, strong) FlutterMethodChannel *methodChannel;
@property (nonatomic, strong) FlutterEventChannel *eventChannel;
@property (nonatomic, copy, nullable) FlutterEventSink eventSink;
@end

@implementation UtouchPumpChannel

+ (void)initChannel:(FlutterViewController *)controller {
    UtouchPumpChannel *channel = [UtouchPumpChannel new];
    channel.controller = controller;
    channel.methodChannel = [FlutterMethodChannel methodChannelWithName:UtouchPumpMethodChannelName
                                                        binaryMessenger:controller.binaryMessenger];
    channel.eventChannel = [FlutterEventChannel eventChannelWithName:UtouchPumpEventChannelName
                                                     binaryMessenger:controller.binaryMessenger];
    [channel.methodChannel setMethodCallHandler:^(FlutterMethodCall *call, FlutterResult result) {
        [channel handleMethodCall:call result:result];
    }];
    [channel.eventChannel setStreamHandler:channel];
    [[UtouchPumpSessionManager sharedInstance] initWithEventSink:^(NSDictionary *event) {
        if (channel.eventSink) {
            channel.eventSink(event);
        }
    }];
}

- (void)handleMethodCall:(FlutterMethodCall *)call result:(FlutterResult)result {
    UtouchPumpSessionManager *mgr = [UtouchPumpSessionManager sharedInstance];
    if ([call.method isEqualToString:@"startScan"]) {
        ECLog(@"%@ method startScan", kTag);
        [mgr startScan];
        result(@YES);
    } else if ([call.method isEqualToString:@"stopScan"]) {
        ECLog(@"%@ method stopScan", kTag);
        [mgr stopScan];
        result(@YES);
    } else if ([call.method isEqualToString:@"connect"]) {
        NSDictionary *args = [call.arguments isKindOfClass:[NSDictionary class]] ? call.arguments : @{};
        NSString *mac = args[@"mac"];
        NSString *sn = args[@"sn"];
        NSNumber *pairingCode = args[@"pairingCode"];
        [mgr connectWithMac:mac sn:sn pairingCode:pairingCode];
        result(@YES);
    } else if ([call.method isEqualToString:@"submitPairingCode"]) {
        NSDictionary *args = [call.arguments isKindOfClass:[NSDictionary class]] ? call.arguments : @{};
        NSNumber *code = args[@"code"];
        if (!code) {
            result([FlutterError errorWithCode:@"invalid" message:@"pairing code required" details:nil]);
            return;
        }
        [mgr submitPairingCode:code.intValue];
        result(@YES);
    } else if ([call.method isEqualToString:@"disconnect"]) {
        [mgr disconnect];
        result(@YES);
    } else if ([call.method isEqualToString:@"resetAfterUnbind"]) {
        ECLog(@"%@ method resetAfterUnbind", kTag);
        [mgr resetAfterUnbind];
        result(@YES);
    } else if ([call.method isEqualToString:@"ensureConnected"]) {
        NSDictionary *args = [call.arguments isKindOfClass:[NSDictionary class]] ? call.arguments : @{};
        NSString *mac = args[@"mac"];
        NSString *sn = args[@"sn"];
        NSNumber *pairingCode = args[@"pairingCode"];
        [mgr ensureConnectedWithMac:mac sn:sn pairingCode:pairingCode];
        result(@([mgr isSessionReady]));
    } else if ([call.method isEqualToString:@"isSessionReady"]) {
        result(@([mgr isSessionReady]));
    } else if ([call.method isEqualToString:@"sendCommand"]) {
        NSDictionary *args = [call.arguments isKindOfClass:[NSDictionary class]] ? call.arguments : @{};
        NSNumber *cmd = args[@"cmd"];
        if (!cmd) {
            result([FlutterError errorWithCode:@"invalid" message:@"cmd required" details:nil]);
            return;
        }
        NSString *payloadHex = args[@"payloadHex"];
        [mgr sendCommand:cmd.intValue payloadHex:payloadHex];
        result(@YES);
    } else if ([call.method isEqualToString:@"clearPendingHostCommands"]) {
        [mgr clearPendingHostCommands];
        result(@YES);
    } else {
        result(FlutterMethodNotImplemented);
    }
}

#pragma mark - FlutterStreamHandler

- (FlutterError *)onListenWithArguments:(id)arguments eventSink:(FlutterEventSink)events {
    self.eventSink = events;
    ECLog(@"%@ event channel listen", kTag);
    return nil;
}

- (FlutterError *)onCancelWithArguments:(id)arguments {
    self.eventSink = nil;
    ECLog(@"%@ event channel cancel", kTag);
    return nil;
}

@end
