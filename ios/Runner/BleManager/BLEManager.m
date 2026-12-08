//
//  BLEManager.m
//  Runner
//
//  Created by mac on 2026/1/25.
//

#import "BLEManager.h"
#import "BLEDeviceContext.h"
#import "BLEConstants.h"
#import <EaglenosCore/EaglenosCore-Swift.h>
//#import <EaglenosEN/EaglenosEN-Swift.h>
#import <EaglenosCMP/EaglenosCMP-Swift.h>
#import "ECBlueToothBean.h"

#define callStartScan @"ble_startScan"
#define callStopScan @"ble_stopScan"
#define callConnect @"ble_connect"
#define callDisconnect @"ble_disconnect"
#define callDiscoverServices @"ble_discoverServices"
#define callEnable @"ble_enableNotification"
#define callRead @"ble_readCharacteristic"
#define callWrite @"ble_writeCharacteristic"
#define callRelease @"releaseBle"
#define callIsConnecting @"isConnecting"
#define callIsConnected @"isConnected"
//晶捷EAG特殊指令
#define callRequestMtu @"ble_requestMtu"//修改最大传输单元
#define callCorrectGluData @"ble_correctGluData"//血糖值修正


#define cgmNamePre @"Eaglenos CGM"//cgm的设备名前缀

@interface BLEManager ()
//蓝牙管理=======================
@property (nonatomic, strong) CBCentralManager *central;
@property (nonatomic, strong) NSMutableDictionary<NSString *, BLEDeviceContext *> *devices;


//与flutter交互======================
//指令交互：接收dart端的指令:_methodChannel setMethodCallHandler
@property (nonatomic, strong) FlutterMethodChannel* methodChannel;
/**数据交互
 接收数据：_messageChannel setMessageHandler
 发送数据：_messageChannel sendMessage，扫描结果、连接状态变化、设备列表、读取结果、数据更新
 */
@property (nonatomic, strong) FlutterBasicMessageChannel* messageChannel;


@end

@implementation BLEManager

+ (instancetype)shared {
    static BLEManager *mgr;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        mgr = [BLEManager new];
    });
    return mgr;
}

- (instancetype)init {
    if (self = [super init]) {
        _devices = [NSMutableDictionary dictionary];
    }
    return self;
}

+(void)initChannel:(FlutterViewController*)controller{
    [[BLEManager shared] initDataChannel:controller];
    [[BLEManager shared] initNfcInfoChannel:controller];
}


#pragma mark - 数据交互
-(void)initNfcInfoChannel:(FlutterViewController*)controller{
    
    // MARK: - BasicMessageChannel配置（处理字符串消息）
    _messageChannel = [FlutterBasicMessageChannel
                            messageChannelWithName:@"ble_response_data"
                            binaryMessenger:controller.binaryMessenger
                            codec:[FlutterStringCodec sharedInstance]];
    SCWeakSelf
    [_messageChannel setMessageHandler:^(id message, FlutterReply reply) {
        // 处理来自Dart端的消息（此处message类型为NSString）
        if ([message isKindOfClass:[NSString class]]) {
            [weakSelf handleNfcDataMessage:message];
            
        }
        // 必须回复空字符串以完成Dart端的Future
        reply(@"");
    }];
}

// 处理来自Dart的NFC数据消息
- (void)handleNfcDataMessage:(NSString*)message {
    ECLog(@"iOS端: 收到BasicMessageChannel或logMessageChannel消息 - %@", message);
}

#pragma mark - 指令交互
-(void)initDataChannel:(FlutterViewController*)controller{
    
    // MARK: - MethodChannel配置（处理Dart端方法调用）
    _methodChannel = [FlutterMethodChannel
                      methodChannelWithName:@"ble_communication"
                      binaryMessenger:controller.binaryMessenger];
    
    SCWeakSelf
    [_methodChannel setMethodCallHandler:^(FlutterMethodCall* call, FlutterResult result) {
        NSDictionary *params = ([call.arguments isKindOfClass:[NSDictionary class]]) ? call.arguments : @{};
        NSString *method = call.method;
        
        if ([method isEqualToString:callIsConnecting]) {
            [weakSelf handleIsconnectingWithAdr:params[@"macAddress"] result:result];
            return;
        }
        if ([method isEqualToString:callIsConnected]) {
            [weakSelf handleIsconnectedWithAdr:params[@"macAddress"] result:result];
            return;
        }
        if ([method isEqualToString:callCorrectGluData]) {
            [weakSelf handleCorrectGluDataWithAdr:params[@"macAddress"]
                                  originalValues:params[@"originalValues"]
                              prevOriginalValues:params[@"prevOriginalValues"]
                                  prevGlucoseVal:params[@"prevGlucoseVal"]
                                             mK2:params[@"mK2"]
                                          preIndex:params[@"preIndex"]
                                          addition:params[@"addition"]
                                            result:result];
            return;
        }
        
        if ([method isEqualToString:callStartScan]) {
            [weakSelf handleStart];
        } else if ([method isEqualToString:callStopScan]) {
            [weakSelf handleStop];
        } else if ([method isEqualToString:callConnect]) {
            [weakSelf handleConnect:params[@"bluetoothName"] adr:params[@"macAddress"]];
        } else if ([method isEqualToString:callDiscoverServices]) {
            [weakSelf handleDiscoverService:params[@"bluetoothName"] adr:params[@"macAddress"]];
        } else if ([method isEqualToString:callDisconnect] || [method isEqualToString:callRelease]) {
            [weakSelf handleDisconnectWithAdr:params[@"macAddress"]];
        } else if ([method isEqualToString:callEnable]) {
            [weakSelf handleEnableWithAdr:params[@"macAddress"]
                              serviceUUID:params[@"serviceUUID"]
                       characteristicUUID:params[@"characteristicUUID"]
                           descriptorUUID:params[@"descriptorUUID"]
                                 property:[params[@"property"] intValue]
                                   enable:[params[@"enable"] boolValue]];
        } else if ([method isEqualToString:callRead]) {
            [weakSelf handleReadWithAdr:params[@"macAddress"]
                            serviceUUID:params[@"serviceUUID"]
                     characteristicUUID:params[@"characteristicUUID"]];
        } else if ([method isEqualToString:callWrite]) {
            [weakSelf handleWriteWithAdr:params[@"macAddress"]
                             serviceUUID:params[@"serviceUUID"]
                      characteristicUUID:params[@"characteristicUUID"]
                                 command:params[@"command"]];
        } else if ([method isEqualToString:callRequestMtu]) {
            [weakSelf handleRequestMtuWithdr:params[@"macAddress"]];
        } else {
            result(FlutterMethodNotImplemented);
            return;
        }
        result(nil);
    }];
}

