#import "BleGattSession.h"
#import "BleGattEngine.h"
#import "BleHex.h"

@interface BleGattSession ()
@property (nonatomic, copy) NSString *preferredServiceUuid;
@property (nonatomic, copy) NSString *preferredNotifyUuid;
@property (nonatomic, copy) NSString *preferredWriteUuid;
@property (nonatomic, strong, nullable) CBCharacteristic *notifyChar;
@property (nonatomic, strong, nullable) CBCharacteristic *writeChar;
@property (nonatomic, copy) NSString *notifyServiceUuid;
@property (nonatomic, copy) NSString *writeServiceUuid;
@property (nonatomic, assign) BOOL ready;
@property (nonatomic, assign) BOOL discoverStarted;
@property (nonatomic, assign) BOOL notifySwitchPending;
@property (nonatomic, assign) BOOL autoEnableNotify;
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *writeQueue;
@property (nonatomic, assign) BOOL writing;
@end

@implementation BleGattSession

- (instancetype)initWithSessionId:(NSString *)sessionId
                       deviceKind:(NSString *)deviceKind
                              mac:(NSString *)mac {
    self = [super init];
    if (self) {
        _sessionId = [sessionId copy];
        _deviceKind = [deviceKind copy];
        _mac = [[mac uppercaseString] copy];
        _writeQueue = [NSMutableArray array];
        _autoEnableNotify = YES;
    }
    return self;
}

- (void)setAutoEnableNotify:(BOOL)autoEnableNotify {
    self.autoEnableNotify = autoEnableNotify;
}

- (void)setPreferredCharacteristicsWithService:(NSString *)serviceUuid
                                    notifyUuid:(NSString *)notifyUuid
                                     writeUuid:(NSString *)writeUuid {
    self.preferredServiceUuid = serviceUuid ?: @"";
    self.preferredNotifyUuid = notifyUuid ?: @"";
    self.preferredWriteUuid = writeUuid ?: @"";
}

- (BOOL)isReady {
    return self.ready;
}

- (void)connectPeripheral:(CBPeripheral *)peripheral central:(CBCentralManager *)central {
    self.peripheral = peripheral;
    self.ready = NO;
    self.discoverStarted = NO;
    self.notifyChar = nil;
    self.writeChar = nil;
    peripheral.delegate = self;
    [self emitConnectionState:@"CONNECTING"];
    if (peripheral.state == CBPeripheralStateConnected) {
        [self emitConnectionState:@"CONNECTED"];
        [self startDiscoverServices];
        return;
    }
    [central connectPeripheral:peripheral options:nil];
}

- (void)disconnectCentral:(CBCentralManager *)central {
    self.ready = NO;
    [self.writeQueue removeAllObjects];
    self.writing = NO;
    if (self.peripheral) {
        [central cancelPeripheralConnection:self.peripheral];
    }
}

- (void)requestMtu:(NSInteger)mtu {
    (void)mtu;
}

- (BOOL)readCharacteristicWithService:(NSString *)serviceUuid
                   characteristicUuid:(NSString *)characteristicUuid {
    if (!self.peripheral) {
        return NO;
    }
    CBCharacteristic *target = [self findCharacteristic:serviceUuid
                                     characteristicUuid:characteristicUuid];
    if (!target) {
        [self emitError:@"read characteristic missing"];
        return NO;
    }
    [self.peripheral readValueForCharacteristic:target];
    return YES;
}

- (BOOL)enableNotifyWithService:(NSString *)serviceUuid
             characteristicUuid:(NSString *)characteristicUuid {
    if (!self.peripheral) {
        return NO;
    }
    CBCharacteristic *target = [self findCharacteristic:serviceUuid
                                     characteristicUuid:characteristicUuid];
    if (!target) {
        [self emitError:@"enable notify characteristic missing"];
        return NO;
    }
    if (self.notifyChar && ![self uuid:self.notifyChar.UUID.UUIDString matches:target.UUID.UUIDString]) {
        [self.peripheral setNotifyValue:NO forCharacteristic:self.notifyChar];
    }
    self.notifyChar = target;
    self.notifyServiceUuid = serviceUuid ?: @"";
    self.notifySwitchPending = YES;
    [self.peripheral setNotifyValue:YES forCharacteristic:self.notifyChar];
    return YES;
}

- (BOOL)writeCharacteristicWithService:(NSString *)serviceUuid
                    characteristicUuid:(NSString *)characteristicUuid
                             payloadHex:(NSString *)payloadHex
                              requestId:(NSString *)requestId {
    if (!self.ready || !self.peripheral) {
        return NO;
    }
    [self.writeQueue addObject:@{
        @"serviceUuid": serviceUuid ?: @"",
        @"characteristicUuid": characteristicUuid ?: @"",
        @"payloadHex": payloadHex ?: @"",
        @"requestId": requestId ?: @"",
    }];
    [self pumpWriteQueue];
    return YES;
}

#pragma mark - CBPeripheralDelegate

