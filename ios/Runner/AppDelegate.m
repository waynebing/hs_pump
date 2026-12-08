
#import "AppDelegate.h"
#import "GeneratedPluginRegistrant.h"
#import <CoreNFC/CoreNFC.h>
#import "GlucoseModel.h"
#import "LoginInfoModel.h"
#import <Bugly/Bugly.h>
#import "AsyncTaskExecutor.h"
#import "PNSBuildModelUtils.h"
#import <ATAuthSDK_D/ATAuthSDK.h>
#import <CgmPostProcAlgo/cgmPostProcAlgo.h>

#import "ECBlueToothModel.h"
#import "BLEManager.h"
#import "BlePlatformChannel.h"
#import "CgmSdkBridgeChannel.h"



//#define methodName  @"nfc_info"
//#define msgName  @"nfc_data"
#define methodName  @"nfc_data"
#define methodNumberAuth @"number_auth"
#define msgName  @"nfc_info"
#define logInfoName  @"log_info_channel"
#define BASE_TIME 1356883200

// 读取patch信息的指令
#define CMD_READ_PATCH [NSData dataWithBytes:(Byte[]){0x02, 0xA1, 0x07} length:3]

// 传感器型号
#define LIBRE_H @"700010"
#define LIBRE1_NEW @"A20800"
#define LIBRE1 @"DF0000"
#define LIBRE2 @"9D0830"

typedef NS_ENUM(NSInteger, ECLibreSensorKind) {
    ECLibreSensorKindLibre1 = 0,
    ECLibreSensorKindLibreH = 1,
    ECLibreSensorKindLibre1New = 2,
    ECLibreSensorKindLibre2 = 3,
    ECLibreSensorKindLibre2Gen2 = 5,
    ECLibreSensorKindUnknown = -1,
};

// 数字+大写字母表格（用于SN号字符查找）
#define DIGIT_ALPHABET @[@"0",@"1",@"2",@"3",@"4",@"5",@"6",@"7",@"8",@"9",\
@"A",@"C",@"D",@"E",@"F",@"G",@"H",@"J",@"K",@"L",\
@"M",@"N",@"P",@"Q",@"R",@"T",@"U",@"V",@"W",@"X",\
@"Y",@"Z"]

// 基准时间（2012-12-31 00:00:00 UTC）
#define BASE_TIME 1356883200

// 传感器状态
#define STATE @[@"UNKNOWN",@"UNACTIVATED",@"WARMINGUP",\
@"ACTIVATED",@"EXPIRED",@"SHUTDOWN",@"FAILURE"]

// 计算参数
#define CA 0.0009180023
#define CB 0.0001964561
#define CC 0.0000007061775
#define CD 0.00000005283566

// 血糖值查找表A
#define TABLE_A @[@0.75,@0.75,@0.75,@1.75,@0.75,@1.0,@1.25,@1.5,@1.75,@0.75,\
@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,\
@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,\
@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,\
@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,\
@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,@0.75,\
@0.75,@0.75,@0.75,@0.75,@0.75,@2.5,@2.25,@2.0,@1.75,@1.5,\
@1.5,@1.25,@1.0,@0.75,@2.75,@2.5,@2.25,@2.0,@1.75,@1.5,\
@1.25,@1.0,@0.75,@2.75,@2.5,@2.25,@2.0,@1.75,@1.5,@1.5,\
@1.5,@1.5,@1.5,@1.5,@1.5,@1.5,@1.5,@1.5,@1.5,@1.5,\
@1.5,@1.5,@1.5,@1.5,@1.5,@1.5,@1.5,@1.5,@1.5,@1.5,\
@1.5,@1.5,@1.5,@1.25,@1.0,@2.75,@2.75,@2.5,@2.0,@1.75,@1.5]

// 血糖值查找表B
#define TABLE_B @[@0.0381217,@0.0385029,@0.0388879,@0.0408716,@0.0412803,@0.0416931,\
@0.04211,@0.0425311,@0.0425311,@0.0408716,@0.0412803,@0.04211,\
@0.0425311,@0.0425311,@0.0429565,@0.0433860,@0.0438199,@0.0442581,\
@0.0447007,@0.0451477,@0.0460551,@0.0465157,@0.0469808,@0.0474506,\
@0.0479252,@0.0484044,@0.0488884,@0.0493773,@0.0498711,@0.0503698,\
@0.0508735,@0.0513823,@0.0518961,@0.052415,@0.0529392,@0.0540033,\
@0.0545433,@0.0550887,@0.0556396,@0.056196,@0.056758,@0.0573256,\
@0.0578988,@0.0584778,@0.0590626,@0.0596532,@0.0602497,@0.0608522,\
@0.0614607,@0.0620754,@0.0626961,@0.0633231,@0.0639563,@0.0645959,\
@0.0652418,@0.0658942,@0.0665532,@0.0672187,@0.0678909,@0.0685698,\
@0.0692555,@0.0699481,@0.0706475,@0.0713540,@0.0720676,@0.0720676,\
@0.0727882,@0.0735161,@0.0742513,@0.0749938,@0.0757437,@0.0757437,\
@0.0765012,@0.0772662,@0.0780388,@0.0780388,@0.0788192,@0.0796074,\
@0.0804035,@0.0812075,@0.0820196,@0.0828398,@0.0836682,@0.0845049,\
@0.0845049,@0.0853499,@0.0862034,@0.0870655,@0.0879361,@0.0888155,\
@0.0897036,@0.0906007,@0.0915067,@0.0924217,@0.093346,@0.0942794,\
@0.0952222,@0.0961744,@0.0971362,@0.0981075,@0.0990886,@0.1000795,\
@0.1010803,@0.1020911,@0.103112,@0.1041431,@0.1051846,@0.1062364,\
@0.1072988,@0.1083718,@0.1094555,@0.11055,@0.1116555,@0.1127721,\
@0.1138998,@0.1150388,@0.1161892,@0.1173511,@0.1185246,@0.1197099,\
@0.120907,@0.122116,@0.1233372,@0.1233372,@0.1245706,@0.1270744,\
@0.1283452,@0.1283452]

#pragma mark- flutter方法名
//nfc设备操作
#define callStart @"open_sensor_scan"
#define callActivate @"activate_sensor"
#define callReadInfo @"read_sensor_info"
#define callReadGlucose @"read_sensor_glucose"
#define callClose @"close_sensor_scan"
#define callExecuteNfcCommand @"execute_nfc_command"
#define callNfcScannerPhase @"nfc_scanner_phase"
#define callNfcAuthCommand @"nfc_auth_command"
#define callNfcReadEncryptedBlocks @"nfc_read_encrypted_blocks"
//一键登录操作
#define callGetLoginToken @"get_login_token"
#define callInitAuthSdk @"init_auth_sdk"
#define callQuitLogin @"quit_login_page"


//nfc设备操作
#define noticeDataError @"数据读取错误"
#define nfcMsgStart @"贴近CGM探头读取数据"
#define nfcMsgReading @"正在读取数据，请保持姿势"
#define nfcMsgSuccess @"数据读取成功"
#define errorForStatusFour @"探头已过期，请更换"
#define errorForStatusSix @"探头异常，获取数据失败"

//nfc设备操作
#define errorStart @"1001"//开启扫描失败
#define errorReadCom @"1002"//读取通用信息失败
#define errorActivate @"1003"//激活失败
#define errorReadGlu @"1004"//读取血糖失败
#define errorClose @"1005"//用户关闭 或 超时
#define errorData @"1006"//数据解析错误
//一键登录操作
#define errorGetLoginToken @"2001"//获取一键登录token错误
//关闭一键登录应该不会出错

@interface AppDelegate()<NFCTagReaderSessionDelegate>
@property (nonatomic, strong) FlutterMethodChannel* nfcDateMethodChannel;//接收dart端的指令:_nfcDateMethodChannel setMethodCallHandler
@property (nonatomic, strong) NSString *fluMethodName; // flutter调用的方法
/**跟dart交互数据
 接收数据：_nfcInfoMessageChannel setMessageHandler
 发送数据：_nfcInfoMessageChannel sendMessage
 */
@property (nonatomic, strong) FlutterBasicMessageChannel* nfcInfoMessageChannel;

@property (nonatomic, strong) NFCTagReaderSession *nfcSession;
@property (nonatomic, copy) FlutterResult numberAuthResult;
@property (nonatomic, copy) FlutterResult fluResult; // 保存flutter端的异步回调
@property (nonatomic, strong) id<NFCISO15693Tag> nfcV;
@property (nonatomic, strong) NSData *uid;
@property (nonatomic, assign) int rcdNum;
@property (nonatomic, strong) GlucoseResponse *commModel;
@property (nonatomic, assign) BOOL readDataError;

@property (nonatomic, strong) NSArray<NSNumber *> *calibration; // 对应 private int[]

@property (nonatomic, strong) NSNumber* startReadGluTime;//开始读取的时间（分）
@property (nonatomic, strong) NSNumber* readGluNumber;

@property (nonatomic, assign) NSInteger sensorType; // 1=LibreH, 2=Libre2
@property (nonatomic, copy) NSString *patchInfoHex; // 传感器 patchInfo hex

//一键登录
@property (nonatomic, strong) FlutterMethodChannel* numberMethodChannel;//接收dart端的指令(一键登录):_numberMethodChannel setMethodCallHandler
@property (nonatomic, assign) BOOL isAuthSdkPreInitialized;

@end

@implementation AppDelegate

static AppDelegate *delegate = nil;
+(instancetype)shareDelegate{
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        delegate = (AppDelegate *)[UIApplication sharedApplication].delegate;
    });
    return delegate;
}

-(UIWindow *)rootWindow{
    if (!_rootWindow) {
        _rootWindow = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
        [_rootWindow makeKeyAndVisible];
    }
    return _rootWindow;
}