// 处理打开扫描
- (void)handleStart{
    [self startScan];
}
// 处理关闭扫描
- (void)handleStop{
    [self.central stopScan];
}
-(CBPeripheral*)getPeripheralWithAdr:(NSString*)macAddress{
    if (!macAddress) {
        return nil;
    }
    BLEDeviceContext* tmpDevice = self.devices[macAddress];
    if (!tmpDevice) {
        return nil;
    }
    return tmpDevice.peripheral;
}

// 连接蓝牙
- (void)handleConnect:(NSString*)bluetoothName adr:(NSString*)macAddress {
    CBPeripheral* p = [self getPeripheralWithAdr:macAddress];
    if (p) {
        if (p.state == CBPeripheralStateConnected) {
            [self sendConnectInfoWithName:p.name adr:p.identifier.UUIDString errMsg:nil isSuccess:YES];
            return;
        }
        if (p.state == CBPeripheralStateConnecting) {
            ECLog(@"设备已在连接中，跳过重复 connect: %@", macAddress);
            return;
        }
        [self.central connectPeripheral:p options:nil];
    }else{
        [self sendConnectInfoWithName:bluetoothName adr:macAddress errMsg:@"没找到" isSuccess:NO];
    }
}

// 发现已连接设备服务（Dart mtu 回调后会再次触发，需允许重复 discover）
- (void)handleDiscoverService:(NSString*)bluetoothName adr:(NSString*)macAddress {
    CBPeripheral *p = [self getPeripheralWithAdr:macAddress];
    if (!p || p.state != CBPeripheralStateConnected) {
        ECLog(@"discoverServices 取消：设备未连接 %@", macAddress);
        return;
    }
    BLEDeviceContext *ctx = self.devices[p.identifier.UUIDString];
    if (ctx) {
        ctx.servicesDiscovered = NO;
        ctx.characteristicsDiscovered = NO;
        ctx.writeChar = nil;
        ctx.notifyChar = nil;
    }
    [p discoverServices:nil];
}

// 断开蓝牙
- (void)handleDisconnectWithAdr:(NSString*)macAddress {
    CBPeripheral* p = [self getPeripheralWithAdr:macAddress];
    if (p) {
        [self.central cancelPeripheralConnection:p];
    }
}

// 获取connecting
- (void)handleIsconnectingWithAdr:(NSString*)macAddress result:(FlutterResult)result {
    if (!result) return;
    CBPeripheral* p = [self getPeripheralWithAdr:macAddress];
    NSString *safeMac = macAddress ?: @"";
    if (p) {
        NSDictionary* resultDic = @{
            @"status": @"Success",
            @"message": @"获取connecting成功",
            @"data": [ByteUtil dicToStr:@{
                @"bluetoothName": p.name ?: @"",
                @"macAddress": safeMac,
                @"connecting":@(p.state == CBPeripheralStateConnecting ? 1 : 0)
            }]
        };
        result([ByteUtil dicToStr:resultDic]);
    } else {
        NSDictionary* resultDic = @{
            @"status": @"Failed",
            @"message": @"获取connecting失败",
            @"data": [ByteUtil dicToStr:@{
                @"bluetoothName": @"",
                @"macAddress": safeMac,
                @"connecting":@(0)
            }]
        };
        result([ByteUtil dicToStr:resultDic]);
    }
}

// 获取connected
- (void)handleIsconnectedWithAdr:(NSString*)macAddress result:(FlutterResult)result {
    if (!result) return;
    CBPeripheral* p = [self getPeripheralWithAdr:macAddress];
    NSString *safeMac = macAddress ?: @"";
    if (p) {
        NSDictionary* resultDic = @{
            @"status": @"Success",
            @"message": @"获取connected成功",
            @"data": [ByteUtil dicToStr:@{
                @"bluetoothName": p.name ?: @"",
                @"macAddress": safeMac,
                @"connected":@(p.state == CBPeripheralStateConnected ? 1 : 0)
            }]
        };
        result([ByteUtil dicToStr:resultDic]);
    } else {
        NSDictionary* resultDic = @{
            @"status": @"Success",
            @"message": @"获取connected失败",
            @"data": [ByteUtil dicToStr:@{
                @"bluetoothName": @"",
                @"macAddress": safeMac,
                @"connected":@(0)
            }]
        };
        result([ByteUtil dicToStr:resultDic]);
    }
}



