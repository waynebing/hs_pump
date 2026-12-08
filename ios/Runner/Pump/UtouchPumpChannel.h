//
//  UtouchPumpChannel.h
//  Runner
//

#import <Foundation/Foundation.h>
#import <Flutter/Flutter.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString *const UtouchPumpMethodChannelName;
extern NSString *const UtouchPumpEventChannelName;

@interface UtouchPumpChannel : NSObject <FlutterStreamHandler>

+ (void)initChannel:(FlutterViewController *)controller;

@end

NS_ASSUME_NONNULL_END