- (BOOL)application:(UIApplication*)application didFinishLaunchingWithOptions:(NSDictionary*)launchOptions {
//#ifdef DEBUG
//    NSLog(@"buglyDeviceId=====%@",[Bugly buglyDeviceId]);
//#else
    [Bugly startWithAppId:@"3f3c5cb16c"];
//#endif
    [GeneratedPluginRegistrant registerWithRegistry:self];
    // 获取FlutterViewController（确保Storyboard中已正确设置）
    FlutterViewController* controller = (FlutterViewController*)self.window.rootViewController;
    
    [self initNfcDataChannel:controller];
    [self initNfcInfoChannel:controller];
    [ECLogger initChannel:controller];
    [self initNumberChannel:controller];
    //原生蓝牙替代Baby
    [BLEManager initChannel:controller];
    [[BlePlatformChannel alloc] initWithMessenger:controller.binaryMessenger];
    [[CgmSdkBridgeChannel alloc] initWithMessenger:controller.binaryMessenger];
//    [ECBlueToothModel initChannel:controller];
    
    return [super application:application didFinishLaunchingWithOptions:launchOptions];
}

-(void)initNfcDataChannel:(FlutterViewController*)controller{
    
    // MARK: - MethodChannel配置（处理Dart端方法调用）
    _nfcDateMethodChannel = [FlutterMethodChannel
                      methodChannelWithName:methodName
                      binaryMessenger:controller.binaryMessenger];
    
    SCWeakSelf
    [_nfcDateMethodChannel setMethodCallHandler:^(FlutterMethodCall* call, FlutterResult result) {
        weakSelf.fluMethodName = call.method;
        if ([call.method isEqualToString:callStart]) {
            [weakSelf handleStartSensorWithResult:result];
        }
        else if ([call.method isEqualToString:callActivate]) {
            [weakSelf handleActivateSensorWithResult:result];
        }
        else if ([call.method isEqualToString:callReadInfo]) {
            [weakSelf handleReadSensorInfoWithResult:result];
        }
        else if ([call.method isEqualToString:callReadGlucose]) {
            [weakSelf handleReadSensorGlucoseWithCall:call result:result];
        }
        else if ([call.method isEqualToString:callClose]) {
            NSDictionary *arguments = call.arguments;
            BOOL showSuccess = NO;
            BOOL isError = NO;
            NSString *successMessage = nfcMsgSuccess;
            NSString *errorMessage = @"";
            if ([arguments isKindOfClass:[NSDictionary class]]) {
                id showSuccessObj = arguments[@"showSuccess"];
                if ([showSuccessObj respondsToSelector:@selector(boolValue)]) {
                    showSuccess = [showSuccessObj boolValue];
                }
                id isErrorObj = arguments[@"isError"];
                if ([isErrorObj respondsToSelector:@selector(boolValue)]) {
                    isError = [isErrorObj boolValue];
                }
                NSString *msg = arguments[@"successMessage"];
                if ([msg isKindOfClass:[NSString class]] && msg.length > 0) {
                    successMessage = msg;
                }
                NSString *errMsg = arguments[@"errorMessage"];
                if ([errMsg isKindOfClass:[NSString class]] && errMsg.length > 0) {
                    errorMessage = errMsg;
                }
            }
            if (weakSelf.readDataError && !isError) {
                // 已在原生错误路径关闭过会话，避免重复关闭
                return;
            }
            if (isError) {
                weakSelf.readDataError = YES;
                [weakSelf clearSessionWithErrorMsg:errorMessage];
                return;
            }
            if (showSuccess && weakSelf.nfcSession) {
                weakSelf.nfcSession.alertMessage = successMessage;
            }
            [weakSelf clearSessionWithErrorMsg:@""];
        }
        else if ([call.method isEqualToString:callExecuteNfcCommand]) {
            [weakSelf handleExecuteNfcCommandWithCall:call result:result];
        }
        else if ([call.method isEqualToString:callNfcScannerPhase]) {
            [weakSelf handleNfcScannerPhaseWithResult:result];
        }
        else if ([call.method isEqualToString:callNfcAuthCommand]) {
            [weakSelf handleNfcAuthCommandWithCall:call result:result];
        }
        else if ([call.method isEqualToString:callNfcReadEncryptedBlocks]) {
            [weakSelf handleNfcReadEncryptedBlocksWithResult:result];
        }
        // 未实现的方法
        else {
            result(FlutterMethodNotImplemented);
        }
    }];
}

-(void)initNfcInfoChannel:(FlutterViewController*)controller{
    
    // MARK: - BasicMessageChannel配置（处理字符串消息）
    _nfcInfoMessageChannel = [FlutterBasicMessageChannel
                            messageChannelWithName:msgName
                            binaryMessenger:controller.binaryMessenger
                            codec:[FlutterStringCodec sharedInstance]];
    SCWeakSelf
    [_nfcInfoMessageChannel setMessageHandler:^(id message, FlutterReply reply) {
        // 处理来自Dart端的消息（此处message类型为NSString）
        if ([message isKindOfClass:[NSString class]]) {
            [weakSelf handleNfcDataMessage:message];
            
        }
        // 必须回复空字符串以完成Dart端的Future
        reply(@"");
    }];
}

#pragma mark - NFC MethodChannel Handler Methods

// 处理打开NFC扫描
- (void)handleStartSensorWithResult:(FlutterResult)result {
    [ECLogger log:@"iOS端: open_sensor_scan方法被调用"];
    self.fluResult = result;  // 保存回调
    [self startNfcScanning];
}

// 处理激活NFC传感器
- (void)handleActivateSensorWithResult:(FlutterResult)result {
    [ECLogger log:[NSString stringWithFormat:@"iOS端: activate_sensor方法被调用, sensorType=%ld", (long)self.sensorType]];
    self.fluResult = result;
    
    if (self.sensorType == 2) {
        // Libre2: 返回 uid + patchInfo 给 Flutter，由 Flutter 通过 MQTT 让后端计算激活指令
        NSDictionary *rawData = @{
            @"uid": [ByteUtil dataToHexString:self.uid],
            @"patchInfo": self.patchInfoHex ?: @""
        };
        NSDictionary *dataDic = @{
            @"sensorType": @(2),
            @"needRemoteActivation": @(YES),
            @"rawNfcData": rawData
        };
        NSDictionary *dic = @{
            @"status": @"Success",
            @"message": @"Libre2需要远程激活",
            @"data": [ByteUtil dicToStr:dataDic]
        };
        [self dealWithResult:[ByteUtil dicToStr:dic]];
    } else {
        // LibreH: 原有本地激活逻辑
        [self activeNfc];
    }
}

// 执行后端返回的 NFC 激活指令（Libre2 远程激活第二步）
- (void)handleExecuteNfcCommandWithCall:(FlutterMethodCall*)call result:(FlutterResult)result {
    NSDictionary *arguments = call.arguments;
    NSString *commandHex = arguments[@"command"];
    
    [ECLogger log:[NSString stringWithFormat:@"iOS端: execute_nfc_command, command=%@", commandHex]];
    self.fluResult = result;
    
    if (!commandHex || commandHex.length == 0) {
        [self dealWithErrorMsg:@"激活指令为空" errorCode:errorActivate];
        return;
    }
    
    NSData *commandData = [ByteUtil dataFromHexString:commandHex];
    if (!commandData || commandData.length < 2) {
        [self dealWithErrorMsg:@"激活指令无效" errorCode:errorActivate];
        return;
    }
    
    // 第一个字节是 flags，第二个字节是 commandCode，剩余是 data
    const uint8_t *bytes = (const uint8_t *)commandData.bytes;
    NSInteger flags = bytes[0];
    NSInteger commandCode = bytes[1];
    NSData *payload = nil;
    if (commandData.length > 2) {
        payload = [commandData subdataWithRange:NSMakeRange(2, commandData.length - 2)];
    }
    
    [self.nfcV sendRequestWithFlag:flags
                       commandCode:commandCode
                              data:payload
                 completionHandler:^(NFCISO15693ResponseFlag responseFlag, NSData * _Nullable responseData, NSError * _Nullable error) {
        if (error) {
            [self dealWithErrorMsg:error.description errorCode:errorActivate];
            return;
        }
        
        NSDictionary *dataDic = @{
            @"activeResult": @(1),
            @"sensorType": @(2)
        };
        NSDictionary *dic = @{
            @"status": @"Success",
            @"message": @"激活成功",
            @"data": [ByteUtil dicToStr:dataDic]
        };
        NSLog(@"Libre2 activation response (flag: %lu): %@", (unsigned long)responseFlag, responseData);
        [self dealWithResult:[ByteUtil dicToStr:dic]];
    }];
}

#pragma mark - Libre2 多轮认证 NFC 方法

// Libre2 多轮路径每条 NFC 命令的最大重试次数（对齐 Android AlgNfcV.nfcTransTimes 的 retries）。
// 单次抖动不终止整条多轮流程，只有全部重试仍失败才视为真正失败。
#define LIBRE2_NFC_RETRY_MAX 4
// 每次重试之间的退避时延（秒），在 main queue 上通过 dispatch_after 调度，不阻塞线程。
#define LIBRE2_NFC_RETRY_DELAY 0.1

// Libre2 多轮路径专用 NFC 请求封装：
// - 失败（IO 错误 / responseFlag bit0=1 / 空响应）自动重试
// - 重试期间 NFC 会话保持打开，不调用 invalidateSession
// - 全部重试仍失败时 completion 传 nil，由调用方决定后续（通常走 dealWithErrorMsg 关会话）
- (void)sendLibre2NfcRequestWithFlag:(NSInteger)flags
                         commandCode:(NSInteger)commandCode
                                data:(NSData *)data
                          retryCount:(NSInteger)retryCount
                              logTag:(NSString *)logTag
                          completion:(void(^)(NSData * _Nullable responseData))completion {
    if (!self.nfcV) {
        [ECLogger log:[NSString stringWithFormat:@"%@: NFC 会话已失效", logTag]];
        completion(nil);
        return;
    }
    __weak typeof(self) weakSelf = self;
    [self.nfcV sendRequestWithFlag:flags
                       commandCode:commandCode
                              data:data
                 completionHandler:^(NFCISO15693ResponseFlag responseFlag, NSData *responseData, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            completion(nil);
            return;
        }
        BOOL good = (!error && responseData.length > 0 && (responseFlag & 1) == 0);
        if (good) {
            if (strongSelf.nfcSession) {
                strongSelf.nfcSession.alertMessage = nfcMsgReading;
            }
            completion(responseData);
            return;
        }
        if (retryCount <= 0) {
            [ECLogger log:[NSString stringWithFormat:@"%@ 重试耗尽 flag=0x%02lx len=%lu err=%@",
                           logTag, (unsigned long)responseFlag,
                           (unsigned long)responseData.length, error]];
            completion(nil);
            return;
        }
        [ECLogger log:[NSString stringWithFormat:@"%@ 失败待重试 剩余=%ld flag=0x%02lx len=%lu err=%@",
                       logTag, (long)(retryCount - 1),
                       (unsigned long)responseFlag, (unsigned long)responseData.length, error]];
        dispatch_time_t delay = dispatch_time(DISPATCH_TIME_NOW, (int64_t)(LIBRE2_NFC_RETRY_DELAY * NSEC_PER_SEC));
        dispatch_after(delay, dispatch_get_main_queue(), ^{
            [strongSelf sendLibre2NfcRequestWithFlag:flags
                                         commandCode:commandCode
                                                data:data
                                          retryCount:retryCount - 1
                                              logTag:logTag
                                          completion:completion];
        });
    }];
}

