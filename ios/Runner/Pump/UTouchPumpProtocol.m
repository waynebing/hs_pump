//
//  UTouchPumpProtocol.m
//  Runner
//

#import "UTouchPumpProtocol.h"
#import "UTouchPumpGattClient.h"
#import "ByteUtil.h"
#import <CommonCrypto/CommonCrypto.h>

#pragma mark - Constants

static CBUUID *sServiceUUID;
static CBUUID *sCharUUID;
static CBUUID *sDescUUID;

CBUUID *UTouchPumpServiceUUID(void) {
    if (!sServiceUUID) {
        sServiceUUID = [CBUUID UUIDWithString:@"00004d35-0000-1000-8000-00805f9b34fb"];
    }
    return sServiceUUID;
}

CBUUID *UTouchPumpCharacteristicUUID(void) {
    if (!sCharUUID) {
        sCharUUID = [CBUUID UUIDWithString:@"0000ffe8-0000-1000-8000-00805f9b34fb"];
    }
    return sCharUUID;
}

CBUUID *UTouchPumpDescriptorUUID(void) {
    if (!sDescUUID) {
        sDescUUID = [CBUUID UUIDWithString:@"00002902-0000-1000-8000-00805f9b34fb"];
    }
    return sDescUUID;
}

const int UTouchPumpHeader = 0x7e7e;
const int UTouchPumpTail = 0x2e2e;
const uint8_t UTouchPumpResHost = 0xf1;
const uint8_t UTouchPumpResPump = 0xf2;

const int UTouchPumpCmdPairRequest = 0x1010;
const int UTouchPumpCmdPairCode = 0x1030;
const int UTouchPumpCmdHostDisconnect = 0x0105;
const int UTouchPumpCmdHistoryLargeBolus = 0x0131;
const int UTouchPumpCmdHistoryTempBasal = 0x0a31;
const int UTouchPumpCmdHistoryChangeMed = 0x0831;
const int UTouchPumpCmdHistoryDailyTotal = 0x0231;
const int UTouchPumpCmdHistoryAlarm = 0x0531;
const int UTouchPumpCmdHistoryDone = 0xf131;
const int UTouchPumpCmdHistoryRecentBolus2H = 0x0631;
const int UTouchPumpCmdHistoryRecentTemp5H = 0x0133;
const int UTouchPumpCmdQueryHistoryIndex = 0x0283;
const int UTouchPumpCmdQueryHistoryFromIndex = 0x0293;
const int UTouchPumpCmdQueryDeliveryStatus = 0x0303;
const int UTouchPumpCmdQueryBasicStatus = 0x0a02;
const int UTouchPumpCmdQueryAlarmStatus = 0x0206;
const int UTouchPumpCmdQuerySquareWaveBolusStatus = 0x0702;
const int UTouchPumpCmdQueryPercentTempBasalStatus = 0x0502;
const int UTouchPumpCmdQueryAbsoluteTempBasalStatus = 0x0d02;
const int UTouchPumpCmdQueryMaxLimits = 0x0532;
const int UTouchPumpCmdQueryBasalProfile = 0x0273;
const int UTouchPumpCmdQueryBasalMode = 0x0c32;
const int UTouchPumpCmdSetBasalProfile48 = 0x0243;
const int UTouchPumpCmdSetPresetBolus = 0x0253;
const int UTouchPumpCmdGetPresetBolus = 0x0263;
const int UTouchPumpCmdControlInfusionPause = 0x02E3;
const int UTouchPumpCmdGetPumpTime = 0x0a32;
const int UTouchPumpCmdSetPumpTime = 0x0a33;
const int UTouchPumpObfuscatedKeyLen = 64;
const int UTouchPumpAesKeyLen = 16;
const int UTouchPumpAdTypeDeviceSn = 0x24;
const int UTouchPumpServiceUuid16 = 0x4D35;

#pragma mark - PumpSessionAuth

@implementation PumpSessionAuth
@end

#pragma mark - PumpPairingResult

@implementation PumpPairingResult
+ (int)codeSuccess { return 1; }
+ (int)codeWrongOnce { return 2; }
+ (int)codeWrongTwice { return 3; }
+ (BOOL)isSuccess:(int)resultCode { return resultCode == 1; }
+ (BOOL)canRetry:(int)resultCode { return resultCode == 2; }
+ (BOOL)isFinalFailure:(int)resultCode {
    return resultCode == 3 || (resultCode != 1 && resultCode != 2);
}
@end

#pragma mark - UTouchPumpCrc16

@implementation UTouchPumpCrc16
+ (int)modbus:(NSData *)data offset:(int)offset length:(int)length {
    int crc = 0xffff;
    const uint8_t *bytes = data.bytes;
    for (int i = 0; i < length; i++) {
        crc ^= (bytes[offset + i] & 0xff);
        for (int b = 0; b < 8; b++) {
            if ((crc & 1) != 0) {
                crc = (crc >> 1) ^ 0xa001;
            } else {
                crc >>= 1;
            }
        }
    }
    return crc & 0xffff;
}

+ (void)writeLe:(NSMutableData *)packet crcOffset:(int)crcOffset crc:(int)crc {
    uint8_t lo = (uint8_t)(crc & 0xff);
    uint8_t hi = (uint8_t)((crc >> 8) & 0xff);
    [packet replaceBytesInRange:NSMakeRange(crcOffset, 1) withBytes:&lo];
    [packet replaceBytesInRange:NSMakeRange(crcOffset + 1, 1) withBytes:&hi];
}
@end

#pragma mark - UTouchPumpCrypto

@implementation UTouchPumpCrypto

+ (nullable NSData *)generateKey:(NSData *)input64 {
    if (!input64 || input64.length < UTouchPumpObfuscatedKeyLen) {
        return nil;
    }
    const uint8_t *input = input64.bytes;
    uint8_t output[UTouchPumpAesKeyLen];
    memset(output, 0, sizeof(output));
    for (int i = 0; i < 64; i++) {
        int v = input[i] & 0xff;
        output[i % 16] = (uint8_t)((output[i % 16] & 0xff) ^ v);
        output[(i + 5) % 16] = (uint8_t)(((output[(i + 5) % 16] & 0xff) + v) & 0xff);
        int rot = ((v >> 4) | (v << 4)) & 0xff;
        output[(i + 11) % 16] = (uint8_t)((output[(i + 11) % 16] & 0xff) ^ rot);
    }
    for (int i = 0; i < 16; i++) {
        int a = output[i] & 0xff;
        int b = output[(i + 7) % 16] & 0xff;
        int c = output[(i + 13) % 16] & 0xff;
        output[i] = (uint8_t)((((a + b) & 0xff) ^ c) & 0xff);
    }
    return [NSData dataWithBytes:output length:UTouchPumpAesKeyLen];
}

+ (nullable NSData *)aesEcbEncrypt:(NSData *)key16 plain:(NSData *)plain {
    NSData *padded = [self pkcsZeroPad:plain];
    return [self aesEcbTransform:padded key:key16 encrypt:YES];
}