// 启用蓝牙通知
- (void)handleEnableWithAdr:(NSString*)macAddress
         serviceUUID:(NSString*)serviceUUID
  characteristicUUID:(NSString*)characteristicUUID
      descriptorUUID:(NSString*)descriptorUUID
            property:(NSInteger)property//:1:notify  2:indicate
              enable:(BOOL)enable {
    
    CBPeripheral *targetPeripheral = [self getPeripheralWithAdr:macAddress];
    
    // 1. 参数校验
    if (!serviceUUID || !characteristicUUID) {
        ECLog(@"服务UUID和特征UUID不能为空");
        return;
    }
    
    // 2. 检查当前连接的设备
    if (!targetPeripheral) {
        ECLog(@"没有已连接的设备");
        return;
    }
    
    BLEDeviceContext *ctx = self.devices[macAddress];
    CBCharacteristic *targetCharacteristic = nil;
    if (property == 1 && ctx.notifyChar && [self ble_UUID:ctx.notifyChar.UUID.UUIDString matches:characteristicUUID]) {
        targetCharacteristic = ctx.notifyChar;
    } else if (property == 2 && ctx.notifyChar && [self ble_UUID:ctx.notifyChar.UUID.UUIDString matches:characteristicUUID]) {
        targetCharacteristic = ctx.notifyChar;
    } else {
        targetCharacteristic = [self findCharacteristicForPeripheral:targetPeripheral
                                                         serviceUUID:serviceUUID
                                                  characteristicUUID:characteristicUUID];
    }
    
    if (!targetCharacteristic) {
        ECLog(@"未找到指定特征: %@", characteristicUUID);
        return;
    }
    switch (property) {
        case 1: // notify
            if (targetCharacteristic.properties & CBCharacteristicPropertyNotify) {
                [targetPeripheral setNotifyValue:enable forCharacteristic:targetCharacteristic];
            } else {
                ECLog(@"该特征不支持Notify通知");
                [self sendNotifyResultToFlutterWithCharacteristicUUID:characteristicUUID isNotifying:NO error:[NSError errorWithDomain:@"BLEManager" code:-1 userInfo:@{NSLocalizedDescriptionKey: @"特征不支持Notify"}]];
            }
            break;
            
        case 2: // indicate
            if (targetCharacteristic.properties & CBCharacteristicPropertyIndicate) {
                [targetPeripheral setNotifyValue:enable forCharacteristic:targetCharacteristic];
            } else {
                ECLog(@"该特征不支持Indicate通知");
                [self sendNotifyResultToFlutterWithCharacteristicUUID:characteristicUUID isNotifying:NO error:[NSError errorWithDomain:@"BLEManager" code:-1 userInfo:@{NSLocalizedDescriptionKey: @"特征不支持Indicate"}]];
            }
            break;
            
        default:
            break;
    }
}

-(void)sendNotifyResultToFlutterWithCharacteristicUUID:(NSString*)characteristicUUID
                                            isNotifying:(BOOL)isNotifying
                                                  error:(NSError*)error{
    ECBlueToothBean* tmpBean = [ECBlueToothBean new];
    tmpBean.status = @"Failed";
    tmpBean.message = @"启用失败";
    NSDictionary* tmpDic = @{
        @"characteristicUUID": @"",
        @"state":@(1)
    };
    if (!error && characteristicUUID.length > 0 && isNotifying) {
        tmpDic = @{
            @"characteristicUUID": characteristicUUID,
            @"state":@(0)
        };
        tmpBean.status = @"Success";
        tmpBean.message = @"启用成功";
    } else if (error) {
        tmpBean.message = error.localizedDescription ?: @"启用失败";
    }
    tmpBean.method = @"descriptorWriteResult";
    tmpBean.data = tmpDic;
    [self.messageChannel sendMessage:[tmpBean toJSONString]];
}

// 读取蓝牙
- (void)handleReadWithAdr:(NSString*)macAddress
       serviceUUID:(NSString*)serviceUUID
characteristicUUID:(NSString*)characteristicUUID {
    
    CBPeripheral *targetPeripheral = [self getPeripheralWithAdr:macAddress];
    
    // 1. 检查当前连接的设备
    if (!targetPeripheral) {
        ECLog(@"没有已连接的设备");
        return;
    }
    
    // 2. 查找指定的服务和特征
    CBService *targetService = nil;
    CBCharacteristic *targetCharacteristic = nil;
    
    // 遍历所有服务
    for (CBService *service in targetPeripheral.services) {
        if ([service.UUID.UUIDString.lowercaseString isEqualToString:serviceUUID.lowercaseString]) {
            targetService = service;
            break;
        }
    }
    
    if (!targetService) {
        ECLog(@"未找到指定服务: %@", serviceUUID);
        return;
    }
    
    // 遍历服务的所有特征
    for (CBCharacteristic *characteristic in targetService.characteristics) {
        if ([characteristic.UUID.UUIDString.lowercaseString isEqualToString:characteristicUUID.lowercaseString]) {
            targetCharacteristic = characteristic;
            break;
        }
    }
    
    if (!targetCharacteristic) {
        ECLog(@"未找到指定特征: %@", characteristicUUID);
        return;
    }
    // 3. 检查特征是否支持读取属性
    if (!(targetCharacteristic.properties & CBCharacteristicPropertyRead)) {
        ECLog(@"特征不支持读取操作");
        return;
    }
    
    //TODO: 7. 执行读取操作
    [targetPeripheral readValueForCharacteristic:targetCharacteristic];
}

