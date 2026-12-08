//
//  ECBlueToothModel.m
//  Runner
//
//  Created by mac on 2025/11/24.
//
#import "ECBlueToothModel.h"
#import <BabyBluetooth/BabyBluetooth.h>
#import <EaglenosCore/EaglenosCore-Swift.h>
//#import <EaglenosEN/EaglenosEN-Swift.h>
#import <EaglenosCMP/EaglenosCMP-Swift.h>
#import "ECBlueToothBean.h"

#define callStartScan @"ble_startScan"
#define callStopScan @"ble_stopScan"
#define callGetHistoryDevice @"ble_getConnectedDevice"
#define callConnect @"ble_connect"
#define callDisconnect @"ble_disconnect"
#define callDiscoverServices @"ble_discoverServices"
#define callEnable @"ble_enableNotification"
#define callRead @"ble_readCharacteristic"
#define callWrite @"ble_writeCharacteristic"
#define callRelease @"releaseBle"
//晶捷EAG特殊指令
#define callRequestMtu @"ble_requestMtu"//修改最大传输单元
#define callCorrectGluData @"ble_correctGluData"//血糖值修正


#define cgmNamePre @"Eaglenos CGM"//cgm的设备名前缀



@interface ECBlueToothModel()
//指令交互：接收dart端的指令:_methodChannel setMethodCallHandler
@property (nonatomic, strong) FlutterMethodChannel* methodChannel;
// 存储flutter调用的方法，后面好用
@property (nonatomic, strong) NSString *fluMethodName;
// 保存flutter端的异步回调，得到结果后，通过它返回给flutter
@property (nonatomic, copy) FlutterResult fluResult;
/**数据交互
 接收数据：_messageChannel setMessageHandler
 发送数据：_messageChannel sendMessage，扫描结果、连接状态变化、设备列表、读取结果、数据更新
 */
@property (nonatomic, strong) FlutterBasicMessageChannel* messageChannel;

@property (nonatomic, strong) BabyBluetooth *baby;
@property (nonatomic, strong) NSMutableArray<CBPeripheral*> *scanPeripherals; // 发现的设备列表
@property (nonatomic, strong) NSMutableArray<CBPeripheral*> *hisPeripherals; // 发现的设备列表

// 存储最终发现的所有特征的数组
@property (nonatomic, strong) NSMutableArray<CBCharacteristic *> *allCharacteristics;
// 记录已经完成特征发现的服务数
@property (nonatomic, assign) NSInteger completedServicesCount;

@end

@implementation ECBlueToothModel

+ (instancetype)sharedInstance
{
    static ECBlueToothModel *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [ECBlueToothModel new];
    });
    return instance;
}

+(void)initChannel:(FlutterViewController*)controller{
    [[ECBlueToothModel sharedInstance] initDataChannel:controller];
    [[ECBlueToothModel sharedInstance] initNfcInfoChannel:controller];
}

