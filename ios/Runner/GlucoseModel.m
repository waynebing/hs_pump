
#import "GlucoseModel.h"

@implementation RealTimeGlucose
- (instancetype)initWithDictionary:(NSDictionary *)dict {
    self = [super init];
    if (self) {
        _glucoseId = [dict[@"id"] integerValue];
        _value = [dict[@"value"] integerValue];
    }
    return self;
}
@end

@implementation GlucoseData

- (NSDictionary *)toDictionary {
    NSMutableArray *historicArray = [NSMutableArray array];
    for (RealTimeGlucose *item in _historicGlucose) {
        [historicArray addObject:@{@"id": @(item.glucoseId), @"value": @(item.value)}];
    }
    
    NSDictionary* realDic = @{
        @"id":@(_realTimeGlucose.glucoseId),
        @"value":@(_realTimeGlucose.value)
    };
    
    NSMutableDictionary *dict = [NSMutableDictionary dictionaryWithDictionary:@{
        @"historicGlucose": [historicArray copy],
        @"realTimeGlucose": realDic,
        @"sensorTime": @(_sensorTime),
        @"serialNumber": _serialNumber ?: @"",
        @"startTime": @(_startTime),
        @"status": @(_status),
        @"sensorType": @(_sensorType)
    }];
    
    if (_rawNfcData) {
        dict[@"rawNfcData"] = _rawNfcData;
    }
    
    return [dict copy];
}
@end

@implementation GlucoseResponse

- (NSString *)toJSONString {
    NSDictionary *dict = @{
        @"status": _status,
        @"message": _message,
        @"data": [ByteUtil dicToStr:[_data toDictionary]]
    };
    return [ByteUtil dicToStr:dict];
}
@end