#pragma mark - UUID 匹配（与 Dart substring(4,8) 一致，兼容 4 位/128 位 UUID）

- (NSString *)ble_coreUUIDFragment:(NSString *)uuid {
    if (!uuid.length) {
        return @"";
    }
    NSString *lower = uuid.lowercaseString;
    if (lower.length >= 8) {
        return [lower substringWithRange:NSMakeRange(4, 4)];
    }
    return lower;
}

- (BOOL)ble_UUID:(NSString *)uuid matches:(NSString *)other {
    if (!uuid.length || !other.length) {
        return NO;
    }
    return [[self ble_coreUUIDFragment:uuid] isEqualToString:[self ble_coreUUIDFragment:other]];
}

- (CBCharacteristic *)findCharacteristicForPeripheral:(CBPeripheral *)peripheral
                                         serviceUUID:(NSString *)serviceUUID
                                  characteristicUUID:(NSString *)characteristicUUID {
    if (!peripheral || !serviceUUID.length || !characteristicUUID.length) {
        return nil;
    }
    for (CBService *service in peripheral.services) {
        if (![self ble_UUID:service.UUID.UUIDString matches:serviceUUID]) {
            continue;
        }
        for (CBCharacteristic *c in service.characteristics) {
            if ([self ble_UUID:c.UUID.UUIDString matches:characteristicUUID]) {
                return c;
            }
        }
    }
    return nil;
}

// 写入蓝牙
- (void)handleWriteWithAdr:(NSString*)macAddress
        serviceUUID:(NSString*)serviceUUID
 characteristicUUID:(NSString*)characteristicUUID
            command:(NSString*)command {
    
    if (![macAddress isKindOfClass:[NSString class]] || macAddress.length == 0) {
        ECLog(@"写入失败：macAddress 无效");
        return;
    }
    if (![serviceUUID isKindOfClass:[NSString class]] || ![characteristicUUID isKindOfClass:[NSString class]]) {
        ECLog(@"写入失败：UUID 无效");
        return;
    }
    if (![command isKindOfClass:[NSString class]] || command.length == 0) {
        ECLog(@"写入失败：command 无效");
        return;
    }
    
    BLEDeviceContext *ctx = self.devices[macAddress];
    CBPeripheral *peripheral = ctx.peripheral;
    if (!peripheral || peripheral.state != CBPeripheralStateConnected) {
        ECLog(@"写入失败：设备未连接 %@", macAddress);
        return;
    }
    
    CBCharacteristic *characteristic = nil;
    if (ctx.writeChar && [self ble_UUID:ctx.writeChar.UUID.UUIDString matches:characteristicUUID]) {
        characteristic = ctx.writeChar;
    } else {
        characteristic = [self findCharacteristicForPeripheral:peripheral
                                                   serviceUUID:serviceUUID
                                            characteristicUUID:characteristicUUID];
    }
    if (!characteristic) {
        ECLog(@"写入失败：未找到特征 service=%@ char=%@", serviceUUID, characteristicUUID);
        return;
    }
    
    BOOL canWrite = (characteristic.properties & CBCharacteristicPropertyWrite) ||
                    (characteristic.properties & CBCharacteristicPropertyWriteWithoutResponse);
    if (!canWrite) {
        ECLog(@"特征不支持写入操作");
        return;
    }
    
    NSData *writeData = [ByteUtil dataFromHexString:command];
    if (!writeData.length) {
        ECLog(@"命令数据转换失败");
        return;
    }
    
    CBCharacteristicWriteType writeType =
        (characteristic.properties & CBCharacteristicPropertyWrite)
            ? CBCharacteristicWriteWithResponse
            : CBCharacteristicWriteWithoutResponse;
    
    ECLog(@"准备写入 CGM 特征 %@，%lu 字节",
          [self ble_coreUUIDFragment:characteristic.UUID.UUIDString],
          (unsigned long)writeData.length);
    [peripheral writeValue:writeData forCharacteristic:characteristic type:writeType];
}

// 修改最大传输单元
- (void)handleRequestMtuWithdr:(NSString*)macAddress {
    // 1. 参数校验
    
    if (!macAddress || macAddress.length == 0) {
        ECLog(@"MAC地址不能为空");
        return;
    }
    
    // 2. 检查设备是否已连接
    CBPeripheral *targetPeripheral = [self getPeripheralWithAdr:macAddress];
    if (!targetPeripheral) {
        ECLog(@"没有已连接的设备，请先连接设备");
        return;
    }
    
    NSInteger resultMtu = [targetPeripheral maximumWriteValueLengthForType:CBCharacteristicWriteWithResponse];
    ECLog(@"获取到设备%@的mtu为：%ld",targetPeripheral.name, resultMtu);
    
    NSDictionary* tmpDic = @{
        @"bluetoothName": targetPeripheral.name,
        @"macAddress": macAddress,
        @"mtu":@(resultMtu)
    };
    
    ECBlueToothBean* tmpBean = [ECBlueToothBean new];
    tmpBean.status = @"Success";
    tmpBean.message = @"设置成功";
    tmpBean.method = @"onMtuChanged";
    tmpBean.data = tmpDic;
    
    [self.messageChannel sendMessage:[tmpBean toJSONString]];
    
}

