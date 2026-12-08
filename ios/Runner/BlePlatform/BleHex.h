#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface BleHex : NSObject
+ (NSString *)bytesToHex:(NSData *)data;
+ (NSData *)hexToBytes:(NSString *)hex;
@end

NS_ASSUME_NONNULL_END
