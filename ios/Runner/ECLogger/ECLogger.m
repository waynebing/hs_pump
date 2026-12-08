//
//  ECLogger.m
//  Runner
//
//  Created by 吴晓龙 on 2025/11/28.
//

#import "ECLogger.h"

@interface ECLogger()
@property (nonatomic, strong) FlutterBasicMessageChannel* logMessageChannel;

@end

@implementation ECLogger

+ (instancetype)sharedInstance{
    static ECLogger *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [ECLogger new];
    });
    return instance;
}
+(void)initChannel:(FlutterViewController*)controller{
    [[ECLogger sharedInstance] initLogChannel:controller];
}
-(void)initLogChannel:(FlutterViewController*)controller{
    // MARK: - logMessageChannel配置（处理字符串消息）
    _logMessageChannel = [FlutterBasicMessageChannel
                            messageChannelWithName:@"log_info_channel"
                            binaryMessenger:controller.binaryMessenger
                            codec:[FlutterStringCodec sharedInstance]];
    [_logMessageChannel setMessageHandler:^(id message, FlutterReply reply) {
        // 处理来自Dart端的消息（此处message类型为NSString）
        if ([message isKindOfClass:[NSString class]]) {
            ECLog(@"iOS端: 收到BasicMessageChannel或logMessageChannel消息 - %@", message);
        }
        // 必须回复空字符串以完成Dart端的Future
        reply(@"");
    }];
}

//处理日志
+(void)log:(NSString*)logStr{
    [[ECLogger sharedInstance] log:logStr];
}
-(void)log:(NSString*)logStr{
    if (logStr.length == 0) {
        return;
    }
#ifdef DEBUG
    NSLog(@"%@", logStr);
#endif
    if (self.logMessageChannel == nil) {
        return;
    }
    NSDictionary* dic = @{
        @"tag":@"IOSLog",
        @"message":logStr
    };
    NSString* logJsonStr = [ByteUtil dicToStr:dic];
    [self.logMessageChannel sendMessage:logJsonStr reply:^(id  _Nullable reply) {
//        NSLog(@"logMessageChannel收到Flutter回复: %@", @"ready"); // 处理Flutter端返回的空字符串
//        if ([reply isKindOfClass:[NSString class]]) {
//            NSLog(@"logMessageChannel收到Flutter回复: %@", reply); // 处理Flutter端返回的空字符串
//        }
    }];
}

@end
