//
//  ECBlueToothBean.h
//  Runner
//
//  Created by mac on 2025/12/1.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface ECBlueToothBean : NSObject

@property (nonatomic, copy) NSString *status;
@property (nonatomic, copy) NSString *message;
@property (nonatomic, copy) NSString *method;
@property (nonatomic, strong) NSDictionary *data;
- (NSString *)toJSONString;

@end

NS_ASSUME_NONNULL_END