// scanner1 + scanner2：获取 numb 和 challenge payload（对应 Gen2.scanner1 + scanner2）
- (void)handleNfcScannerPhaseWithResult:(FlutterResult)result {
    [ECLogger log:@"iOS端: nfc_scanner_phase 被调用"];
    self.fluResult = result;

    if (!self.nfcV || !self.uid || self.uid.length < 7) {
        [self dealWithErrorMsg:@"NFC会话无效" errorCode:errorReadGlu];
        return;
    }

    const uint8_t *uidBytes = (const uint8_t *)self.uid.bytes;
    uint8_t always7 = uidBytes[6];

    // scanner1: {0x02, 0xA1, uid[6], 0x22} → 获取 numb
    uint8_t scanner1Data[] = {always7, 0x22};
    [self sendLibre2NfcRequestWithFlag:0x02
                           commandCode:0xA1
                                  data:[NSData dataWithBytes:scanner1Data length:2]
                            retryCount:LIBRE2_NFC_RETRY_MAX
                                logTag:@"scanner1"
                            completion:^(NSData *responseData) {
        if (!responseData || responseData.length < 4) {
            [ECLogger log:[NSString stringWithFormat:@"scanner1 最终失败 len=%lu", (unsigned long)responseData.length]];
            [self dealWithErrorMsg:@"scanner1失败" errorCode:errorReadGlu];
            return;
        }

        const uint8_t *bytes1 = (const uint8_t *)responseData.bytes;
        int numb = (bytes1[2] | (bytes1[3] << 8)) & 0xFFFF;

        // scanner2: {0x02, 0xA1, uid[6], 0x20} → 获取 challenge payload
        uint8_t scanner2Data[] = {always7, 0x20};
        [self sendLibre2NfcRequestWithFlag:0x02
                               commandCode:0xA1
                                      data:[NSData dataWithBytes:scanner2Data length:2]
                                retryCount:LIBRE2_NFC_RETRY_MAX
                                    logTag:@"scanner2"
                                completion:^(NSData *responseData2) {
            if (!responseData2 || responseData2.length == 0) {
                [self dealWithErrorMsg:@"scanner2失败" errorCode:errorReadGlu];
                return;
            }
            if (responseData2.length < 20) {
                [ECLogger log:[NSString stringWithFormat:@"scanner2 响应偏短 len=%lu（预期≥20）",
                               (unsigned long)responseData2.length]];
            }

            // iOS responseData 不含 flag 字节，等同于 Android transceive 结果去掉首字节
            NSString *payloadHex = [ByteUtil dataToHexString:responseData2];

            NSDictionary *dataDic = @{
                @"numb": @(numb),
                @"payload": payloadHex
            };
            NSDictionary *dic = @{
                @"status": @"Success",
                @"message": @"scanner完成",
                @"data": [ByteUtil dicToStr:dataDic]
            };
            [self dealWithResult:[ByteUtil dicToStr:dic]];
        }];
    }];
}

// 发送 NFC 认证指令（outAr），返回原始响应数据（对应 nfcTransTimes(nfc, outAr)）
- (void)handleNfcAuthCommandWithCall:(FlutterMethodCall*)call result:(FlutterResult)result {
    NSDictionary *arguments = call.arguments;
    NSString *commandHex = arguments[@"command"];

    [ECLogger log:[NSString stringWithFormat:@"iOS端: nfc_auth_command, command=%@", commandHex]];
    self.fluResult = result;

    if (!commandHex || commandHex.length == 0) {
        [self dealWithErrorMsg:@"认证指令为空" errorCode:errorReadGlu];
        return;
    }

    NSData *commandData = [ByteUtil dataFromHexString:commandHex];
    if (!commandData || commandData.length < 2) {
        [self dealWithErrorMsg:@"认证指令无效" errorCode:errorReadGlu];
        return;
    }

    const uint8_t *bytes = (const uint8_t *)commandData.bytes;
    NSInteger flags = bytes[0];
    NSInteger commandCode = bytes[1];
    NSData *payload = nil;
    if (commandData.length > 2) {
        payload = [commandData subdataWithRange:NSMakeRange(2, commandData.length - 2)];
    }

    [self sendLibre2NfcRequestWithFlag:flags
                           commandCode:commandCode
                                  data:payload
                            retryCount:LIBRE2_NFC_RETRY_MAX
                                logTag:@"auth_command"
                            completion:^(NSData *responseData) {
        if (!responseData) {
            [self dealWithErrorMsg:@"NFC认证失败" errorCode:errorReadGlu];
            return;
        }

        NSDictionary *dataDic = @{
            @"responseData": [ByteUtil dataToHexString:responseData]
        };
        NSDictionary *dic = @{
            @"status": @"Success",
            @"message": @"认证成功",
            @"data": [ByteUtil dicToStr:dataDic]
        };
        [self dealWithResult:[ByteUtil dicToStr:dic]];
    }];
}

// 读取 43 个加密数据块（对应 Gen2.readScanEnd 中的 NFC 读取部分）
- (void)handleNfcReadEncryptedBlocksWithResult:(FlutterResult)result {
    [ECLogger log:@"iOS端: nfc_read_encrypted_blocks 被调用"];
    self.fluResult = result;

    if (!self.nfcV) {
        [self dealWithErrorMsg:@"NFC会话无效" errorCode:errorReadGlu];
        return;
    }

    int startInBlocks = 0;
    int blocks = 43;
    int lenWholeBlocks = blocks * 8;

    NSMutableData *buf = [NSMutableData dataWithLength:lenWholeBlocks];

    [self readEncryptedBlocksRecursive:buf
                                  iter:0
                                blocks:blocks
                         startInBlocks:startInBlocks
                                 uitit:0
                            completion:^(BOOL success) {
        if (!success) {
            [self dealWithErrorMsg:@"读取加密数据块失败" errorCode:errorReadGlu];
            return;
        }

        NSDictionary *dataDic = @{
            @"buf": [ByteUtil dataToHexString:buf],
            @"startInBlocks": @(startInBlocks),
            @"blocks": @(blocks),
            @"startBlock": @(0),
            @"totLen": @(344)
        };
        NSDictionary *dic = @{
            @"status": @"Success",
            @"message": @"读取成功",
            @"data": [ByteUtil dicToStr:dataDic]
        };
        self.nfcSession.alertMessage = nfcMsgReading;
        [self dealWithResult:[ByteUtil dicToStr:dic]];
    }];
}

// 递归读取加密块：每次读最多 3 个块，对应 Gen2.readScanEnd 的循环
// 每个块级 NFC 指令独立重试，任何一个块最终失败才整体失败
- (void)readEncryptedBlocksRecursive:(NSMutableData *)buf
                                iter:(int)iter
                              blocks:(int)blocks
                       startInBlocks:(int)startInBlocks
                               uitit:(int)uitit
                          completion:(void(^)(BOOL success))completion {
    if (iter >= blocks) {
        completion(YES);
        return;
    }

    int curBlock = startInBlocks + iter;
    int minCount = MIN(3, blocks - iter);

    // 命令: {0x02, 0xA1, 0x07, 0x21, curBlock, count-1}
    uint8_t cmdData[] = {0x07, 0x21, (uint8_t)curBlock, (uint8_t)(minCount - 1)};
    NSString *logTag = [NSString stringWithFormat:@"read_enc_block_%d", curBlock];

    [self sendLibre2NfcRequestWithFlag:0x02
                           commandCode:0xA1
                                  data:[NSData dataWithBytes:cmdData length:4]
                            retryCount:LIBRE2_NFC_RETRY_MAX
                                logTag:logTag
                            completion:^(NSData *responseData) {
        // 预期长度：(minCount + 1) * 8（含 1 个 header 块 + minCount 个数据块，iOS 已剥去 flag 字节）
        NSUInteger expectLen = (NSUInteger)(minCount + 1) * 8;
        if (!responseData || responseData.length < expectLen) {
            [ECLogger log:[NSString stringWithFormat:@"%@ 最终失败 len=%lu 预期≥%lu",
                           logTag, (unsigned long)responseData.length, (unsigned long)expectLen]];
            completion(NO);
            return;
        }

        // 跳过首个 8 字节 header 块，取后续实际数据
        int takeLen = (int)responseData.length - 8;
        const uint8_t *respBytes = (const uint8_t *)responseData.bytes;
        [buf replaceBytesInRange:NSMakeRange(uitit, takeLen) withBytes:respBytes + 8];

        [self readEncryptedBlocksRecursive:buf
                                      iter:iter + minCount
                                    blocks:blocks
                             startInBlocks:startInBlocks
                                     uitit:uitit + takeLen
                                completion:completion];
    }];
}

// 处理读取传感器信息
- (void)handleReadSensorInfoWithResult:(FlutterResult)result {
    [ECLogger log:@"iOS端: read_sensor_info方法被调用"];
    self.fluResult = result;  // 保存回调
    [self readCommonInfoWithResultCallback:^(GlucoseResponse *responseModel,int rcdNum) {
        [self dealWithResult:[responseModel toJSONString]];
    }];
}

