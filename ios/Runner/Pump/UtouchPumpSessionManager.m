//
//  UtouchPumpSessionManager.m
//  Runner
//

#import "UtouchPumpSessionManager.h"
#import "UTouchPumpGattClient.h"
#import "UTouchPumpProtocol.h"
#import "ByteUtil.h"
#import <CoreBluetooth/CoreBluetooth.h>

static NSString *const kTag = @"UtouchPumpSession";

@interface UtouchPumpSessionManager () <CBCentralManagerDelegate, UTouchPumpGattClientListener>
@property (nonatomic, copy, nullable) UtouchPumpEventSink eventSink;
@property (nonatomic, strong) CBCentralManager *central;
@property (nonatomic, strong, nullable) UTouchPumpGattClient *gattClient;
@property (nonatomic, assign) BOOL scanning;
@property (nonatomic, copy) NSString *pumpSn;
@property (nonatomic, copy) NSString *pumpMac;
@property (nonatomic, assign) int savedPairingCode;
@property (nonatomic, strong) NSMutableDictionary<NSString *, CBPeripheral *> *discoveredPeripherals;
/// 合并多次广播/扫描响应（iOS 常分包），与 Android ScanRecord.getBytes() 对齐。
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSMutableDictionary<NSString *, id> *> *advertisementCache;
/// 调试：merged 广播内容变化时才再打完整 dump，避免刷屏。
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *lastAdvDumpHexByMac;
@end

@implementation UtouchPumpSessionManager

+ (instancetype)sharedInstance {
    static UtouchPumpSessionManager *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [UtouchPumpSessionManager new];
    });
    return instance;
}

- (instancetype)init {
    if (self = [super init]) {
        _pumpSn = @"";
        _pumpMac = @"";
        _savedPairingCode = -1;
        _discoveredPeripherals = [NSMutableDictionary dictionary];
        _advertisementCache = [NSMutableDictionary dictionary];
        _lastAdvDumpHexByMac = [NSMutableDictionary dictionary];
        dispatch_queue_t queue = dispatch_queue_create("com.hesi.care.utouch_pump.central", DISPATCH_QUEUE_SERIAL);
        _central = [[CBCentralManager alloc] initWithDelegate:self queue:queue options:@{
            CBCentralManagerOptionShowPowerAlertKey: @NO
        }];
    }
    return self;
}

- (void)initWithEventSink:(UtouchPumpEventSink)sink {
    self.eventSink = sink;
}

#pragma mark - Scan

- (void)startScan {
    ECLog(@"%@ startScan enter", kTag);
    self.scanning = YES;
    if (self.central.state != CBManagerStatePoweredOn) {
        ECLog(@"%@ startScan: bluetooth not ready state=%ld, wait for powered on", kTag, (long)self.central.state);
        return;
    }
    [self.central scanForPeripheralsWithServices:nil options:@{
        CBCentralManagerScanOptionAllowDuplicatesKey: @YES
    }];
    ECLog(@"%@ pump scan started (own CBCentralManager)", kTag);
}

- (void)stopScan {
    [self.central stopScan];
    self.scanning = NO;
    [self emit:@{@"type": @"scanStopped"}];
}

#pragma mark - Connect

- (void)connectWithMac:(NSString *)mac sn:(NSString *)sn pairingCode:(NSNumber *)pairingCode {
    [self stopScan];
    if (mac.length == 0) {
        [self emitError:@"mac empty"];
        return;
    }
    if (self.central.state != CBManagerStatePoweredOn) {
        [self emitError:@"bluetooth off"];
        return;
    }
    self.pumpMac = mac;
    self.pumpSn = sn ?: @"";
    self.savedPairingCode = (pairingCode && pairingCode.intValue > 0) ? pairingCode.intValue : -1;

    if (self.gattClient) {
        self.gattClient.listener = nil;
        [self.gattClient disconnectAndClose];
    }
    self.gattClient = [UTouchPumpGattClient new];
    self.gattClient.listener = self;

    CBPeripheral *peripheral = self.discoveredPeripherals[[mac uppercaseString]];
    if (!peripheral) {
        peripheral = self.discoveredPeripherals[mac];
    }
    if (!peripheral) {
        NSUUID *uuid = [[NSUUID alloc] initWithUUIDString:mac];
        if (uuid) {
            NSArray<CBPeripheral *> *retrieved = [self.central retrievePeripheralsWithIdentifiers:@[uuid]];
            peripheral = retrieved.firstObject;
        }
    }
    if (!peripheral) {
        [self emitError:[NSString stringWithFormat:@"peripheral not found for %@", mac]];
        return;
    }
    NSNumber *code = self.savedPairingCode > 0 ? @(self.savedPairingCode) : nil;
    [self.gattClient connect:peripheral savedPairingCode:code];
    [self.central connectPeripheral:peripheral options:nil];
}

