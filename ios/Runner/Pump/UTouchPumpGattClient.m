//
//  UTouchPumpGattClient.m
//  Runner
//

#import "UTouchPumpGattClient.h"
#import "ByteUtil.h"

static NSString *const kTag = @"UTouchPumpGatt";

typedef NS_ENUM(NSInteger, UTouchPumpPhase) {
    UTouchPumpPhaseIdle = 0,
    UTouchPumpPhaseConnecting,
    UTouchPumpPhaseDiscover,
    UTouchPumpPhaseReadKey,
    UTouchPumpPhaseEnableNotify,
    UTouchPumpPhaseSession,
};

@interface UTouchPumpPendingHostSend : NSObject
@property (nonatomic, assign) int cmd16;
@property (nonatomic, copy, nullable) NSData *afterCmd;
@end

@implementation UTouchPumpPendingHostSend
@end

@interface UTouchPumpGattClient ()
@property (nonatomic, strong, nullable) CBPeripheral *peripheral;
@property (nonatomic, strong, nullable) CBCharacteristic *commChar;
@property (nonatomic, strong, nullable) NSData *sessionKey;
@property (nonatomic, strong, nullable) NSNumber *savedPairingCode;
@property (nonatomic, strong, nullable) NSNumber *pendingPairingCode;
@property (nonatomic, strong) UTouchPumpNotifyPipeline *cipherPlainPipeline;
@property (nonatomic, strong) PumpSessionAuth *authState;
@property (nonatomic, strong) NSMutableArray<NSData *> *writeQueue;
@property (nonatomic, assign) BOOL writeBusy;
@property (nonatomic, strong) NSMutableArray<UTouchPumpPendingHostSend *> *hostCmdQueue;
@property (nonatomic, assign) BOOL awaitingProtocolAck;
@property (nonatomic, assign) BOOL pendingExpectsHistoryDone;
@property (nonatomic, assign) int pendingHostCmd16;
@property (nonatomic, assign) UTouchPumpPhase phase;
@property (nonatomic, assign) int readKeyAttempts;
@property (nonatomic, assign) NSTimeInterval connectStartedMs;
@end

@implementation UTouchPumpGattClient {
    dispatch_queue_t _serializeQueue;
}

static const NSTimeInterval kProtocolAckTimeoutMs = 20.0;
static const NSTimeInterval kIndexedHistoryAckTimeoutMs = 60.0;
static const NSTimeInterval kReadKeyTimeoutMs = 8.0;
static const NSTimeInterval kGattConnectTimeoutMs = 30.0;

- (instancetype)init {
    if (self = [super init]) {
        _cipherPlainPipeline = [UTouchPumpNotifyPipeline new];
        _authState = [PumpSessionAuth new];
        _writeQueue = [NSMutableArray array];
        _hostCmdQueue = [NSMutableArray array];
        _pendingHostCmd16 = -1;
        _phase = UTouchPumpPhaseIdle;
        _serializeQueue = dispatch_queue_create("com.hesi.care.utouch_pump.serialize", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)connect:(CBPeripheral *)peripheral savedPairingCode:(NSNumber *)savedSixDigitPairingCodeOrNull {
    if (!peripheral) return;
    [self resetSession];
    self.savedPairingCode = savedSixDigitPairingCodeOrNull;
    self.authState.awaitingPairingInput = (savedSixDigitPairingCodeOrNull == nil);
    self.authState.authenticated = NO;
    ECLog(@"%@ connect device=%@ savedPairingCode=%@", kTag, peripheral.identifier.UUIDString,
          savedSixDigitPairingCodeOrNull ? [NSString stringWithFormat:@"%06d", savedSixDigitPairingCodeOrNull.intValue] : @"(none)");
    self.phase = UTouchPumpPhaseConnecting;
    self.connectStartedMs = [[NSDate date] timeIntervalSince1970] * 1000.0;
    [self notifyConn:PumpConnectionStateConnecting address:peripheral.identifier.UUIDString];
    self.peripheral = peripheral;
    peripheral.delegate = self;
    [self performSelector:@selector(onConnectTimeout) withObject:nil afterDelay:kGattConnectTimeoutMs];
}

- (void)disconnectAndClose {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onConnectTimeout) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onReadKeyTimeout) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onProtocolAckTimeout) object:nil];
    if (self.peripheral) {
        @try {
            // central manager handles cancel; peripheral stays until released
        } @catch (__unused NSException *e) {}
    }
    self.peripheral = nil;
    self.commChar = nil;
    [self resetSession];
}