// 处理读取血糖数据
- (void)handleReadSensorGlucoseWithCall:(FlutterMethodCall*)call result:(FlutterResult)result {
    NSDictionary* arguments = call.arguments;
    self.startReadGluTime = arguments[@"offsetTime"];
    self.readGluNumber = arguments[@"number"];
    
    NSLog(@"iOS端: read_sensor_glucose被调用，sensorType=%ld, offsetTime=%@, number=%@", (long)self.sensorType, self.startReadGluTime, self.readGluNumber);
    self.fluResult = result;
    
    if (self.sensorType == 2) {
        // Libre2: 数据已加密，通知 Flutter 启动多轮 NFC+MQTT 认证解密流程
        self.commModel.data.rawNfcData = @{
            @"uid": [ByteUtil dataToHexString:self.uid],
            @"patchInfo": self.patchInfoHex ?: @"",
            @"needMultiRound": @(YES)
        };
        self.commModel.data.sensorType = 2;
        self.commModel.message = @"Libre2需要多轮认证";
        [self dealWithResult:[self.commModel toJSONString]];
    } else {
        // LibreH: 原有逻辑
        [self readAllRecordWithRecordNum:self.rcdNum resultCallback:^(NSArray<RealTimeGlucose *> *historicGlucose) {
            self.nfcSession.alertMessage = nfcMsgSuccess;
            if (historicGlucose.count>1) {
                [self cgmResultData:historicGlucose];
            }
            
            self.commModel.data.historicGlucose = historicGlucose;
            self.commModel.message = [self.commModel.message stringByAppendingString:@"==血糖数据"];
            [self dealWithResult:[self.commModel toJSONString]];
        }];
    }
}

#pragma mark - cgm优化数据
-(void)cgmResultData:(NSArray<RealTimeGlucose *>*)historicGlucose{
    
    // 初始化算法
    if ([cgmPostProcAlgo initAlgorithm]) {
        NSLog(@"算法初始化成功");
         
        // 循环处理所有已产生数据点
        for (int i = 0; i < historicGlucose.count; i++) {
            RealTimeGlucose* tmpModel = historicGlucose[i];
//            NSLog(@"处理前的值===%d===%f",i,tmpModel.value);
            if (tmpModel.value==0) {
                tmpModel.value = [self getNotZeroValue:i arr:historicGlucose];
            }
            tmpModel.value = [self dealWithValue:[cgmPostProcAlgo dataProcess:tmpModel.value]];
//            NSLog(@"处理后的值===%d===%f",i,tmpModel.value);
            
        }
        
        // 反初始化
        [cgmPostProcAlgo uninitAlgorithm];
    } else {
        NSLog(@"算法初始化失败");
    }
    
}

-(double)getNotZeroValue:(int)index arr:(NSArray<RealTimeGlucose *>*)historicGlucose{
    double result = 0;
    double preNotZero = [self getPreNotZeroValue:index arr:historicGlucose];
    double nextNotZero = [self getNextNotZeroValue:index arr:historicGlucose];
    if (preNotZero==0 && nextNotZero != 0) {
        result = nextNotZero;
    }else if (preNotZero!=0 && nextNotZero == 0) {
        result = preNotZero;
    }else if (preNotZero==nextNotZero) {
        result = preNotZero;
    }else{
        // 获取两个double值的较大值
        double max = fmax(preNotZero, nextNotZero);
        // 获取两个double值的较小值
        double min = fmin(preNotZero, nextNotZero);

        double random = (double)rand() / RAND_MAX;
        result = min + random * (max - min);
    }
    
    return result;
}

-(double)getPreNotZeroValue:(int)index arr:(NSArray<RealTimeGlucose *>*)historicGlucose{
    if (index==0) {
        return 0;
    }
    double result = historicGlucose[index-1].value;
    if (result==0) {
        return [self getPreNotZeroValue:index arr:historicGlucose];
    }
    return result;
}

-(double)getNextNotZeroValue:(int)index arr:(NSArray<RealTimeGlucose *>*)historicGlucose{
    if (index==historicGlucose.count-1) {
        return 0;
    }
    double result = historicGlucose[index+1].value;
    if (result==0) {
        return [self getNextNotZeroValue:index arr:historicGlucose];
    }
    return result;
    
}

-(double)dealWithValue:(double)original{
    return round(original * 10.0) / 10.0;
}

#pragma mark - BasicMessageChannel Handler Method

// 处理来自Dart的NFC数据消息
- (void)handleNfcDataMessage:(NSString*)message {
    NSLog(@"iOS端: 收到BasicMessageChannel或logMessageChannel消息 - %@", message);
}

#pragma mark - NFC核心逻辑
- (void)startNfcScanning {
    if (![NFCNDEFReaderSession readingAvailable]) {
        [self dealWithErrorMsg:@"设备不支持NFC"];
        return;
    }
    self.readDataError = NO;
    self.nfcSession = [[NFCTagReaderSession alloc]
                       initWithPollingOption:NFCPollingISO15693
                       delegate:self
                       queue:dispatch_get_main_queue()];
    self.nfcSession.alertMessage = nfcMsgStart;
    [self.nfcSession beginSession]; // 开始扫描
    
}

#pragma mark - NFCTagReaderSessionDelegate
-(void)tagReaderSessionDidBecomeActive:(NFCTagReaderSession *)session{
    
}
-(void)impact{
//    UIImpactFeedbackGenerator*impactLight = [[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleHeavy];
//    [impactLight prepare];
//    [impactLight impactOccurred];
}
- (void)tagReaderSession:(NFCTagReaderSession *)session didDetectTags:(NSArray<__kindof id<NFCTag>> *)tags {
    
    [self impact];
    
    id<NFCTag> tag = [tags firstObject];
    if (tag.type != NFCTagTypeISO15693) return;
    self.nfcV = [tag asNFCISO15693Tag];
    self.nfcSession.alertMessage = nfcMsgReading;
    
    [self.nfcSession connectToTag:tag completionHandler:^(NSError * _Nullable error) {
        if (error) {
            [self dealWithErrorMsg:error.description];
            return;
        }
        [self.nfcV getSystemInfoAndUIDWithRequestFlag:NFCISO15693RequestFlagHighDataRate completionHandler:^(NSData * _Nullable uid, NSInteger dsfid, NSInteger afi, NSInteger blockSize, NSInteger totalBlocks, NSInteger icReference, NSError * _Nullable error) {
            if (error) {
                [self dealWithErrorMsg:error.description];
                return;
            }
#define MAX_BLOCKS_PER_READ 32  // 单次最多读取32块（128字节）
            
            NSLog(@"dsfid:%ld====afi:%ld====blockSize:%ld====totalBlocks:%ld====uid:%@",dsfid,afi,blockSize,totalBlocks,uid);
            
            self.uid = uid;
            //开始扫描，通过nfcInfoMessageChannel发消息给flutter
            [self readCommonInfoWithResultCallback:^(GlucoseResponse *responseModel,int rcdNum) {
                [self.nfcInfoMessageChannel sendMessage:[responseModel toJSONString] reply:^(id reply) {
                    [ECLogger log:@"nfcInfoMessageChannel收到Flutter回复: ready"];
                    
                    if ([reply isKindOfClass:[NSString class]]) {
                        NSLog(@"nfcInfoMessageChannel收到Flutter回复: %@", reply);
                    }
                }];
            }];
            
        }];
        
    }];
}

- (void)tagReaderSession:(nonnull NFCTagReaderSession *)session didInvalidateWithError:(nonnull NSError *)error {
    [self dealWithErrorMsg:error.description errorCode:errorClose];
}


#pragma mark - 读取通用数据

-(void)readCommonInfoWithResultCallback:(void(^)(GlucoseResponse *responseModel,int rcdNum))completionHandler{
    // 先读 patchInfo 判断传感器类型
    [self readPatchInfoCompletion:^(NSString *patchInfoHex, NSError *snError) {
        if (!patchInfoHex) {
            [self dealWithErrorMsg:@"读取patchInfo失败" errorCode:errorReadCom];
            return;
        }
        self.patchInfoHex = patchInfoHex;
        NSString *snStr = [self decodeSnWithPatchInfo:patchInfoHex];

        ECLibreSensorKind sensorKind = [self sensorKindFromPatchInfoHex:patchInfoHex];
        if (sensorKind != ECLibreSensorKindLibre2 && sensorKind != ECLibreSensorKindLibreH) {
            GlucoseData *resData = [GlucoseData new];
            resData.sensorTime = 0;
            resData.serialNumber = snStr ?: @"";
            resData.startTime = 0;
            resData.status = 0;
            resData.sensorType = -1;
            resData.historicGlucose = @[];

            GlucoseResponse *resModel = [GlucoseResponse new];
            resModel.data = resData;
            resModel.message = @"传感器不兼容";
            resModel.status = @"Success";

            self.readDataError = NO;
            completionHandler(resModel, 0);
            return;
        }

        BOOL isLibre2 = (sensorKind == ECLibreSensorKindLibre2);
        self.sensorType = isLibre2 ? 2 : 1;
        [ECLogger log:[NSString stringWithFormat:@"传感器类型: %@, SN: %@",
                       [self sensorKindName:sensorKind], snStr]];

        if (isLibre2) {
            [self readCommonInfoLibre2WithSN:snStr completionHandler:completionHandler];
        } else {
            [self readCommonInfoLibreHWithSN:snStr completionHandler:completionHandler];
        }
    }];
}

#pragma mark - Libre2 读取通用信息
// Libre2 的 344 字节原始数据是加密密文，本地无法解密：
//   - 标准 READ_MULTI (0xB3) 读到的是密文，对 Flutter 多轮流程完全无用
//   - 真实血糖/状态由 Flutter 走 MQTT 多轮：getinfogen → abbottinit → scanner → v1v2addCommand
//     → auth → v1check → {0xA1,0x21} 读取 43 个加密块 → V2 解密
// 因此此处不再预读 43 块，只回传 uid + patchInfo，把 NFC 会话时间留给后面真正需要的加密块读取。
-(void)readCommonInfoLibre2WithSN:(NSString *)snStr completionHandler:(void(^)(GlucoseResponse *responseModel,int rcdNum))completionHandler{
    [ECLogger log:@"Libre2 cgmState=UNKNOWN(encrypted), skip eager 43-block read; 由 Flutter 多轮流程解密"];

    GlucoseData *resData = [GlucoseData new];
    resData.sensorTime = 0;
    resData.serialNumber = snStr;
    resData.startTime = 0;
    resData.status = 0; // UNKNOWN，真实状态由 so_pre_dev 侧 decodeCgmState 返回
    resData.sensorType = 2;
    resData.historicGlucose = @[];
    resData.rawNfcData = @{
        @"uid": [ByteUtil dataToHexString:self.uid],
        @"patchInfo": self.patchInfoHex ?: @""
    };

    GlucoseResponse *resModel = [GlucoseResponse new];
    resModel.data = resData;
    resModel.message = @"获取信息成功";
    resModel.status = @"Success";

    self.commModel = resModel;
    self.rcdNum = 0;

    // Libre2 加密数据状态不可靠，不做 readDataError 判断，保持 NFC 会话供后续多轮流程使用
    self.readDataError = NO;

    completionHandler(resModel, 0);
}

