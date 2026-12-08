#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/**
 // 使用示例

 cgmPostProcAlgo *pAlgo = [[cgmPostProcAlgo alloc] init];

 // 初始化算法
 if ([pAlgo initAlgorithm]) {
     NSLog(@"算法初始化成功");
      
     // 循环处理所有已产生数据点
     for (int i = 0; i < N; i++) {
         double processed = [pAlgo dataProcess:dataPoint];
     }
     
     // 反初始化
     [pAlgo uninitAlgorithm];
 } else {
     NSLog(@"算法初始化失败");
 }
 */

@interface cgmPostProcAlgo : NSObject

// 初始化算法
+ (BOOL)initAlgorithm;

// 反初始化算法
+ (BOOL)uninitAlgorithm;

// 数据处理
+ (double)dataProcess:(double)srcData;

@end

NS_ASSUME_NONNULL_END
