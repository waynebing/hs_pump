
#import "ByteUtil.h"

@implementation ByteUtil

+ (int)getTypeLen:(int)formatType {
    return formatType & 0xF;
}

+ (int)unsignedByteToInt:(Byte)b {
    return b & 0xFF;
}

+ (int)unsignedBytesToIntB0:(Byte)b0 b1:(Byte)b1 {
    return [self unsignedByteToInt:b0] + ([self unsignedByteToInt:b1] << 8);
}

+ (int)unsignedBytesToIntB0:(Byte)b0 b1:(Byte)b1 b2:(Byte)b2 {
    return [self unsignedBytesToIntB0:b0 b1:b1] + ([self unsignedByteToInt:b2] << 16);
}

+ (int)unsignedBytesToIntB0:(Byte)b0 b1:(Byte)b1 b2:(Byte)b2 b3:(Byte)b3 {
    return [self unsignedBytesToIntB0:b0 b1:b1 b2:b2] + ([self unsignedByteToInt:b3] << 24);
}

+ (int)unsignedToSigned:(int)byte size:(int)size {
    if ((byte & (1 << (size - 1))) != 0) {
        byte = -1 * ((1 << (size - 1)) - (byte & ((1 << (size - 1)) - 1)));
    }
    return byte;
}

+ (short)bytesToShort:(Byte[])b {
    return (short)(((b[1] << 8) | b[0] & 0xff));
}

+ (float)bytesToFloatB0:(Byte)b0 b1:(Byte)b1 {
    return (float)[self unsignedByteToInt:b0] + (([self unsignedByteToInt:b1] & 0x0F) << 8);
}

+ (float)bytesToFloatB0:(Byte)b0 b1:(Byte)b1 b2:(Byte)b2 b3:(Byte)b3 {
    int mantissa = [self unsignedToSigned:[self unsignedByteToInt:b0] +
                  ([self unsignedByteToInt:b1] << 8) +
                  ([self unsignedByteToInt:b2] << 16) size:24];
    return (float)(mantissa * pow(10, b3));
}

+ (float)bytesToFloatWithArray:(NSArray<NSNumber *> *)array {
    if (array.count > 4) {
        return 0;
    }
    int value = 0;
    value = value | ([array[0] unsignedCharValue] & 0xff);
    value = value | ([array[1] unsignedCharValue] & 0xff) << 8;
    value = value | ([array[2] unsignedCharValue] & 0xff) << 16;
    value = value | ([array[3] unsignedCharValue] & 0xff) << 24;
    return *(float*)&value;
}

+ (NSString *)byteToHexStr:(Byte)data {
    NSString *hexStr = [NSString stringWithFormat:@"%02x", data & 0xFF];
    return [hexStr uppercaseString];
}

+ (NSString *)bytesToHexString:(Byte[])bArray length:(NSUInteger)length {
    NSMutableString *sb = [NSMutableString stringWithCapacity:length * 2];
    for (int i = 0; i < length; i++) {
        [sb appendFormat:@"%02X", bArray[i] & 0xFF];
    }
    return sb;
}

+ (NSString *)bytesToHexStringWithArray:(NSArray<NSNumber *> *)array {
    NSMutableString *sb = [NSMutableString stringWithCapacity:array.count * 2];
    for (NSNumber *num in array) {
        [sb appendFormat:@"%02X", [num unsignedCharValue] & 0xFF];
    }
    return sb;
}

+ (NSString *)decode:(NSString *)bytes {
    NSMutableData *data = [NSMutableData dataWithCapacity:bytes.length/2];
    NSString *hexString = @"0123456789abcdef";
    
    for (int i = 0; i < bytes.length; i += 2) {
        NSString *byteString = [bytes substringWithRange:NSMakeRange(i, 2)];
        NSScanner *scanner = [NSScanner scannerWithString:byteString];
        unsigned int byte;
        [scanner scanHexInt:&byte];
        [data appendBytes:&byte length:1];
    }
    
    return [[NSString alloc] initWithData:data encoding:NSUTF16LittleEndianStringEncoding] ?: @"";
}

