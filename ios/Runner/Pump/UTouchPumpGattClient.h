//
//  UTouchPumpGattClient.h
//  Runner
//

#import <Foundation/Foundation.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import "UTouchPumpProtocol.h"

NS_ASSUME_NONNULL_BEGIN

@protocol UTouchPumpGattClientListener <NSObject>
- (void)onConnectionState:(PumpConnectionState)state address:(NSString *)address;
- (void)onSessionKeyDerived:(NSData *)sessionKey16;
- (void)onPairingCodeRequired;
- (void)onPairingCodeResult:(int)result;
- (void)onSessionReady;
- (void)onHostCommandFinished:(int)completedCmd16;
- (void)onPlainFrame:(NSData *)frame;
- (void)onError:(NSString *)message;
@end

@interface UTouchPumpGattClient : NSObject <CBPeripheralDelegate, UTouchPumpPlainFrameConsumer>

@property (nonatomic, weak, nullable) id<UTouchPumpGattClientListener> listener;
@property (nonatomic, strong, readonly, nullable) CBPeripheral *peripheral;
@property (nonatomic, readonly) PumpSessionAuth *authState;

- (void)connect:(CBPeripheral *)peripheral savedPairingCode:(nullable NSNumber *)savedSixDigitPairingCodeOrNull;
- (void)disconnectAndClose;
- (void)submitPairingCode:(int)sixDigitDecimal;
- (void)prepareForPairingRetry;
/// 由 [UtouchPumpSessionManager] 在 CBCentralManager 连接/断开回调中转发。
- (void)onCentralConnected:(CBPeripheral *)peripheral;
- (void)onCentralDisconnected:(CBPeripheral *)peripheral;
- (void)sendHostCommand:(int)cmd16 afterCmd:(nullable NSData *)afterCmd;
- (void)clearPendingHostCommands;
- (BOOL)isReady;
- (BOOL)isConnecting;
- (BOOL)isConnectStalled:(NSTimeInterval)timeoutMs;
- (nullable NSData *)getSessionKey;

@end

NS_ASSUME_NONNULL_END
