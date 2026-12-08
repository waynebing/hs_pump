//
//  LoginInfoModel.m
//  Runner
//
//  Created by mac on 2025/9/30.
//

#import "LoginInfoModel.h"

@implementation LoginInfoModel

- (NSString *)toJSONString {
    
    NSDictionary* dataDic = @{@"token":_token};
    
    NSString* dataStr = [ByteUtil dicToStr:dataDic];
    
    NSDictionary *dict = @{
        @"code": _code,
        @"message": _message,
        @"data":dataStr
    };
    
    NSString* resultStr = [ByteUtil dicToStr:dict];
    return resultStr;
}

@end