// 血糖值修正preIndex、addition
- (void)handleCorrectGluDataWithAdr:(NSString*)macAddress
              originalValues:(NSArray<NSNumber*>*)originalValues
          prevOriginalValues:(NSArray<NSNumber*>*)prevOriginalValues
              prevGlucoseVal:(NSNumber*)prevGlucoseVal
                         mK2:(NSNumber*)mK2
                           preIndex:(NSNumber*)preIndex
                           addition:(NSString*)addition
                             result:(FlutterResult)result {
    if (!result) return;
    CBPeripheral *targetPeripheral = [self getPeripheralWithAdr:macAddress];
    if (!targetPeripheral) {
        ECLog(@"没有已连接的设备，请先连接设备");
        result([ByteUtil dicToStr:@{@"status": @"Failed", @"message": @"没有已连接的设备", @"data": @""}]);
        return;
    }
    
    NSMutableArray* currentArr = [NSMutableArray new];
    for (id valueObj in originalValues) {
        EgCmpMeasurementStatus* status = [[EgCmpMeasurementStatus alloc] initWithRaw:0
                                                                           lowBattery:NO
                                                                          tempTooHigh:NO
                                                                          tempTooLow:NO
                                                                         afeAbnormal:NO
                                                                        currentInvalid:NO
                                                                     glucoseChangeTooFast:NO];

        double originalValue = 0.0;
        NSInteger timeOffset = 0;

        if ([valueObj isKindOfClass:[NSNumber class]]) {
            // 兼容旧端：originalValues 仍是纯 double 数组时，timeOffset 默认 0
            originalValue = [valueObj doubleValue];
        } else if ([valueObj isKindOfClass:[NSDictionary class]]) {
            // 新端：每一项是 { originalValue: double, timeOffset: int }
            id v = valueObj[@"originalValue"];
            if (!v) {
                v = valueObj[@"value"];
            }
            if ([v isKindOfClass:[NSNumber class]]) {
                originalValue = [v doubleValue];
            } else if ([v isKindOfClass:[NSString class]]) {
                originalValue = [v doubleValue];
            }

            id t = valueObj[@"timeOffset"];
            if ([t isKindOfClass:[NSNumber class]]) {
                timeOffset = [t integerValue];
            } else if ([t isKindOfClass:[NSString class]]) {
                timeOffset = [t integerValue];
            }
        }

        EgCmpRawResultModel* model = [[EgCmpRawResultModel alloc] initWithOriginalValue:originalValue timeOffset:timeOffset status:status];
        [currentArr addObject:model];
    }
    NSArray<EgCgmGluResultModel *> *resultModelArr = [EgCGMUtil convertGlucoseValuesWithCurrentValues:currentArr previousValues:prevOriginalValues preGluValue:[prevGlucoseVal doubleValue] compCoeff:[mK2 doubleValue] timeIndex:[preIndex integerValue] addition:addition];
    
    NSMutableArray* resultValueArr = [NSMutableArray new];
    for (EgCgmGluResultModel* model in resultModelArr) {
        [resultValueArr addObject:@(model.gluValue)];
    }
    NSDictionary* resultDic = @{
        @"status": @"Success",
        @"message": @"激活成功",
        @"data": [ByteUtil dicToStr:@{
            @"glucoseValue":resultValueArr
        }]
    };
    result([ByteUtil dicToStr:resultDic]);
}


#pragma mark - 蓝牙代理方法===================================================================

#pragma mark - Start
- (void)startScan {
    if (!self.central) {
        self.central = [[CBCentralManager alloc]
                        initWithDelegate:self
                        queue:nil
                        options:@{CBCentralManagerOptionRestoreIdentifierKey : @"com.hesi.ecare.restore"}
        ];
    }
    [self.central scanForPeripheralsWithServices:nil options:@{CBCentralManagerScanOptionAllowDuplicatesKey: @YES}];
//    [self sendHistoryDevices];
}

#pragma mark - CBCentralManagerDelegate

- (void)centralManagerDidUpdateState:(CBCentralManager *)central {
    if (central.state == CBManagerStatePoweredOn) {
        NSLog(@"✅ BLE Powered On");
        [self startScan];
    }
}

-(void)sendHistoryDevices{
    for (NSString* key in self.devices.allKeys) {
        BLEDeviceContext *ctx = self.devices[key];
        CBPeripheral *p = ctx.peripheral;
        if ([ctx checkIsConnected]) {
            [self sendConnectInfoWithName:p.name adr:p.identifier.UUIDString errMsg:nil isSuccess:YES];
        }else{
            [self sendScanedPeripheral:p deviceName:p.name];
        }
    }
}

#pragma mark - State Restore
//配合上面的‘com.demo.ble.restore’，在APP启动时，把可能存在的设备返回给你，可以根据它们的连接状态做相应的处理。
//对“获取已连接的历史设备”很关键
- (void)centralManager:(CBCentralManager *)central
      willRestoreState:(NSDictionary<NSString *,id> *)dict {

    NSArray *peripherals =
    dict[CBCentralManagerRestoredStatePeripheralsKey];

    for (CBPeripheral *p in peripherals) {
        [self attachPeripheral:p];
    }
}

