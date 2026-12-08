
#import <Foundation/Foundation.h>

@interface ByteUtil : NSObject

+ (int)getTypeLen:(int)formatType;
+ (int)unsignedByteToInt:(Byte)b;
+ (int)unsignedBytesToIntB0:(Byte)b0 b1:(Byte)b1;
+ (int)unsignedBytesToIntB0:(Byte)b0 b1:(Byte)b1 b2:(Byte)b2;
+ (int)unsignedBytesToIntB0:(Byte)b0 b1:(Byte)b1 b2:(Byte)b2 b3:(Byte)b3;
+ (int)unsignedToSigned:(int)byte size:(int)size;
+ (short)bytesToShort:(Byte[])b;
+ (float)bytesToFloatB0:(Byte)b0 b1:(Byte)b1;
+ (float)bytesToFloatB0:(Byte)b0 b1:(Byte)b1 b2:(Byte)b2 b3:(Byte)b3;
+ (float)bytesToFloatWithArray:(NSArray<NSNumber *> *)array;
+ (NSString *)byteToHexStr:(Byte)data;
+ (NSString *)bytesToHexString:(Byte[])bArray length:(NSUInteger)length;
+ (NSString *)bytesToHexStringWithArray:(NSArray<NSNumber *> *)array;
+ (NSString *)decode:(NSString *)bytes;
+ (NSString *)hexToAsciiChar:(NSString *)hex;
+ (NSString *)bytesToBinaryStr:(NSData *)data;
+ (NSString *)dataToDecimalStr:(NSData *)data;
+ (NSString *)dataToHexString:(NSData *)data;
+ (NSData *)dataFromHexString:(NSString *)hexString;
+(NSString* )dicToStr:(NSDictionary*)dict;
+(NSString* )arrToStr:(NSArray*)array;

@end