- (void)submitPairingCode:(int)sixDigitDecimal {
    if (sixDigitDecimal < 0 || sixDigitDecimal > 999999) {
        [self onErr:@"pairing code must be 0..999999"];
        return;
    }
    self.pendingPairingCode = @(sixDigitDecimal);
    [self flushPendingPairingCode];
}

- (void)prepareForPairingRetry {
    self.savedPairingCode = nil;
    self.pendingPairingCode = nil;
    self.authState.awaitingPairingInput = YES;
    self.authState.authenticated = NO;
}

- (void)sendHostCommand:(int)cmd16 afterCmd:(NSData *)afterCmd {
    if (!self.authState.authenticated || !self.sessionKey) {
        ECLog(@"%@ sendHostCommand skipped: not authenticated", kTag);
        return;
    }
    if (cmd16 == UTouchPumpCmdHostDisconnect) {
        dispatch_sync(_serializeQueue, ^{
            [self.hostCmdQueue removeAllObjects];
            self.awaitingProtocolAck = NO;
            self.pendingHostCmd16 = -1;
        });
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onProtocolAckTimeout) object:nil];
        [self enqueueOutbound:[UTouchPumpOutboundOp hostDisconnect]];
        return;
    }
    UTouchPumpPendingHostSend *pending = [UTouchPumpPendingHostSend new];
    pending.cmd16 = cmd16;
    pending.afterCmd = afterCmd ? [NSData dataWithData:afterCmd] : nil;
    dispatch_sync(_serializeQueue, ^{
        if (self.awaitingProtocolAck && self.pendingHostCmd16 == cmd16) {
            ECLog(@"%@ sendHostCommand skipped: already awaiting cmd=0x%@", kTag,
                  [PumpTransportUtil formatCmdHex:cmd16]);
            return;
        }
        [self.hostCmdQueue addObject:pending];
        ECLog(@"%@ sendHostCommand queued cmd=0x%@ queueSize=%lu", kTag,
              [PumpTransportUtil formatCmdHex:cmd16], (unsigned long)self.hostCmdQueue.count);
    });
    [self dispatchNextSerializedHostCommand];
}

- (void)clearPendingHostCommands {
    dispatch_sync(_serializeQueue, ^{
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onProtocolAckTimeout) object:nil];
        [self.hostCmdQueue removeAllObjects];
        self.awaitingProtocolAck = NO;
        self.pendingHostCmd16 = -1;
        self.pendingExpectsHistoryDone = NO;
    });
    ECLog(@"%@ clearPendingHostCommands: flushed host cmd queue", kTag);
}

- (BOOL)isReady {
    return self.authState.authenticated && self.sessionKey != nil && self.phase == UTouchPumpPhaseSession;
}

- (BOOL)isConnecting {
    return self.phase != UTouchPumpPhaseIdle && ![self isReady];
}

- (BOOL)isConnectStalled:(NSTimeInterval)timeoutMs {
    if (self.phase == UTouchPumpPhaseIdle || [self isReady] || self.connectStartedMs <= 0) {
        return NO;
    }
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970] * 1000.0;
    return (now - self.connectStartedMs) >= timeoutMs;
}

- (NSData *)getSessionKey {
    return self.sessionKey ? [NSData dataWithData:self.sessionKey] : nil;
}

#pragma mark - Session reset