+ (NSString *)hexToAsciiChar:(NSString *)hex {
    NSMutableString *sb = [NSMutableString string];
    for (int i = 0; i < hex.length - 1; i += 2) {
        NSString *output = [hex substringWithRange:NSMakeRange(i, 2)];
        unsigned decimal;
        [[NSScanner scannerWithString:output] scanHexInt:&decimal];
        [sb appendFormat:@"%c", decimal];
    }
    return sb;
}

+ (NSString *)bytesToBinaryStr:(NSData *)data {
    if (!data || data.length == 0) {
        return nil;
    }
    
    NSMutableString *binaryStr = [NSMutableString string];
    const uint8_t *bytes = (const uint8_t *)data.bytes;
    
    for (NSUInteger i = 0; i < data.length; i++) {
        [binaryStr appendString:[self byteToBinaryStr:bytes[i]]];
    }
    
    return binaryStr;
}



+ (NSString *)byteToBinaryStr:(uint8_t)byte {
    NSMutableString *str = [NSMutableString string];
    
    for (int8_t bit = 7; bit >= 0; bit--) {
        [str appendFormat:@"%d", (byte >> bit) & 1];
    }
    
    return str;
}
//nsdata转十进制数据
+ (NSString *)dataToDecimalStr:(NSData *)data {
    if (!data || data.length == 0) {
        NSLog(@"数据为空");
        return nil;
    }
    
    const uint8_t *bytes = (const uint8_t *)data.bytes;
    NSMutableString *output = [NSMutableString stringWithString:@""];
    
    for (NSUInteger i = 0; i < data.length; i++) {
        [output appendFormat:@"%d", bytes[i]];  // 直接转换为十进制整数
        
        if (i < data.length - 1) {
            [output appendString:@", "];  // 添加分隔符
        }
    }
    return output;
}


+ (NSString *)dataToHexString:(NSData *)data {
    const unsigned char *bytes = (const unsigned char *)data.bytes;
    NSMutableString *hexString = [NSMutableString string];
    
    for (NSUInteger i = 0; i < data.length; i++) {
        [hexString appendFormat:@"%02X", bytes[i]];
    }
    
    return [hexString copy];
}

+ (NSData *)dataFromHexString:(NSString *)hexString {
    // 移除可能存在的空格或换行符
    NSString *trimmedHex = [[hexString stringByReplacingOccurrencesOfString:@" " withString:@""]
                            stringByReplacingOccurrencesOfString:@"\n" withString:@""];
    
    // 验证长度是否为偶数（每2字符=1字节）
    if (trimmedHex.length % 2 != 0) {
        NSLog(@"Invalid hex string: Length must be even");
        return nil;
    }
    
    NSMutableData *data = [NSMutableData dataWithCapacity:trimmedHex.length / 2];
    for (NSUInteger i = 0; i < trimmedHex.length; i += 2) {
        NSRange range = NSMakeRange(i, 2);
        NSString *byteStr = [trimmedHex substringWithRange:range];
        
        // NSScanner 需要 unsigned int 指针，不能直接写入 1 字节变量。
        unsigned int byteValue = 0;
        NSScanner *scanner = [NSScanner scannerWithString:byteStr];
        [scanner scanHexInt:&byteValue];
        unsigned char byte = (unsigned char)(byteValue & 0xff);
        
        [data appendBytes:&byte length:1];
    }
    return [data copy];
}


+(NSString* )dicToStr:(NSDictionary*)dict{
    NSString* jsonString = @"";
    
    NSError *error;
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:dict
                                                       options:NSJSONWritingPrettyPrinted
                                                         error:&error];
    if (!jsonData) {
        NSLog(@"JSON序列化错误: %@", error);
        return nil;
    }
    jsonString = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
//    NSLog(@"JSON序列化成功: %@", jsonString);
    return jsonString;
}

+(NSString* )arrToStr:(NSArray*)array{
    NSString* jsonString = @"";
    
    
    NSError *error;
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:array
                                                       options:0
                                                         error:&error];
    
    if (!jsonData) {
        NSLog(@"JSON序列化错误: %@", error);
        return nil;
    }
    
    jsonString = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];

    NSLog(@"%@", jsonString);   // 输出: ["A","B","C"]

    return jsonString;
}



@end
