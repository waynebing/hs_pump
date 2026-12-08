#import "BleHex.h"

@implementation BleHex

+ (NSString *)bytesToHex:(NSData *)data {
    if (!data || data.length == 0) {
        return @"";
    }
    const unsigned char *bytes = data.bytes;
    NSMutableString *out = [NSMutableString stringWithCapacity:data.length * 2];
    for (NSUInteger i = 0; i < data.length; i++) {
        [out appendFormat:@"%02X", bytes[i]];
    }
    return out;
}

+ (NSData *)hexToBytes:(NSString *)hex {
    if (!hex.length) {
        return [NSData data];
    }
    NSString *clean = [[hex stringByReplacingOccurrencesOfString:@" " withString:@""] uppercaseString];
    if (clean.length % 2 == 1) {
        clean = [@"0" stringByAppendingString:clean];
    }
    NSMutableData *data = [NSMutableData dataWithCapacity:clean.length / 2];
    for (NSUInteger i = 0; i < clean.length; i += 2) {
        unsigned int byte = 0;
        [[NSScanner scannerWithString:[clean substringWithRange:NSMakeRange(i, 2)]] scanHexInt:&byte];
        uint8_t b = (uint8_t)byte;
        [data appendBytes:&b length:1];
    }
    return data;
}

@end