- (void)resetSession {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onReadKeyTimeout) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onProtocolAckTimeout) object:nil];
    self.phase = UTouchPumpPhaseIdle;
    self.connectStartedMs = 0;
    self.readKeyAttempts = 0;
    self.pendingPairingCode = nil;
    self.sessionKey = nil;
    self.commChar = nil;
    [self.cipherPlainPipeline reset];
    @synchronized (self.writeQueue) {
        [self.writeQueue removeAllObjects];
        self.writeBusy = NO;
    }
    dispatch_sync(_serializeQueue, ^{
        [self.hostCmdQueue removeAllObjects];
        self.awaitingProtocolAck = NO;
        self.pendingHostCmd16 = -1;
    });
}

#pragma mark - Pairing flush

- (void)flushPendingPairingCode {
    if (!self.pendingPairingCode || !self.sessionKey || self.phase != UTouchPumpPhaseSession) return;
    int code = self.pendingPairingCode.intValue;
    self.pendingPairingCode = nil;
    [self enqueueOutbound:[UTouchPumpOutboundOp pairingCode:code]];
}

#pragma mark - Notify / errors

- (void)notifyConn:(PumpConnectionState)s address:(NSString *)mac {
    if (self.listener) {
        [self.listener onConnectionState:s address:mac ?: @""];
    }
}

- (void)notifySessionKey {
    if (self.listener && self.sessionKey) {
        [self.listener onSessionKeyDerived:[NSData dataWithData:self.sessionKey]];
    }
}

- (void)onErr:(NSString *)msg {
    ECLog(@"%@ error: %@", kTag, msg);
    if (self.listener) {
        [self.listener onError:msg];
    }
}

#pragma mark - CBPeripheralDelegate

- (void)peripheral:(CBPeripheral *)peripheral didDiscoverServices:(NSError *)error {
    ECLog(@"%@ didDiscoverServices error=%@", kTag, error);
    if (error || self.phase != UTouchPumpPhaseDiscover) {
        if (error) [self onErr:[NSString stringWithFormat:@"discover fail %@", error.localizedDescription]];
        return;
    }
    NSMutableArray<NSString *> *foundUuids = [NSMutableArray array];
    CBService *svc = nil;
    for (CBService *s in peripheral.services) {
        [foundUuids addObject:s.UUID.UUIDString ?: @"(null)"];
        if ([UTouchPumpAdvertisementParser isPumpServiceUuid:s.UUID]) {
            svc = s;
        }
    }
    ECLog(@"%@ discovered services count=%lu uuids=[%@]",
          kTag, (unsigned long)peripheral.services.count,
          [foundUuids componentsJoinedByString:@", "]);
    if (!svc) {
        [self onErr:@"service 4D35 not found"];
        return;
    }
    ECLog(@"%@ matched pump service uuid=%@", kTag, svc.UUID.UUIDString);
    [peripheral discoverCharacteristics:@[UTouchPumpCharacteristicUUID()] forService:svc];
}

- (void)peripheral:(CBPeripheral *)peripheral didDiscoverCharacteristicsForService:(CBService *)service error:(NSError *)error {
    if (error || self.phase != UTouchPumpPhaseDiscover) {
        if (error) [self onErr:[NSString stringWithFormat:@"discover char fail %@", error.localizedDescription]];
        return;
    }
    NSMutableArray<NSString *> *foundUuids = [NSMutableArray array];
    CBCharacteristic *ch = nil;
    for (CBCharacteristic *c in service.characteristics) {
        [foundUuids addObject:c.UUID.UUIDString ?: @"(null)"];
        if ([UTouchPumpAdvertisementParser isPumpCommCharacteristicUuid:c.UUID]) {
            ch = c;
        }
    }
    ECLog(@"%@ discovered characteristics count=%lu uuids=[%@]",
          kTag, (unsigned long)service.characteristics.count,
          [foundUuids componentsJoinedByString:@", "]);
    if (!ch) {
        [self onErr:@"ffe8 not found"];
        return;
    }
    ECLog(@"%@ matched pump comm char uuid=%@", kTag, ch.UUID.UUIDString);
    self.commChar = ch;
    ECLog(@"%@ read obfuscated key", kTag);
    self.phase = UTouchPumpPhaseReadKey;
    self.readKeyAttempts = 1;
    [self scheduleReadKeyTimeout];
    [peripheral readValueForCharacteristic:ch];
}