#pragma mark - LibreH 读取通用信息（原有逻辑）
-(void)readCommonInfoLibreHWithSN:(NSString *)snStr completionHandler:(void(^)(GlucoseResponse *responseModel,int rcdNum))completionHandler{
    [self readBlockDataStartBlk:0 readNum:22 resultCallback:^(NSMutableData *fullData) {
        const unsigned char *bytes = (const unsigned char *)fullData.bytes;
        int cgmState = bytes[4];
        
        int startTime = 60 * [ByteUtil unsignedBytesToIntB0:bytes[39] b1:bytes[38] b2:bytes[37]]+BASE_TIME;
        NSString* activeTime = [self toTargetFormat:startTime format:@"yyyy-MM-dd HH:mm:ss"];
        NSLog(@"activeTime=%d===%@",startTime,activeTime);
        
        int sensorTime = [ByteUtil unsignedBytesToIntB0:bytes[74] b1:bytes[75]];
        NSLog(@"runTime=%d",sensorTime);
        
        int rcdNum = [ByteUtil unsignedBytesToIntB0:bytes[78] b1:bytes[79]]+1;
        NSLog(@"records num=%d",rcdNum);
        if (rcdNum<=1344) {
            [self decodeCalibration:fullData];
        }else{
            [self dealWithErrorMsg:noticeDataError errorCode:errorData];
            return;
        }
        
        GlucoseData* resData = [GlucoseData new];
        resData.sensorTime = sensorTime;
        resData.serialNumber = snStr;
        resData.startTime = startTime;
        resData.status = cgmState;
        resData.sensorType = 1;
        resData.historicGlucose = @[];
        
        GlucoseResponse* resModel = [GlucoseResponse new];
        resModel.data = resData;
        resModel.message = @"获取信息成功";
        resModel.status = @"Success";
        
        void (^dataCallback)(void) = ^{
            self.commModel = resModel;
            self.rcdNum = rcdNum;
            NSInteger deviceStatus = self.commModel.data.status;
            self.readDataError = deviceStatus>5 || deviceStatus==4;
            
            completionHandler(self.commModel,rcdNum);
            
            if (self.readDataError) {
                if (deviceStatus==4) {
                    [self clearSessionWithErrorMsg:errorForStatusFour];
                }else if(deviceStatus==6){
                    [self clearSessionWithErrorMsg:errorForStatusSix];
                }else{
                    [self dealWithErrorMsg:noticeDataError errorCode:errorData];
                }
            }
        };
        
        int realGluIndex = [ByteUtil unsignedBytesToIntB0:bytes[76] b1:bytes[77]];
        NSLog(@"last realTimeGlu index=%d",realGluIndex);
        
        [self decodeRealTimeRecord:fullData runTimeMin:sensorTime index:realGluIndex resultCallback:^(RealTimeGlucose *realTimeGlucose) {
            resModel.data.realTimeGlucose = realTimeGlucose;
            dataCallback();
        } failCallback:dataCallback];
        
    }];
}

- (void)decodeRealTimeRecord:(NSData *)commData 
                  runTimeMin:(int)runTimeMin
                       index:(int)index
              resultCallback:(void(^)(RealTimeGlucose* realTimeGlucose))completionHandler
                failCallback:(void(^)(void))failHandler{
    NSMutableArray *recordArr = [NSMutableArray arrayWithCapacity:16];
    const Byte *bytes = [commData bytes];
    
    for (int i = 0; i < 16; i++) {
        NSData *subData = [NSData dataWithBytes:bytes + 80 + i * 6 length:6];
        [recordArr addObject:subData];
    }
    
    [self nfcCgmParseWithData:recordArr[index] index:index glucoseId:runTimeMin resultCallback:^(RealTimeGlucose *realTimeGlucose) {
        completionHandler(realTimeGlucose);
    } failCallback:failHandler];
    
}


-(NSString*)changeDicToJsonstr:(NSDictionary*)responseDict{
    NSString *jsonString = @"";
    // 转换为JSON数据
    NSError *error;
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:responseDict
                                                       options:NSJSONWritingPrettyPrinted
                                                         error:&error];
    
    if (!error && jsonData) {
        jsonString = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
        NSLog(@"生成的JSON字符串:\n%@", jsonString);
    }
    return jsonString;
}

- (void)readPatchInfoCompletion:(void (^)(NSString *patchInfoHex, NSError *error))completion {
    // 定义 ISO15693 自定义命令
    // 自定义命令 0xA1 是 Android 下很多 FreeStyle Libre 血糖仪使用的读取 patch info 命令
    // 如果你确认具体命令不同，请替换以下指令
    uint8_t flags = 0x02;  // addressed + high data rate
    uint8_t commandCode = 0xA1;  // 自定义命令码
    uint8_t payload[] = {0x07};  // 参数

    [self.nfcV sendRequestWithFlag:flags  // 标志
                 commandCode:commandCode  // 命令码（读patch的自定义命令）
                        data:[NSData dataWithBytes:payload length:1]   // 无附加参数
           completionHandler:^(NFCISO15693ResponseFlag responseFlag, NSData * _Nullable responseData, NSError * _Nullable error) {
        if (error || responseData.length < 2) {
            completion(nil, error ?: [NSError errorWithDomain:@"nfc" code:-1 userInfo:@{NSLocalizedDescriptionKey: @"响应数据无效"}]);
            [self dealWithErrorMsg:error.description];
            return;
        }

        // 转换为 hex 字符串
        const unsigned char *bytes = responseData.bytes;
        NSMutableString *hexStr = [NSMutableString string];
        for (NSInteger i = 0; i < responseData.length; i++) {
            [hexStr appendFormat:@"%02X", bytes[i]];
        }

        NSLog(@"patch info = %@", hexStr);
        completion(hexStr, nil);
    }];
}


- (NSString *)decodeSnWithPatchInfo:(NSString *)patchInfo {
    if (self.uid.length < 2) return nil;
    NSString *patchInfoUpper = [patchInfo.uppercaseString ?: @"" uppercaseString];

    // 去掉后两个字节
    NSData *snRaw = [self.uid subdataWithRange:NSMakeRange(0, self.uid.length - 2)];

    // 反转字节顺序
    NSMutableData *reversedData = [NSMutableData dataWithCapacity:snRaw.length];
    const uint8_t *bytes = snRaw.bytes;
    for (NSInteger i = snRaw.length - 1; i >= 0; i--) {
        uint8_t b = bytes[i];
        [reversedData appendBytes:&b length:1];
    }

    // 转为二进制字符串
    NSMutableString *binaryStr = [NSMutableString stringWithString:[ByteUtil bytesToBinaryStr:reversedData]];
    [binaryStr appendString:@"00"]; // 补足 50 bits

    // 序号前缀
    NSMutableString *sn = [NSMutableString string];

    ECLibreSensorKind sensorKind = [self sensorKindFromPatchInfoHex:patchInfoUpper];
    switch (sensorKind) {
        case ECLibreSensorKindLibre1:
            [sn appendString:@"0"];
            break;
        case ECLibreSensorKindLibreH:
            [sn appendString:@"1"];
            break;
        case ECLibreSensorKindLibre1New:
            [sn appendString:@"2"];
            break;
        case ECLibreSensorKindLibre2:
            [sn appendString:@"3"];
            break;
        case ECLibreSensorKindLibre2Gen2:
            [sn appendString:@"5"];
            break;
        default:
            [sn appendString:@"0"];
            break;
    }

    // 按每5位分组
    NSUInteger len = binaryStr.length;
    for (NSInteger i = 0; i < len; i += 5) {
        NSString *bitGroup = [binaryStr substringWithRange:NSMakeRange(i, MIN(5, len - i))];
        NSInteger index = strtol([bitGroup UTF8String], NULL, 2);
        if (index < DIGIT_ALPHABET.count) {
            unichar c = [DIGIT_ALPHABET[index] characterAtIndex:0];
            [sn appendFormat:@"%C", c];
        }
    }

    NSLog(@"SN = %@", sn);
    return sn;
}


