class CommonNetUrl {
  /*
  * 1.0上传CGM血糖数据，老接口：api/outpatient/cgm/upload
  * 6.1.1 对接到院外，更新接口url
  */
  static const String uploadCgmData = '/api/ecare/v1/cgm/upload';

  /*
  * 1.0获取CGM报告图片地址，老接口：api/outpatient/cgm/image
  * 6.1.1 对接到院外，更新接口url
  */
  static const String getCgmImage = '/api/ecare/v1/cgm/image';

  /*
  * 1.0下载指定患者和传感器的CGM血糖数据，老接口：api/outpatient/cgm/data/list
  * 6.1.1 对接到院外，更新接口url
  */
  static const String downloadCgmData = '/api/ecare/v1/cgm/data/list';

  //6.1.1 从服务器获取基本配置
  static const String getConfig = '/api/ecare/v1/config';

  //6.1.1 同步当前CGM设备的激活信息
  static const String uploadCgmState = '/api/ecare/v1/cgm/active';

  //6.1.1 登录
  static const String login = '/api/ecare/v1/login';

  //6.1.1 获取验证码
  static const String getMobileCode = '/api/common/v1/getMobileCode';

  //6.1.1 获取患者信息
  static const String getPatientInfo = '/api/ecare/v1/patient/info';

  //6.1.1 修改患者信息
  static const String modifyPatientInfo = '/api/ecare/v1/patient/edit';

  //6.1.1 胰岛素泵绑定患者
  static const String bindPump = '/api/ecare/v1/pump/bind';

  //6.1.1 保存胰岛素泵信息
  static const String savePumpInfo = '/api/ecare/v1/pump/savePumpInfo';

  //6.1.1 保存胰岛素泵报警信息
  static const String savePumpAlert = '/api/ecare/v1/pump/savePumpAlertInfo';

  //6.1.1 保存胰岛素泵执行记录
  static const String savePumpExecution = '/api/ecare/v1/pump/saveExecution';

  ///6.1.2 新增接口
  //生化分析仪绑定患者
  static const String bindAnalyzer = '/api/ecare/v1/analyzer/bind';
  //批量上传血糖记录
  static const String uploadBgmGlucose = '/api/ecare/v1/bloodGlucose/upload';
  //批量上传血脂记录
  static const String uploadBloodLipid = '/api/ecare/v1/bloodLipid/upload';
  //批量上传血酮记录
  static const String uploadBloodKetone = '/api/ecare/v1/bloodKetone/upload';
  //批量上传尿酸记录
  static const String uploadUricAcid = '/api/ecare/v1/uricAcid/upload';
  //获取血糖历史数据
  static const String bloodGlucoseList = '/api/ecare/v1/bloodGlucose/list';
  //获取血脂,血酮,尿酸历史数据
  static const String analyzerDataList = '/api/ecare/v1/analyzer/data/list';
  //获取最新的血脂,血酮,尿酸数据
  static const String analyzerDataLatest = '/api/ecare/v1/analyzer/data/latest';
  //扫码绑定医生
  static const String bindDoctor = '/api/ecare/v1/patient/bind';
  //手动绑定医院科室，医生非必填
  static const String bindDoctorV2 = '/api/ecare/v2/patient/bind';

  //院内医院科室列表
  static const String inHospitalDeptList = '/api/v1/dept/list';

  //向服务器请求设备的code参数（连接码 + 算法参数）
  static const String cgmConnCode = '/api/ecare/v1/cgm/getEquipmentConnCode';

  ///AI相关接口
  //用户登录
  static const String aiLogin = '/v1/login';
  //获取用户信息
  static const String aiGetUserInfo = '/v1/user';
  //同步医院科室关联信息到 AI 后端
  static const String aiBindDoctor = '/v1/doctors/bind';
  //更新用户信息
  static const String aiUpdateUserInfo = '/v1/users/';
  //获取报告列表
  static const String aiGetReports = '/v1/reports';
  //获取报告详情 "/v1/reports/{reportId}"
  static const String aiGetReportsDetails = '/v1/reports/';
  // 获取猜你想问数据
  static const String aiGuessQuestion = '/v1/generateQuestion';
  // 创建会话（目前未使用，由服务端自动管理会话）
  static const String aiCreateDialogue = '/v1/sessions';
  // 获取会话列表
  static const String aiGetDialogue = '/v1/sessions';
  // 发送消息
  static const String aiSendMessage = '/v1/chat';
  // SOP完成以后调用, 防止追问
  static const String sopAdvice = '/v1/sop/advice';
  // 获取历史对话
  static const String aiHistoryDialogue = '/v1/chats';
  // SOP 提交答案（逐题，与 AI 同 10088 端口）
  static const String sopSessionAnswer = '/v1/sop/answer';
  // SOP 结束后更新用户 Profile
  static const String sopComplete = '/v1/sop/complete';
  //数据上报
  static const String aiUploadGluData = '/v1/data/upload';
  //获取数据 hours=12&days=7&limit=100
  static const String aiGetCluData = '/v1/data';
  //文件上传
  static const String aiUploadFiles = '/v1/uploadFiles';
  // OSS 直传预签名（App 压缩后直传，避免经业务服务器中转）
  static const String aiOssUploadSign = '/v1/oss/upload-sign';

  /// 过去 12 小时血糖概览（非 SOP，与聊天/SOP 提交接口分离）
  static const String glucoseOverview = '/v1/glucose/overview';

  /// 概览配套基础信息采集答案提交
  static const String glucoseOverviewAnswer = '/v1/glucose/overview/answer';

  /// 概览 C1 分析建议（SSE 流式）
  static const String glucoseOverviewAdvice = '/v1/glucose/overview/advice';

  /// 胰岛素泵数据镜像上传 AI（路径不含 ecare/v1，与主站接口区分）
  static const String aiBindPump = '/api/pump/bind';
  static const String aiSavePumpInfo = '/api/pump/savePumpInfo';
  static const String aiSavePumpAlert = '/api/pump/savePumpAlertInfo';
  static const String aiSavePumpExecution = '/api/pump/saveExecution';
  static const String aiSavePumpPresetValue = '/api/pump/savePresetValue';

  //获取CGM分页数据
  static const String cgmDatalist = '/api/ecare/v2/cgm/data/list';
  //获取胰岛素泵记录（按日期分组）
  static const String pumpDataByDate = '/api/ecare/v2/pump/dataByDate';
  //保存胰岛素泵大剂量和基础率预设值
  static const String savePumpPresetValue =
      '/api/ecare/v2/pump/savePresetValue';
  //解绑CGM
  static const String unBindCgmState = '/api/ecare/v1/cgm/unbind';

  //6.1.6新增 文件上传
  static const String fileUpload = '/api/ecare/v1/fileUpload';
  //6.1.6新增 意见反馈
  static const String feedback = '/api/ecare/v1/patient/feedback';
  //6.1.6新增 注销账户
  static const String deleteAccount = '/api/ecare/v1/patient/deleteAccount';
  //6.1.6新增 退出登录
  static const String logout = '/api/ecare/v1/logout';
}
