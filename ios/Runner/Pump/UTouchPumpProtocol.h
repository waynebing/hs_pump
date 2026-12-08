//
//  UTouchPumpProtocol.h
//  Runner
//
//  uAP_550S 胰岛素泵 BLE 协议：常量、帧、加解密、CRC、广播解析、入站路由。
//

#import <Foundation/Foundation.h>
#import <CoreBluetooth/CoreBluetooth.h>

NS_ASSUME_NONNULL_BEGIN

#pragma mark - Connection state

typedef NS_ENUM(NSInteger, PumpConnectionState) {
    PumpConnectionStateConnecting = 0,
    PumpConnectionStateConnected,
    PumpConnectionStateDisconnected,
};

#pragma mark - Session auth (mutable during handshake)

@interface PumpSessionAuth : NSObject
@property (nonatomic, assign) BOOL awaitingPairingInput;
@property (nonatomic, assign) BOOL authenticated;
@end

#pragma mark - Pairing result (protocol 3.4.2)

@interface PumpPairingResult : NSObject
+ (int)codeSuccess;
+ (int)codeWrongOnce;
+ (int)codeWrongTwice;
+ (BOOL)isSuccess:(int)resultCode;
+ (BOOL)canRetry:(int)resultCode;
+ (BOOL)isFinalFailure:(int)resultCode;
@end

#pragma mark - Constants

extern CBUUID *UTouchPumpServiceUUID(void);
extern CBUUID *UTouchPumpCharacteristicUUID(void);
extern CBUUID *UTouchPumpDescriptorUUID(void);

extern const int UTouchPumpHeader;
extern const int UTouchPumpTail;
extern const uint8_t UTouchPumpResHost;
extern const uint8_t UTouchPumpResPump;

extern const int UTouchPumpCmdPairRequest;
extern const int UTouchPumpCmdPairCode;
extern const int UTouchPumpCmdHostDisconnect;
extern const int UTouchPumpCmdHistoryLargeBolus;
extern const int UTouchPumpCmdHistoryTempBasal;
extern const int UTouchPumpCmdHistoryChangeMed;
extern const int UTouchPumpCmdHistoryDailyTotal;
extern const int UTouchPumpCmdHistoryAlarm;
extern const int UTouchPumpCmdHistoryDone;
extern const int UTouchPumpCmdHistoryRecentBolus2H;
extern const int UTouchPumpCmdHistoryRecentTemp5H;
extern const int UTouchPumpCmdQueryHistoryIndex;
extern const int UTouchPumpCmdQueryHistoryFromIndex;
extern const int UTouchPumpCmdQueryDeliveryStatus;
extern const int UTouchPumpCmdQueryBasicStatus;
extern const int UTouchPumpCmdQueryAlarmStatus;
extern const int UTouchPumpCmdQuerySquareWaveBolusStatus;
extern const int UTouchPumpCmdQueryPercentTempBasalStatus;
extern const int UTouchPumpCmdQueryAbsoluteTempBasalStatus;
extern const int UTouchPumpCmdQueryMaxLimits;
extern const int UTouchPumpCmdQueryBasalProfile;
extern const int UTouchPumpCmdQueryBasalMode;
extern const int UTouchPumpCmdSetBasalProfile48;
extern const int UTouchPumpCmdSetPresetBolus;
extern const int UTouchPumpCmdGetPresetBolus;
extern const int UTouchPumpCmdGetPumpTime;
extern const int UTouchPumpCmdSetPumpTime;

extern const int UTouchPumpObfuscatedKeyLen;
extern const int UTouchPumpAesKeyLen;

extern const int UTouchPumpAdTypeDeviceSn;
extern const int UTouchPumpServiceUuid16;

#pragma mark - Frame codec

@interface UTouchPumpFrame : NSObject
+ (NSData *)buildHostPlainFrameWithCmd16:(int)cmd16 afterCmd:(nullable NSData *)afterCmd;
+ (NSData *)buildPairingRequest;
+ (NSData *)buildPairingCodeFrame:(int)sixDigitDecimalCode;
+ (NSData *)buildHostDisconnect;
+ (nullable NSArray<NSNumber *> *)findFirstCompleteFrameSpan:(NSData *)buf;
+ (NSData *)sliceFrame:(NSData *)buf offset:(int)offset frameLen:(int)frameLen;
+ (int)readCommand:(NSData *)frame;
+ (int)readCommandLe:(NSData *)frame;
+ (int)readResByte:(NSData *)frame;
+ (BOOL)isPumpOrigin:(NSData *)frame;
+ (NSData *)readPayload:(NSData *)frame;
@end

