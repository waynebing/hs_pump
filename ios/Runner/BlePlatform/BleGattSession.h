#import <CoreBluetooth/CoreBluetooth.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@class BleGattEngine;

@interface BleGattSession : NSObject <CBPeripheralDelegate>

@property (nonatomic, copy, readonly) NSString *sessionId;
@property (nonatomic, copy, readonly) NSString *deviceKind;
@property (nonatomic, copy, readonly) NSString *mac;
@property (nonatomic, weak, nullable) BleGattEngine *engine;
@property (nonatomic, strong, nullable) CBPeripheral *peripheral;

- (instancetype)initWithSessionId:(NSString *)sessionId
                       deviceKind:(NSString *)deviceKind
                              mac:(NSString *)mac;
- (void)setPreferredCharacteristicsWithService:(NSString *)serviceUuid
                                    notifyUuid:(NSString *)notifyUuid
                                     writeUuid:(NSString *)writeUuid;
- (void)setAutoEnableNotify:(BOOL)autoEnableNotify;
- (void)connectPeripheral:(CBPeripheral *)peripheral central:(CBCentralManager *)central;
- (void)disconnectCentral:(CBCentralManager *)central;
- (BOOL)isReady;
- (void)requestMtu:(NSInteger)mtu;
- (BOOL)writeCharacteristicWithService:(NSString *)serviceUuid
                    characteristicUuid:(NSString *)characteristicUuid
                             payloadHex:(NSString *)payloadHex
                              requestId:(NSString *)requestId;
- (BOOL)enableNotifyWithService:(NSString *)serviceUuid
             characteristicUuid:(NSString *)characteristicUuid;
- (BOOL)readCharacteristicWithService:(NSString *)serviceUuid
                   characteristicUuid:(NSString *)characteristicUuid;

- (void)startDiscoverServices;
- (void)emitConnectionState:(NSString *)state;
- (void)emitError:(NSString *)message;

@end

NS_ASSUME_NONNULL_END
