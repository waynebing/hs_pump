//
//  BLEDeviceContext.h
//  Runner
//
//  Created by mac on 2026/1/25.
//

#import <Foundation/Foundation.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import "BLEConstants.h"/**


* BLEDeviceContext
*
* 这是【每一台设备】的“独立状态容器”
* 为什么必须有它？
* - 多设备并发时，不能用全局变量
* - 每台设备的连接 / discover / 特征 都是独立的
*/

@interface BLEDeviceContext : NSObject

/// 系统给的 peripheral 对象（唯一）
@property (nonatomic, strong) CBPeripheral *peripheral;

/// 设备型号（用于区分协议）
@property (nonatomic, assign) BLEDeviceType deviceType;

/// 是否已发现服务（防止重复 discover）
@property (nonatomic, assign) BOOL servicesDiscovered;

/// 是否已发现特征
@property (nonatomic, assign) BOOL characteristicsDiscovered;

/// 写特征
@property (nonatomic, strong) CBCharacteristic *writeChar;

/// 通知特征
@property (nonatomic, strong) CBCharacteristic *notifyChar;

/// 连接状态
-(BOOL)checkIsConnected;

@end

