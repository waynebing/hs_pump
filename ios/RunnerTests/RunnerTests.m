#import <Flutter/Flutter.h>
#import <UIKit/UIKit.h>
#import <XCTest/XCTest.h>
#import "ByteUtil.h"

@interface RunnerTests : XCTestCase

@end

@implementation RunnerTests

- (void)testDataFromHexStringConvertsEveryByteSafely {
  NSData *data = [ByteUtil dataFromHexString:@"2469456C6C61696E65"];

  XCTAssertEqualObjects([ByteUtil dataToHexString:data], @"2469456C6C61696E65");
}

@end
