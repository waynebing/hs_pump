//
//  ECBlueToothBean.m
//  Runner
//
//  Created by mac on 2025/12/1.
//

#import "ECBlueToothBean.h"

@implementation ECBlueToothBean

- (NSString *)toJSONString {
    NSDictionary *dict = @{
        @"status": _status,
        @"message": _message,
        @"method": _method,
        @"data":[ByteUtil dicToStr:_data]
    };
    
    NSString* resultStr = [ByteUtil dicToStr:dict];
    return resultStr;
}

@end
