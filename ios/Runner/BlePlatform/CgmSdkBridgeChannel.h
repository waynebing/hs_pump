#import <Flutter/Flutter.h>

NS_ASSUME_NONNULL_BEGIN

@interface CgmSdkBridgeChannel : NSObject
+ (NSString *)methodChannelName;
- (instancetype)initWithMessenger:(NSObject<FlutterBinaryMessenger> *)messenger;
@end

NS_ASSUME_NONNULL_END
