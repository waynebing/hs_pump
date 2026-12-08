//
//  LoginInfoModel.h
//  Runner
//
//  Created by mac on 2025/9/30.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface LoginInfoModel : NSObject

@property (nonatomic, copy) NSString *code;
@property (nonatomic, copy) NSString *message;
@property (nonatomic, copy) NSString *token;
- (NSString *)toJSONString;

@end

NS_ASSUME_NONNULL_END