- (void)peripheral:(CBPeripheral *)peripheral didUpdateValueForCharacteristic:(CBCharacteristic *)characteristic error:(NSError *)error {
    if ([UTouchPumpAdvertisementParser isPumpCommCharacteristicUuid:characteristic.UUID]) {
        if (self.phase == UTouchPumpPhaseReadKey) {
            [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onReadKeyTimeout) object:nil];
            if (error) {
                [self onErr:[NSString stringWithFormat:@"read key fail %@", error.localizedDescription]];
                return;
            }
            NSData *obfuscated = characteristic.value;
            ECLog(@"%@ read key %@", kTag, obfuscated ? [ByteUtil dataToHexString:obfuscated] : @"len=0");
            if (!obfuscated || obfuscated.length < UTouchPumpObfuscatedKeyLen) {
                [self onErr:@"obfuscated key length invalid"];
                return;
            }
            ECLog(@"%@ derive session key", kTag);
            self.sessionKey = [UTouchPumpCrypto generateKey:obfuscated];
            if (!self.sessionKey) {
                [self onErr:@"generateKey failed"];
                return;
            }
            [self notifySessionKey];
            self.phase = UTouchPumpPhaseEnableNotify;
            ECLog(@"%@ enable notify", kTag);
            [peripheral setNotifyValue:YES forCharacteristic:characteristic];
            return;
        }
        if (error) return;
        NSData *cipher = characteristic.value;
        ECLog(@"%@ notify cipher=%@", kTag, cipher ? [ByteUtil dataToHexString:cipher] : @"null");
        if (!cipher || cipher.length == 0) return;
        if (![self.cipherPlainPipeline feedCipherChunk:self.sessionKey chunk:cipher consumer:self]) {
            [self onErr:@"cipher pipeline decrypt failed"];
        }
    }
}

- (void)peripheral:(CBPeripheral *)peripheral didUpdateNotificationStateForCharacteristic:(CBCharacteristic *)characteristic error:(NSError *)error {
    if (self.phase != UTouchPumpPhaseEnableNotify) return;
    if ([UTouchPumpAdvertisementParser isPumpCommCharacteristicUuid:characteristic.UUID]) {
        if (error) {
            [self onErr:[NSString stringWithFormat:@"enable notify fail %@", error.localizedDescription]];
            return;
        }
        ECLog(@"%@ notify enabled, start auth", kTag);
        self.phase = UTouchPumpPhaseSession;
        if (self.pendingPairingCode) {
            ECLog(@"%@ auth: flush pending pairing code", kTag);
            [self flushPendingPairingCode];
        } else if (self.savedPairingCode) {
            ECLog(@"%@ reconnect auth: submit saved pairing code=%06d", kTag, self.savedPairingCode.intValue);
            [self enqueueOutbound:[UTouchPumpOutboundOp pairingCode:self.savedPairingCode.intValue]];
        } else {
            ECLog(@"%@ reconnect auth: no saved pairing code, request pairing", kTag);
            [self enqueueOutbound:[UTouchPumpOutboundOp pairingRequest]];
        }
    }
}

- (void)peripheral:(CBPeripheral *)peripheral didWriteValueForCharacteristic:(CBCharacteristic *)characteristic error:(NSError *)error {
    ECLog(@"%@ write done error=%@ value=%@", kTag, error, [ByteUtil dataToHexString:characteristic.value]);
    @synchronized (self.writeQueue) {
        if (self.writeQueue.count > 0) {
            [self.writeQueue removeObjectAtIndex:0];
        }
        self.writeBusy = NO;
        [self pumpWriteQueueLocked];
    }
}

#pragma mark - External connection callbacks (from session manager)

- (void)onCentralConnected:(CBPeripheral *)peripheral {
    if (self.phase != UTouchPumpPhaseConnecting) return;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onConnectTimeout) object:nil];
    self.phase = UTouchPumpPhaseDiscover;
    [self notifyConn:PumpConnectionStateConnected address:peripheral.identifier.UUIDString];
    ECLog(@"%@ discoverServices (all)", kTag);
    [peripheral discoverServices:nil];
}