#pragma mark - 指令交互
-(void)initDataChannel:(FlutterViewController*)controller{
    
    // MARK: - MethodChannel配置（处理Dart端方法调用）
    _methodChannel = [FlutterMethodChannel
                      methodChannelWithName:@"ble_communication"
                      binaryMessenger:controller.binaryMessenger];
    
    SCWeakSelf
    [_methodChannel setMethodCallHandler:^(FlutterMethodCall* call, FlutterResult result) {
        weakSelf.fluMethodName = call.method;
        weakSelf.fluResult = result;
        NSDictionary *params = call.arguments;
//        ECLog(@"call.method====%@-----%@",call.method,params);
        if ([call.method isEqualToString:callStartScan]) {
            [weakSelf handleStart];
        }else if([call.method isEqualToString:callStopScan]){
            [weakSelf handleStop];
        }else if([call.method isEqualToString:callGetHistoryDevice]){
            [weakSelf getHistoryPeripheralsWithBluetoothName:params[@"bluetoothName"] adr:params[@"macAddress"] serviceUUID:params[@"serviceUUID"]];
        }else if([call.method isEqualToString:callConnect]){
            [weakSelf handleConnect:params[@"bluetoothName"] adr:params[@"macAddress"]];
        }else if([call.method isEqualToString:callDisconnect]){
            [weakSelf handleDisconnect:params[@"bluetoothName"] adr:params[@"macAddress"]];
        }else if([call.method isEqualToString:callEnable]){
            [weakSelf handleEnable:params[@"bluetoothName"] serviceUUID:params[@"serviceUUID"] characteristicUUID:params[@"characteristicUUID"] descriptorUUID:params[@"descriptorUUID"] property:[params[@"property"] intValue] enable:[params[@"enable"] boolValue]];
        }else if([call.method isEqualToString:callRead]){
            [weakSelf handleRead:params[@"bluetoothName"] serviceUUID:params[@"serviceUUID"] characteristicUUID:params[@"characteristicUUID"]];
        }else if([call.method isEqualToString:callWrite]){
            [weakSelf handleWrite:params[@"bluetoothName"] serviceUUID:params[@"serviceUUID"] characteristicUUID:params[@"characteristicUUID"] command:params[@"command"]];
        }else if([call.method isEqualToString:callRelease]){
//            [weakSelf handleRelease];
            [weakSelf handleDisconnect:params[@"bluetoothName"] adr:params[@"macAddress"]];
        }else if([call.method isEqualToString:callRequestMtu]){
            [weakSelf handleRequestMtu:params[@"bluetoothName"] adr:params[@"macAddress"]];
        }else if([call.method isEqualToString:callCorrectGluData]){
            [weakSelf handleCorrectGluData:params[@"bluetoothName"] originalValues:params[@"originalValues"] prevOriginalValues:params[@"prevOriginalValues"] prevGlucoseVal:params[@"prevGlucoseVal"] mK2:params[@"mK2"] preIndex:params[@"preIndex"] addition:params[@"addition"]];
        }
        // 未实现的方法
        else {
            result(FlutterMethodNotImplemented);
        }
    }];
}

-(void)getHistoryPeripheralsWithBluetoothName:(NSString*)bluetoothName adr:(NSString*)macAddress serviceUUID:(NSString*)uuid{
    if (!macAddress) {
        return;
    }
    return;
    NSUUID* testUUid = [[NSUUID alloc] initWithUUIDString:macAddress];
    NSArray<CBPeripheral *> *connectedPeripherals = [self.baby.centralManager retrievePeripheralsWithIdentifiers:@[testUUid]];
    for (CBPeripheral *targetPeripheral in connectedPeripherals) {
        
        if (!targetPeripheral.name) {
            return;
        }
        if (![bluetoothName isEqualToString:targetPeripheral.name]) {
            return;
        }
        
//        [self.baby cancelPeripheralConnection:targetPeripheral];
        
        if (![self.hisPeripherals containsObject:targetPeripheral]) {
            [self.hisPeripherals addObject:targetPeripheral];
        }
        ECLog(@"历史设备：%@--连接成功", targetPeripheral.name);
        // 更新UI或进行后续操作
        
        NSDictionary* tmpDic = @{
            @"bluetoothName": targetPeripheral.name,
            @"macAddress": targetPeripheral.identifier.UUIDString,//苹果这边不公开macAddress
            @"state":@(2)//0：已断开 1：连接中 2：已连接 3：正在断开连接
        };
        
        ECBlueToothBean* tmpBean = [ECBlueToothBean new];
        tmpBean.status = @"Success";
        tmpBean.message = @"获取信息成功";
        tmpBean.method = @"connectionStateChange";
        tmpBean.data = tmpDic;
        
        ECLog(@"发送历史设备数据给flutter：%@", [tmpBean toJSONString]);
        
        [self.messageChannel sendMessage:[tmpBean toJSONString]];
    }
}

// 处理打开扫描
- (void)handleStart {
    if (!self.baby) {
        [[ECBlueToothModel sharedInstance] initBlueTooth];
    }
    //设置委托后直接可以使用，无需等待CBCentralManagerStatePoweredOn状态。
    
    SCWeakSelf
    //设置扫描到设备的委托
    [self.baby setBlockOnDiscoverToPeripherals:^(CBCentralManager *central, CBPeripheral *peripheral, NSDictionary *advertisementData, NSNumber *RSSI) {
        
        //特殊设备，为了他们的测试机
        if ([peripheral.name isEqualToString:cgmNamePre]) {
            [weakSelf sendScanedBleAdvData:advertisementData peripheral:peripheral RSSI:RSSI];
        }else{
            [weakSelf sendScanedPeripheral:peripheral deviceName:peripheral.name];
        }
    }];
    self.baby.scanForPeripherals().begin();
}