- (void)peripheral:(CBPeripheral *)peripheral didDiscoverServices:(NSError *)error {
    if (error) {
        [self emitError:error.localizedDescription];
        return;
    }
    if (![self selectCharacteristicsForPeripheral:peripheral]) {
        for (CBService *service in peripheral.services) {
            [peripheral discoverCharacteristics:nil forService:service];
        }
        return;
    }
    if (!self.autoEnableNotify) {
        [self emitGattDiscovered];
        return;
    }
    [self enableNotifyIfNeeded];
}

- (void)peripheral:(CBPeripheral *)peripheral
didDiscoverCharacteristicsForService:(CBService *)service
             error:(NSError *)error {
    (void)service;
    if (error) {
        [self emitError:error.localizedDescription];
        return;
    }
    if ([self selectCharacteristicsForPeripheral:peripheral]) {
        if (!self.autoEnableNotify) {
            [self emitGattDiscovered];
            return;
        }
        [self enableNotifyIfNeeded];
    }
}

- (void)peripheral:(CBPeripheral *)peripheral
didUpdateNotificationStateForCharacteristic:(CBCharacteristic *)characteristic
             error:(NSError *)error {
    if (error) {
        [self emitError:error.localizedDescription];
        return;
    }
    if (self.notifyChar && [self uuid:characteristic.UUID.UUIDString matches:self.notifyChar.UUID.UUIDString]) {
        if (characteristic.isNotifying) {
            if (self.notifySwitchPending) {
                self.notifySwitchPending = NO;
                self.ready = YES;
                [self emitNotifyEnabledWithService:self.notifyServiceUuid
                                    characteristic:characteristic.UUID.UUIDString];
            } else if (!self.ready) {
                self.ready = YES;
                [self emitSessionReady];
            }
        }
    }
}

- (void)peripheral:(CBPeripheral *)peripheral
didUpdateValueForCharacteristic:(CBCharacteristic *)characteristic
             error:(NSError *)error {
    (void)peripheral;
    if (error) {
        [self emitError:error.localizedDescription];
        return;
    }
    if (!characteristic.value.length) {
        return;
    }
    if (self.notifyChar &&
        [self uuid:characteristic.UUID.UUIDString matches:self.notifyChar.UUID.UUIDString] &&
        characteristic.isNotifying) {
        [self emitNotifyWithService:self.notifyServiceUuid
                   characteristic:characteristic.UUID.UUIDString
                            payload:characteristic.value];
        return;
    }
    [self emitReadResultWithService:characteristic.service.UUID.UUIDString
                     characteristic:characteristic.UUID.UUIDString
                            payload:characteristic.value];
}

- (void)peripheral:(CBPeripheral *)peripheral
didWriteValueForCharacteristic:(CBCharacteristic *)characteristic
             error:(NSError *)error {
    (void)peripheral;
    (void)characteristic;
    NSDictionary *current = self.writeQueue.firstObject;
    NSString *requestId = current[@"requestId"] ?: @"";
    [self emitWriteResult:requestId success:(error == nil) message:error.localizedDescription ?: @""];
    if (self.writeQueue.count > 0) {
        [self.writeQueue removeObjectAtIndex:0];
    }
    self.writing = NO;
    [self pumpWriteQueue];
}

#pragma mark - Internal

- (void)startDiscoverServices {
    if (self.discoverStarted || !self.peripheral) {
        return;
    }
    self.discoverStarted = YES;
    [self.peripheral discoverServices:nil];
}

- (BOOL)selectCharacteristicsForPeripheral:(CBPeripheral *)peripheral {
    self.writeChar = nil;
    self.notifyChar = nil;
    for (CBService *service in peripheral.services) {
        if (self.preferredServiceUuid.length &&
            ![self uuid:service.UUID.UUIDString matches:self.preferredServiceUuid]) {
            continue;
        }
        for (CBCharacteristic *c in service.characteristics) {
            if (!self.writeChar &&
                (c.properties & CBCharacteristicPropertyWrite ||
                 c.properties & CBCharacteristicPropertyWriteWithoutResponse) &&
                [self uuid:c.UUID.UUIDString matches:self.preferredWriteUuid]) {
                self.writeChar = c;
                self.writeServiceUuid = service.UUID.UUIDString;
            }
            if (!self.notifyChar &&
                (c.properties & CBCharacteristicPropertyNotify ||
                 c.properties & CBCharacteristicPropertyIndicate) &&
                [self uuid:c.UUID.UUIDString matches:self.preferredNotifyUuid]) {
                self.notifyChar = c;
                self.notifyServiceUuid = service.UUID.UUIDString;
            }
        }
    }
    return self.writeChar != nil && self.notifyChar != nil;
}

- (void)enableNotifyIfNeeded {
    if (!self.peripheral || !self.notifyChar) {
        return;
    }
    if (self.notifyChar.isNotifying) {
        self.ready = YES;
        [self emitSessionReady];
        return;
    }
    [self.peripheral setNotifyValue:YES forCharacteristic:self.notifyChar];
}

