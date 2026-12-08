//
//  BLEDeviceContext.m
//  Runner
//
//  Created by mac on 2026/1/25.
//

#import "BLEDeviceContext.h"

@implementation BLEDeviceContext

-(BOOL)checkIsConnected{
    return self.peripheral.state == CBPeripheralStateConnected;
}

@end