- (void)submitPairingCode:(int)code {
    self.savedPairingCode = code;
    if (!self.gattClient) {
        ECLog(@"%@ submitPairingCode skipped: no gatt client", kTag);
        return;
    }
    [self.gattClient submitPairingCode:code];
}

- (void)disconnect {
    CBPeripheral *peripheral = self.gattClient.peripheral;
    if (peripheral) {
        [self.central cancelPeripheralConnection:peripheral];
    }
    if (self.gattClient) {
        self.gattClient.listener = nil;
        [self.gattClient disconnectAndClose];
        self.gattClient = nil;
    }
}

- (void)resetAfterUnbind {
    [self stopScan];
    [self disconnect];
    self.pumpSn = @"";
    self.pumpMac = @"";
    self.savedPairingCode = -1;
    [self.discoveredPeripherals removeAllObjects];
    [self.advertisementCache removeAllObjects];
    [self.lastAdvDumpHexByMac removeAllObjects];
    ECLog(@"%@ reset after pump unbind", kTag);
}

- (void)ensureConnectedWithMac:(NSString *)mac sn:(NSString *)sn pairingCode:(NSNumber *)pairingCode {
    static const NSTimeInterval kConnectStallTimeoutMs = 45000.0;
    if (self.gattClient && [self.gattClient isReady]) return;
    if (self.gattClient && [self.gattClient isConnecting]) {
        if ([self.gattClient isConnectStalled:kConnectStallTimeoutMs]) {
            ECLog(@"%@ ensureConnected: connect stalled, recovering", kTag);
            [self recoverStalledConnect];
        } else {
            return;
        }
    }
    [self connectWithMac:mac sn:sn pairingCode:pairingCode];
}

- (void)recoverStalledConnect {
    if (self.gattClient) {
        self.gattClient.listener = nil;
        [self.gattClient disconnectAndClose];
        self.gattClient = nil;
    }
}

- (BOOL)isSessionReady {
    return self.gattClient != nil && [self.gattClient isReady];
}

- (void)sendCommand:(int)cmd16 payloadHex:(NSString *)payloadHex {
    if (!self.gattClient || ![self.gattClient isReady]) {
        ECLog(@"%@ sendCommand skipped: session not ready cmd=0x%@", kTag, [PumpTransportUtil formatCmdHex:cmd16]);
        return;
    }
    NSData *payload = nil;
    if (payloadHex.length > 0) {
        payload = [ByteUtil dataFromHexString:payloadHex];
    }
    ECLog(@"%@ sendCommand cmd=0x%@ payloadLen=%lu", kTag, [PumpTransportUtil formatCmdHex:cmd16],
          (unsigned long)(payload ? payload.length : 0));
    [self.gattClient sendHostCommand:cmd16 afterCmd:payload];
}

- (void)clearPendingHostCommands {
    if (self.gattClient && [self.gattClient isReady]) {
        [self.gattClient clearPendingHostCommands];
    }
}

#pragma mark - Advertisement merge