#pragma mark - 读取血糖数据
- (void)readAllRecordWithRecordNum:(int)recordNum resultCallback:(void(^)(NSMutableArray<RealTimeGlucose *>* historicGlucose))completionHandler{
    // 计算需要读取的块数
    
    if (recordNum>1344) {//安全代码
        recordNum = 1344;
    }
    
    int startTime = [self.startReadGluTime intValue];
    int recNum = [self.readGluNumber intValue];
    int startBlk = 22;
    int blkNum = (recordNum * 6 + 5) / 8;
    int startRcdIndex = 0;
    NSLog(@"read record, startTime=%lu, recNum=%ld, recordNum=%d, blkNum=%d", (unsigned long)startTime, (long)recNum,recordNum,blkNum);
    
    
    
    
    //时间处理为blockIndex
    //血糖记录是每15分钟一条，所以此处需要将开始记录时间处理
    if (startTime % 15 != 0) {
        startTime = startTime + (15 - (startTime % 15));
    }
    //计算起始记录的序号
    startRcdIndex = startTime / 15 - 1;
    //计算首条记录在NFC存储中所占的数据块位置序号
    int startBlkIndex = startRcdIndex * 6 / 8;
    //计算起始数据记录字节偏移
    int startRcdOffset = (startRcdIndex * 6) % 8;
    //计算结束记录在NFC存储中所占的数据库位置序号
    int endBleIndex = (startRcdIndex * 6 + startRcdOffset + recNum * 6 + 5) / 8;
    
    //读取记录
    startBlk = startBlkIndex+22;
    //计算需要读取的数据块数量
    if (recNum>0) {
        blkNum = endBleIndex - startBlkIndex;
    }else{
        blkNum = blkNum-startBlkIndex;
        if (blkNum<0) {
            blkNum = 0;
        }
    }
    NSLog(@"read final startTime=%ld,startBlk=%ld, blkNum=%ld, startRcdOffset=%ld", (long)startTime,(long)startBlk, (long)blkNum, (long)startRcdOffset);
    
    
    
    
    
    // 读取块数据
    SCWeakSelf
    [self readBlockDataStartBlk:startBlk readNum:blkNum resultCallback:^(NSMutableData *records) {
        
        if (blkNum>0) {
            NSLog(@"血糖数据====>1===%d===%lu===%@",startRcdOffset,(unsigned long)records.length,[ByteUtil dataToHexString:records]);
            @try {
                records = [NSMutableData dataWithData:[records subdataWithRange:NSMakeRange(startRcdOffset, records.length-startRcdOffset)]];
            } @catch (NSException *exception) {
                [self dealWithErrorMsg:exception.reason errorCode:errorData];
                return;
            }
        }
        
        NSLog(@"血糖数据====>2===%@",[ByteUtil dataToHexString:records]);
        NSMutableArray* resHistoricGlucose = [NSMutableArray new];
        int rcdArrLength = (int)(records.length + 5) / 6;
        NSLog(@"records bytes length=%lu, rcdArrLength=%d", (unsigned long)records.length, rcdArrLength);
        if (rcdArrLength<=0) {
            completionHandler(resHistoricGlucose);
            return;
        }
        NSLog(@"血糖数据====>3====%lu, rcdArrLength=%d", (unsigned long)records.length, rcdArrLength);
        
        NSInteger indexTable = self.calibration[1].intValue - 1;
        if (indexTable>=TABLE_A.count) {
            NSLog(@"nfcCgmParseWithData====%ld",indexTable);
            [self dealWithErrorMsg:noticeDataError errorCode:errorData];
            return;
        }
        
        // 解析记录数据
        for (int i = 0; i < rcdArrLength; i++) {
            if (i * 6 + 6 >= records.length) {
                completionHandler(resHistoricGlucose);
                break;
            }
            
            NSData *recordData = [records subdataWithRange:NSMakeRange(i*6,6)];
            [weakSelf nfcCgmParseWithData:recordData index:i glucoseId:(startTime + i * 15) resultCallback:^(RealTimeGlucose *realTimeGlucose) {
                [resHistoricGlucose addObject:realTimeGlucose];
            }];
        }
    }];
}

- (void)nfcCgmParseWithData:(NSData *)bytes
                      index:(NSInteger)index
                  glucoseId:(NSInteger)glucoseId
             resultCallback:(void(^)(RealTimeGlucose* realTimeGlucose))completionHandler{
    [self nfcCgmParseWithData:bytes index:index glucoseId:glucoseId resultCallback:completionHandler failCallback:nil];
}
// 血糖记录解析计算
- (void)nfcCgmParseWithData:(NSData *)bytes
                      index:(NSInteger)index
                  glucoseId:(NSInteger)glucoseId
             resultCallback:(void(^)(RealTimeGlucose* realTimeGlucose))completionHandler
             failCallback:(void(^)(void))failHandler{
    
    @try {
        
        // 读取原始ADC值（14位）
        int rawValue = [self readBitsFromData:bytes byteOffset:0 bitOffset:0 bitLength:14] & 0x1FFF;
        
        // 错误标志（1位）
        int errorCode = [self readBitsFromData:bytes byteOffset:0 bitOffset:25 bitLength:1];
        
        // 温度采样值1（12位）并乘以4
        int rawTemp1 = [self readBitsFromData:bytes byteOffset:0 bitOffset:26 bitLength:12] * 4;
        
        // 温度采样值2（9位）并乘以4
        int rawTemp2 = [self readBitsFromData:bytes byteOffset:0 bitOffset:38 bitLength:9] * 4;
        
        // 温度符号标志（1位）
        int rawTemp2Flag = [self readBitsFromData:bytes byteOffset:0 bitOffset:47 bitLength:1];
        if (rawTemp2Flag != 0) {
            rawTemp2 = -rawTemp2;
        }
        
        // 计算对数参数
        double lgR = log(((rawTemp1 * 72500.0) / (rawTemp2 + self.calibration[5].intValue)) - 1000.0);
        
        // 多项式计算（假设CA/CB/CC/CD为预定义常量）
        double dVal = pow(lgR, 3.0) * CD + lgR * lgR * CC + lgR * CB + CA;
        
        // 计算温度值
        double temperature = 1.0 / dVal - 273.15;
        
        // 温度补偿系数
        double coefTemp = pow(1.045, 32.5 - temperature);
        
        // 血糖初步计算
        double g1 = 65.0 * (rawValue - self.calibration[2].intValue) / (self.calibration[3].intValue - self.calibration[2].intValue);
        double g3 = g1 * coefTemp;
        
        
        // 最终血糖值（mg/dL）
        NSInteger indexTable = self.calibration[1].intValue - 1;
        double iGluMgdl = (g3 - ((NSNumber*)TABLE_A[indexTable]).doubleValue) / ((NSNumber*)TABLE_B[indexTable]).doubleValue;
        
        // 单位转换（mg/dL -> mmol/L）
        NSDecimalNumber *mgdl = [NSDecimalNumber decimalNumberWithDecimal:@(iGluMgdl).decimalValue];
        NSDecimalNumber *mmol = [mgdl decimalNumberByDividingBy:[NSDecimalNumber decimalNumberWithString:@"18"]
                                                   withBehavior:[NSDecimalNumberHandler
                                                                 decimalNumberHandlerWithRoundingMode:NSRoundPlain
                                                                 scale:1
                                                                 raiseOnExactness:NO
                                                                 raiseOnOverflow:NO
                                                                 raiseOnUnderflow:NO
                                                                 raiseOnDivideByZero:YES]];
        
        
        if (rawValue<=0) {
            NSLog(@"rawData=%@,id[%ld]=%ld:gluValue(%d -> %.1f(mg/dl) -> %.1f(mmol/L)), error=%d, rawTemp1=%d, rawTemp2=%d, rawTemp2Flag=%d===异常数据",[ByteUtil dataToHexString:bytes],(long)(index),(long)glucoseId,
                  rawValue, iGluMgdl, mmol.doubleValue, errorCode, rawTemp1, rawTemp2, rawTemp2Flag);
            if (failHandler) {
                failHandler();
            }
            return;
        }else{
            NSLog(@"rawData=%@,id[%ld]=%ld:gluValue(%d -> %.1f(mg/dl) -> %.1f(mmol/L)), error=%d, rawTemp1=%d, rawTemp2=%d, rawTemp2Flag=%d",[ByteUtil dataToHexString:bytes],(long)(index),(long)glucoseId,
                         rawValue, iGluMgdl, mmol.doubleValue, errorCode, rawTemp1, rawTemp2, rawTemp2Flag);
        }
        RealTimeGlucose* tmpModel = [RealTimeGlucose new];
        tmpModel.glucoseId = glucoseId;
        tmpModel.value = iGluMgdl/18;
        completionHandler(tmpModel);
    } @catch (NSException *exception) {
        NSLog(@"解析血糖值异常: %@", exception.reason);
        if (failHandler) {
            failHandler();
        }
    }
}

// 假设存在的位读取方法
- (int)readBitsFromData:(NSData *)buffer
             byteOffset:(int)byteOffset
              bitOffset:(int)bitOffset
              bitLength:(int)bitCount {
    
    if (bitCount == 0) {
        return 0;
    }
    
    int res = 0;
    const Byte *bytes = [buffer bytes];
    
    for (int i = 0; i < bitCount; i++) {
        @try {
            int totalBitOffset = (byteOffset * 8) + bitOffset + i;
            int flor = floor((float)totalBitOffset / 8);
            int bit = totalBitOffset % 8;
            
            if (totalBitOffset >= 0 && ((bytes[flor] >> bit) & 1) == 1) {
                res |= 1 << i;
            }
        } @catch (NSException *exception) {
            @throw [NSException exceptionWithName:@"BitReadException"
                                           reason:exception.reason
                                         userInfo:exception.userInfo];
        }
    }
    
    return res;
}


- (void)decodeCalibration:(NSData *)commData {
    NSMutableArray<NSNumber *> *calibration = [NSMutableArray arrayWithCapacity:6];
    
    [calibration addObject:@([self readBits:commData length:64 startBit:0 bitCount:3])];
    [calibration addObject:@([self readBits:commData length:64 startBit:3 bitCount:10])];
    
    int i3 = [self readBits:commData length:56 startBit:0 bitCount:8];
    int i3Negative = [self readBits:commData length:56 startBit:33 bitCount:1];
    [calibration addObject:@(i3Negative != 0 ? -i3 : i3)];
    
    [calibration addObject:@([self readBits:commData length:56 startBit:8 bitCount:14])];
    [calibration addObject:@([self readBits:commData length:56 startBit:40 bitCount:12] << 2)];
    [calibration addObject:@([self readBits:commData length:56 startBit:52 bitCount:12] << 2)];
    
    self.calibration = [calibration copy];
    NSLog(@"self.calibration====%@",self.calibration);
}

- (int)readBits:(NSData *)buffer length:(int)byteOffset startBit:(int)bitOffset bitCount:(int)bitCount {
    if (bitCount == 0) {
        return 0;
    }
    
    int res = 0;
    const uint8_t *bytes = (const uint8_t *)buffer.bytes;
    
    for (int i = 0; i < bitCount; i++) {
        @try {
            int totalBitOffset = (byteOffset * 8) + bitOffset + i;
            int flor = floor((float)totalBitOffset / 8);
            int bit = totalBitOffset % 8;
            
            if (totalBitOffset >= 0 && flor < buffer.length && ((bytes[flor] >> bit) & 1) == 1) {
                res |= 1 << i;
            }
        } @catch (NSException *exception) {
            @throw [NSException exceptionWithName:@"BitReadException" reason:exception.reason userInfo:nil];
        }
    }
    
    return res;
}