+ (nullable NSData *)aesEcbDecrypt:(NSData *)key16 cipher:(NSData *)cipher {
    if (!cipher || cipher.length == 0 || (cipher.length % 16) != 0) {
        return nil;
    }
    return [self aesEcbTransform:cipher key:key16 encrypt:NO];
}

+ (nullable NSData *)aesEcbTransform:(NSData *)data key:(NSData *)key16 encrypt:(BOOL)encrypt {
    if (!key16 || key16.length != UTouchPumpAesKeyLen || !data) {
        return nil;
    }
    size_t outLen = data.length + kCCBlockSizeAES128;
    void *outBuf = malloc(outLen);
    if (!outBuf) return nil;
    size_t moved = 0;
    CCCryptorStatus status = CCCrypt(encrypt ? kCCEncrypt : kCCDecrypt,
                                     kCCAlgorithmAES,
                                     kCCOptionECBMode,
                                     key16.bytes, key16.length,
                                     NULL,
                                     data.bytes, data.length,
                                     outBuf, outLen,
                                     &moved);
    if (status != kCCSuccess) {
        free(outBuf);
        ECLog(@"UTouchPumpCrypto AES %@ failed: %d", encrypt ? @"encrypt" : @"decrypt", status);
        return nil;
    }
    NSData *result = [NSData dataWithBytesNoCopy:outBuf length:moved freeWhenDone:YES];
    return result;
}

+ (NSData *)pkcsZeroPad:(NSData *)plain {
    int rem = (int)(plain.length % 16);
    int pad = rem == 0 ? 0 : 16 - rem;
    if (pad == 0) {
        return plain;
    }
    NSMutableData *padded = [NSMutableData dataWithData:plain];
    uint8_t zero = 0;
    for (int i = 0; i < pad; i++) {
        [padded appendBytes:&zero length:1];
    }
    return padded;
}

+ (void)writeUint16Le:(NSMutableData *)buf offset:(int)offset value:(int)value {
    uint8_t b0 = (uint8_t)(value & 0xff);
    uint8_t b1 = (uint8_t)((value >> 8) & 0xff);
    [buf replaceBytesInRange:NSMakeRange(offset, 1) withBytes:&b0];
    [buf replaceBytesInRange:NSMakeRange(offset + 1, 1) withBytes:&b1];
}

+ (int)readUint16Le:(NSData *)buf offset:(int)offset {
    const uint8_t *b = buf.bytes;
    return (b[offset] & 0xff) | ((b[offset + 1] & 0xff) << 8);
}

+ (void)writeUint16Be:(NSMutableData *)buf offset:(int)offset value:(int)value {
    uint8_t b0 = (uint8_t)((value >> 8) & 0xff);
    uint8_t b1 = (uint8_t)(value & 0xff);
    [buf replaceBytesInRange:NSMakeRange(offset, 1) withBytes:&b0];
    [buf replaceBytesInRange:NSMakeRange(offset + 1, 1) withBytes:&b1];
}

+ (int)readUint16Be:(NSData *)buf offset:(int)offset {
    const uint8_t *b = buf.bytes;
    return ((b[offset] & 0xff) << 8) | (b[offset + 1] & 0xff);
}

@end

#pragma mark - UTouchPumpFrame

@implementation UTouchPumpFrame

+ (NSData *)buildHostPlainFrameWithCmd16:(int)cmd16 afterCmd:(NSData *)afterCmd {
    NSData *rest = afterCmd ?: [NSData data];
    int innerLen = 1 + 2 + (int)rest.length;
    int total = 2 + 1 + innerLen + 2 + 2;
    NSMutableData *p = [NSMutableData dataWithLength:total];
    uint8_t *bytes = p.mutableBytes;
    int i = 0;
    bytes[i++] = 0x7e;
    bytes[i++] = 0x7e;
    bytes[i++] = (uint8_t)innerLen;
    bytes[i++] = UTouchPumpResHost;
    [UTouchPumpCrypto writeUint16Le:p offset:i value:cmd16];
    i += 2;
    if (rest.length > 0) {
        [p replaceBytesInRange:NSMakeRange(i, rest.length) withBytes:rest.bytes];
        i += (int)rest.length;
    }
    int crc = [UTouchPumpCrc16 modbus:p offset:3 length:innerLen];
    [UTouchPumpCrc16 writeLe:p crcOffset:i crc:crc];
    i += 2;
    bytes[i++] = 0x2e;
    bytes[i++] = 0x2e;
    return p;
}

+ (NSData *)buildPairingRequest {
    uint8_t zeros[4] = {0, 0, 0, 0};
    return [self buildHostPlainFrameWithCmd16:UTouchPumpCmdPairRequest
                                     afterCmd:[NSData dataWithBytes:zeros length:4]];
}

+ (NSData *)buildPairingCodeFrame:(int)sixDigitDecimalCode {
    if (sixDigitDecimalCode < 0 || sixDigitDecimalCode > 999999) {
        @throw [NSException exceptionWithName:NSInvalidArgumentException
                                       reason:@"pairing code must be 0..999999"
                                     userInfo:nil];
    }
    uint8_t code[4] = {
        (uint8_t)((sixDigitDecimalCode >> 24) & 0xff),
        (uint8_t)((sixDigitDecimalCode >> 16) & 0xff),
        (uint8_t)((sixDigitDecimalCode >> 8) & 0xff),
        (uint8_t)(sixDigitDecimalCode & 0xff)
    };
    return [self buildHostPlainFrameWithCmd16:UTouchPumpCmdPairCode
                                     afterCmd:[NSData dataWithBytes:code length:4]];
}

+ (NSData *)buildHostDisconnect {
    return [self buildHostPlainFrameWithCmd16:UTouchPumpCmdHostDisconnect afterCmd:nil];
}

+ (nullable NSArray<NSNumber *> *)findFirstCompleteFrameSpan:(NSData *)buf {
    if (!buf || buf.length < 6) return nil;
    const uint8_t *bytes = buf.bytes;
    int len = (int)buf.length;
    for (int s = 0; s + 4 <= len; s++) {
        if (bytes[s] != 0x7e || bytes[s + 1] != 0x7e) continue;
        int innerLen = bytes[s + 2] & 0xff;
        int frameEnd = s + 3 + innerLen + 2 + 2;
        if (frameEnd > len) return nil;
        if (bytes[frameEnd - 2] == 0x2e && bytes[frameEnd - 1] == 0x2e) {
            return @[@(s), @(frameEnd - s)];
        }
    }
    return nil;
}

+ (NSData *)sliceFrame:(NSData *)buf offset:(int)offset frameLen:(int)frameLen {
    return [buf subdataWithRange:NSMakeRange(offset, frameLen)];
}

+ (int)readCommandLe:(NSData *)frame {
    if (frame.length < 6) return -1;
    return [UTouchPumpCrypto readUint16Le:frame offset:4];
}

+ (int)readCommandBe:(NSData *)frame {
    if (frame.length < 6) return -1;
    return [UTouchPumpCrypto readUint16Be:frame offset:4];
}

