//
//  BLEConstants.h
//  Runner
//
//  Created by mac on 2026/1/25.
//

#import <Foundation/Foundation.h>

/**
 * BLEConstants
 * 作用：
 * 1. 集中管理所有 UUID，避免散落在代码里
 * 2. 不同型号设备，通过 UUID 区分
 */

#pragma mark - Device Type

typedef NS_ENUM(NSInteger, BLEDeviceType) {
    BLEDeviceTypeUnknown = 0,
    BLEDeviceTypeA,
    BLEDeviceTypeB
};

#pragma mark - Service UUID

static NSString * const kServiceUUID_A = @"FFF0";
static NSString * const kServiceUUID_B = @"AAA0";

#pragma mark - Characteristic UUID

static NSString * const kWriteCharUUID_A  = @"FFF1";
static NSString * const kNotifyCharUUID_A = @"FFF2";

static NSString * const kWriteCharUUID_B  = @"AAA1";
static NSString * const kNotifyCharUUID_B = @"AAA2";