- (void)attachPeripheral:(CBPeripheral *)p {
    BLEDeviceContext *ctx = [BLEDeviceContext new];
    ctx.peripheral = p;

    self.devices[p.identifier.UUIDString] = ctx;
    p.delegate = self;
    if ([ctx checkIsConnected]) {
        [self sendConnectInfoWithName:p.name adr:p.identifier.UUIDString errMsg:nil isSuccess:YES];
    }
}

#pragma mark - Discover

- (void)centralManager:(CBCentralManager *)central
 didDiscoverPeripheral:(CBPeripheral *)p
     advertisementData:(NSDictionary *)adv
                  RSSI:(NSNumber *)RSSI {
    
//    //bug:======
//    if (self.devices[p.identifier.UUIDString]){
//        [self sendScanedPeripheral:p deviceName:p.name];
//        return;
//    }
    
    if (!p.name) {
        return;
    }

    NSString *deviceKey = p.identifier.UUIDString;
    BLEDeviceContext *ctx = self.devices[deviceKey];
    if (!ctx) {
        ctx = [BLEDeviceContext new];
        self.devices[deviceKey] = ctx;
    }
    ctx.peripheral = p;
    ctx.deviceType = [self detectDeviceType:adv];
    p.delegate = self;
    
    //特殊设备，为了他们的测试机
    BOOL isSpecial = [p.name isEqualToString:cgmNamePre];
//    ECLog(@"扫描回调的设备信息:%@========%@===名字是不是Eaglenos CGM%d",p.name,p.identifier.UUIDString,isSpecial);
    if (isSpecial) {
        [self sendScanedBleAdvData:adv peripheral:p RSSI:RSSI];
    }else{
        [self sendScanedPeripheral:p deviceName:p.name];
    }

}
- (void)sendScanedBleAdvData:(NSDictionary *)advertisementData peripheral:(CBPeripheral *)peripheral RSSI:(NSNumber *)RSSI{
    NSString *deviceName = peripheral.name ?: @"";
    
    NSArray<NSString *> *parts = [deviceName componentsSeparatedByString:@" "];
    NSString *sn = parts.lastObject;
    // 如果SN长度是8，使用原设备名
    if (parts.count > 1 && sn.length == 8) {
        // 什么都不做，保持原设备名
        return;
    }
    
    NSData *manufacturerData = advertisementData[CBAdvertisementDataManufacturerDataKey];
    
    if (manufacturerData && manufacturerData.length > 2) {
        // 跳过前2字节（制造商ID）
        const uint8_t *bytes = (const uint8_t *)manufacturerData.bytes;
        NSData *dataWithoutID = [NSData dataWithBytes:bytes + 2 length:manufacturerData.length - 2];
        
        NSString *manufacturerDataString = [[NSString alloc] initWithData:dataWithoutID encoding:NSUTF8StringEncoding];
        
        if (manufacturerDataString) {
            deviceName = [NSString stringWithFormat:@"%@ %@",cgmNamePre, manufacturerDataString];
            
            [self sendScanedPeripheral:peripheral deviceName:deviceName];
        }
    }
}
-(void)sendScanedPeripheral:(CBPeripheral *)peripheral deviceName:(NSString*)deviceName{
    if (!deviceName || !deviceName.length) {
        return;
    }
//    ECLog(@"扫描到了设备:%@",deviceName);
    
    NSDictionary* tmpDic = @{
        @"bluetoothName": deviceName,
        @"macAddress": peripheral.identifier.UUIDString,//苹果这边不公开macAddress
//                @"rssi":peripheral.RSSI
    };
    
    ECBlueToothBean* tmpBean = [ECBlueToothBean new];
    tmpBean.status = @"Success";
    tmpBean.message = @"获取信息成功";
    tmpBean.method = @"deviceScanResult";
    tmpBean.data = tmpDic;
    
    [self.messageChannel sendMessage:[tmpBean toJSONString]];
}

#pragma mark - Connect
- (void)peripheral:(CBPeripheral *)p didDisconnectWithError:(NSError *)error{
    NSString* errMsg = @"";
    if (error) {
        ECLog(@"断开原因：%@", error.localizedDescription);
        errMsg = error.localizedDescription;
    }
    [self sendConnectInfoWithName:p.name adr:p.identifier.UUIDString errMsg:errMsg isSuccess:NO];
}
- (void)centralManager:(CBCentralManager *)central
 didConnectPeripheral:(CBPeripheral *)p {
    [self sendConnectInfoWithName:p.name adr:p.identifier.UUIDString errMsg:nil isSuccess:YES];
}

