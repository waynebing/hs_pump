//
//  ColorUtil.m
//  Runner
//
//  Created by mac on 2025/10/11.
//

#import "ColorUtil.h"

@implementation ColorUtil

// 将十六进制颜色值转换为UIColor对象
+ (UIColor *)colorWithHexString:(NSString *)hexString {
    NSString *colorString = [[hexString stringByReplacingOccurrencesOfString:@"#" withString:@""] uppercaseString];
    CGFloat alpha, red, blue, green;
    
    // 转换十六进制值到RGB分量
    unsigned int hexValue;
    [[NSScanner scannerWithString:colorString] scanHexInt:&hexValue];
    
    if ([colorString length] == 6) {
        red = ((hexValue & 0xFF0000) >> 16) / 255.0f;
        green = ((hexValue & 0x00FF00) >> 8) / 255.0f;
        blue = (hexValue & 0x0000FF) / 255.0f;
        alpha = 1.0f;
    }
    
    return [UIColor colorWithRed:red green:green blue:blue alpha:alpha];
}

@end