#pragma mark - Crypto

@interface UTouchPumpCrypto : NSObject
+ (nullable NSData *)generateKey:(NSData *)input64;
+ (nullable NSData *)aesEcbEncrypt:(NSData *)key16 plain:(NSData *)plain;
+ (nullable NSData *)aesEcbDecrypt:(NSData *)key16 cipher:(NSData *)cipher;
+ (NSData *)pkcsZeroPad:(NSData *)plain;
+ (void)writeUint16Le:(NSMutableData *)buf offset:(int)offset value:(int)value;
+ (int)readUint16Le:(NSData *)buf offset:(int)offset;
+ (void)writeUint16Be:(NSMutableData *)buf offset:(int)offset value:(int)value;
+ (int)readUint16Be:(NSData *)buf offset:(int)offset;
@end

#pragma mark - CRC16

@interface UTouchPumpCrc16 : NSObject
+ (int)modbus:(NSData *)data offset:(int)offset length:(int)length;
+ (void)writeLe:(NSMutableData *)packet crcOffset:(int)crcOffset crc:(int)crc;
@end

#pragma mark - Transport util

@interface PumpTransportUtil : NSObject
+ (NSString *)formatCmdHex:(int)cmd16;
+ (BOOL)isPumpResponseFrame:(NSData *)frame;
+ (BOOL)isIndexedHistoryStreamBatchEnd:(NSData *)frame;
+ (BOOL)expectsHistoryStreamDone:(int)cmd16;
@end

#pragma mark - Advertisement parser

@interface UTouchPumpAdvertisementParser : NSObject
+ (BOOL)isLikelyUtouchPump:(CBPeripheral *)peripheral advertisementData:(NSDictionary<NSString *, id> *)advertisementData;
+ (NSString *)parseDisplaySn:(CBPeripheral *)peripheral advertisementData:(NSDictionary<NSString *, id> *)advertisementData;
+ (BOOL)advertisementHasPumpServiceUuid:(NSDictionary<NSString *, id> *)advertisementData;
+ (BOOL)isPumpServiceUuid:(CBUUID *)uuid;
+ (BOOL)isPumpCommCharacteristicUuid:(CBUUID *)uuid;
+ (BOOL)isValidPumpDisplaySn:(NSString *)sn;
+ (nullable NSString *)parseSnFromAdType24:(NSData *)raw;
+ (NSString *)mergedAdvertisementFingerprintHex:(NSDictionary<NSString *, id> *)advertisementData;
+ (void)logPumpScanAdvertisementDebug:(CBPeripheral *)peripheral
                               packet:(NSDictionary<NSString *, id> *)packet
                               merged:(NSDictionary<NSString *, id> *)merged
                                 rssi:(NSNumber *)rssi;
+ (BOOL)isPumpLikeBroadcastName:(NSString *)name;
@end

#pragma mark - Notify pipeline

@protocol UTouchPumpPlainFrameConsumer <NSObject>
- (void)onCompletePlainFrame:(NSData *)frame;
@end

@interface UTouchPumpNotifyPipeline : NSObject
- (void)reset;
- (BOOL)feedCipherChunk:(NSData *)sessionKey16 chunk:(NSData *)chunk consumer:(id<UTouchPumpPlainFrameConsumer>)consumer;
@end

#pragma mark - Outbound operations

@interface UTouchPumpOutboundOp : NSObject
@property (nonatomic, copy) NSString *operationName;
@property (nonatomic, copy) NSData * _Nullable (^buildPlainFrame)(void);
+ (instancetype)pairingRequest;
+ (instancetype)pairingCode:(int)sixDigitDecimalCode;
+ (instancetype)hostDisconnect;
+ (instancetype)hostCommand:(int)cmd16 afterCmd:(nullable NSData *)afterCmd;
@end

#pragma mark - Inbound router

@protocol UTouchPumpGattClientListener;

@interface UtouchPumpInboundRouter : NSObject
+ (void)routePlainFrame:(NSData *)frame
               listener:(id<UTouchPumpGattClientListener>)listener
                   auth:(PumpSessionAuth *)auth;
@end

NS_ASSUME_NONNULL_END