- (NSDictionary<NSString *, id> *)mergeAdvertisementData:(NSDictionary<NSString *, id> *)existing
                                              withNew:(NSDictionary<NSString *, id> *)newData {
    NSMutableDictionary<NSString *, id> *merged = existing
        ? [existing mutableCopy]
        : [NSMutableDictionary dictionary];
    for (NSString *key in newData) {
        id newVal = newData[key];
        if ([key isEqualToString:CBAdvertisementDataManufacturerDataKey]) {
            if (![newVal isKindOfClass:[NSData class]]) continue;
            NSData *newMfg = (NSData *)newVal;
            if (newMfg.length == 0) continue;
            NSData *oldMfg = merged[key];
            if (![oldMfg isKindOfClass:[NSData class]] || newMfg.length > ((NSData *)oldMfg).length) {
                merged[key] = newMfg;
            }
            continue;
        }
        if ([key isEqualToString:CBAdvertisementDataServiceDataKey]) {
            if (![newVal isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary<CBUUID *, NSData *> *newSd = (NSDictionary *)newVal;
            NSMutableDictionary<CBUUID *, NSData *> *outSd = [NSMutableDictionary dictionary];
            NSDictionary<CBUUID *, NSData *> *oldSd = merged[key];
            if ([oldSd isKindOfClass:[NSDictionary class]]) {
                [outSd addEntriesFromDictionary:oldSd];
            }
            for (CBUUID *uuid in newSd) {
                NSData *newBytes = newSd[uuid];
                if (![newBytes isKindOfClass:[NSData class]] || newBytes.length == 0) continue;
                NSData *oldBytes = outSd[uuid];
                if (![oldBytes isKindOfClass:[NSData class]] || newBytes.length > oldBytes.length) {
                    outSd[uuid] = newBytes;
                }
            }
            if (outSd.count > 0) {
                merged[key] = outSd;
            }
            continue;
        }
        if ([key isEqualToString:CBAdvertisementDataLocalNameKey]) {
            if ([newVal isKindOfClass:[NSString class]] && [(NSString *)newVal length] > 0) {
                merged[key] = newVal;
            }
            continue;
        }
        if ([key isEqualToString:CBAdvertisementDataServiceUUIDsKey] ||
            [key isEqualToString:CBAdvertisementDataOverflowServiceUUIDsKey] ||
            [key isEqualToString:CBAdvertisementDataSolicitedServiceUUIDsKey]) {
            if (![newVal isKindOfClass:[NSArray class]] || [(NSArray *)newVal count] == 0) continue;
            NSArray *oldArr = merged[key];
            merged[key] = [self mergeUuidArrays:oldArr withNew:(NSArray *)newVal];
            continue;
        }
        if (newVal != nil) {
            merged[key] = newVal;
        }
    }
    return merged;
}

- (NSArray *)mergeUuidArrays:(NSArray *)existing withNew:(NSArray *)newArr {
    NSMutableArray *out = existing ? [existing mutableCopy] : [NSMutableArray array];
    for (id item in newArr) {
        BOOL found = NO;
        for (id existingItem in out) {
            if ([existingItem isEqual:item]) {
                found = YES;
                break;
            }
        }
        if (!found) {
            [out addObject:item];
        }
    }
    return out;
}

#pragma mark - CBCentralManagerDelegate

- (void)centralManagerDidUpdateState:(CBCentralManager *)central {
    ECLog(@"%@ central state=%ld", kTag, (long)central.state);
    if (central.state == CBManagerStatePoweredOn) {
        if (self.scanning) {
            ECLog(@"%@ central powered on, resume pump scan", kTag);
            [self.central scanForPeripheralsWithServices:nil options:@{
                CBCentralManagerScanOptionAllowDuplicatesKey: @YES
            }];
        }
        return;
    }
    if (self.scanning) {
        [self.central stopScan];
        [self emitError:@"bluetooth off"];
    }
}

- (void)centralManager:(CBCentralManager *)central
 didDiscoverPeripheral:(CBPeripheral *)peripheral
     advertisementData:(NSDictionary<NSString *, id> *)advertisementData
                  RSSI:(NSNumber *)RSSI {
    NSString *mac = [peripheral.identifier.UUIDString uppercaseString];
    NSDictionary<NSString *, id> *cached = self.advertisementCache[mac];
    NSDictionary<NSString *, id> *merged = [self mergeAdvertisementData:cached withNew:advertisementData];
    self.advertisementCache[mac] = [merged mutableCopy];

    NSString *localName = advertisementData[CBAdvertisementDataLocalNameKey];
    if (![localName isKindOfClass:[NSString class]]) localName = @"";
    NSString *mergedName = merged[CBAdvertisementDataLocalNameKey];
    if (![mergedName isKindOfClass:[NSString class]]) mergedName = @"";
    NSString *perName = peripheral.name ?: @"";
    BOOL pumpLike = [UTouchPumpAdvertisementParser isPumpLikeBroadcastName:localName]
        || [UTouchPumpAdvertisementParser isPumpLikeBroadcastName:mergedName]
        || [UTouchPumpAdvertisementParser isPumpLikeBroadcastName:perName];
    if (pumpLike) {
        NSString *mergedHex = [UTouchPumpAdvertisementParser mergedAdvertisementFingerprintHex:merged];
        NSString *lastHex = self.lastAdvDumpHexByMac[mac];
        if (lastHex == nil || ![mergedHex isEqualToString:lastHex]) {
            self.lastAdvDumpHexByMac[mac] = mergedHex;
            [UTouchPumpAdvertisementParser logPumpScanAdvertisementDebug:peripheral
                                                                packet:advertisementData
                                                                merged:merged
                                                                  rssi:RSSI];
        }
    }

    if (![UTouchPumpAdvertisementParser isLikelyUtouchPump:peripheral advertisementData:merged] && !pumpLike) {
        return;
    }
    self.discoveredPeripherals[mac] = peripheral;
    NSString *sn = [UTouchPumpAdvertisementParser parseDisplaySn:peripheral advertisementData:merged];
    NSString *name = merged[CBAdvertisementDataLocalNameKey];
    if (![name isKindOfClass:[NSString class]] || [(NSString *)name length] == 0) {
        name = peripheral.name ?: @"";
    }
    NSData *mfg = merged[CBAdvertisementDataManufacturerDataKey];
    NSString *mfgHex = ([mfg isKindOfClass:[NSData class]] && mfg.length > 0)
        ? [ByteUtil dataToHexString:mfg]
        : @"";
    BOOL has4D35 = [UTouchPumpAdvertisementParser advertisementHasPumpServiceUuid:merged];
    ECLog(@"%@ scanResult name=%@ sn=%@ mac=%@ mfgHex=%@ has4D35=%d",
          kTag, name, sn.length > 0 ? sn : @"_", mac, mfgHex, has4D35);
    [self emit:@{
        @"type": @"scanResult",
        @"mac": mac,
        @"sn": sn ?: @"",
        @"name": name ?: @"",
        @"rssi": RSSI ?: @0,
        @"hasPumpService": @(has4D35),
    }];
}

- (void)centralManager:(CBCentralManager *)central didConnectPeripheral:(CBPeripheral *)peripheral {
    ECLog(@"%@ didConnect %@", kTag, peripheral.identifier.UUIDString);
    if (!self.gattClient) {
        ECLog(@"%@ didConnect ignored: no gatt client", kTag);
        return;
    }
    [self.gattClient onCentralConnected:peripheral];
}

- (void)centralManager:(CBCentralManager *)central didFailToConnectPeripheral:(CBPeripheral *)peripheral error:(NSError *)error {
    ECLog(@"%@ didFailToConnect %@ error=%@", kTag, peripheral.identifier.UUIDString, error);
    [self emitError:error.localizedDescription ?: @"connect failed"];
    if (!self.gattClient) {
        return;
    }
    [self.gattClient onCentralDisconnected:peripheral];
}

- (void)centralManager:(CBCentralManager *)central didDisconnectPeripheral:(CBPeripheral *)peripheral error:(NSError *)error {
    ECLog(@"%@ didDisconnect %@ error=%@", kTag, peripheral.identifier.UUIDString, error);
    if (!self.gattClient) {
        return;
    }
    [self.gattClient onCentralDisconnected:peripheral];
}

#pragma mark - UTouchPumpGattClientListener

- (void)onConnectionState:(PumpConnectionState)state address:(NSString *)address {
    NSString *stateName = @"DISCONNECTED";
    if (state == PumpConnectionStateConnecting) stateName = @"CONNECTING";
    else if (state == PumpConnectionStateConnected) stateName = @"CONNECTED";
    [self emit:@{
        @"type": @"connectionState",
        @"state": stateName,
        @"mac": address ?: @""
    }];
}

- (void)onSessionKeyDerived:(NSData *)sessionKey16 {
    [self emit:@{
        @"type": @"sessionKey",
        @"hex": sessionKey16 ? [ByteUtil dataToHexString:sessionKey16] : @""
    }];
}

- (void)onPairingCodeRequired {
    [self emit:@{@"type": @"pairingCodeRequired"}];
}

- (void)onPairingCodeResult:(int)result {
    if ([PumpPairingResult canRetry:result] && self.gattClient) {
        self.savedPairingCode = -1;
        [self.gattClient prepareForPairingRetry];
    }
    [self emit:@{@"type": @"pairingCodeResult", @"result": @(result)}];
}

- (void)onSessionReady {
    [self emit:@{
        @"type": @"sessionReady",
        @"mac": self.pumpMac ?: @"",
        @"sn": self.pumpSn ?: @"",
        @"pairingCode": @(self.savedPairingCode > 0 ? self.savedPairingCode : 0)
    }];
}

- (void)onHostCommandFinished:(int)completedCmd16 {
    [self emit:@{
        @"type": @"hostCommandFinished",
        @"cmd": @(completedCmd16),
        @"pumpSN": self.pumpSn ?: @"",
        @"pumpMac": self.pumpMac ?: @""
    }];
}

- (void)onPlainFrame:(NSData *)frame {
    if (!frame || frame.length == 0) return;
    int cmd = [UTouchPumpFrame readCommand:frame];
    NSData *payload = [UTouchPumpFrame readPayload:frame];
    NSMutableDictionary *event = [@{
        @"type": @"plainFrame",
        @"cmd": @(cmd),
        @"frameHex": [ByteUtil dataToHexString:frame],
        @"pumpSN": self.pumpSn ?: @"",
        @"pumpMac": self.pumpMac ?: @""
    } mutableCopy];
    if (payload.length > 0) {
        event[@"payloadHex"] = [ByteUtil dataToHexString:payload];
    }
    [self emit:event];
}

- (void)onError:(NSString *)message {
    [self emitError:message];
}

#pragma mark - Event emit

- (void)emitError:(NSString *)message {
    [self emit:@{@"type": @"error", @"message": message ?: @""}];
}

- (void)emit:(NSDictionary *)event {
    if (!self.eventSink || !event) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.eventSink) {
            self.eventSink(event);
        }
    });
}

@end