+ (BOOL)isKnownCommand:(int)cmd {
    switch (cmd) {
        case UTouchPumpCmdPairRequest:
        case UTouchPumpCmdPairCode:
        case UTouchPumpCmdHostDisconnect:
        case UTouchPumpCmdHistoryLargeBolus:
        case UTouchPumpCmdHistoryTempBasal:
        case UTouchPumpCmdHistoryChangeMed:
        case UTouchPumpCmdHistoryDailyTotal:
        case UTouchPumpCmdHistoryAlarm:
        case UTouchPumpCmdHistoryDone:
        case UTouchPumpCmdHistoryRecentBolus2H:
        case UTouchPumpCmdHistoryRecentTemp5H:
        case UTouchPumpCmdQueryHistoryIndex:
        case UTouchPumpCmdQueryHistoryFromIndex:
        case UTouchPumpCmdQueryDeliveryStatus:
        case UTouchPumpCmdQueryBasicStatus:
        case UTouchPumpCmdQueryAlarmStatus:
        case UTouchPumpCmdQuerySquareWaveBolusStatus:
        case UTouchPumpCmdQueryPercentTempBasalStatus:
        case UTouchPumpCmdQueryAbsoluteTempBasalStatus:
        case UTouchPumpCmdQueryMaxLimits:
        case UTouchPumpCmdQueryBasalProfile:
        case UTouchPumpCmdQueryBasalMode:
        case UTouchPumpCmdSetBasalProfile48:
        case UTouchPumpCmdSetPresetBolus:
        case UTouchPumpCmdGetPresetBolus:
        case UTouchPumpCmdControlInfusionPause:
        case UTouchPumpCmdGetPumpTime:
        case UTouchPumpCmdSetPumpTime:
            return YES;
        default:
            return NO;
    }
}

+ (int)readCommand:(NSData *)frame {
    int le = [self readCommandLe:frame];
    if ([self isKnownCommand:le]) return le;
    int be = [self readCommandBe:frame];
    if ([self isKnownCommand:be]) return be;
    return le;
}

+ (int)readResByte:(NSData *)frame {
    if (!frame || frame.length < 4) return -1;
    const uint8_t *b = frame.bytes;
    return b[3] & 0xff;
}

+ (BOOL)isPumpOrigin:(NSData *)frame {
    return [self readResByte:frame] == (UTouchPumpResPump & 0xff);
}

+ (NSData *)readPayload:(NSData *)frame {
    if (!frame || frame.length < 7) return [NSData data];
    const uint8_t *bytes = frame.bytes;
    int innerLen = bytes[2] & 0xff;
    int dataLen = innerLen - 3;
    if (dataLen <= 0) return [NSData data];
    int end = 6 + dataLen;
    if (end > (int)frame.length - 4) {
        end = (int)frame.length - 4;
    }
    if (end <= 6) return [NSData data];
    return [frame subdataWithRange:NSMakeRange(6, end - 6)];
}

@end

#pragma mark - PumpTransportUtil

@implementation PumpTransportUtil

+ (NSString *)formatCmdHex:(int)cmd16 {
    return [NSString stringWithFormat:@"%04X", cmd16 & 0xffff];
}

+ (BOOL)isPumpResponseFrame:(NSData *)frame {
    if (!frame || frame.length < 4) return NO;
    int res = [UTouchPumpFrame readResByte:frame];
    return res == (UTouchPumpResPump & 0xff) || res == 0xf3;
}

+ (BOOL)isIndexedHistoryStreamBatchEnd:(NSData *)frame {
    if (!frame) return NO;
    if ([UTouchPumpFrame readCommand:frame] != UTouchPumpCmdQueryHistoryFromIndex) return NO;
    NSData *payload = [UTouchPumpFrame readPayload:frame];
    if (payload.length >= 1) {
        const uint8_t *b = payload.bytes;
        return (b[0] & 0xff) == 0;
    }
    return NO;
}

+ (BOOL)expectsHistoryStreamDone:(int)cmd16 {
    switch (cmd16) {
        case UTouchPumpCmdHistoryRecentBolus2H:
        case UTouchPumpCmdHistoryRecentTemp5H:
        case UTouchPumpCmdHistoryLargeBolus:
        case UTouchPumpCmdHistoryTempBasal:
        case UTouchPumpCmdHistoryChangeMed:
        case UTouchPumpCmdHistoryDailyTotal:
        case UTouchPumpCmdHistoryAlarm:
        case UTouchPumpCmdQueryHistoryFromIndex:
            return YES;
        default:
            return NO;
    }
}

@end

#pragma mark - UTouchPumpAdvertisementParser

static NSString *UTouchPumpLogText(NSString * _Nullable text, NSString *fallback) {
    if (text != nil && text.length > 0) {
        return text;
    }
    return fallback;
}

@interface UTouchPumpAdvertisementParser (Private)
+ (NSString *)parseSnFromUtouchManufacturerRule:(NSData * _Nullable)manufacturerData
                                     deviceName:(NSString * _Nullable)deviceName;
@end

@implementation UTouchPumpAdvertisementParser

+ (BOOL)isPumpServiceUuid:(CBUUID *)uuid {
    if (!uuid) return NO;
    NSString *s = uuid.UUIDString.uppercaseString;
    if ([s isEqualToString:@"4D35"]) return YES;
    if ([s containsString:@"4D35"]) return YES;
    return [s isEqualToString:UTouchPumpServiceUUID().UUIDString.uppercaseString];
}

+ (BOOL)isPumpCommCharacteristicUuid:(CBUUID *)uuid {
    if (!uuid) return NO;
    NSString *s = uuid.UUIDString.uppercaseString;
    if ([s isEqualToString:@"FFE8"]) return YES;
    if ([s containsString:@"FFE8"]) return YES;
    return [s isEqualToString:UTouchPumpCharacteristicUUID().UUIDString.uppercaseString];
}

/// iOS 不暴露完整 AD 原始字节时，uAP_550S 常以广播名 uAP 550S 出现（与 CGM 通道扫描结果一致）。
+ (BOOL)isLikelyUtouchPumpByName:(CBPeripheral *)peripheral
               advertisementData:(NSDictionary<NSString *, id> *)advertisementData {
    NSString *name = advertisementData[CBAdvertisementDataLocalNameKey];
    if (![name isKindOfClass:[NSString class]] || name.length == 0) {
        name = peripheral.name;
    }
    if (name.length == 0) return NO;
    NSString *upper = name.uppercaseString;
    return [upper containsString:@"UAP"];
}

+ (BOOL)isLikelyUtouchPump:(CBPeripheral *)peripheral advertisementData:(NSDictionary<NSString *, id> *)advertisementData {
    NSString *sn = [self parseDisplaySn:peripheral advertisementData:advertisementData];
    if ([self isValidPumpDisplaySn:sn]) return YES;
    if ([self advertisementHasPumpServiceUuid:advertisementData]) return YES;
    NSData *synthetic = [self buildSyntheticScanRecordFromAdvertisement:advertisementData];
    if ([self rawAdContainsPumpService:synthetic]) return YES;
    for (NSData *blob in [self allAdvertisementDataBlobs:advertisementData]) {
        if ([self rawAdContainsPumpService:blob]) return YES;
    }
    NSDictionary *serviceData = advertisementData[CBAdvertisementDataServiceDataKey];
    if ([serviceData isKindOfClass:[NSDictionary class]]) {
        for (CBUUID *key in serviceData) {
            if (![self isPumpServiceUuid:key]) continue;
            NSData *targetData = serviceData[key];
            if ([targetData isKindOfClass:[NSData class]] && targetData.length > 0) {
                return YES;
            }
        }
    }
    return NO;
}