-(void)sendConnectInfoWithName:(NSString*)bluetoothName adr:(NSString*)macAddress errMsg:(NSString*)errMsg isSuccess:(BOOL)isSuccess{
    if (isSuccess) {
        ECLog(@"设备：%@--连接成功", bluetoothName);
    }else{
        ECLog(@"设备：%@--连接失败--%@", bluetoothName,errMsg);
    }
    // 更新UI或进行后续操作
    
    NSMutableDictionary* tmpDic = [NSMutableDictionary dictionaryWithDictionary:@{
        @"bluetoothName": bluetoothName,
        @"macAddress": macAddress,//苹果这边不公开macAddress
        @"state":@(2)//0：已断开 1：连接中 2：已连接 3：正在断开连接
    }];
    
    ECBlueToothBean* tmpBean = [ECBlueToothBean new];
    tmpBean.status = @"Success";
    tmpBean.message = @"获取信息成功";
    tmpBean.method = @"connectionStateChange";
    if (!isSuccess) {
        tmpDic[@"state"] = @(0);
        tmpBean.status = @"Failed";
        tmpBean.message = errMsg?errMsg:@"获取信息失败";
    }
    tmpBean.data = tmpDic;
    
    [self.messageChannel sendMessage:[tmpBean toJSONString]];
    if (isSuccess) {
        CBPeripheral* p = [self getPeripheralWithAdr:macAddress];
        BLEDeviceContext *ctx = self.devices[macAddress];
        if (ctx) {
            ctx.servicesDiscovered = NO;
            ctx.characteristicsDiscovered = NO;
            ctx.writeChar = nil;
            ctx.notifyChar = nil;
        }
        if (p) {
            [p discoverServices:nil];
        }
    }else{
        BLEDeviceContext* tmpDevice = self.devices[macAddress];
        if (tmpDevice) {
            tmpDevice.servicesDiscovered = NO;
            tmpDevice.characteristicsDiscovered = NO;
            self.devices[macAddress] = nil;
        }
    }
}

- (void)centralManager:(CBCentralManager *)central didDisconnectPeripheral:(CBPeripheral *)peripheral error:(nullable NSError *)error{
    NSString* errMsg = @"";
    if (error) {
        ECLog(@"断开原因：%@", error.localizedDescription);
        errMsg = error.localizedDescription;
    }
    BLEDeviceContext *ctx = self.devices[peripheral.identifier.UUIDString];
    if (ctx) {
        ctx.servicesDiscovered = NO;
        ctx.characteristicsDiscovered = NO;
        ctx.writeChar = nil;
        ctx.notifyChar = nil;
    }
    [self sendDisconnectResultToFlutter:peripheral.name adr:peripheral.identifier.UUIDString errMsg:errMsg];
}

-(void)sendDisconnectResultToFlutter:(NSString*)bluetoothName adr:(NSString*)macAddress errMsg:(NSString*)errMsg{
    if (!bluetoothName || !macAddress) {
        return;
    }
    
    NSDictionary* tmpDic = @{
        @"bluetoothName": bluetoothName,
        @"macAddress": macAddress,//苹果这边不公开macAddress
        @"state":@(0)//0：已断开 1：连接中 2：已连接 3：正在断开连接
    };
    
    ECBlueToothBean* tmpBean = [ECBlueToothBean new];
    tmpBean.status = @"Failed";
    tmpBean.message = errMsg;
    tmpBean.method = @"connectionStateChange";
    tmpBean.data = tmpDic;
    
    [self.messageChannel sendMessage:[tmpBean toJSONString]];
}

#pragma mark - Discover Services

- (void)peripheral:(CBPeripheral *)p
didDiscoverServices:(NSError *)error {

    BLEDeviceContext *ctx = self.devices[p.identifier.UUIDString];
    if (!ctx) {
        ECLog(@"didDiscoverServices: 未找到设备上下文");
        return;
    }
    if (ctx.servicesDiscovered) {
        return;
    }
    ctx.servicesDiscovered = YES;
    
    //如果是晶捷设备，只发现一个固定的服务
    if ([p.name hasPrefix:cgmNamePre]) {
        for (CBService *s in p.services) {
            if ([self checkIsCGM:s.UUID.UUIDString]) {
                [p discoverCharacteristics:nil forService:s];
                break;
            }
        }
    }else{
        for (CBService *s in p.services) {
            [p discoverCharacteristics:nil forService:s];
        }
    }
}

- (BOOL)checkIsCGM:(NSString *)input {
    NSString *core = [self ble_coreUUIDFragment:input];
    BOOL isCgm = [core isEqualToString:@"000a"];
    ECLog(@"checkIsCGM %@ => %@ (%d)", input, core, isCgm);
    return isCgm;
}


#pragma mark - Discover Characteristics

- (void)peripheral:(CBPeripheral *)p
didDiscoverCharacteristicsForService:(CBService *)s
              error:(NSError *)error {

    BLEDeviceContext *ctx = self.devices[p.identifier.UUIDString];
    if (!ctx) {
        ECLog(@"didDiscoverCharacteristics: 未找到设备上下文");
        return;
    }
    
    for (CBCharacteristic *c in s.characteristics) {
        NSString *core = [self ble_coreUUIDFragment:c.UUID.UUIDString];
        if ([core isEqualToString:@"000c"]) {
            ctx.writeChar = c;
        } else if ([core isEqualToString:@"000b"]) {
            ctx.notifyChar = c;
        }
    }

    ctx.characteristicsDiscovered = YES;
    
    [self sendCharactersToFlutter:s peripheral:p];
}

-(void)sendCharactersToFlutter:(CBService *)s peripheral:(CBPeripheral *)p{
    NSMutableArray *charactArray = [NSMutableArray array];
    NSString *serviceUUID = s.UUID.UUIDString ?: @"";
    for (CBCharacteristic* charact in s.characteristics) {
        NSDictionary* tmpDic = @{
            @"bluetoothName": p.name ?: @"",
            @"macAddress": p.identifier.UUIDString,
            @"serviceUUID": serviceUUID,
            @"characteristicUUID": charact.UUID.UUIDString ?: @"",
            @"property":@{
                @"readable":@(charact.properties & CBCharacteristicPropertyRead),
                @"writeable":@(charact.properties & CBCharacteristicPropertyWrite),
                @"writeWithoutResponse":@(charact.properties & CBCharacteristicPropertyWriteWithoutResponse),
                @"notifiable":@(charact.properties & CBCharacteristicPropertyNotify),
                @"indicatable":@(charact.properties & CBCharacteristicPropertyIndicate)
            }
        };
        [charactArray addObject:tmpDic];
    }
    
    NSDictionary* resultDic = @{
        @"status": @"Success",
        @"message": @"获取设备服务成功",
        @"method": @"discoverServicesResult",
        @"data":[ByteUtil arrToStr:charactArray]
    };
    
    [self.messageChannel sendMessage:[ByteUtil dicToStr:resultDic]];
}