//读取通用信息
-(void)readBlockDataStartBlk:(int)startBlk readNum:(int)readNum resultCallback:(void(^)(NSMutableData *fullData))completionHandler{
    int endBlk = startBlk+readNum;
    NSMutableData *fullData = [NSMutableData new];
    NSLog(@"readBlockData===startBlk:%d===endBlk:%d",startBlk,endBlk);
    
    //下面两种方式，得到的结果一致。说明读取阶段没问题，就是解析问题。
    if (startBlk>=endBlk) {
        completionHandler(fullData);
        return;
    }
    
    //方法3：异步消息同步化，按顺序读取，同时要处理重试
    NSMutableArray *tasks = [NSMutableArray arrayWithArray:@[]];
    for (int i=startBlk; i<endBlk; i+=3) {
        
        int ibkNum = MIN(endBlk-i, 3);
        uint8_t dataBytes[] = {
            0x07, (i & 0xFF), (i >> 8),(ibkNum - 1)
        };
        
        NSData *data = [NSData dataWithBytes:dataBytes length:sizeof(dataBytes)];
        
        // 0x02 表示 addressed mode，包含 UID
        NSInteger flags = 0x02;
        NSInteger commandCode = 0xB3;
        
        
        [tasks addObject:^(void(^done)(BOOL)) {
//            NSLog(@"readBlockWithFlags=====start===%d",i);
            [self readBlockWithFlags:flags
                         commandCode:commandCode
                                data:data
                          retryCount:10
                   completionHandler:^(NSData * _Nullable_result data) {
//                NSLog(@"readBlockWithFlags=====end===%d",i);
                if (!data) {
                    done(NO);
                    [self dealWithErrorMsg:noticeDataError errorCode:errorData];
                    return;
                }
                [fullData appendData:data];
                done(YES);
                //任务执行完成
                if (i>=endBlk-3) {
                    completionHandler(fullData);
                }
            }];
        }];
    }
    
    AsyncTaskExecutor *executor = [AsyncTaskExecutor new];
    [executor executeTasks:tasks completion:^{
        NSLog(@"All tasks completed or failed");
    }];
    
}

-(void)readBlockWithFlags:(NSInteger)flags
              commandCode:(NSInteger)commandCode
                     data:(NSData * _Nullable)data
               retryCount:(int)retryCount
        completionHandler:(void(^)(NSData * _Nullable_result data))completionHandler{
    
    [self.nfcV sendRequestWithFlag:flags
                  commandCode:commandCode
                         data:data
            completionHandler:^(NFCISO15693ResponseFlag responseFlag, NSData * _Nullable responseData, NSError * _Nullable error) {
        {
            //1、重试三次，失败了就造0数据；2、判断抖动还是拿开（连续10条算失败）
            if (error) {
                if (retryCount==0) {
                    completionHandler(nil);
                    return;
                }
                self.nfcSession.alertMessage = nfcMsgStart;
                [NSThread sleepForTimeInterval:0.2];
                [self readBlockWithFlags:flags commandCode:commandCode data:data retryCount:retryCount-1 completionHandler:completionHandler];
                return;
            }
            self.nfcSession.alertMessage = nfcMsgReading;
            completionHandler(responseData);
            
        }
    }];
}

//激活CGM
- (void)activeNfc{
    // 当前 Unix 时间戳（单位：秒）
    NSTimeInterval currentTime = [[NSDate date] timeIntervalSince1970];
    int diffMinutes = (int)((currentTime - BASE_TIME) / 60);

    // 构造 cmd20, cmd21, cmd22 字节
    uint8_t cmd20 = (diffMinutes >> 16) & 0xFF;
    uint8_t cmd21 = (diffMinutes >> 8) & 0xFF;
    uint8_t cmd22 = diffMinutes & 0xFF;

    // 构造 data 部分（不含 flags 和 commandCode）
    uint8_t dataBytes[] = {
        0x07, 0xC2, 0xAD, 0x00, 0x90,
        0x4A, 0x45, 0x4D, 0x57, 0x31, 0x36, 0x38,
        0x2D, 0x54, 0x38, 0x36, 0x32, 0x30,
        cmd20, cmd21, cmd22
    };

    NSData *data = [NSData dataWithBytes:dataBytes length:sizeof(dataBytes)];

    // 0x02 表示 addressed mode，包含 UID
    NSInteger flags = 0x02;
    NSInteger commandCode = 0xA0;

    [self.nfcV sendRequestWithFlag:flags
                  commandCode:commandCode
                         data:data
            completionHandler:^(NFCISO15693ResponseFlag responseFlag, NSData * _Nullable responseData, NSError * _Nullable error) {
        if (error) {
            [self dealWithErrorMsg:error.description];
            return;
        }
        NSDictionary* dataDic = @{
            @"activeResult":@([ByteUtil dataToHexString:responseData].integerValue)
        };
        NSDictionary* dic = @{
            @"status":@"Success",
            @"message":@"激活成功",
            @"data":[ByteUtil dicToStr:dataDic]
        };

        NSLog(@"NFC response (flag: %lu): %@", (unsigned long)responseFlag, responseData);
        [self dealWithResult:[ByteUtil dicToStr:dic]];

    }];
}
// 将时间戳(秒级)转换为格式化字符串
- (NSString *)toTargetFormat:(NSTimeInterval)timestamp format:(NSString*)formatStr {
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:timestamp];
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    [formatter setDateFormat:formatStr];
    return [formatter stringFromDate:date];
}


#pragma mark 错误处理
-(void)dealWithErrorMsg:(NSString*)msg{
    [self dealWithErrorMsg:msg errorCode:@""];
}
-(void)dealWithErrorMsg:(NSString*)msg errorCode:(NSString*)errorCode{
    [self dealWithErrorMsg:msg errorCode:errorCode windowNoticeStr:@""];
}
-(void)dealWithErrorMsg:(NSString*)msg errorCode:(NSString*)errorCode windowNoticeStr:(NSString*)windowNoticeStr{
    self.readDataError = YES;
    
    
    NSString* code = @"1001";
    
    
    if([self.fluMethodName isEqualToString:callStart]){//开始扫描
        code = errorStart;
    }else if ([self.fluMethodName isEqualToString:callActivate]) {//激活
        code = errorActivate;
    }else if([self.fluMethodName isEqualToString:callReadInfo]){//读取通用信息
        code = errorReadCom;
    }else if([self.fluMethodName isEqualToString:callReadGlucose]){//读取血糖数据
        code = errorReadGlu;
    }else if([self.fluMethodName isEqualToString:callGetLoginToken]){//获取一键登录token
        code = errorGetLoginToken;
    }
    if (errorCode.length) {//用户关闭或超时
        code = errorCode;
    }
    NSLog(@"dealWithErrorMsg===code=%@===%@",code,msg);
    
    GlucoseResponse* resModel = [GlucoseResponse new];
    GlucoseData* resData = [GlucoseData new];
    resData.sensorTime = 0;
    resData.serialNumber = @"0";
    resData.startTime = 0;
    resData.status = 0;
    resData.historicGlucose = @[];
    resModel.data = resData;
    resModel.message = [NSString stringWithFormat:@"ios返回错误消息：%@",msg];
    resModel.status = code;
    
    [self dealWithResult:[resModel toJSONString]];
    [self clearSessionWithErrorMsg:windowNoticeStr];
    
    
}

-(void)dealWithResult:(NSString*)jsonStr{
    if (self.fluResult) {
        self.fluResult(jsonStr);
        self.fluResult = nil; // 释放回调
    }
}

//关闭和报错后，要清理
-(ECLibreSensorKind)sensorKindFromPatchInfoHex:(NSString *)patchInfoHex {
    if (!patchInfoHex || patchInfoHex.length < 2) return ECLibreSensorKindUnknown;
    NSString *prefix = [[patchInfoHex substringToIndex:2] uppercaseString];
    if ([prefix isEqualToString:@"DF"]) return ECLibreSensorKindLibre1;
    if ([prefix isEqualToString:@"70"]) return ECLibreSensorKindLibreH;
    if ([prefix isEqualToString:@"A2"]) return ECLibreSensorKindLibre1New;
    if ([prefix isEqualToString:@"76"] ||
        [prefix isEqualToString:@"2B"] ||
        [prefix isEqualToString:@"2C"]) return ECLibreSensorKindLibre2;
    if ([prefix isEqualToString:@"9D"] ||
        [prefix isEqualToString:@"C5"] ||
        [prefix isEqualToString:@"C6"] ||
        [prefix isEqualToString:@"7F"]) return ECLibreSensorKindLibre2Gen2;
    return ECLibreSensorKindUnknown;
}

-(NSString *)sensorKindName:(ECLibreSensorKind)sensorKind {
    switch (sensorKind) {
        case ECLibreSensorKindLibre1:
            return @"Libre1";
        case ECLibreSensorKindLibreH:
            return @"LibreH";
        case ECLibreSensorKindLibre1New:
            return @"Libre1_New";
        case ECLibreSensorKindLibre2:
            return @"Libre2";
        case ECLibreSensorKindLibre2Gen2:
            return @"Libre2Gen2";
        default:
            return @"Unknown";
    }
}

-(void)clearSessionWithErrorMsg:(NSString* )errorMsg{
    if (errorMsg.length==0) {
        errorMsg = @"数据读取错误，请重试";
    }
    if (self.readDataError) {
        [self.nfcSession invalidateSessionWithErrorMessage:errorMsg];
    }else{
        [self.nfcSession invalidateSession];
    }
    self.fluResult = nil;
    self.nfcSession = nil;
    self.nfcV = nil;
    self.uid = nil;
    self.rcdNum = 0;
    self.commModel = nil;
    self.sensorType = 0;
    self.patchInfoHex = nil;
}


#pragma mark - Number Auth MethodChannel Handler Methods

