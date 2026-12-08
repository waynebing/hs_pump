#import "BleGattEngine.h"
#import "BleGattSession.h"
#import "BleHex.h"
#import <CoreBluetooth/CoreBluetooth.h>

@interface BleGattEngine () <CBCentralManagerDelegate>
@property (nonatomic, strong) CBCentralManager *central;
@property (nonatomic, strong) NSMutableDictionary<NSString *, BleGattSession *> *sessions;
@property (nonatomic, strong) NSMutableDictionary<NSString *, CBPeripheral *> *peripherals;
@property (nonatomic, assign) BOOL scanning;
@property (nonatomic, copy, nullable) void (^eventSink)(NSDictionary *event);
@end

@implementation BleGattEngine

+ (instancetype)shared {
    static BleGattEngine *engine;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        engine = [BleGattEngine new];
    });
    return engine;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _sessions = [NSMutableDictionary dictionary];
        _peripherals = [NSMutableDictionary dictionary];
        _central = [[CBCentralManager alloc] initWithDelegate:self queue:dispatch_get_main_queue()];
    }
    return self;
}

- (void)setEventSink:(void (^)(NSDictionary *))eventSink {
    _eventSink = [eventSink copy];
}

- (void)emitEvent:(NSDictionary *)event {
    if (self.eventSink) {
        self.eventSink(event);
    }
}

- (BOOL)startScan:(NSArray<NSString *> *)serviceUuids {
    if (self.central.state != CBManagerStatePoweredOn) {
        [self emitSimple:@"error" message:@"bluetooth off"];
        return NO;
    }
    [self stopScan];
    NSMutableArray<CBUUID *> *uuids = [NSMutableArray array];
    for (NSString *uuid in serviceUuids) {
        if (uuid.length) {
            [uuids addObject:[CBUUID UUIDWithString:uuid]];
        }
    }
    NSDictionary *options = @{CBCentralManagerScanOptionAllowDuplicatesKey: @YES};
    if (uuids.count > 0) {
        [self.central scanForPeripheralsWithServices:uuids options:options];
    } else {
        [self.central scanForPeripheralsWithServices:nil options:options];
    }
    self.scanning = YES;
    return YES;
}

- (BOOL)stopScan {
    if (self.scanning) {
        [self.central stopScan];
        self.scanning = NO;
        [self emitSimple:@"scanStopped" message:@""];
    }
    return YES;
}

- (BOOL)connectWithSessionId:(NSString *)sessionId
                  deviceKind:(NSString *)deviceKind
                         mac:(NSString *)mac
                 serviceUuid:(NSString *)serviceUuid
                  notifyUuid:(NSString *)notifyUuid
                   writeUuid:(NSString *)writeUuid
             autoEnableNotify:(BOOL)autoEnableNotify {
    if (!sessionId.length || !mac.length) {
        return NO;
    }
    [self stopScan];
    BleGattSession *existing = self.sessions[sessionId];
    if (existing) {
        [existing disconnectCentral:self.central];
        [self.sessions removeObjectForKey:sessionId];
    }
    CBPeripheral *peripheral = self.peripherals[[mac uppercaseString]];
    if (!peripheral) {
        NSUUID *uuid = [[NSUUID alloc] initWithUUIDString:mac];
        if (uuid) {
            NSArray<CBPeripheral *> *restored = [self.central retrievePeripheralsWithIdentifiers:@[uuid]];
            peripheral = restored.firstObject;
        }
    }
    if (!peripheral) {
        [self emitSimple:@"error" message:@"peripheral not found"];
        return NO;
    }
    BleGattSession *session = [[BleGattSession alloc] initWithSessionId:sessionId
                                                             deviceKind:deviceKind
                                                                    mac:mac];
    session.engine = self;
    [session setPreferredCharacteristicsWithService:serviceUuid
                                       notifyUuid:notifyUuid
                                        writeUuid:writeUuid];
    session.autoEnableNotify = autoEnableNotify;
    self.sessions[sessionId] = session;
    self.peripherals[[mac uppercaseString]] = peripheral;
    [session connectPeripheral:peripheral central:self.central];
    return YES;
}

- (BOOL)connectWithSessionId:(NSString *)sessionId
                  deviceKind:(NSString *)deviceKind
                         mac:(NSString *)mac
                 serviceUuid:(NSString *)serviceUuid
                  notifyUuid:(NSString *)notifyUuid
                   writeUuid:(NSString *)writeUuid {
    return [self connectWithSessionId:sessionId
                           deviceKind:deviceKind
                                  mac:mac
                          serviceUuid:serviceUuid
                           notifyUuid:notifyUuid
                            writeUuid:writeUuid
                      autoEnableNotify:YES];
}

- (BOOL)disconnectSessionId:(NSString *)sessionId {
    BleGattSession *session = self.sessions[sessionId];
    if (!session) {
        return YES;
    }
    [session disconnectCentral:self.central];
    [self.sessions removeObjectForKey:sessionId];
    return YES;
}

- (BOOL)isSessionReady:(NSString *)sessionId {
    BleGattSession *session = self.sessions[sessionId];
    return session.isReady;
}

