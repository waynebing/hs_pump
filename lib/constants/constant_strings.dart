class ConstantString{
  static const String APP_NAME = 'AI健康行';

  //SmartRefresher相关
  static const int LOAD_PAGE_SIZE = 10;
  static const REFRESHER_IDLE_TEXT = '下拉可以刷新';
  static const REFRESHER_COMPLETE_TEXT = '刷新完成';
  static const REFRESHER_FAILED_TEXT = '刷新失败';
  static const REFRESHER_REFRESHING_TEXT = '正在刷新...';
  static const REFRESHER_RELEASE_TEXT = '释放立即刷新';
  static const LOAD_IDLE_TEXT = '上拉可以加载';
  static const LOAD_FAILED_TEXT = '加载失败';
  static const LOAD_CAN_LOADING_TEXT = '松手开始加载数据';
  static const LOAD_LOADING_TEXT = '正在加载...';
  static const LOAD_NO_DATA_TEXT = '';
  static const LOADING_DATA = '正在加载数据，请稍等...';

  //网络请求相关
  static const NET_CONNECT_FAIL = '网络连接超时,请检测您的网络';
  static const NET_CONNECT_EXCEPTION = '网络未连接,请检测您的网络';
  static const PAGE_ERROR = '服务器连接异常,请稍后重试';
  static const CANCEL_REQUEST = '取消网络请求';
  static const KNOWN_ERROR = '未知错误';
}

class HesiConstants {
  static const double GLUCOSE_VALUE_MIN = 3.9;
  static const double GLUCOSE_VALUE_MAX = 10.0;
  static const double REPORT_COUNT_LIMIT = 4;
  static const bool COMPLEMENT_CGM = false;

  static const double EAGLENOS_REPORT_COUNT_LIMIT = 20;

  /// Libre2 实时血糖在 cgm_data.index 中的固定序号。
  static const int LIBRE2_REALTIME_CGM_INDEX = 100001;
}

//一键登录返回code
class AuthLoginCode {
  //获取token成功
  static const getTokenSuccess = '600000';
  //唤起授权页成功
  static const openAuthorizationSuccess = '600001';
  //点击切换其他登录方式
  static const switchOtherLogin = '700001';
  // 用户取消、授权页返回按钮、物理返回键
  static const userCancel = '700000';
  static const userCancelByBtn = '700010';
  static const userCancelByKey = '700011';
  //未勾选同意隐私政策和服务协议
  static const policyUnChecked = '900001';
}

//CGM设备厂家类型
class CGMDeviceModel {
  static const DEVICE_MODEL_FREESTYLEH = '雅培';//雅培辅理善
  static const DEVICE_MODEL_EAGLENOS = '晶捷';//晶捷
}

class CGMEquipmentName {
  static const EQUIPMENT_FREESTYLEH = '雅培LibreH';
  static const EQUIPMENT_FREESTYLE2 = '雅培Libre2';
  static const EQUIPMENT_EAGLENOS = '晶捷CGM';
}

//设备类别类型
class DeviceCategoryType {
  static const DEVICE_CGM = 'cgm';//CGM血糖
  static const DEVICE_PUMP = 'pump';//胰岛素泵
  static const DEVICE_BGM = 'bgm';//BGM血糖
  static const DEVICE_ANALYZER = 'analyzer';//生化分析仪
}

//设备类别类型
class DeviceCategoryName {
  static const DEVICE_CGM_NAME = 'CGM血糖';//CGM血糖
  static const DEVICE_PUMP_NAME  = '胰岛素泵';//胰岛素泵
  static const DEVICE_BGM_NAME  = 'BGM血糖';//BGM血糖
  static const DEVICE_ANALYZER_NAME  = '生化分析仪';//生化分析仪
}

//设备类型
class EquipmentType {
  //1.0版本APP使用的设备类型
  static const EQUIPMENT_FREESTYLE = 'cj_yapei_freestyle';//雅培LibreH
  //CGM
  static const EQUIPMENT_LIBREH = 'LibreH';//雅培LibreH
  static const EQUIPMENT_EAGLENOS = 'EAGLENOS-CGM';//晶捷CGM
  static const EQUIPMENT_LIBRE2 = 'Libre2';//雅培Libre2
  //胰岛素泵
  /** 联影 uAP_550S 蓝牙胰岛素泵 */
  static const EQUIPMENT_UTOUCH_550S = 'uAP_550s';
  //生化分析仪
  static const EQUIPMENT_HS_BF02W = 'HS-BF02W';//4G
  static const EQUIPMENT_HS_BF02B = 'HS-BF02B';//蓝牙
}

//服务端返回胰岛素泵状态
class PumpState {
  static const int PAUSE = 0; //输注暂停
  static const int NORMAL = 1; //正常
  static const int CURE_END = 3; //疗程结束
  static const int BLOCK = 11; //堵塞
  static const int LOW_BATTERY = 21; //低电量
  static const int NO_BATTERY = 22; //无电量
  static const int LOW_MEDICINE = 31; //低药
  static const int NO_MEDICINE = 32; //无药
}