- (void)onCentralDisconnected:(CBPeripheral *)peripheral {
    ECLog(@"%@ disconnected", kTag);
    NSString *addr = peripheral.identifier.UUIDString;
    [self resetSession];
    [self notifyConn:PumpConnectionStateDisconnected address:addr];
    self.peripheral = nil;
}

#pragma mark - Timeouts

- (void)onConnectTimeout {
    if (self.phase == UTouchPumpPhaseConnecting) {
        ECLog(@"%@ GATT connect timeout", kTag);
        [self onErr:@"connect timeout"];
    }
}

- (void)scheduleReadKeyTimeout {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onReadKeyTimeout) object:nil];
    [self performSelector:@selector(onReadKeyTimeout) withObject:nil afterDelay:kReadKeyTimeoutMs];
}

- (void)onReadKeyTimeout {
    if (self.phase != UTouchPumpPhaseReadKey || !self.peripheral || !self.commChar) return;
    if (self.readKeyAttempts < 2) {
        self.readKeyAttempts++;
        ECLog(@"%@ read key timeout, retry attempt=%d", kTag, self.readKeyAttempts);
        [self.peripheral readValueForCharacteristic:self.commChar];
        [self scheduleReadKeyTimeout];
        return;
    }
    [self onErr:@"read key timeout"];
}

- (void)scheduleProtocolAckTimeout:(int)pendingCmd16 {
    NSTimeInterval timeout = pendingCmd16 == UTouchPumpCmdQueryHistoryFromIndex ? kIndexedHistoryAckTimeoutMs : kProtocolAckTimeoutMs;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onProtocolAckTimeout) object:nil];
    [self performSelector:@selector(onProtocolAckTimeout) withObject:nil afterDelay:timeout];
}

- (void)bumpProtocolAckTimeout {
    __block int pending = -1;
    dispatch_sync(_serializeQueue, ^{
        if (self.awaitingProtocolAck) pending = self.pendingHostCmd16;
    });
    if (pending >= 0) [self scheduleProtocolAckTimeout:pending];
}

- (void)onProtocolAckTimeout {
    __block int timedCmd = -1;
    id<UTouchPumpGattClientListener> listener = self.listener;
    dispatch_sync(_serializeQueue, ^{
        if (!self.awaitingProtocolAck) return;
        timedCmd = self.pendingHostCmd16;
        ECLog(@"%@ protocol ack timeout, drop pending cmd=0x%@", kTag, [PumpTransportUtil formatCmdHex:timedCmd]);
        if (self.hostCmdQueue.count > 0) {
            [self.hostCmdQueue removeObjectAtIndex:0];
        }
        self.awaitingProtocolAck = NO;
        self.pendingHostCmd16 = -1;
    });
    if (listener && timedCmd >= 0) {
        [listener onHostCommandFinished:timedCmd];
    }
    [self dispatchNextSerializedHostCommand];
}

#pragma mark - Plain frame consumer

- (void)onCompletePlainFrame:(NSData *)frame {
    [UtouchPumpInboundRouter routePlainFrame:frame listener:self.listener auth:self.authState];
    [self onInboundPlainFrameMaybeCompletePending:frame];
}

