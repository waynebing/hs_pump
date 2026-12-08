class ChannelName {
  //NFC相关Channel
  static const String NFC_DATA_CHANNEL = 'nfc_data';
  static const String NFC_INFO_CHANNEL = 'nfc_info';
  //日志打印Channel
  static const String LOG_INFO_CHANNEL = 'log_info_channel';
  //一键登录Channel
  static const String NUMBER_AUTH_CHANNEL = 'number_auth';
  //授权页面操作Channel
  static const String LOGIN_OPERATION_CHANNEL = 'login_operation';
  //蓝牙通信
  static const String BLE_COMMUNICATION_CHANNEL = 'ble_communication';
  static const String BLE_RESPONSE_DATA_CHANNEL = 'ble_response_data';
  //通知
  static const String NOTIFICATION_CHANNEL = 'notification_channel';
  //回到桌面
  static const String BACK_DESKTOP_CHANNEL = 'back_desktop_channel';
  //拉起应用
  static const String BRING_TO_FRONT_CHANNEL = 'bring_to_front_channel';
  //联影 uAP_550s 胰岛素泵（独立 BLE 通道，不复用 ble_communication）
  static const String UTOUCH_PUMP_METHOD_CHANNEL = 'com.hesi.care/utouch_pump';
  static const String UTOUCH_PUMP_EVENT_CHANNEL = 'com.hesi.care/utouch_pump_events';
  static const String BLE_PLATFORM_METHOD_CHANNEL = 'com.hesi.care/ble_platform';
  static const String BLE_PLATFORM_EVENT_CHANNEL = 'com.hesi.care/ble_platform_events';
  static const String CGM_SDK_BRIDGE_METHOD_CHANNEL = 'com.hesi.care/cgm_sdk_bridge';

}