+ (NSString *)parseDisplaySn:(CBPeripheral *)peripheral advertisementData:(NSDictionary<NSString *, id> *)advertisementData {
    NSString *deviceName = advertisementData[CBAdvertisementDataLocalNameKey];
    if (![deviceName isKindOfClass:[NSString class]] || deviceName.length == 0) {
        deviceName = peripheral.name;
    }
    NSData *mfg = advertisementData[CBAdvertisementDataManufacturerDataKey];
    if ([mfg isKindOfClass:[NSData class]] && mfg.length > 0) {
        NSString *fromMfgRule = [self parseSnFromUtouchManufacturerRule:mfg deviceName:deviceName];
        if (![self isValidPumpDisplaySn:fromMfgRule] && mfg.length > 2) {
            NSData *afterCompany = [mfg subdataWithRange:NSMakeRange(2, mfg.length - 2)];
            fromMfgRule = [self parseSnFromUtouchManufacturerRule:afterCompany deviceName:deviceName];
        }
        if ([self isValidPumpDisplaySn:fromMfgRule]) return fromMfgRule;
    }

    // 与 Android 一致：优先 AD 0x24；iOS 无完整 ScanRecord，需合成原始 AD 并扫描 0x24 0x01 标记。
    NSData *synthetic = [self buildSyntheticScanRecordFromAdvertisement:advertisementData];
    NSString *fromSynthetic = [self parseSnFromAdType24:synthetic];
    if ([self isValidPumpDisplaySn:fromSynthetic]) return fromSynthetic;

    NSData *concat = [self concatenatedAdvertisementBytes:advertisementData];
    NSString *fromMarker = [self findSnMarkerInRawBytes:concat];
    if ([self isValidPumpDisplaySn:fromMarker]) return fromMarker;

    NSData *allValues = [self concatenatedAllAdvertisementValues:advertisementData];
    fromMarker = [self findSnMarkerInRawBytes:allValues];
    if ([self isValidPumpDisplaySn:fromMarker]) return fromMarker;

    for (NSData *blob in [self allAdvertisementDataBlobs:advertisementData]) {
        NSString *fromAd24 = [self parseSnFromAdType24:blob];
        if ([self isValidPumpDisplaySn:fromAd24]) return fromAd24;
        fromMarker = [self findSnMarkerInRawBytes:blob];
        if ([self isValidPumpDisplaySn:fromMarker]) return fromMarker;
    }
    if ([mfg isKindOfClass:[NSData class]] && mfg.length > 2) {
        NSData *afterCompany = [mfg subdataWithRange:NSMakeRange(2, mfg.length - 2)];
        NSString *fromAd24 = [self parseSnFromAdType24:afterCompany];
        if ([self isValidPumpDisplaySn:fromAd24]) return fromAd24;
        fromMarker = [self findSnMarkerInRawBytes:afterCompany];
        if ([self isValidPumpDisplaySn:fromMarker]) return fromMarker;
    }
    NSDictionary *serviceData = advertisementData[CBAdvertisementDataServiceDataKey];
    if ([serviceData isKindOfClass:[NSDictionary class]]) {
        for (CBUUID *key in serviceData) {
            if (![self isPumpServiceUuid:key]) continue;
            NSData *sd = serviceData[key];
            if (![sd isKindOfClass:[NSData class]] || sd.length == 0) continue;
            NSString *fromSd = [self parseSnFromPumpServiceData:sd];
            if ([self isValidPumpDisplaySn:fromSd]) return fromSd;
        }
    }
    return @"";
}