- (void)sendScanedBleAdvData:(NSDictionary *)advertisementData peripheral:(CBPeripheral *)peripheral RSSI:(NSNumber *)RSSI {
    NSString *deviceName = peripheral.name ?: @"";
    
    // 只处理以 cgmNamePre 开头的设备
    if (![deviceName hasPrefix:cgmNamePre]){
        return;
    }
    
    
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
    ECLog(@"扫描到了设备:%@",deviceName);
    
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
    
    if (![self.scanPeripherals containsObject:peripheral]) {
        [self.scanPeripherals addObject:peripheral];
    }
}

// 处理关闭扫描
- (void)handleStop {
    [self.baby setBlockOnDiscoverToPeripherals:nil];
}

-(CBPeripheral*)getConnectedPeripheralWithBluetoothName:(NSString*)bluetoothName adr:(NSString*)macAddress{
    CBPeripheral *targetPeripheral = nil;
    for (CBPeripheral *peripheral in [self.baby findConnectedPeripherals]){
        if ([peripheral.identifier.UUIDString isEqualToString:macAddress]) {
            targetPeripheral = peripheral;
            break;
        }else if ([peripheral.name isEqualToString:bluetoothName]) {
            targetPeripheral = peripheral;
            break;
        }
    }
    for (CBPeripheral *peripheral in self.hisPeripherals){
        if ([peripheral.identifier.UUIDString isEqualToString:macAddress]) {
            targetPeripheral = peripheral;
            break;
        }else if ([peripheral.name isEqualToString:bluetoothName]) {
            targetPeripheral = peripheral;
            break;
        }
    }
    return targetPeripheral;
}

-(CBPeripheral*)getScanedPeripheralWithBluetoothName:(NSString*)bluetoothName adr:(NSString*)macAddress{
    CBPeripheral *targetPeripheral = nil;
    ECLog(@"目标设备：%@-----%@",bluetoothName,macAddress);
    for (CBPeripheral *peripheral in self.scanPeripherals){
        ECLog(@"遍历设备列表：%@------%@", peripheral.name,peripheral.identifier.UUIDString);
        if ([peripheral.identifier.UUIDString isEqualToString:macAddress]) {
            targetPeripheral = peripheral;
            break;
        }
    }
    return targetPeripheral;
}



