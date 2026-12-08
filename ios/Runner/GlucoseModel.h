
#import <Foundation/Foundation.h>

@interface RealTimeGlucose : NSObject
@property (nonatomic, assign) NSInteger glucoseId;
@property (nonatomic, assign) double value;
@end

@interface GlucoseData : NSObject
@property (nonatomic, strong) NSArray<RealTimeGlucose *> *historicGlucose;
@property (nonatomic, strong) RealTimeGlucose *realTimeGlucose;
@property (nonatomic, assign) NSInteger sensorTime;
@property (nonatomic, copy) NSString *serialNumber;
@property (nonatomic, assign) NSTimeInterval startTime;
@property (nonatomic, assign) NSInteger status;
@property (nonatomic, assign) NSInteger sensorType; // 1=LibreH, 2=Libre2
@property (nonatomic, strong) NSDictionary *rawNfcData; // Libre2: uid/patchInfo/tagData hex
- (NSDictionary *)toDictionary;
@end

@interface GlucoseResponse : NSObject
@property (nonatomic, copy) NSString *status;
@property (nonatomic, copy) NSString *message;
@property (nonatomic, strong) GlucoseData *data;
- (NSString *)toJSONString;
@end
