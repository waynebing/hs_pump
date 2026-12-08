#import <Flutter/Flutter.h>

NS_ASSUME_NONNULL_BEGIN

@interface BlePlatformChannel : NSObject
+ (NSString *)methodChannelName;
+ (NSString *)eventChannelName;
- (instancetype)initWithMessenger:(NSObject<FlutterBinaryMessenger> *)messenger;
@end

NS_ASSUME_NONNULL_END
