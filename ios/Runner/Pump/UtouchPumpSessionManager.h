//
//  UtouchPumpSessionManager.h
//  Runner
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^UtouchPumpEventSink)(NSDictionary *event);

@interface UtouchPumpSessionManager : NSObject

+ (instancetype)sharedInstance;

- (void)initWithEventSink:(UtouchPumpEventSink)sink;
- (void)startScan;
- (void)stopScan;
- (void)connectWithMac:(NSString *)mac sn:(nullable NSString *)sn pairingCode:(nullable NSNumber *)pairingCode;
- (void)submitPairingCode:(int)code;
- (void)disconnect;
- (void)resetAfterUnbind;
- (void)ensureConnectedWithMac:(NSString *)mac sn:(nullable NSString *)sn pairingCode:(nullable NSNumber *)pairingCode;
- (BOOL)isSessionReady;
- (void)sendCommand:(int)cmd16 payloadHex:(nullable NSString *)payloadHex;
- (void)clearPendingHostCommands;

@end

NS_ASSUME_NONNULL_END