//生化分析仪中的常量
class AnalyzerValue {
  static const double MEASURE_LO = 9990.0;
  static const double MEASURE_HI = 9991.0;
  static const double MEASURE_OR = 9992.0;

  static const double GLUCOSE_KETONE_MEASURE_LO = 990.0;
  static const double GLUCOSE_KETONE_MEASURE_HI = 991.0;

  static const String TC_HI = '>12.93';
  static const String TC_LO = '<2.59';
  static const String TG_HI = '>7.34';
  static const String TG_LO = '<0.51';
  static const String HDL_HI = '>3.10';
  static const String HDL_LO = '<0.39';
  static const String HI = 'HI';
  static const String LO = 'LO';
  static const String OR = 'OR';

  static const double TC_MIN = 2.59;
  static const double TC_MAX = 12.93;
  static const double TG_MIN = 0.51;
  static const double TG_MAX = 7.34;
  static const double HDL_MIN = 0.39;
  static const double HDL_MAX = 3.10;

  //生化分析仪匹配的名字
  static List<String> nameRegexList = [".*HS.*"];
  static String NAME_FILTER = 'HS8';
}

//生化分析仪蓝牙相关
class AnalyzerBleUUID {
  //通知特征值
  static String android_notifyCharacteristic = '0000fff1-0000-1000-8000-00805f9b34fb';
  //写特征值
  static String android_writeCharacteristic = '0000fff2-0000-1000-8000-00805f9b34fb';
  //描述符UUID
  static String android_descriptorUUID = '00002902-0000-1000-8000-00805f9b34fb';

  static String iOS_serviceUUID = 'FFF0';
  //通知特征值
  static String iOS_notifyCharacteristic = 'fff1';
  //写特征值
  static String iOS_writeCharacteristic = 'fff2';
  //描述符UUID
  static String iOS_descriptorUUID = '2902';
}

//生化分析仪数据相关
class AnalyzerBleCMD {
  //数据包头
  static final int PACKET_HEADER = 0x02;
  //数据包尾
  static final int PACKET_END = 0x03;
  //命令字--测量数据
  static final int CMD_MEASURE_DATA = 0x01;
  //命令字--步骤状态
  static final int CMD_STEP = 0x02;
  //命令字--异常信息
  static final int CMD_ABNORMAL_INFO = 0x03;
}

class NetworkTips {
  static const NET_NOT_CONNECTED = '当前无网络连接';
}

//LibreH 相关
class LibreHConstant {
  static final double LO_VALUE = 2.2;
  static final double HI_VALUE = 27.8;

  static const String HI = 'HI';
  static const String LO = 'LO';
}

//Libre2 蓝牙相关
class Libre2BleUUID {
  static final String SERVICE_UUID = '0000fde3-0000-1000-8000-00805f9b34fb';
  static final String BLE_LOGIN_UUID = '0000f001-0000-1000-8000-00805f9b34fb'; //鉴权notify
  static final String BLE_DATA_UUID = '0000f002-0000-1000-8000-00805f9b34fb'; //数据notify
  static final String DESCRIPTOR_UUID = '00002902-0000-1000-8000-00805f9b34fb'; //描述
}

class SensorType {
  static final int LIBREH_TYPE = 1; //LibreH
  static final int LIBRE2_TYPE = 2; //Libre2
  static final int EAGLENOS_TYPE = 3; //Eaglenos
  /// NFC 实时血糖无效（GlucoseNow.value<=0），对齐 cgm_dev LibreOperator.ERROR_CURRENT_INVALID(6)。
  static const int APP_ERROR_CURRENT_INVALID = 9;
}

class EaglenosCgmConstant {
  //血糖值显示下限
  static final double GLU_VALUE_LOWER_LIMIT = 2.2;
  //血糖值显示上限
  static final double GLU_VALUE_UPPER_LIMIT = 25.0;
  //一个疗程的默认周期（产出测量数据为15天，不包含初始化的1个小时，所以完整周期为15天加1个小时）
  static final int TREATMENT_PERIOD = (15 * 24 + 1) * 60 * 60;
  //历史数据的最大条数
  static final int totalHistoryCount = 20*24*15+20;
  //晶捷CGM历史数据列表最大条数(减去初始化中的20条)
  static final int totalHistoryRecordCount = 20*24*15;
  //探头蓝牙名前缀
  static String NAME_FILTER = 'Eaglenos CGM';
  //晶捷CGM修正数据需要传入的前x条
  static int eaglenosPreCount = 6;
}

//EaglenosCgm 蓝牙相关
class EaglenosCgmBleUUID {
  static final String SERVICE_UUID = '8653000a-43e6-47b7-9cb0-5fc21d4ae340';
  static final String BLE_NOTIFY_UUID = '8653000b-43e6-47b7-9cb0-5fc21d4ae340';
  static final String BLE_WRITE_UUID = '8653000c-43e6-47b7-9cb0-5fc21d4ae340';
  static final String DESCRIPTOR_UUID = '00002902-0000-1000-8000-00805f9b34fb'; //描述
  static final String DESCRIPTOR_UUID_IOS = '2902'; //描述
}

class EventArgs {
  static final String LOGOUT_ARG = 'logout';
  static final String LOGIN_ARG = 'login';
}