+ (BOOL)isValidPumpDisplaySn:(NSString *)sn {
    if (![sn isKindOfClass:[NSString class]]) return NO;
    NSString *trimmed = [sn stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (trimmed.length < 8 || trimmed.length > 20) return NO;
    if ([self isPumpBroadcastName:trimmed]) return NO;
    NSCharacterSet *alnum = [NSCharacterSet alphanumericCharacterSet];
    for (NSUInteger i = 0; i < trimmed.length; i++) {
        unichar c = [trimmed characterAtIndex:i];
        if (![alnum characterIsMember:c]) return NO;
    }
    return YES;
}

+ (BOOL)advertisementHasPumpServiceUuid:(NSDictionary<NSString *, id> *)advertisementData {
    NSArray *keys = @[
        CBAdvertisementDataServiceUUIDsKey,
        CBAdvertisementDataOverflowServiceUUIDsKey,
        CBAdvertisementDataSolicitedServiceUUIDsKey,
    ];
    for (NSString *key in keys) {
        NSArray *uuids = advertisementData[key];
        if (![uuids isKindOfClass:[NSArray class]]) continue;
        for (CBUUID *uuid in uuids) {
            if ([self isPumpServiceUuid:uuid]) return YES;
        }
    }
    return NO;
}

+ (NSArray<NSNumber *> *)collect16BitServiceUuidsFromAdvertisement:(NSDictionary<NSString *, id> *)advertisementData {
    NSMutableOrderedSet<NSNumber *> *set = [NSMutableOrderedSet orderedSet];
    NSArray *keys = @[
        CBAdvertisementDataServiceUUIDsKey,
        CBAdvertisementDataOverflowServiceUUIDsKey,
        CBAdvertisementDataSolicitedServiceUUIDsKey,
    ];
    for (NSString *key in keys) {
        NSArray *uuids = advertisementData[key];
        if (![uuids isKindOfClass:[NSArray class]]) continue;
        for (CBUUID *uuid in uuids) {
            if (![uuid isKindOfClass:[CBUUID class]]) continue;
            NSString *s = uuid.UUIDString.uppercaseString;
            if (s.length == 4) {
                unsigned int value = 0;
                [[NSScanner scannerWithString:s] scanHexInt:&value];
                [set addObject:@(value & 0xffff)];
                continue;
            }
            if ([s containsString:@"4D35"]) {
                [set addObject:@(UTouchPumpServiceUuid16)];
            }
        }
    }
    return set.array;
}

+ (void)appendAdStructure:(NSMutableData *)raw type:(uint8_t)type payload:(NSData *)payload {
    if (!raw || !payload || payload.length == 0) return;
    if (payload.length + 1 > 31) return;
    uint8_t len = (uint8_t)(1 + payload.length);
    [raw appendBytes:&len length:1];
    [raw appendBytes:&type length:1];
    [raw appendData:payload];
}

+ (NSData *)buildSyntheticScanRecordFromAdvertisement:(NSDictionary<NSString *, id> *)advertisementData {
    NSMutableData *raw = [NSMutableData data];
    NSString *name = advertisementData[CBAdvertisementDataLocalNameKey];
    if ([name isKindOfClass:[NSString class]] && name.length > 0) {
        NSData *nameBytes = [name dataUsingEncoding:NSISOLatin1StringEncoding];
        if (nameBytes.length > 0) {
            [self appendAdStructure:raw type:0x09 payload:nameBytes];
        }
    }
    NSArray<NSNumber *> *uuids16 = [self collect16BitServiceUuidsFromAdvertisement:advertisementData];
    if (uuids16.count > 0) {
        NSMutableData *uuidPayload = [NSMutableData data];
        for (NSNumber *u16 in uuids16) {
            uint16_t v = u16.unsignedShortValue;
            uint8_t le[2] = {(uint8_t)(v & 0xff), (uint8_t)((v >> 8) & 0xff)};
            [uuidPayload appendBytes:le length:2];
        }
        [self appendAdStructure:raw type:0x02 payload:uuidPayload];
    }
    NSData *mfg = advertisementData[CBAdvertisementDataManufacturerDataKey];
    if ([mfg isKindOfClass:[NSData class]] && mfg.length > 0) {
        [self appendAdStructure:raw type:0xFF payload:mfg];
    }
    NSDictionary *serviceData = advertisementData[CBAdvertisementDataServiceDataKey];
    if ([serviceData isKindOfClass:[NSDictionary class]]) {
        for (CBUUID *uuid in serviceData) {
            NSData *sd = serviceData[uuid];
            if (![sd isKindOfClass:[NSData class]] || sd.length == 0) continue;
            NSMutableData *sdPayload = [NSMutableData data];
            NSArray<NSNumber *> *one = [self collect16BitServiceUuidsFromAdvertisement:@{
                CBAdvertisementDataServiceUUIDsKey: @[uuid]
            }];
            if (one.count > 0) {
                uint16_t v = one.firstObject.unsignedShortValue;
                uint8_t le[2] = {(uint8_t)(v & 0xff), (uint8_t)((v >> 8) & 0xff)};
                [sdPayload appendBytes:le length:2];
            }
            [sdPayload appendData:sd];
            [self appendAdStructure:raw type:0x16 payload:sdPayload];
        }
    }
    return raw;
}

+ (NSData *)concatenatedAdvertisementBytes:(NSDictionary<NSString *, id> *)advertisementData {
    NSMutableData *raw = [NSMutableData dataWithData:[self buildSyntheticScanRecordFromAdvertisement:advertisementData]];
    [raw appendData:[self concatenatedAllAdvertisementValues:advertisementData]];
    return raw;
}

+ (void)appendAdvertisementValue:(id)val to:(NSMutableData *)raw {
    if ([val isKindOfClass:[NSData class]]) {
        [raw appendData:(NSData *)val];
        return;
    }
    if ([val isKindOfClass:[NSDictionary class]]) {
        for (id sub in [(NSDictionary *)val allValues]) {
            [self appendAdvertisementValue:sub to:raw];
        }
        return;
    }
    if ([val isKindOfClass:[NSArray class]]) {
        for (id item in (NSArray *)val) {
            [self appendAdvertisementValue:item to:raw];
        }
        return;
    }
    if ([val isKindOfClass:[NSString class]]) {
        NSData *encoded = [(NSString *)val dataUsingEncoding:NSISOLatin1StringEncoding];
        if (encoded.length > 0) {
            [raw appendData:encoded];
        }
    }
}

+ (NSData *)concatenatedAllAdvertisementValues:(NSDictionary<NSString *, id> *)advertisementData {
    NSMutableData *raw = [NSMutableData data];
    for (NSString *key in advertisementData) {
        [self appendAdvertisementValue:advertisementData[key] to:raw];
    }
    return raw;
}

+ (nullable NSString *)findSnMarkerInRawBytes:(NSData *)raw {
    if (!raw || raw.length < 11) return nil;
    const uint8_t *bytes = raw.bytes;
    int len = (int)raw.length;
    for (int i = 0; i < len - 10; i++) {
        if (bytes[i] == UTouchPumpAdTypeDeviceSn && bytes[i + 1] == 0x01) {
            NSData *payload = [raw subdataWithRange:NSMakeRange(i + 1, len - i - 1)];
            NSString *sn = [self formatSnPayload:payload];
            if ([self isValidPumpDisplaySn:sn]) return sn;
        }
        if (i + 2 < len) {
            int adLen = bytes[i] & 0xff;
            if (adLen >= 3 && adLen <= 31 && bytes[i + 1] == UTouchPumpAdTypeDeviceSn && i + 1 + adLen <= len) {
                NSData *payload = [raw subdataWithRange:NSMakeRange(i + 2, adLen - 1)];
                NSString *sn = [self formatSnPayload:payload];
                if ([self isValidPumpDisplaySn:sn]) return sn;
            }
        }
    }
    return nil;
}

+ (NSString *)parseSnFromPumpServiceData:(NSData *)serviceData {
    NSString *fromFmt = [self formatSnPayload:serviceData];
    if ([self isValidPumpDisplaySn:fromFmt]) return fromFmt;
    NSString *ascii = [self tryAsciiPrintable:serviceData];
    if ([self isValidPumpDisplaySn:ascii]) return ascii;
    return [self scanAlphanumericSnInData:serviceData];
}

+ (BOOL)isPumpBroadcastName:(NSString *)name {
    if (name.length == 0) return NO;
    return [name.uppercaseString containsString:@"UAP"];
}

+ (BOOL)isPumpLikeBroadcastName:(NSString *)name {
    return [self isPumpBroadcastName:name];
}

+ (NSString *)formatAdvValueForLog:(id)value {
    if (value == nil || value == [NSNull null]) return @"(null)";
    if ([value isKindOfClass:[NSString class]]) return (NSString *)value;
    if ([value isKindOfClass:[NSNumber class]]) return [(NSNumber *)value stringValue];
    if ([value isKindOfClass:[NSData class]]) {
        return [ByteUtil dataToHexString:(NSData *)value];
    }
    if ([value isKindOfClass:[NSArray class]]) {
        NSMutableArray<NSString *> *parts = [NSMutableArray array];
        for (id item in (NSArray *)value) {
            if ([item isKindOfClass:[CBUUID class]]) {
                [parts addObject:((CBUUID *)item).UUIDString];
            } else {
                [parts addObject:[self formatAdvValueForLog:item]];
            }
        }
        return [parts componentsJoinedByString:@", "];
    }
    if ([value isKindOfClass:[NSDictionary class]]) {
        NSMutableArray<NSString *> *parts = [NSMutableArray array];
        for (id key in (NSDictionary *)value) {
            id sub = ((NSDictionary *)value)[key];
            NSString *keyStr = [key isKindOfClass:[CBUUID class]]
                ? ((CBUUID *)key).UUIDString
                : [NSString stringWithFormat:@"%@", key];
            [parts addObject:[NSString stringWithFormat:@"%@=%@", keyStr, [self formatAdvValueForLog:sub]]];
        }
        return [parts componentsJoinedByString:@"; "];
    }
    return [NSString stringWithFormat:@"%@", value];
}

+ (void)logSnProbeInValue:(id)value field:(NSString *)field {
    if ([value isKindOfClass:[NSData class]]) {
        NSData *data = (NSData *)value;
        NSString *fromAd24 = [self parseSnFromAdType24:data];
        NSString *fromMarker = [self findSnMarkerInRawBytes:data];
        NSString *ascii = [self tryAsciiPrintable:data];
        if (fromAd24.length > 0 || fromMarker.length > 0 || ascii.length > 0) {
            ECLog(@"PumpScanDump probe field=%@ ad24=%@ marker=%@ ascii=%@",
                  field, fromAd24 ?: @"-", fromMarker ?: @"-", ascii.length > 0 ? ascii : @"-");
        }
        return;
    }
    if ([value isKindOfClass:[NSDictionary class]]) {
        for (id key in (NSDictionary *)value) {
            NSString *subField = [key isKindOfClass:[CBUUID class]]
                ? ((CBUUID *)key).UUIDString
                : [NSString stringWithFormat:@"%@", key];
            [self logSnProbeInValue:((NSDictionary *)value)[key]
                              field:[NSString stringWithFormat:@"%@.%@", field, subField]];
        }
        return;
    }
    if ([value isKindOfClass:[NSArray class]]) {
        int idx = 0;
        for (id item in (NSArray *)value) {
            [self logSnProbeInValue:item field:[NSString stringWithFormat:@"%@[%d]", field, idx]];
            idx++;
        }
    }
}

+ (void)logAdvertisementSection:(NSString *)title data:(NSDictionary<NSString *, id> *)data {
    ECLog(@"PumpScanDump --- %@ (keys=%lu) ---", title, (unsigned long)data.count);
    if (data.count == 0) {
        ECLog(@"PumpScanDump   (empty)");
        return;
    }
    for (NSString *key in data) {
        ECLog(@"PumpScanDump   %@ = %@", key, [self formatAdvValueForLog:data[key]]);
        [self logSnProbeInValue:data[key] field:key];
    }
}

+ (NSString *)mergedAdvertisementFingerprintHex:(NSDictionary<NSString *, id> *)advertisementData {
    NSData *concat = [self concatenatedAllAdvertisementValues:advertisementData];
    return concat.length > 0 ? [ByteUtil dataToHexString:concat] : @"";
}

+ (void)logPumpScanAdvertisementDebug:(CBPeripheral *)peripheral
                               packet:(NSDictionary<NSString *, id> *)packet
                               merged:(NSDictionary<NSString *, id> *)merged
                                 rssi:(NSNumber *)rssi {
    NSString *mac = [peripheral.identifier.UUIDString uppercaseString];
    ECLog(@"PumpScanDump ===== begin mac=%@ rssi=%@ =====", mac, rssi);
    ECLog(@"PumpScanDump peripheral.name=%@", peripheral.name ?: @"(null)");
    ECLog(@"PumpScanDump NOTE: iOS scan only exposes advertisementData (no ScanRecord.getBytes API)");

    [self logAdvertisementSection:@"this callback packet" data:packet ?: @{}];
    [self logAdvertisementSection:@"merged cache" data:merged ?: @{}];

    NSData *synthetic = [self buildSyntheticScanRecordFromAdvertisement:merged];
    ECLog(@"PumpScanDump syntheticAd hex=%@", synthetic.length > 0 ? [ByteUtil dataToHexString:synthetic] : @"(empty)");
    NSString *fromSynthetic = [self parseSnFromAdType24:synthetic];
    ECLog(@"PumpScanDump synthetic parseSnFromAdType24=%@",
          UTouchPumpLogText(fromSynthetic, @"(none)"));

    NSString *mergedHex = [self mergedAdvertisementFingerprintHex:merged];
    ECLog(@"PumpScanDump merged allValues hex=%@",
          UTouchPumpLogText(mergedHex, @"(empty)"));
    NSString * _Nullable fromMergedMarker = nil;
    if (mergedHex.length > 0) {
        NSData *mergedRaw = [ByteUtil dataFromHexString:mergedHex];
        if (mergedRaw.length > 0) {
            fromMergedMarker = [self findSnMarkerInRawBytes:mergedRaw];
        }
    }
    if (fromMergedMarker.length == 0) {
        fromMergedMarker = [self findSnMarkerInRawBytes:[self concatenatedAllAdvertisementValues:merged]];
    }
    ECLog(@"PumpScanDump merged findSnMarker=%@",
          UTouchPumpLogText(fromMergedMarker, @"(none)"));

    NSString *parsedSn = [self parseDisplaySn:peripheral advertisementData:merged];
    NSData *mfg = merged[CBAdvertisementDataManufacturerDataKey];
    NSString *deviceName = merged[CBAdvertisementDataLocalNameKey];
    if (![deviceName isKindOfClass:[NSString class]] || deviceName.length == 0) {
        deviceName = peripheral.name;
    }
    NSString *fromMfgRule = [self parseSnFromUtouchManufacturerRule:mfg deviceName:deviceName];
    ECLog(@"PumpScanDump parseSnFromUtouchManufacturerRule=%@",
          UTouchPumpLogText(fromMfgRule, @"(none)"));
    ECLog(@"PumpScanDump parseDisplaySn=%@",
          UTouchPumpLogText(parsedSn, @"(empty)"));
    ECLog(@"PumpScanDump has4D35=%d isLikelyUtouchPump=%d",
          [self advertisementHasPumpServiceUuid:merged],
          [self isLikelyUtouchPump:peripheral advertisementData:merged]);
    ECLog(@"PumpScanDump ===== end mac=%@ =====", mac);
}

+ (BOOL)isSnChar:(uint8_t)b {
    return (b >= '0' && b <= '9') || (b >= 'A' && b <= 'Z') || (b >= 'a' && b <= 'z');
}

+ (NSString *)scanAlphanumericSnInString:(NSString *)text {
    if (text.length < 8) return nil;
    NSData *data = [text dataUsingEncoding:NSISOLatin1StringEncoding];
    return [self scanAlphanumericSnInData:data];
}

+ (NSString *)scanAlphanumericSnInData:(NSData *)data {
    if (!data || data.length < 8) return nil;
    const uint8_t *bytes = data.bytes;
    NSUInteger len = data.length;
    int bestLen = 0;
    int bestStart = -1;
    int runStart = -1;
    int runLen = 0;
    for (NSUInteger i = 0; i <= len; i++) {
        BOOL valid = i < len && [self isSnChar:bytes[i]];
        if (valid) {
            if (runLen == 0) runStart = (int)i;
            runLen++;
        } else {
            if (runLen >= 8 && runLen <= 20 && runLen > bestLen) {
                bestLen = runLen;
                bestStart = runStart;
            }
            runLen = 0;
        }
    }
    if (bestStart < 0) return nil;
    NSString *candidate = [[NSString alloc] initWithBytes:bytes + bestStart
                                                   length:bestLen
                                                 encoding:NSISOLatin1StringEncoding];
    candidate = candidate.uppercaseString;
    if (![self isValidPumpDisplaySn:candidate]) return nil;
    return candidate;
}

+ (NSArray<NSData *> *)allAdvertisementDataBlobs:(NSDictionary<NSString *, id> *)advertisementData {
    NSMutableArray<NSData *> *blobs = [NSMutableArray array];
    NSData *mfg = advertisementData[CBAdvertisementDataManufacturerDataKey];
    if (mfg.length > 0) [blobs addObject:mfg];
    NSDictionary *serviceData = advertisementData[CBAdvertisementDataServiceDataKey];
    for (NSData *sd in serviceData.allValues) {
        if ([sd isKindOfClass:[NSData class]] && sd.length > 0) {
            [blobs addObject:sd];
        }
    }
    return blobs;
}

+ (NSString *)pumpModelCodeFromDeviceName:(NSString *)deviceName macSecondByte:(int)macSecondByte {
    NSString *upper = deviceName.uppercaseString ?: @"";
    if ([upper containsString:@"550SE"]) {
        return @"J3U";
    }
    if ([upper containsString:@"550S"]) {
        return @"FQ1";
    }
    if (macSecondByte == 0x01) return @"J3U";
    if (macSecondByte == 0x00) return @"FQ1";
    return @"";
}

+ (BOOL)utouchMsdByteAtIndex:(int)index fromData:(NSData *)data outByte:(uint8_t *)outByte {
    if (!data || !outByte) return NO;
    const uint8_t *bytes = data.bytes;
    NSUInteger len = data.length;
    if (len >= 8) {
        if (index < 0 || index >= 8) return NO;
        *outByte = bytes[index];
        return YES;
    }
    if (len >= 6 && index >= 2 && index <= 7) {
        *outByte = bytes[index - 2];
        return YES;
    }
    return NO;
}

+ (NSString *)utouchSnDecimalPairFromByte:(uint8_t)value index4:(BOOL)isIndex4 {
    if (isIndex4 && value == 0x00) {
        return @"RD";
    }
    return [NSString stringWithFormat:@"%02d", value];
}

+ (NSString *)parseSnFromUtouchManufacturerRule:(NSData *)manufacturerData deviceName:(NSString *)deviceName {
    if (!manufacturerData || manufacturerData.length < 6) {
        return @"";
    }
    if (deviceName == nil) {
        deviceName = @"";
    }
    uint8_t b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0, b7 = 0;
    if (![self utouchMsdByteAtIndex:2 fromData:manufacturerData outByte:&b2] ||
        ![self utouchMsdByteAtIndex:3 fromData:manufacturerData outByte:&b3] ||
        ![self utouchMsdByteAtIndex:4 fromData:manufacturerData outByte:&b4] ||
        ![self utouchMsdByteAtIndex:5 fromData:manufacturerData outByte:&b5] ||
        ![self utouchMsdByteAtIndex:6 fromData:manufacturerData outByte:&b6] ||
        ![self utouchMsdByteAtIndex:7 fromData:manufacturerData outByte:&b7]) {
        return @"";
    }
    NSString *modelCode = [self pumpModelCodeFromDeviceName:deviceName macSecondByte:-1];
    if (modelCode.length == 0) {
        return @"";
    }
    if (b5 < 0x20 || b5 >= 0x7F || b6 < 0x20 || b6 >= 0x7F || b7 < 0x20 || b7 >= 0x7F) {
        return @"";
    }
    NSString *pair4 = [self utouchSnDecimalPairFromByte:b4 index4:YES];
    NSString *pair3 = [self utouchSnDecimalPairFromByte:b3 index4:NO];
    NSString *pair2 = [self utouchSnDecimalPairFromByte:b2 index4:NO];
    NSString *sn = [NSString stringWithFormat:@"%c%cF%@%@%@%@%c",
                    (char)b5,
                    (char)b6,
                    pair4,
                    pair3,
                    pair2,
                    modelCode,
                    (char)b7];
    return sn.uppercaseString;
}

+ (nullable NSString *)parseSnFromAdType24:(NSData *)raw {
    if (!raw || raw.length < 3) return nil;
    const uint8_t *bytes = raw.bytes;
    int len = (int)raw.length;
    int i = 0;
    while (i < len - 2) {
        int adLen = bytes[i] & 0xff;
        if (adLen == 0) { i++; continue; }
        if (i + 1 + adLen > len) break;
        int type = bytes[i + 1] & 0xff;
        if (type == UTouchPumpAdTypeDeviceSn && adLen >= 1) {
            int dataLen = adLen - 1;
            if (dataLen > 0) {
                NSData *payload = [raw subdataWithRange:NSMakeRange(i + 2, dataLen)];
                NSString *sn = [self formatSnPayload:payload];
                if ([self isValidPumpDisplaySn:sn]) return sn;
            }
        }
        i += 1 + adLen;
    }
    return nil;
}

+ (BOOL)rawAdContainsPumpService:(NSData *)raw {
    if (!raw || raw.length < 4) return NO;
    const uint8_t *bytes = raw.bytes;
    int len = (int)raw.length;
    int i = 0;
    while (i < len - 2) {
        int adLen = bytes[i] & 0xff;
        if (adLen == 0) { i++; continue; }
        if (i + 1 + adLen > len) break;
        int type = bytes[i + 1] & 0xff;
        if (type == 0x02 || type == 0x03) {
            for (int j = i + 2; j + 1 < i + 1 + adLen; j += 2) {
                int u16 = (bytes[j] & 0xff) | ((bytes[j + 1] & 0xff) << 8);
                if (u16 == UTouchPumpServiceUuid16) return YES;
            }
        } else if (type == 0x16 && adLen >= 2) {
            int u16 = (bytes[i + 2] & 0xff) | ((bytes[i + 3] & 0xff) << 8);
            if (u16 == UTouchPumpServiceUuid16) return YES;
        }
        i += 1 + adLen;
    }
    return NO;
}

+ (NSString *)parseSnFromServiceData:(NSData *)serviceData {
    NSString *ascii = [self tryAsciiPrintable:serviceData];
    if (ascii.length >= 4) return ascii;
    return [ByteUtil dataToHexString:serviceData];
}

+ (NSString *)formatSnPayload:(NSData *)payload {
    if (!payload || payload.length < 2) return @"";
    NSData *rest = [payload subdataWithRange:NSMakeRange(1, payload.length - 1)];
    const uint8_t *bytes = rest.bytes;
    int end = (int)rest.length;
    while (end > 0 && bytes[end - 1] == 0) end--;
    if (end == 0) return @"";
    NSData *trimmed = end == (int)rest.length ? rest : [rest subdataWithRange:NSMakeRange(0, end)];
    NSString *s = [[NSString alloc] initWithData:trimmed encoding:NSISOLatin1StringEncoding];
    if (!s) return @"";
    s = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSRange zero = [s rangeOfString:@"\0"];
    if (zero.location != NSNotFound) {
        s = [[s substringToIndex:zero.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    }
    return s;
}

+ (NSString *)tryAsciiPrintable:(NSData *)data {
    NSMutableString *sb = [NSMutableString string];
    const uint8_t *bytes = data.bytes;
    for (NSUInteger i = 0; i < data.length; i++) {
        int v = bytes[i] & 0xff;
        if (v >= 0x20 && v < 0x7f) {
            [sb appendFormat:@"%c", (char)v];
        } else if (v == 0) {
            break;
        } else {
            return @"";
        }
    }
    return sb;
}

+ (NSString *)safeMac:(NSString *)address {
    return address.length > 0 ? [address uppercaseString] : @"";
}

@end

#pragma mark - UTouchPumpNotifyPipeline

@interface UTouchPumpNotifyPipeline ()
@property (nonatomic, strong) NSMutableData *cipherBuffer;
@property (nonatomic, strong) NSMutableData *plainBuffer;
@end

@implementation UTouchPumpNotifyPipeline

- (instancetype)init {
    if (self = [super init]) {
        _cipherBuffer = [NSMutableData data];
        _plainBuffer = [NSMutableData data];
    }
    return self;
}

- (void)reset {
    [_cipherBuffer setLength:0];
    [_plainBuffer setLength:0];
}

- (BOOL)feedCipherChunk:(NSData *)sessionKey16 chunk:(NSData *)chunk consumer:(id<UTouchPumpPlainFrameConsumer>)consumer {
    if (!sessionKey16) {
        ECLog(@"PumpPipeline: session key null, skip chunk");
        return YES;
    }
    if (!chunk || chunk.length == 0) return YES;

    [_cipherBuffer appendData:chunk];
    int take = (int)((_cipherBuffer.length / 16) * 16);
    if (take <= 0) {
        ECLog(@"PumpPipeline: buffered cipher=%lu waiting for 16-byte block", (unsigned long)_cipherBuffer.length);
        return YES;
    }
    NSData *decryptBuf = [_cipherBuffer subdataWithRange:NSMakeRange(0, take)];
    if (_cipherBuffer.length > take) {
        NSData *leftover = [_cipherBuffer subdataWithRange:NSMakeRange(take, _cipherBuffer.length - take)];
        [_cipherBuffer setLength:0];
        [_cipherBuffer appendData:leftover];
    } else {
        [_cipherBuffer setLength:0];
    }
    ECLog(@"PumpPipeline: decrypt %d block(s), leftover cipher=%lu", take / 16, (unsigned long)_cipherBuffer.length);
    for (int o = 0; o + 16 <= take; o += 16) {
        NSData *block = [decryptBuf subdataWithRange:NSMakeRange(o, 16)];
        NSData *plain = [UTouchPumpCrypto aesEcbDecrypt:sessionKey16 cipher:block];
        if (!plain) {
            ECLog(@"PumpPipeline: AES decrypt failed at offset %d", o);
            return NO;
        }
        [_plainBuffer appendData:plain];
    }
    [self drainCompleteFrames:consumer];
    return YES;
}

- (void)drainCompleteFrames:(id<UTouchPumpPlainFrameConsumer>)consumer {
    while (YES) {
        NSArray<NSNumber *> *span = [UTouchPumpFrame findFirstCompleteFrameSpan:_plainBuffer];
        if (!span) break;
        int start = span[0].intValue;
        int flen = span[1].intValue;
        if (start > 0) {
            ECLog(@"PumpPipeline: plain skip %d byte(s) before 7E7E", start);
        }
        NSData *frame = [UTouchPumpFrame sliceFrame:_plainBuffer offset:start frameLen:flen];
        int removeLen = start + flen;
        if (removeLen >= (int)_plainBuffer.length) {
            [_plainBuffer setLength:0];
        } else {
            NSData *rest = [_plainBuffer subdataWithRange:NSMakeRange(removeLen, _plainBuffer.length - removeLen)];
            [_plainBuffer setLength:0];
            [_plainBuffer appendData:rest];
        }
        ECLog(@"PumpPipeline: plain frame complete len=%d start=%d", flen, start);
        [consumer onCompletePlainFrame:frame];
    }
}

@end

#pragma mark - UTouchPumpOutboundOp

@implementation UTouchPumpOutboundOp

+ (instancetype)pairingRequest {
    UTouchPumpOutboundOp *op = [UTouchPumpOutboundOp new];
    op.operationName = @"PAIR_REQUEST";
    op.buildPlainFrame = ^{ return [UTouchPumpFrame buildPairingRequest]; };
    return op;
}

+ (instancetype)pairingCode:(int)sixDigitDecimalCode {
    UTouchPumpOutboundOp *op = [UTouchPumpOutboundOp new];
    op.operationName = @"PAIR_CODE";
    op.buildPlainFrame = ^{ return [UTouchPumpFrame buildPairingCodeFrame:sixDigitDecimalCode]; };
    return op;
}

+ (instancetype)hostDisconnect {
    UTouchPumpOutboundOp *op = [UTouchPumpOutboundOp new];
    op.operationName = @"HOST_DISCONNECT";
    op.buildPlainFrame = ^{ return [UTouchPumpFrame buildHostDisconnect]; };
    return op;
}

+ (instancetype)hostCommand:(int)cmd16 afterCmd:(NSData *)afterCmd {
    UTouchPumpOutboundOp *op = [UTouchPumpOutboundOp new];
    op.operationName = [NSString stringWithFormat:@"HOST_CMD_0x%@", [PumpTransportUtil formatCmdHex:cmd16]];
    NSData *copy = afterCmd ? [NSData dataWithData:afterCmd] : nil;
    op.buildPlainFrame = ^{ return [UTouchPumpFrame buildHostPlainFrameWithCmd16:cmd16 afterCmd:copy]; };
    return op;
}

@end

#pragma mark - UtouchPumpInboundRouter

@implementation UtouchPumpInboundRouter

+ (void)routePlainFrame:(NSData *)frame
               listener:(id<UTouchPumpGattClientListener>)listener
                   auth:(PumpSessionAuth *)auth {
    if (!frame || frame.length < 6 || !listener || !auth) return;
    int cmd = [UTouchPumpFrame readCommand:frame];
    [listener onPlainFrame:frame];
    if (!auth.authenticated) {
        [self routePairing:cmd frame:frame listener:listener auth:auth];
    }
}

+ (void)routePairing:(int)cmd frame:(NSData *)frame listener:(id<UTouchPumpGattClientListener>)listener auth:(PumpSessionAuth *)auth {
    if (cmd == UTouchPumpCmdPairRequest) {
        if (auth.awaitingPairingInput) {
            [listener onPairingCodeRequired];
        }
    } else if (cmd == UTouchPumpCmdPairCode) {
        int result = [self readPairingResult:frame];
        ECLog(@"UtouchPumpInbound PAIR_CODE result=%d", result);
        [listener onPairingCodeResult:result];
        if ([PumpPairingResult isSuccess:result]) {
            auth.authenticated = YES;
            auth.awaitingPairingInput = NO;
            [listener onSessionReady];
        } else if ([PumpPairingResult canRetry:result]) {
            auth.authenticated = NO;
            auth.awaitingPairingInput = YES;
            [listener onPairingCodeRequired];
        }
    }
}

+ (int)readPairingResult:(NSData *)frame {
    const uint8_t *bytes = frame.bytes;
    if (frame.length > 6) {
        return bytes[6] & 0xff;
    }
    NSData *payload = [UTouchPumpFrame readPayload:frame];
    if (payload.length > 0) {
        const uint8_t *p = payload.bytes;
        return p[0] & 0xff;
    }
    return -1;
}

@end