- (void)onInboundPlainFrameMaybeCompletePending:(NSData *)frame {
    if (!frame || frame.length < 6 || !self.authState.authenticated) return;
    __block BOOL unlock = NO;
    __block int completedCmd = -1;
    dispatch_sync(_serializeQueue, ^{
        if (!self.awaitingProtocolAck) return;
        int respCmd = [UTouchPumpFrame readCommand:frame];
        if (self.pendingExpectsHistoryDone) {
            if (self.pendingHostCmd16 == UTouchPumpCmdQueryHistoryFromIndex
                && respCmd == UTouchPumpCmdQueryHistoryFromIndex) {
                if ([PumpTransportUtil isIndexedHistoryStreamBatchEnd:frame]) {
                    unlock = YES;
                    ECLog(@"%@ protocol ack: 0293 batch complete", kTag);
                } else {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        [self bumpProtocolAckTimeout];
                    });
                }
            } else {
                unlock = (respCmd == UTouchPumpCmdHistoryDone);
                if (unlock) {
                    ECLog(@"%@ protocol ack: HISTORY_DONE for pending 0x%@", kTag,
                          [PumpTransportUtil formatCmdHex:self.pendingHostCmd16]);
                }
            }
        } else {
            BOOL pumpAck = [PumpTransportUtil isPumpResponseFrame:frame]
                && respCmd != UTouchPumpCmdPairRequest
                && respCmd != UTouchPumpCmdPairCode;
            BOOL cmdEcho = respCmd == self.pendingHostCmd16;
            unlock = pumpAck || cmdEcho;
            if (unlock) {
                ECLog(@"%@ protocol ack: cmd=0x%@%@ completes pending 0x%@", kTag,
                      [PumpTransportUtil formatCmdHex:respCmd], cmdEcho ? @" (echo)" : @" (pump)",
                      [PumpTransportUtil formatCmdHex:self.pendingHostCmd16]);
            }
        }
        if (!unlock) return;
        completedCmd = self.pendingHostCmd16;
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(onProtocolAckTimeout) object:nil];
        if (self.hostCmdQueue.count > 0) {
            [self.hostCmdQueue removeObjectAtIndex:0];
        }
        self.awaitingProtocolAck = NO;
        self.pendingHostCmd16 = -1;
    });
    if (unlock && self.listener && completedCmd >= 0) {
        [self.listener onHostCommandFinished:completedCmd];
    }
    if (unlock) {
        [self dispatchNextSerializedHostCommand];
    }
}

#pragma mark - Host command queue

- (void)dispatchNextSerializedHostCommand {
    __block UTouchPumpPendingHostSend *head = nil;
    __block BOOL expectHistory = NO;
    dispatch_sync(_serializeQueue, ^{
        if (self.awaitingProtocolAck || self.hostCmdQueue.count == 0) return;
        head = self.hostCmdQueue.firstObject;
        self.awaitingProtocolAck = YES;
        expectHistory = [PumpTransportUtil expectsHistoryStreamDone:head.cmd16];
        self.pendingExpectsHistoryDone = expectHistory;
        self.pendingHostCmd16 = head.cmd16;
    });
    if (!head) return;
    int cmd16 = head.cmd16;
    NSData *afterCmd = head.afterCmd;
    [self scheduleProtocolAckTimeout:cmd16];
    ECLog(@"%@ dispatch serialized host cmd=0x%@ awaitHistoryDone=%d", kTag,
          [PumpTransportUtil formatCmdHex:cmd16], expectHistory);
    [self enqueueOutbound:[UTouchPumpOutboundOp hostCommand:cmd16 afterCmd:afterCmd]];
}

#pragma mark - Write queue

- (void)enqueueOutbound:(UTouchPumpOutboundOp *)operation {
    if (!self.commChar || !self.peripheral || !self.sessionKey) {
        ECLog(@"%@ enqueue skip: not ready op=%@", kTag, operation.operationName);
        return;
    }
    NSData *plain = operation.buildPlainFrame ? operation.buildPlainFrame() : nil;
    ECLog(@"%@ %@ plain=%@", kTag, operation.operationName, [ByteUtil dataToHexString:plain]);
    NSData *cipher = [UTouchPumpCrypto aesEcbEncrypt:self.sessionKey plain:plain];
    if (!cipher) {
        [self onErr:@"encrypt fail"];
        return;
    }
    ECLog(@"%@ %@ cipherLen=%lu", kTag, operation.operationName, (unsigned long)cipher.length);
    @synchronized (self.writeQueue) {
        [self.writeQueue addObject:cipher];
        [self pumpWriteQueueLocked];
    }
}

- (void)pumpWriteQueueLocked {
    if (self.writeBusy || !self.peripheral || !self.commChar) return;
    if (self.writeQueue.count == 0) return;
    NSData *next = self.writeQueue.firstObject;
    self.writeBusy = YES;
    [self.peripheral writeValue:next forCharacteristic:self.commChar type:CBCharacteristicWriteWithResponse];
}

@end
