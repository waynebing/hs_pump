
#import <Foundation/Foundation.h>

typedef void (^AsyncTaskCompletion)(BOOL success);

@interface AsyncTaskExecutor : NSObject

/// 执行异步任务数组（每个任务必须调用completion回调）
/// @param tasks 任务数组，每个任务接收一个AsyncTaskCompletion参数
/// @param completion 所有任务完成或中断后的回调
- (void)executeTasks:(NSArray<void(^)(AsyncTaskCompletion)> *)tasks
          completion:(void(^)(void))completion;

@end