// 连接蓝牙
- (void)handleConnect:(NSString*)bluetoothName adr:(NSString*)macAddress {
    // 在设备列表中查找匹配的设备
    CBPeripheral *targetPeripheral = [self getScanedPeripheralWithBluetoothName:bluetoothName adr:macAddress];
    
    if (!targetPeripheral) {
        return;
    }
    
//    ECLog(@"尝试连接设备：%@--%@", targetPeripheral.name,targetPeripheral.identifier.UUIDString);
    SCWeakSelf
    // 2. 设置连接前的过滤条件
    [self.baby setFilterOnConnectToPeripherals:^BOOL(NSString *peripheralName, NSDictionary *advertisementData, NSNumber *RSSI) {
        // 只允许目标设备连接
        return [peripheralName isEqualToString:bluetoothName] || [peripheralName isEqualToString:cgmNamePre];
    }];
    // 设置连接状态回调
    [self.baby setBlockOnConnected:^(CBCentralManager *central, CBPeripheral *peripheral) {
        ECLog(@"设备：%@--连接成功", targetPeripheral.name);
        // 更新UI或进行后续操作
        
        NSDictionary* tmpDic = @{
            @"bluetoothName": targetPeripheral.name,
            @"macAddress": targetPeripheral.identifier.UUIDString,//苹果这边不公开macAddress
            @"state":@(2)//0：已断开 1：连接中 2：已连接 3：正在断开连接
        };
        
        ECBlueToothBean* tmpBean = [ECBlueToothBean new];
        tmpBean.status = @"Success";
        tmpBean.message = @"获取信息成功";
        tmpBean.method = @"connectionStateChange";
        tmpBean.data = tmpDic;
        
        [weakSelf.messageChannel sendMessage:[tmpBean toJSONString]];
    }];
    // 连接失败回调
    [self.baby setBlockOnFailToConnect:^(CBCentralManager *central, CBPeripheral *peripheral, NSError *error) {
        ECLog(@"设备：%@--连接失败", targetPeripheral.name);
        ECLog(@"错误原因：%@", error.localizedDescription);
        
        NSDictionary* tmpDic = @{
            @"bluetoothName": targetPeripheral.name,
            @"macAddress": targetPeripheral.identifier.UUIDString,//苹果这边不公开macAddress
            @"state":@(0)//0：已断开 1：连接中 2：已连接 3：正在断开连接
        };
        
        ECBlueToothBean* tmpBean = [ECBlueToothBean new];
        tmpBean.status = @"Failed";
        tmpBean.message = error.localizedDescription;
        tmpBean.method = @"connectionStateChange";
        tmpBean.data = tmpDic;
        
        [weakSelf.messageChannel sendMessage:[tmpBean toJSONString]];
    }];
    
    // 设置服务发现回调
    [self.baby setBlockOnDiscoverServices:^(CBPeripheral *peripheral, NSError *error) {
        if (error) {
            ECLog(@"服务发现失败: %@", error.localizedDescription);
            return;
        }
        ECLog(@"设备%@成功发现 %ld 个服务", peripheral.name,peripheral.services.count);
        
        // 遍历所有服务
        for (CBService *service in targetPeripheral.services) {
            ECLog(@"设备%@的服务 UUID: %@", targetPeripheral.name, service.UUID.UUIDString);
        }        
    }];
    // 设置特征发现回调
    [self.baby setBlockOnDiscoverCharacteristics:^(CBPeripheral *peripheral, CBService *targetService, NSError *error) {
        if (error) {
            ECLog(@"设备%@的特征发现失败: %@", targetPeripheral.name, error.localizedDescription);
            return;
        }
        
        ECLog(@"设备%@的服务 %@ 发现 %ld 个特征", targetPeripheral.name, targetService.UUID.UUIDString, targetService.characteristics.count);
        [weakSelf.allCharacteristics addObjectsFromArray:targetService.characteristics];
        weakSelf.completedServicesCount+=1;
        if (weakSelf.completedServicesCount == targetPeripheral.services.count) {
            [weakSelf sendCharactersToFlutter];
        }
    }];
    // 执行发现特征
    ECLog(@"尝试连接设备：%@，以及发现它的服务、特征",targetPeripheral.name);
    self.baby.having(targetPeripheral).connectToPeripherals().discoverServices().discoverCharacteristics().begin();
}

// 断开蓝牙
- (void)handleDisconnect:(NSString*)bluetoothName adr:(NSString*)macAddress {
    CBPeripheral *targetPeripheral = [self getConnectedPeripheralWithBluetoothName:bluetoothName adr:macAddress];
    if (targetPeripheral) {
        [self.baby cancelPeripheralConnection:targetPeripheral];
        ECLog(@"设备已断开连接");
    }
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

-(void)sendCharactersToFlutter{
    NSMutableArray *charactArray = [NSMutableArray array];
    for (CBCharacteristic* charact in self.allCharacteristics) {
        NSDictionary* tmpDic = @{
            @"serviceUUID": charact.service.UUID.UUIDString,
            @"characteristicUUID":charact.UUID.UUIDString,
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
//        @"data":charactArray
    };
    
    [self.messageChannel sendMessage:[ByteUtil dicToStr:resultDic]];
    [self clearCharacts];
}



// 启用蓝牙通知
- (void)handleEnable:(NSString*)bluetoothName
         serviceUUID:(NSString*)serviceUUID
  characteristicUUID:(NSString*)characteristicUUID
      descriptorUUID:(NSString*)descriptorUUID
            property:(NSInteger)property//:1:notify  2:indicate
              enable:(BOOL)enable {
    
    CBPeripheral *targetPeripheral = [self getConnectedPeripheralWithBluetoothName:bluetoothName adr:nil];
    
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
    
    // 3. 查找指定的服务和特征
    CBService *targetService = nil;
    CBCharacteristic *targetCharacteristic = nil;
    
    for (CBService *service in targetPeripheral.services) {
        if ([service.UUID.UUIDString isEqualToString:serviceUUID]) {
            targetService = service;
            break;
        }
    }
    
    if (!targetService) {
        ECLog(@"未找到指定服务: %@", serviceUUID);
        return;
    }
    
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
    switch (property) {
        case 1: // notify
            if (targetCharacteristic.properties & CBCharacteristicPropertyNotify) {
                [targetPeripheral setNotifyValue:enable forCharacteristic:targetCharacteristic];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    [self sendNotifyResultToFlutter:targetCharacteristic error:nil];
                    ECLog(@"%@ Notify通知", enable ? @"启用" : @"关闭");
                });
            } else {
                ECLog(@"该特征不支持Notify通知");
            }
            break;
            
        case 2: // indicate
            if (targetCharacteristic.properties & CBCharacteristicPropertyIndicate) {
                [targetPeripheral setNotifyValue:enable forCharacteristic:targetCharacteristic];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    [self sendNotifyResultToFlutter:targetCharacteristic error:nil];
                    ECLog(@"%@ Indicate通知", enable ? @"启用" : @"关闭");
                });
            } else {
                ECLog(@"该特征不支持Indicate通知");
            }
            break;
            
        default:
            break;
    }
}