#pragma mark - 读取/通知回调
- (void)peripheral:(CBPeripheral *)p
didUpdateValueForCharacteristic:(CBCharacteristic *)c
             error:(NSError *)error {
    
    if (error) {
        ECLog(@"读取失败: %@", error.localizedDescription);
        
        NSDictionary* tmpDic = @{
            @"bluetoothName":p.name,
            @"macAddress":p.identifier.UUIDString,
            @"characteristicUUID": c.UUID.UUIDString,
            @"value": @"",
            @"state":@(2)//0：成功 其他：失败
        };
        
        ECBlueToothBean* tmpBean = [ECBlueToothBean new];
        tmpBean.status = @"Failed";
        tmpBean.message = error.localizedDescription;
        tmpBean.method = @"characteristicChanged";
        tmpBean.data = tmpDic;
        
        [self.messageChannel sendMessage:[tmpBean toJSONString]];
        
        return;
    }
    
    
    // 5. 处理读取结果
    NSData *data = c.value;
    NSString *valueString = @"";
    if (data) {
        // 转换为字符串（根据实际数据格式调整）
        valueString = [ByteUtil dataToHexString:data];
//        ECLog(@"读取数据: %@", valueString);
    }
    if (!valueString || valueString.length==0) {
        ECLog(@"空数据不发送: %@", valueString);
        return;
    }
    
    NSDictionary* tmpDic = @{
        @"bluetoothName":p.name,
        @"macAddress":p.identifier.UUIDString,
        @"characteristicUUID": c.UUID.UUIDString,
        @"value": valueString,
        @"state":@(0)//0：成功 其他：失败
    };
    
    ECBlueToothBean* tmpBean = [ECBlueToothBean new];
    tmpBean.status = @"Success";
    tmpBean.message = @"数据更新成功";
    tmpBean.method = @"characteristicChanged";
    tmpBean.data = tmpDic;
    
    [self.messageChannel sendMessage:[tmpBean toJSONString]];
}



#pragma mark - Notify / Indicate 状态回调
- (void)peripheral:(CBPeripheral *)peripheral
didUpdateNotificationStateForCharacteristic:(CBCharacteristic *)characteristic
             error:(NSError *)error {
    NSString *uuid = characteristic.UUID.UUIDString ?: @"";
    if (!error && !characteristic.isNotifying) {
        return;
    }
    [self sendNotifyResultToFlutterWithCharacteristicUUID:uuid
                                              isNotifying:characteristic.isNotifying
                                                    error:error];
}

#pragma mark - 写入回调
- (void)peripheral:(CBPeripheral *)peripheral didWriteValueForCharacteristic:(CBCharacteristic *)characteristic error:(nullable NSError *)error{
    if (error) {
        ECLog(@"写入失败: %@", error.localizedDescription);
        
        NSDictionary* tmpDic = @{
            @"bluetoothName":peripheral.name,
            @"macAddress":peripheral.identifier.UUIDString,
            @"characteristicUUID": characteristic.UUID.UUIDString,
            @"value": @"",
        };
        
        ECBlueToothBean* tmpBean = [ECBlueToothBean new];
        tmpBean.status = @"Failed";
        tmpBean.message = error.localizedDescription;
        tmpBean.method = @"characteristicChanged";
        tmpBean.data = tmpDic;
        
        [self.messageChannel sendMessage:[tmpBean toJSONString]];
        return;
    }
    //写入成功回调
    NSData *data = characteristic.value;
    NSString *valueString = @"";
    if (data) {
        // 转换为字符串（根据实际数据格式调整）
        valueString = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
//        ECLog(@"读取数据: %@", valueString);
    }
    
    NSDictionary* tmpDic = @{
        @"bluetoothName":peripheral.name,
        @"macAddress":peripheral.identifier.UUIDString,
        @"characteristicUUID": characteristic.UUID.UUIDString,
        @"value": valueString,
    };
    
    ECBlueToothBean* tmpBean = [ECBlueToothBean new];
    tmpBean.status = @"Success";
    tmpBean.message = @"数据更新成功";
    tmpBean.method = @"characteristicChanged";
    tmpBean.data = tmpDic;
    
    [self.messageChannel sendMessage:[tmpBean toJSONString]];
}



#pragma mark - Utils

- (BLEDeviceType)detectDeviceType:(NSDictionary *)adv {

    NSArray *services = adv[CBAdvertisementDataServiceUUIDsKey];
    for (CBUUID *uuid in services) {
        if ([uuid.UUIDString.uppercaseString isEqualToString:kServiceUUID_A]) {
            return BLEDeviceTypeA;
        }
        if ([uuid.UUIDString.uppercaseString isEqualToString:kServiceUUID_B]) {
            return BLEDeviceTypeB;
        }
    }
    return BLEDeviceTypeUnknown;
}

@end