- (BOOL)requestMtu:(NSString *)sessionId mtu:(NSInteger)mtu {
    BleGattSession *session = self.sessions[sessionId];
    if (!session) {
        return NO;
    }
    [session requestMtu:mtu];
    return YES;
}

- (BOOL)writeCharacteristicForSession:(NSString *)sessionId
                          serviceUuid:(NSString *)serviceUuid
                   characteristicUuid:(NSString *)characteristicUuid
                           payloadHex:(NSString *)payloadHex
                            requestId:(NSString *)requestId {
    BleGattSession *session = self.sessions[sessionId];
    if (!session || !session.isReady) {
        return NO;
    }
    return [session writeCharacteristicWithService:serviceUuid
                                 characteristicUuid:characteristicUuid
                                         payloadHex:payloadHex
                                          requestId:requestId];
}

- (BOOL)enableNotifyForSession:(NSString *)sessionId
                  serviceUuid:(NSString *)serviceUuid
           characteristicUuid:(NSString *)characteristicUuid {
    BleGattSession *session = self.sessions[sessionId];
    if (!session) {
        return NO;
    }
    return [session enableNotifyWithService:serviceUuid
                         characteristicUuid:characteristicUuid];
}

- (BOOL)readCharacteristicForSession:(NSString *)sessionId
                          serviceUuid:(NSString *)serviceUuid
                   characteristicUuid:(NSString *)characteristicUuid {
    BleGattSession *session = self.sessions[sessionId];
    if (!session) {
        return NO;
    }
    return [session readCharacteristicWithService:serviceUuid
                               characteristicUuid:characteristicUuid];
}

#pragma mark - CBCentralManagerDelegate

- (void)centralManagerDidUpdateState:(CBCentralManager *)central {
    (void)central;
}

- (void)centralManager:(CBCentralManager *)central
 didDiscoverPeripheral:(CBPeripheral *)peripheral
     advertisementData:(NSDictionary<NSString *, id> *)advertisementData
                  RSSI:(NSNumber *)RSSI {
    NSString *mac = peripheral.identifier.UUIDString.uppercaseString;
    self.peripherals[mac] = peripheral;
    NSString *platformName = peripheral.name ?: @"";
    NSString *advName = advertisementData[CBAdvertisementDataLocalNameKey] ?: @"";
    NSString *name = platformName.length ? platformName : advName;
    NSMutableArray<NSString *> *serviceUuids = [NSMutableArray array];
    for (CBUUID *uuid in advertisementData[CBAdvertisementDataServiceUUIDsKey]) {
        if (uuid.UUIDString.length) {
            [serviceUuids addObject:uuid.UUIDString];
        }
    }
    NSMutableDictionary<NSString *, NSString *> *manufacturerData = [NSMutableDictionary dictionary];
    NSData *mfg = advertisementData[CBAdvertisementDataManufacturerDataKey];
    if (mfg.length >= 2) {
        const uint8_t *bytes = (const uint8_t *)mfg.bytes;
        uint16_t companyId = (uint16_t)(bytes[0] | (bytes[1] << 8));
        NSData *payload = mfg.length > 2
            ? [mfg subdataWithRange:NSMakeRange(2, mfg.length - 2)]
            : [NSData data];
        manufacturerData[[NSString stringWithFormat:@"%u", companyId]] = [BleHex bytesToHex:payload];
    } else if (mfg.length > 0) {
        manufacturerData[@"0"] = [BleHex bytesToHex:mfg];
    }
    [self emitEvent:@{
        @"type": @"scanResult",
        @"mac": mac,
        @"name": name,
        @"platformName": platformName,
        @"advName": advName,
        @"remoteId": mac,
        @"serviceUuids": serviceUuids,
        @"manufacturerData": manufacturerData,
        @"rssi": RSSI ?: @0,
    }];
}

- (void)centralManager:(CBCentralManager *)central didConnectPeripheral:(CBPeripheral *)peripheral {
    BleGattSession *session = [self sessionForPeripheral:peripheral];
    if (!session) {
        return;
    }
    [session emitConnectionState:@"CONNECTED"];
    [session startDiscoverServices];
}

- (void)centralManager:(CBCentralManager *)central
didFailToConnectPeripheral:(CBPeripheral *)peripheral
                 error:(NSError *)error {
    BleGattSession *session = [self sessionForPeripheral:peripheral];
    if (!session) {
        return;
    }
    [session emitConnectionState:@"DISCONNECTED"];
    [session emitError:error.localizedDescription ?: @"connect failed"];
}

- (void)centralManager:(CBCentralManager *)central
didDisconnectPeripheral:(CBPeripheral *)peripheral
                 error:(NSError *)error {
    (void)central;
    (void)error;
    BleGattSession *session = [self sessionForPeripheral:peripheral];
    if (!session) {
        return;
    }
    [session emitConnectionState:@"DISCONNECTED"];
}

- (BleGattSession *)sessionForPeripheral:(CBPeripheral *)peripheral {
    for (BleGattSession *session in self.sessions.allValues) {
        if (session.peripheral == peripheral) {
            return session;
        }
    }
    return nil;
}

- (void)emitSimple:(NSString *)type message:(NSString *)message {
    NSMutableDictionary *event = [@{@"type": type} mutableCopy];
    if (message.length) {
        event[@"message"] = message;
    }
    [self emitEvent:event];
}

@end