-(void)sendNotifyResultToFlutter:(CBCharacteristic*)characteristics error:(NSError*)error{
    
    ECBlueToothBean* tmpBean = [ECBlueToothBean new];
    tmpBean.status = @"Failed";
    tmpBean.message = @"启用失败";
    NSDictionary* tmpDic = @{
        @"characteristicUUID": @"",
        @"state":@(1)//0：成功 其他：失败
    };
    
    if (!error) {
        tmpDic = @{
            @"characteristicUUID": characteristics.UUID.UUIDString,
            @"state":@(0)//0：成功 其他：失败
        };
        tmpBean.status = @"Success";
        tmpBean.message = @"启用成功";
    }
    
    tmpBean.method = @"descriptorWriteResult";
    tmpBean.data = tmpDic;
    
    [self.messageChannel sendMessage:[tmpBean toJSONString]];
}

// 读取蓝牙
- (void)handleRead:(NSString*)bluetoothName
       serviceUUID:(NSString*)serviceUUID
characteristicUUID:(NSString*)characteristicUUID {
    
    CBPeripheral *targetPeripheral = [self getConnectedPeripheralWithBluetoothName:bluetoothName adr:nil];
    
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
    
    // 7. 执行读取操作
    self.baby.having(targetPeripheral).connectToPeripherals().readValueForCharacteristic(targetCharacteristic).begin();
}

// 写入蓝牙
- (void)handleWrite:(NSString*)bluetoothName
        serviceUUID:(NSString*)serviceUUID
 characteristicUUID:(NSString*)characteristicUUID
            command:(NSString*)command {
    
    CBPeripheral *targetPeripheral = [self getConnectedPeripheralWithBluetoothName:bluetoothName adr:nil];
    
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
        if ([service.UUID.UUIDString isEqualToString:serviceUUID]) {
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
    
    // 3. 检查特征是否支持写入属性
    BOOL canWrite = (targetCharacteristic.properties & CBCharacteristicPropertyWrite) ||
                          (targetCharacteristic.properties & CBCharacteristicPropertyWriteWithoutResponse);
    
    if (!canWrite) {
        ECLog(@"特征不支持写入操作");
        return;
    }
    
    // 4. 将命令字符串转换为NSData
//    NSData *writeData = [command dataUsingEncoding:NSUTF8StringEncoding];
    NSData *writeData = [ByteUtil dataFromHexString:command];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        
        if (!writeData) {
            ECLog(@"命令数据转换失败");
            return;
        }
        
        // 7. 执行写入操作
        CBCharacteristicWriteType writeType = (targetCharacteristic.properties & CBCharacteristicPropertyWrite) ?
            CBCharacteristicWriteWithResponse : CBCharacteristicWriteWithoutResponse;
        
        [targetPeripheral writeValue:writeData
                          forCharacteristic:targetCharacteristic
                                       type:writeType];
        
        ECLog(@"正在写入数据到特征: %@====%@", characteristicUUID,[ByteUtil dataToDecimalStr:writeData]);
    });
}

