#import "AsyncTaskExecutor.h"

@interface AsyncTaskExecutor ()
@property (nonatomic, strong) dispatch_queue_t serialQueue;
@end

@implementation AsyncTaskExecutor

- (instancetype)init {
    self = [super init];
    if (self) {
        _serialQueue = dispatch_queue_create("com.example.AsyncTaskExecutor", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)executeTasks:(NSArray<void(^)(AsyncTaskCompletion)> *)tasks
          completion:(void(^)(void))completion {
    dispatch_async(self.serialQueue, ^{
        for (void(^task)(AsyncTaskCompletion) in tasks) {
            dispatch_semaphore_t sema = dispatch_semaphore_create(0);
            __block BOOL shouldContinue = YES;
            
            task(^(BOOL success) {
                shouldContinue = success;
                dispatch_semaphore_signal(sema);
            });
            
            dispatch_semaphore_wait(sema, DISPATCH_TIME_FOREVER);
            if (!shouldContinue) break;
        }
        if (completion) dispatch_async(dispatch_get_main_queue(), completion);
    });
}

@end