-(void)initNumberChannel:(FlutterViewController*)controller{
    
    // MARK: - MethodChannel配置（处理Dart端方法调用）
    _numberMethodChannel = [FlutterMethodChannel
                      methodChannelWithName:methodNumberAuth
                      binaryMessenger:controller.binaryMessenger];
    
    SCWeakSelf
    [_numberMethodChannel setMethodCallHandler:^(FlutterMethodCall* call, FlutterResult result) {
        weakSelf.fluMethodName = call.method;
        if ([call.method isEqualToString:callGetLoginToken]) {
            [weakSelf handleGetLoginTokenWithResult:result];
        }
        else if ([call.method isEqualToString:callInitAuthSdk]) {
            [weakSelf preInitAuthSdk];
            result(@YES);
        }
        else if ([call.method isEqualToString:callQuitLogin]) {
            [weakSelf handleQuitLoginWithResult:result];
        }
        // 未实现的方法
        else {
            result(FlutterMethodNotImplemented);
        }
    }];
    
    //TODO:设置app对应的秘钥
    [[TXCommonHandler sharedInstance] setAuthSDKInfo:@"sJ2LvY/iR+TG7u9tX15Z2cSS4DoAIab5DRZUGavnFksCYV/JUK5El+6ffnQEdFY77QEePi/uERpX58riXpsC5UzYsu3ZFrzF6AoXIszWDr4NClG6XRMjU5AxmQxzrP1NU3mLKTCYVT9hYYNmhcEO8mRZ39YX1xaBiOkCKL/6EtS6wVWyjlOv/POJWSiLzU+JPsGdejfAOdKFNzpGt0F8PsZ0fhQSSzW1EKZJ2r4xjBG/tu8e7IJf7j/KmYTqEqcM" complete:^(NSDictionary * _Nonnull resultDic) {
        NSLog(@"设置秘钥结果：%@", resultDic);
        [weakSelf preInitAuthSdk];
    }];
}

- (void)preInitAuthSdk {
    if (self.isAuthSdkPreInitialized) {
        NSLog(@"一键登录SDK已预初始化，跳过");
        return;
    }
    self.isAuthSdkPreInitialized = YES;
    [[TXCommonHandler sharedInstance] checkEnvAvailableWithAuthType:PNSAuthTypeLoginToken complete:^(NSDictionary * _Nullable resultDic) {
        NSLog(@"一键登录环境检查：%@", resultDic);
    }];
    [[TXCommonHandler sharedInstance] accelerateLoginPageWithTimeout:3.0 complete:^(NSDictionary * _Nonnull resultDic) {
        NSLog(@"加速一键登录授权页：%@", resultDic);
    }];
}

- (void)completeNumberAuth:(NSString *)json {
    FlutterResult pending = self.numberAuthResult;
    self.numberAuthResult = nil;
    if (pending) pending(json);
}

-(void)notifyAuthPageShown {
    LoginInfoModel* loginModel = [LoginInfoModel new];
    loginModel.code = @"600001";
    loginModel.message = @"唤起授权页成功";
    loginModel.token = @"";
    [self.loginOperationChannel sendMessage:[loginModel toJSONString]];
}

-(void)gotoSms{
    FlutterResult request = self.numberAuthResult;
    LoginInfoModel* loginModel = [LoginInfoModel new];
    loginModel.code = @"700001";
    loginModel.message = @"";
    loginModel.token = @"";
    [[TXCommonHandler sharedInstance] cancelLoginVCAnimated:YES complete:^{
        if (self.numberAuthResult == request) {
            [self completeNumberAuth:[loginModel toJSONString]];
        }
    }];
}

// 快速显示Toast
- (void)showToast:(NSString *)message inView:(UIView *)view {
    MBProgressHUD *hud = [MBProgressHUD showHUDAddedTo:view animated:YES];
    hud.mode = MBProgressHUDModeText;
    hud.label.text = message;
    hud.removeFromSuperViewOnHide = YES;
    [hud hideAnimated:YES afterDelay:1.0];
}

- (void)handleGetLoginTokenWithResult:(FlutterResult)result {
    [ECLogger log:@"iOS端: get_login_token方法被调用"];
    self.numberAuthResult = result;  // 保存回调

    // 取号前先做一次终端环境检测：无卡、无蜂窝网络、无法判断运营商这三种情况
    // 本地就能得出结论，不用等 getLoginToken 内部超时，直接回验证码登录页
    FlutterResult request = self.numberAuthResult;
    [[TXCommonHandler sharedInstance] checkEnvAvailableWithAuthType:PNSAuthTypeLoginToken
                                                         complete:^(NSDictionary * _Nullable envDic) {
        if (self.numberAuthResult != request) return;
        NSString *envCode = [envDic objectForKey:@"resultCode"];
        if ([PNSCodeNoSIMCard isEqualToString:envCode] ||
            [PNSCodeNoCellularNetwork isEqualToString:envCode] ||
            [PNSCodeUnknownOperator isEqualToString:envCode]) {
            LoginInfoModel *loginModel = [LoginInfoModel new];
            loginModel.code = envCode;
            loginModel.message = [envDic objectForKey:@"msg"] ?: @"";
            loginModel.token = @"";
            [self completeNumberAuth:[loginModel toJSONString]];
            return;
        }
        // 其他结果不抢跳，交给原来的取号流程和 5 秒兜底
        [self startOneClickLogin];
    }];
}

- (void)startOneClickLogin {
    FlutterResult request = self.numberAuthResult;
    TXCustomModel *model = [PNSBuildModelUtils buildModelWithStyle:PNSBuildModelStyleSheetPortrait
                                                      button1Title:@"其他登录方式 >"
                                                           target1:self
                                                         selector1:@selector(gotoSms)
                                                      button2Title:@""
                                                           target2:self
                                                         selector2:@selector(gotoSms)];
    
    
    
//    SCWeakSelf
    [[TXCommonHandler sharedInstance] getLoginTokenWithTimeout:3.0
                                                    controller:self.window.rootViewController
                                                         model:model
                                                      complete:^(NSDictionary * _Nonnull resultDic) {
        if (self.numberAuthResult != request) return;
        
        NSString *resultCode = [resultDic objectForKey:@"resultCode"];
        LoginInfoModel* loginModel = [LoginInfoModel new];
        loginModel.code = resultCode;
        loginModel.message = @"";
        loginModel.token = @"";
        
        
        if ([PNSCodeLoginControllerPresentSuccess isEqualToString:resultCode]) {
            NSLog(@"授权页拉起成功回调：%@", resultDic);
            [self notifyAuthPageShown];
            return;
            
        } else if ([PNSCodeLoginControllerClickCancel isEqualToString:resultCode]) {
            loginModel.message = @"用户取消登录";
            [self completeNumberAuth:[loginModel toJSONString]];
            return;
        } else if ([PNSCodeLoginControllerClickChangeBtn isEqualToString:resultCode] ||
                   [PNSCodeLoginControllerClickLoginBtn isEqualToString:resultCode] ||
                   [PNSCodeLoginControllerClickCheckBoxBtn isEqualToString:resultCode] ||
                   [PNSCodeLoginClickPrivacyAlertView isEqualToString:resultCode] ||
                   [PNSCodeLoginPrivacyAlertViewClickContinue isEqualToString:resultCode] ||
                   [PNSCodeLoginPrivacyAlertViewClose isEqualToString:resultCode]) {
            NSLog(@"页面点击按钮事件回调：%@", resultDic);
            if ([PNSCodeLoginControllerClickLoginBtn isEqualToString:resultCode]) {
                NSInteger isChecked = [resultDic[@"isChecked"] integerValue];
                if (isChecked==0) {
//                    [self showToast:@"请勾选同意协议" inView:self.window];
                }
            }
            return;
        }else if([PNSCodeLoginControllerClickProtocol isEqualToString:resultCode] ||
                 [PNSCodeLoginPrivacyAlertViewPrivacyContentClick isEqualToString:resultCode]){
            NSLog(@"页面点击富文本事件回调：%@", resultDic);
//            NSString *privacyUrl = [resultDic objectForKey:@"url"];
//            NSString *privacyName = [resultDic objectForKey:@"urlName"];
//            NSLog(@"如果TXCustomModel的privacyVCIsCustomized设置成YES，则SDK内部不会跳转协议页，需要自己实现");
//            if(model.privacyVCIsCustomized){
//                PrivacyWebViewController *controller = [[PrivacyWebViewController alloc] initWithUrl:privacyUrl andUrlName:privacyName];
//                controller.isHiddenNavgationBar = NO;
//                UINavigationController *navigationController = weakSelf.navigationController;
//                if (weakSelf.presentedViewController) {
//                    //如果授权页成功拉起，这个时候则需要使用授权页的导航控制器进行跳转
//                    navigationController = (UINavigationController *)weakSelf.presentedViewController;
//                }
//                [navigationController pushViewController:controller animated:YES];
//            }
            return;
        } else if ([PNSCodeLoginControllerSuspendDisMissVC isEqualToString:resultCode]) {
            NSLog(@"页面点击关闭事件回调：%@", resultDic);
            [[TXCommonHandler sharedInstance] cancelLoginVCAnimated:YES complete:nil];
            loginModel.message = @"用户取消登录";
            [self completeNumberAuth:[loginModel toJSONString]];
            return;
        } else if ([PNSCodeLoginControllerDeallocVC isEqualToString:resultCode]) {
            NSLog(@"页面已完全销毁dealloc:%@", resultDic);
            return;
        } else if ([PNSCodeSuccess isEqualToString:resultCode]) {
            NSLog(@"获取LoginToken成功");
            NSString *token = [resultDic objectForKey:@"token"];
            loginModel.token = token;
            [self completeNumberAuth:[loginModel toJSONString]];
            [[TXCommonHandler sharedInstance] cancelLoginVCAnimated:YES complete:nil];
            return;
        } else {
            NSLog(@"获取LoginToken或拉起授权页失败回调：%@", resultDic);
            [self gotoSms];
            return;
        }
        
        [self completeNumberAuth:[loginModel toJSONString]];
    }];
    
//    [[TXCommonHandler sharedInstance] getlogin()];
    
}

- (void)handleQuitLoginWithResult:(FlutterResult)result {
    [ECLogger log:@"iOS端: quit_login_page方法被调用"];
    LoginInfoModel *cancel = [LoginInfoModel new];
    cancel.code = @"700000";
    cancel.message = @"用户取消登录";
    cancel.token = @"";
    [self completeNumberAuth:[cancel toJSONString]];
    // 关闭一键登录
    [[TXCommonHandler sharedInstance] cancelLoginVCAnimated:YES complete:^{
        result(nil);
    }];
    
}

@end