// 释放蓝牙
- (void)handleRelease {
    // 1. 断开已连接的设备
    [self.baby cancelAllPeripheralsConnection];
    
    // 2. 停止扫描
    [self.baby cancelScan];
    
    // 3. 清空设备列表
    [self.scanPeripherals removeAllObjects];
    [self.hisPeripherals removeAllObjects];
    
    // 4. 移除所有回调块
    [self.baby cancelAllPeripheralsConnection];
    self.baby.scanForPeripherals().stop(0);
    
    ECLog(@"蓝牙资源已完全释放");
    [self clearCharacts];
}

// 修改最大传输单元
- (void)handleRequestMtu:(NSString*)bluetoothName adr:(NSString*)macAddress {
    // 1. 参数校验
    if (!bluetoothName || bluetoothName.length == 0) {
        ECLog(@"设备名称不能为空");
        return;
    }
    
    if (!macAddress || macAddress.length == 0) {
        ECLog(@"MAC地址不能为空");
        return;
    }
    
    // 2. 检查设备是否已连接
    CBPeripheral *targetPeripheral = [self getConnectedPeripheralWithBluetoothName:bluetoothName adr:macAddress];
    if (!targetPeripheral) {
        ECLog(@"没有已连接的设备，请先连接设备");
        return;
    }
    
    NSInteger resultMtu = [targetPeripheral maximumWriteValueLengthForType:CBCharacteristicWriteWithResponse];
    ECLog(@"获取到设备%@的mtu为：%ld",bluetoothName, resultMtu);
    
    NSDictionary* tmpDic = @{
        @"bluetoothName": bluetoothName,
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

// 血糖值修正
- (void)handleCorrectGluData:(NSString*)bluetoothName
              originalValues:(NSArray<NSNumber*>*)originalValues
          prevOriginalValues:(NSArray<NSNumber*>*)prevOriginalValues
              prevGlucoseVal:(NSNumber*)prevGlucoseVal
                         mK2:(NSNumber*)mK2
                    preIndex:(NSNumber*)preIndex
                    addition:(NSString*)addition {
    // 1. 参数校验
    if (!bluetoothName || bluetoothName.length == 0) {
        ECLog(@"设备名称不能为空");
        return;
    }
    
    // 2. 检查设备是否已连接
    CBPeripheral *targetPeripheral = [self getConnectedPeripheralWithBluetoothName:bluetoothName adr:@"macAddress"];
    if (!targetPeripheral) {
        ECLog(@"没有已连接的设备，请先连接设备");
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
    self.fluResult([ByteUtil dicToStr:resultDic]);
    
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

#pragma mark - 蓝牙交互
-(void)initBlueTooth{
    
    //初始化BabyBluetooth 蓝牙库
    self.baby = [BabyBluetooth shareBabyBluetooth];
    self.scanPeripherals = [NSMutableArray array];
    self.hisPeripherals = [NSMutableArray array];
    [self clearCharacts];
    //设置蓝牙委托
    [self babyDelegate];
}

//设置蓝牙委托
-(void)babyDelegate{
    
    SCWeakSelf
    // 断开连接回调
    [self.baby setBlockOnDisconnect:^(CBCentralManager *central, CBPeripheral *peripheral, NSError *error) {
        ECLog(@"设备：%@--断开连接", peripheral.name);
        NSString* errMsg = @"";
        if (error) {
            ECLog(@"断开原因：%@", error.localizedDescription);
            errMsg = error.localizedDescription;
        }
        
        [weakSelf sendDisconnectResultToFlutter:peripheral.name adr:peripheral.identifier.UUIDString errMsg:errMsg];
        
    }];
    
    [self.baby setBlockOnCentralManagerDidUpdateState:^(CBCentralManager *central) {
        switch (central.state) {
            case CBManagerStatePoweredOn:
                NSLog(@"✅ 蓝牙已开启 - 可以开始扫描和连接设备");
                // 在这里执行扫描或连接操作
                break;
            case CBManagerStatePoweredOff:
                NSLog(@"❌ 蓝牙已关闭 - 请打开蓝牙");
                [weakSelf sendDisconnectResultToFlutter:@"" adr:@"" errMsg:@"蓝牙已关闭"];
                // 处理蓝牙关闭后的清理工作
                break;
            case CBManagerStateUnauthorized:
                NSLog(@"⚠️ 未授权使用蓝牙");
                break;
            case CBManagerStateUnsupported:
                NSLog(@"🚫 设备不支持蓝牙");
                break;
            default:
                break;
        }
    }];
    
    // 设置读取回调
    [self.baby setBlockOnReadValueForCharacteristic:^(CBPeripheral *peripheral, CBCharacteristic *characteristic, NSError *error) {
        if (error) {
            ECLog(@"读取失败: %@", error.localizedDescription);
            
            NSDictionary* tmpDic = @{
                @"characteristicUUID": characteristic.UUID.UUIDString,
                @"value": @"",
                @"state":@(2)//0：成功 其他：失败
            };
            
            ECBlueToothBean* tmpBean = [ECBlueToothBean new];
            tmpBean.status = @"Failed";
            tmpBean.message = error.localizedDescription;
            tmpBean.method = @"readCharacteristicResult";
            tmpBean.data = tmpDic;
            
            [weakSelf.messageChannel sendMessage:[tmpBean toJSONString]];
            
            return;
        }
        
        // 5. 处理读取结果
        NSData *data = characteristic.value;
        NSString *valueString = @"";
        if (data) {
            // 转换为字符串（根据实际数据格式调整）
            valueString = [ByteUtil dataToHexString:data];
//            ECLog(@"读取数据: %@", valueString);
        }
        if (!valueString || valueString.length==0) {
            ECLog(@"空数据不发送: %@", valueString);
            return;
        }
        
        NSDictionary* tmpDic = @{
            @"characteristicUUID": characteristic.UUID.UUIDString,
            @"value": valueString,
            @"state":@(0)//0：成功 其他：失败
        };
        
        ECBlueToothBean* tmpBean = [ECBlueToothBean new];
        tmpBean.status = @"Success";
        tmpBean.message = @"读取数据成功";
        tmpBean.method = @"readCharacteristicResult";
        tmpBean.data = tmpDic;
        
        [weakSelf.messageChannel sendMessage:[tmpBean toJSONString]];
    }];
    
    // 设置写入回调
    [self.baby setBlockOnDidWriteValueForCharacteristic:^(CBCharacteristic *characteristic, NSError *error) {
        if (![weakSelf.fluMethodName isEqualToString:callWrite]) {
            return;
        }
        if (error) {
            ECLog(@"写入失败: %@", error.localizedDescription);
            
            NSDictionary* tmpDic = @{
                @"characteristicUUID": characteristic.UUID.UUIDString,
                @"value": @"",
            };
            
            ECBlueToothBean* tmpBean = [ECBlueToothBean new];
            tmpBean.status = @"Failed";
            tmpBean.message = error.localizedDescription;
            tmpBean.method = @"characteristicChanged";
            tmpBean.data = tmpDic;
            
            [weakSelf.messageChannel sendMessage:[tmpBean toJSONString]];
            return;
        }
        //写入成功回调
        NSData *data = characteristic.value;
        NSString *valueString = @"";
        if (data) {
            // 转换为字符串（根据实际数据格式调整）
            valueString = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
//            ECLog(@"读取数据: %@", valueString);
        }
        
        NSDictionary* tmpDic = @{
            @"characteristicUUID": characteristic.UUID.UUIDString,
            @"value": valueString,
        };
        
        ECBlueToothBean* tmpBean = [ECBlueToothBean new];
        tmpBean.status = @"Success";
        tmpBean.message = @"数据更新成功";
        tmpBean.method = @"characteristicChanged";
        tmpBean.data = tmpDic;
        
        [weakSelf.messageChannel sendMessage:[tmpBean toJSONString]];
    }];
}

-(void)clearCharacts{
    self.completedServicesCount = 0;
    self.allCharacteristics = [NSMutableArray array];
    [self.baby setBlockOnDiscoverServices:nil];
    [self.baby setBlockOnDiscoverCharacteristics:nil];
}

@end
