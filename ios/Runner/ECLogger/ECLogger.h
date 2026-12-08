//
//  ECLogger.h
//  Runner
//
//  Created by 吴晓龙 on 2025/11/28.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface ECLogger : NSObject

+(void)initChannel:(FlutterViewController*)controller;
+(void)log:(NSString*)logStr;

@end

NS_ASSUME_NONNULL_END
