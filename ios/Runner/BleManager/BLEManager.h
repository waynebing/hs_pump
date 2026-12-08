//
//  BLEManager.h
//  Runner
//
//  Created by mac on 2026/1/25.
//

#import <Foundation/Foundation.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import <Flutter/Flutter.h>

/**
 * BLEManager
 *
 * 设计原则：
 * 1. 整个 App 只有一个 CentralManager
 * 2. 所有蓝牙回调统一从这里进
 * 3. 设备级状态全部交给 BLEDeviceContext
 */

@interface BLEManager : NSObject
<CBCentralManagerDelegate, CBPeripheralDelegate>

+(void)initChannel:(FlutterViewController*)controller;

- (void)handleCorrectGluDataWithAdr:(NSString *)macAddress
                   originalValues:(NSArray *)originalValues
               prevOriginalValues:(NSArray *)prevOriginalValues
                   prevGlucoseVal:(NSNumber *)prevGlucoseVal
                              mK2:(NSNumber *)mK2
                         preIndex:(NSNumber *)preIndex
                         addition:(NSString *)addition
                           result:(FlutterResult)result;

@end
