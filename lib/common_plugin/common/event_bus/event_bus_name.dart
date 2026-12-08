class EventBusName {
  /// 设备状态
  static const String SENSOR_STATUS = 'sensor_status';
  ///CGM报告URL刷新
  static const String REFRESH_REPORT_IMAGE = 'refresh_report_image';
  ///获取CGM报告
  static const String GET_REPORT_IMAGE = 'get_report_image';
  ///刷新我的页面-登录信息
  static const String REFRESH_LOGIN_INFO = 'refresh_login_info';
  ///刷新我的页面-设备信息
  static const String REFRESH_MY_DEVICE = 'refresh_my_device';
  ///选中CGM，跳转到我的页面
  static const String JUMP_TO_MINE_PAGE = 'jump_to_mine_page';
  //刷新数据页面展示，是否显示胰岛素选项
  static const String REFRESH_DATA_PAGE = 'refresh_data_page';
  //联影胰岛素泵 BLE 数据更新
  static const String UTOUCH_PUMP_DATA_REFRESH = 'utouch_pump_data_refresh';
  //联影胰岛素泵需要输入配对码
  static const String UTOUCH_PUMP_PAIRING_REQUIRED = 'utouch_pump_pairing_required';
  //刷新测量页面患者信息
  static const String REFRESH_GLU_LOGININFO = 'refresh_glu_loginInfo';
  //刷新测量页面CGM信息
  static const String REFRESH_GLU_CGMINFO = 'refresh_glu_cgmInfo';
  /// 本地 CGM 血糖数据入库或刷新后通知（如联影泵页同步曲线与最新血糖）
  static const String REFRESH_CGM_LOCAL_DATA = 'refresh_cgm_local_data';

  //扫描到的蓝牙设备
  static const String SCAN_RESULT = 'scan_result';
  static const String EAGLENOS_SCAN_RESULT = 'eaglenos_scan_result';
  //蓝牙连接状态通知
  static const String BLUETOOTH_DEVICE_STATE_CHANGE = 'bluetooth_device_state_change';
  //蓝牙设备数据更新
  static const String CHARACTERISTIC_CHANGED = 'characteristic_changed';
  //BGM血糖数据更新
  static const String REFRESH_BGM_GLUCOSE = 'refresh_bgm_glucose';
  //血脂/其他数据更新
  static const String REFRESH_BLOOD_LIPID = 'refresh_blood_lipid';
  //更新生化分析仪连接状态
  static const String BLUETOOTH_DEVICE_STATE_CHANGE_OFF = 'bluetooth_device_state_change_off';

  //手动添加BGM血糖后刷新页面
  static const String ADD_BGM_REFRESH_PAGE = 'add_bgm_refresh_page';

  //手动添加血脂后刷新页面
  static const String ADD_BLOOD_LIPID_REFRESH_PAGE = 'add_blood_lipid_refresh_page';
  //手动添加血酮后刷新页面
  static const String ADD_KETONE_REFRESH_PAGE = 'add_ketone_refresh_page';
  //手动添加尿酸后刷新页面
  static const String ADD_URIC_ACID_REFRESH_PAGE = 'add_uric_acid_refresh_page';
  //通知血糖时段更新
  static const String MEASURE_PERIOD_CHANGED = 'measure_period_changed';

  //Libre2蓝牙连接状态通知
  static const String BLUETOOTH_DEVICE_STATE_CHANGE_LIBRE2 = 'bluetooth_device_state_change_libre2';
  //Libre2蓝牙接收到血糖数据
  static const String BLE_GLUCOSE_RESULT = 'ble_glucose_result';
  static const String BLUETOOTH_CONNECT_CHANGE_LIBRE2 = 'bluetooth_connect_change_libre2';

  //Eaglenos CGM蓝牙连接状态变化
  static const String EAGLENOS_CGM_DEVICE_STATE_CHANGE = 'eaglenos_cgm_device_state_change';
  static const String EAGLENOS_CGM_DEVICE_STATE_CHANGE_BIND = 'eaglenos_cgm_device_state_change_bind';
  //绑定设备时获取设备状态
  static const String BIND_CGM_DEVICE_STATUS_RESULT = 'bind_cgm_device_status_result';
  //获取设备状态
  static const String CGM_DEVICE_STATUS_RESULT = 'cgm_device_status_result';
  //获取开始时间
  static const String CGM_START_TIME_RESULT = 'cgm_start_time_result';
  //绑定设备时获取开始时间
  static const String BIND_CGM_START_TIME_RESULT = 'bind_cgm_start_time_result';
  //获取运行时间
  static const String CGM_RUN_TIME_RESULT = 'cgm_run_time_result';
  //绑定设备时获取运行时间
  static const String BIND_CGM_RUN_TIME_RESULT = 'bind_cgm_run_time_result';
  //写入参数
  static const String CGM_WRITE_ALGORITHM_RESULT = 'cgm_write_algorithm_result';
  //读取已经写入参数
  static const String CGM_READ_ALGORITHM_RESULT = 'cgm_read_algorithm_result';
  //获取数据失败, 重试
  static const String HANDLE_COMMAND_ERROR = 'handle_command_error';
  //eaglenos 绑定患者
  static const String EAGLENOS_BIND_PATIENT = 'eaglenos_bind_patient';
  //eaglenos 绑定CGM
  static const String EAGLENOS_BIND_EAGLENOS_DEVICE = 'eaglenos_bind_eaglenos_device';
  //获取3分钟一条的血糖值成功
  static const String EAGLENOS_REALTIME_VALUE = 'eaglenos_realtime_value';
  //获取历史值结果
  static const String EAGLENOS_HISTORY_GLU_RESULT = 'eaglenos_history_glu_result';
  //刷新历史数据
  static const String EAGLENOS_REFRESH_HISTORY_GLU = 'eaglenos_refresh_history_glu';

  //晶捷CGM探头失效
  static const String EAGLENOS_SENSOR_FAILURE = 'eaglenos_sensor_failure';
  //晶捷CGM探头温度异常
  static const String EAGLENOS_TEMPERATURE_ABNORMAL = 'eaglenos_temperature_abnormal';
  //登录后刷新AI健康页面
  static const String LOGIN_REFRESH_AI_HEALTH = 'login_refresh_ai_health';
  //登录后刷新小e助手界面
  static const String LOGIN_REFRESH_ASSISTANT = 'login_refresh_assistant';
  //当前页面在小e助手,通知发送消息
  static const String SEND_SOP_MESSAGE = 'send_sop_message';
  /// 前台收到 SOP 推送且未点击通知时，底栏 AI Tab 显示呼吸灯提示。
  static const String AI_TAB_SOP_BREATHING = 'ai_tab_sop_breathing';
  //晶捷CGM探头已结束
  static const String EAGLENOS_CGM_FINISH = 'eaglenos_cgm_finish';
  static const String BIND_SERVICE_DEVICE_CONNECT = 'bind_service_device_connect';

  /// LibreH / Libre2 NFC 扫描后：跳转 AI 并分析血糖。
  /// arg: `Map`，`phase`=`start` | `uploadDone`；`uploadDone` 时可带 `success` bool。
  static const String NFC_SCAN_AI_ANALYZE = 'nfc_scan_ai_analyze';
}
