#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface BleGattEngine : NSObject

+ (instancetype)shared;
- (void)setEventSink:(void (^)(NSDictionary *event))eventSink;
- (void)emitEvent:(NSDictionary *)event;
- (BOOL)startScan:(NSArray<NSString *> *)serviceUuids;
- (BOOL)stopScan;
- (BOOL)connectWithSessionId:(NSString *)sessionId
                  deviceKind:(NSString *)deviceKind
                         mac:(NSString *)mac
                 serviceUuid:(NSString *)serviceUuid
                  notifyUuid:(NSString *)notifyUuid
                   writeUuid:(NSString *)writeUuid;
- (BOOL)connectWithSessionId:(NSString *)sessionId
                  deviceKind:(NSString *)deviceKind
                         mac:(NSString *)mac
                 serviceUuid:(NSString *)serviceUuid
                  notifyUuid:(NSString *)notifyUuid
                   writeUuid:(NSString *)writeUuid
             autoEnableNotify:(BOOL)autoEnableNotify;
- (BOOL)disconnectSessionId:(NSString *)sessionId;
- (BOOL)isSessionReady:(NSString *)sessionId;
- (BOOL)requestMtu:(NSString *)sessionId mtu:(NSInteger)mtu;
- (BOOL)writeCharacteristicForSession:(NSString *)sessionId
                          serviceUuid:(NSString *)serviceUuid
                   characteristicUuid:(NSString *)characteristicUuid
                           payloadHex:(NSString *)payloadHex
                            requestId:(NSString *)requestId;
- (BOOL)enableNotifyForSession:(NSString *)sessionId
                  serviceUuid:(NSString *)serviceUuid
           characteristicUuid:(NSString *)characteristicUuid;
- (BOOL)readCharacteristicForSession:(NSString *)sessionId
                          serviceUuid:(NSString *)serviceUuid
                   characteristicUuid:(NSString *)characteristicUuid;

@end

NS_ASSUME_NONNULL_END
