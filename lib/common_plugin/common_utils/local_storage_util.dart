import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

///SharedPreferences 本地存储
class LocalStorage {

  static Future<bool?> save(String key, value) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.setString(key, value);
  }

  static Future<String?> get(String key) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.get(key) as FutureOr<String?>;
  }

  static Future<bool> saveStringList(String key, List<String> list) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.setStringList(key, list);
  }

  static Future<List<String>?> getStringList(String key) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(key);
  }

  static Future<bool> remove(String key) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.remove(key);
  }
}


class LocalStorageKey{
  ///CGM报告Url
  static const String REPORT_IMAGE_KEY = 'report_image_key';
  ///CGM探头SN号
  static const String CGM_SN_KEY = 'cgm_sn_key';
  ///最近一次获取CGM报告时,CGM数据的条数
  static const String CGM_DATA_COUNT_KEY = 'cgm_data_count_key';
  ///获取CGM报告的时间
  static const String CGM_REPORT_TIME_KEY = 'cgm_report_time_key';
  ///60min倒计时结束后是否再次扫描探头
  static const String TIMER_FINISH_SCAN = 'timer_finish_scan';
  ///上一次数据同步时间
  static const String TIME_SYNC_CGM_DATA = 'time_sync_cgm_data';
  ///首次启动APP
  static const String FIRST_LAUNCH_APP = 'first_launch_app';
  ///登录token
  static const String TOKEN_KEY = 'token_key';
  ///AI登录token
  static const String AI_TOKEN_KEY = 'ai_token_key';
  ///CGM从后台获取报告的间隔时间，单位小时
  static const String REPORT_INTERVAL_KEY = 'report_interval_key';
  ///首次进入上传院内页面
  static const String FIRST_REQUEST_PERMISSION = 'first_request_permission';
  //是否已同意隐私政策
  static const String PRIVACY_ACCEPTED = 'privacy_accepted';

  ///APP的启动时间
  static const String LAUNCH_APP_TIME = 'launch_app_time';
  ///加入医生科室时的二维码类型
  static const String CODE_TYPE = 'code_type';

  ///Libre2 BleName
  static const String LIBRE2_BLE_NAME = 'libre2_ble_name';
  ///Libre2 longKey
  static const String LIBRE2_AUTH_KEY = 'libre2_auth_key';
  ///Libre2 mac
  static const String LIBRE2_MAC_ADDRESS = 'libre2_mac_address';
  //nfc tagId
  static const String NFC_TAG_ID = 'nfc_tag_id';
  //校准信息
  static const String NFC_CALIBRATION = 'nfc_calibration';

  ///Eaglenos BleName
  static const String EAGLENOS_BLE_NAME = 'eaglenos_ble_name';
  ///Eaglenos mac
  static const String EAGLENOS_MAC_ADDRESS = 'eaglenos_mac_address';
  static const String TIME_START_SCAN_DEVICE = 'time_start_scan_device';
  ///联影胰岛素泵配对码（按患者 SN 存储：utouch_pump_pairing_code_{patientId}）
  static const String UTOUCH_PUMP_PAIRING_CODE_PREFIX = 'utouch_pump_pairing_code_';
  /// 联影泵配对失败后隐藏设备列表，直至用户重新绑定（utouch_pump_pairing_blocked_{patientId}）
  static const String UTOUCH_PUMP_PAIRING_BLOCKED_PREFIX = 'utouch_pump_pairing_blocked_';

  ///是否选择过性别
  static const String SAVE_SEX = 'save_sex';
  ///记录蓝牙开始扫描时间
  static const String TIME_BLE_START_SCAN = 'time_ble_start_scan';

  // AI会话的sessionId
  static const String AI_SESSION_ID = 'ai_session_id';
  //周报详情 说明弹窗是否已展示
  static const String HEALTH_WEEKLY_INSTRUCTION = 'health_weekly_instruction';
  // 是否使用语音模式
  static const String IS_VOICEMODE = 'is_voiceMode';

  ///头像地址
  static const String AVATAR_FILE_PATH = 'avatar_file_path';
  ///头像网络地址(按患者维度存 key: 见 mine_logic 拼接)
  static const String AVATAR_URL = 'avatar_url';
  ///修正参数K2
  static const String EAGLENOS_K2 = 'eaglenos_k2';
  ///修正参数addition
  static const String EAGLENOS_ADDITION = 'eaglenos_addition';

  /// 测试环境运行时覆盖的 baseUrl（支持输入 IP:PORT）
  static const String BASE_URL_OVERRIDE = 'base_url_override';
  /// NFC扫描实时血糖异常累计次数
  static const String NFC_REALTIME_GLUCOSE_ABNORMAL_COUNT = 'nfc_realtime_glucose_abnormal_count';
  /// NFC扫描实时血糖异常上次计次时间(毫秒)
  static const String NFC_REALTIME_GLUCOSE_ABNORMAL_TIME = 'nfc_realtime_glucose_abnormal_time';

  /// 非 SOP：上次成功 GET `/v1/glucose/overview` 的时间戳（毫秒）；1 小时内不重复请求，退出 AI 登录时清除。
  static const String GLUCOSE_OVERVIEW_LAST_FETCH_MS =
      'glucose_overview_last_fetch_ms';

  /// NFC 扫描上传 AI 成功后触发的概览请求时间戳（毫秒）；与常规进 Tab 概览分离，默认 1 小时内不重复。
  static const String NFC_SCAN_OVERVIEW_LAST_FETCH_MS =
      'nfc_scan_overview_last_fetch_ms';

  /// 与 [NFC_SCAN_OVERVIEW_LAST_FETCH_MS] 配套：上次成功拉取 NFC 扫描概览时的 CGM SN；换探头后冷却不沿用。
  static const String NFC_SCAN_OVERVIEW_LAST_SN = 'nfc_scan_overview_last_sn';
}

class LogOut {
  static Future logOut() async {
    await LoginUtils.cleanToken();
  }
}

class LoginUtils {
  static Future<bool> isLogin() async {
    var token = await LocalStorage.get(LocalStorageKey.TOKEN_KEY);
    return token?.isNotEmpty ?? false;
  }

  static Future cleanToken() async {
    await LocalStorage.remove(LocalStorageKey.TOKEN_KEY);
  }
}