- (void)pumpWriteQueue {
    if (self.writing || self.writeQueue.count == 0 || !self.peripheral) {
        return;
    }
    NSDictionary *req = self.writeQueue.firstObject;
    CBCharacteristic *target = [self findCharacteristic:req[@"serviceUuid"]
                                   characteristicUuid:req[@"characteristicUuid"]];
    if (!target) {
        target = self.writeChar;
    }
    if (!target) {
        [self emitWriteResult:req[@"requestId"] success:NO message:@"write characteristic missing"];
        [self.writeQueue removeObjectAtIndex:0];
        [self pumpWriteQueue];
        return;
    }
    NSData *payload = [BleHex hexToBytes:req[@"payloadHex"]];
    self.writing = YES;
    CBCharacteristicWriteType type =
        (target.properties & CBCharacteristicPropertyWriteWithoutResponse)
            ? CBCharacteristicWriteWithoutResponse
            : CBCharacteristicWriteWithResponse;
    [self.peripheral writeValue:payload forCharacteristic:target type:type];
    if (type == CBCharacteristicWriteWithoutResponse) {
        [self emitWriteResult:req[@"requestId"] success:YES message:@""];
        [self.writeQueue removeObjectAtIndex:0];
        self.writing = NO;
        [self pumpWriteQueue];
    }
}

- (CBCharacteristic *)findCharacteristic:(NSString *)serviceUuid
                        characteristicUuid:(NSString *)characteristicUuid {
    for (CBService *service in self.peripheral.services) {
        if (![self uuid:service.UUID.UUIDString matches:serviceUuid]) {
            continue;
        }
        for (CBCharacteristic *c in service.characteristics) {
            if ([self uuid:c.UUID.UUIDString matches:characteristicUuid]) {
                return c;
            }
        }
    }
    return nil;
}

- (NSString *)coreFragment:(NSString *)uuid {
    NSString *lower = uuid.lowercaseString;
    if (lower.length >= 8) {
        return [lower substringWithRange:NSMakeRange(4, 4)];
    }
    return lower;
}

- (BOOL)uuid:(NSString *)left matches:(NSString *)right {
    if (!left.length || !right.length) {
        return NO;
    }
    return [[self coreFragment:left] isEqualToString:[self coreFragment:right]];
}

- (void)emitConnectionState:(NSString *)state {
    [self.engine emitEvent:@{
        @"type": @"connectionState",
        @"sessionId": self.sessionId,
        @"deviceKind": self.deviceKind,
        @"mac": self.mac,
        @"state": state,
    }];
}

- (void)emitSessionReady {
    [self.engine emitEvent:@{
        @"type": @"sessionReady",
        @"sessionId": self.sessionId,
        @"deviceKind": self.deviceKind,
        @"mac": self.mac,
    }];
}

- (void)emitNotifyEnabledWithService:(NSString *)serviceUuid
                       characteristic:(NSString *)characteristicUuid {
    [self.engine emitEvent:@{
        @"type": @"notifyEnabled",
        @"sessionId": self.sessionId,
        @"deviceKind": self.deviceKind,
        @"mac": self.mac,
        @"serviceUuid": serviceUuid ?: @"",
        @"characteristicUuid": characteristicUuid ?: @"",
    }];
}

- (void)emitReadResultWithService:(NSString *)serviceUuid
                   characteristic:(NSString *)characteristicUuid
                          payload:(NSData *)payload {
    [self.engine emitEvent:@{
        @"type": @"readResult",
        @"sessionId": self.sessionId,
        @"deviceKind": self.deviceKind,
        @"mac": self.mac,
        @"serviceUuid": serviceUuid ?: @"",
        @"characteristicUuid": characteristicUuid ?: @"",
        @"payloadHex": [BleHex bytesToHex:payload],
    }];
}

- (void)emitGattDiscovered {
    [self.engine emitEvent:@{
        @"type": @"gattDiscovered",
        @"sessionId": self.sessionId,
        @"deviceKind": self.deviceKind,
        @"mac": self.mac,
    }];
}

- (void)emitNotifyWithService:(NSString *)serviceUuid
               characteristic:(NSString *)characteristicUuid
                      payload:(NSData *)payload {
    [self.engine emitEvent:@{
        @"type": @"notify",
        @"sessionId": self.sessionId,
        @"deviceKind": self.deviceKind,
        @"mac": self.mac,
        @"serviceUuid": serviceUuid ?: @"",
        @"characteristicUuid": characteristicUuid ?: @"",
        @"payloadHex": [BleHex bytesToHex:payload],
    }];
}

- (void)emitWriteResult:(NSString *)requestId success:(BOOL)success message:(NSString *)message {
    [self.engine emitEvent:@{
        @"type": @"writeResult",
        @"sessionId": self.sessionId,
        @"deviceKind": self.deviceKind,
        @"mac": self.mac,
        @"requestId": requestId ?: @"",
        @"success": @(success),
        @"message": message ?: @"",
    }];
}

- (void)emitError:(NSString *)message {
    [self.engine emitEvent:@{
        @"type": @"error",
        @"sessionId": self.sessionId,
        @"deviceKind": self.deviceKind,
        @"mac": self.mac,
        @"message": message ?: @"",
    }];
}

@end
