import 'package:ecare_health_flutter/ui/ai_assistant/ai_assistant_page.dart';
import 'package:ecare_health_flutter/ui/ai_health/health_weekly_details/health_weekly_details_page.dart';
import 'package:ecare_health_flutter/ui/ai_health/health_weekly_history/health_weekly_history_page.dart';
import 'package:ecare_health_flutter/ui/bgm_glucose/bgm_glucose_page.dart';
import 'package:ecare_health_flutter/ui/bgm_glucose/history/bgm_history_page.dart';
import 'package:ecare_health_flutter/ui/bgm_glucose/manual/add_glucose_page.dart';
import 'package:ecare_health_flutter/ui/biochemical/history/biochemical_history_page.dart';
import 'package:ecare_health_flutter/ui/biochemical/biochemical_page.dart';
import 'package:ecare_health_flutter/ui/biochemical/manual/biochemical_manual_page.dart';
import 'package:ecare_health_flutter/ui/feed_back/feed_back_page.dart';
import 'package:ecare_health_flutter/ui/glucose_history/history_view.dart';
import 'package:ecare_health_flutter/ui/glucose_measure/glucose_view.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_index_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_page.dart';
import 'package:ecare_health_flutter/ui/hospital_link/department_select_page.dart';
import 'package:ecare_health_flutter/ui/hospital_link/hospital_link_bound_page.dart';
import 'package:ecare_health_flutter/ui/hospital_link/hospital_link_form_page.dart';
import 'package:ecare_health_flutter/ui/hospital_link/hospital_link_success_page.dart';
import 'package:ecare_health_flutter/ui/hospital_link/hospital_select_page.dart';
import 'package:ecare_health_flutter/ui/index_page/index_page.dart';
import 'package:ecare_health_flutter/ui/mobile_code_login/code_login_view.dart';
import 'package:ecare_health_flutter/ui/my_device/my_device_view.dart';
import 'package:ecare_health_flutter/ui/my_qr_code/my_qr_code_page.dart';
import 'package:ecare_health_flutter/ui/patient_edit/patient_edit_view.dart';
import 'package:ecare_health_flutter/ui/privacy_policy/privacy_policy_view.dart';
import 'package:ecare_health_flutter/ui/scan_bind_doctor/scan_bind_doctor_page.dart';
import 'package:ecare_health_flutter/ui/service_agreement/service_agreement_view.dart';
import 'package:ecare_health_flutter/ui/splash/splash_view.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/basal_setting/utouch_basal_setting_page.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/bolus_setting/utouch_bolus_setting_page.dart';
import 'package:ecare_health_flutter/ui/utouch_insulin_pump/insulin_record/utouch_insulin_record_page.dart';
import 'package:ecare_health_flutter/ui/upload_data/upload_data_view.dart';
import 'package:get/get.dart';

import 'package:ecare_health_flutter/ui/change_url/base_url_config_page.dart';

class Routes {
  static String SPLASH_PAGE = '/';
  //主界面
  static String INDEX_PAGE = '/INDEX_PAGE';
  //CGM测量页面
  static String GLUCOSE_MEASURE_PAGE = '/GLUCOSE_MEASURE_PAGE';
  //历史血糖页面
  static String GLUCOSE_HISTORY_PAGE = '/GLUCOSE_HISTORY_PAGE';
  //隐私政策页面
  static String PRIVACY_POLICY_PAGE = '/PRIVACY_POLICY_PAGE';
  //服务协议页面
  static String SERVICE_AGREEMENT_PAGE = '/SERVICE_AGREEMENT_PAGE';
  //我的设备
  static String MY_DEVICE_PAGE = '/MY_DEVICE_PAGE';
  //验证码登录页面
  static String CODE_LOGIN_PAGE = '/CODE_LOGIN_PAGE';
  //上传院内页面
  static String UPLOAD_DATA_PAGE = '/UPLOAD_DATA_PAGE';
  //基本信息页面
  static String PATIENT_EDIT_PAGE = '/PATIENT_EDIT_PAGE';
  //BGM血糖界面
  static String BGM_GLUCOSE_PAGE = '/BGM_GLUCOSE_PAGE';
  //血脂/其他 界面
  static String BLOOD_LIPIDS_PAGE = '/BLOOD_LIPIDS_PAGE';
  //血脂/其他 更多数据界面
  static String BIOCHEMICAL_HISTORY_PAGE = '/BIOCHEMICAL_HISTORY_PAGE';
  //新增血脂/其他 界面
  static String BIOCHEMICAL_MANUAL_PAGE = '/BIOCHEMICAL_MANUAL_PAGE';
  //手动录入血糖
  static String GLUCOSE_MANUAL_PAGE = '/GLUCOSE_MANUAL_PAGE';
  //BGM血糖历史界面
  static String BGM_GLUCOSE_HISTORY_PAGE = '/BGM_GLUCOSE_HISTORY_PAGE';
  //我的二维码界面
  static String MY_QR_CODE_PAGE = '/MY_QR_CODE_PAGE';
  //扫描二维码界面
  static String SCAN_BARCODE_PAGE = '/SCAN_BARCODE_PAGE';
  //关联医院-选择医院
  static String HOSPITAL_LINK_HOSPITAL_PAGE = '/HOSPITAL_LINK_HOSPITAL_PAGE';
  //关联医院-选择科室
  static String HOSPITAL_LINK_DEPARTMENT_PAGE =
      '/HOSPITAL_LINK_DEPARTMENT_PAGE';
  //关联医院-关联信息
  static String HOSPITAL_LINK_FORM_PAGE = '/HOSPITAL_LINK_FORM_PAGE';
  //关联医院-关联成功
  static String HOSPITAL_LINK_SUCCESS_PAGE = '/HOSPITAL_LINK_SUCCESS_PAGE';
  //关联医院-已绑定信息
  static String HOSPITAL_LINK_BOUND_PAGE = '/HOSPITAL_LINK_BOUND_PAGE';
  //意见反馈界面
  static String FEED_BACK_PAGE = '/FEED_BACK_PAGE';

  /// 测试环境：运行时覆盖 baseUrl（输入 IP）
  static String BASE_URL_CONFIG_PAGE = '/BASE_URL_CONFIG_PAGE';
  //健康周报页面
  static String HEALTH_WEEKLY_DETAILS_PAGE = '/HEALTH_WEEKLY_DETAILS_PAGE';
  //历史周报页面
  static String HEALTH_WEEKLY_HISTORY_PAGE = '/HEALTH_WEEKLY_HISTORY_PAGE';
  //小e助手页面
  static String AI_ASSISTANT_PAGE = '/AI_ASSISTANT_PAGE';
  //贴敷泵独立壳（数据 / 设备）
  static String PATCH_PUMP_INDEX_PAGE = '/PATCH_PUMP_INDEX_PAGE';
  //贴敷泵首页内容（不含底栏）
  static String PATCH_PUMP_PAGE = '/PATCH_PUMP_PAGE';
  //联影泵基础率设置
  static String UTOUCH_BASAL_SETTING_PAGE = '/UTOUCH_BASAL_SETTING_PAGE';
  //联影泵大剂量设置
  static String UTOUCH_BOLUS_SETTING_PAGE = '/UTOUCH_BOLUS_SETTING_PAGE';
  //联影泵胰岛素记录
  static String UTOUCH_INSULIN_RECORD_PAGE = '/UTOUCH_INSULIN_RECORD_PAGE';
}

class PageConfig {
  static final pages = [
    GetPage(name: Routes.SPLASH_PAGE, page: () => SplashPage()),
    GetPage(name: Routes.INDEX_PAGE, page: () => IndexPage()),
    GetPage(
        name: Routes.GLUCOSE_MEASURE_PAGE, page: () => GlucoseMeasurePage()),
    GetPage(
        name: Routes.GLUCOSE_HISTORY_PAGE, page: () => GlucoseHistoryPage()),
    GetPage(name: Routes.PRIVACY_POLICY_PAGE, page: () => PrivacyPolicyPage()),
    GetPage(
        name: Routes.SERVICE_AGREEMENT_PAGE,
        page: () => ServiceAgreementPage()),
    GetPage(name: Routes.MY_DEVICE_PAGE, page: () => MyDevicePage()),
    GetPage(name: Routes.CODE_LOGIN_PAGE, page: () => CodeLoginPage()),
    GetPage(name: Routes.UPLOAD_DATA_PAGE, page: () => UploadDataPage()),
    GetPage(name: Routes.PATIENT_EDIT_PAGE, page: () => PatientEditPage()),
    GetPage(name: Routes.BGM_GLUCOSE_PAGE, page: () => BgmGlucosePage()),
    GetPage(name: Routes.BLOOD_LIPIDS_PAGE, page: () => BiochemicalPage()),
    GetPage(
        name: Routes.BIOCHEMICAL_HISTORY_PAGE,
        page: () => BiochemicalHistoryPage()),
    GetPage(
        name: Routes.BIOCHEMICAL_MANUAL_PAGE,
        page: () => BiochemicalManualPage()),
    GetPage(name: Routes.GLUCOSE_MANUAL_PAGE, page: () => AddGlucosePage()),
    GetPage(
        name: Routes.BGM_GLUCOSE_HISTORY_PAGE, page: () => BgmHistoryPage()),
    GetPage(name: Routes.MY_QR_CODE_PAGE, page: () => MyQrCodePage()),
    GetPage(name: Routes.SCAN_BARCODE_PAGE, page: () => ScanPage()),
    GetPage(
        name: Routes.HOSPITAL_LINK_HOSPITAL_PAGE,
        page: () => const HospitalSelectPage()),
    GetPage(
        name: Routes.HOSPITAL_LINK_DEPARTMENT_PAGE,
        page: () => const DepartmentSelectPage()),
    GetPage(
        name: Routes.HOSPITAL_LINK_FORM_PAGE,
        page: () => const HospitalLinkFormPage()),
    GetPage(
        name: Routes.HOSPITAL_LINK_SUCCESS_PAGE,
        page: () => const HospitalLinkSuccessPage()),
    GetPage(
        name: Routes.HOSPITAL_LINK_BOUND_PAGE,
        page: () => const HospitalLinkBoundPage()),
    GetPage(name: Routes.FEED_BACK_PAGE, page: () => FeedBackPage()),
    GetPage(name: Routes.BASE_URL_CONFIG_PAGE, page: () => BaseUrlConfigPage()),
    GetPage(
        name: Routes.HEALTH_WEEKLY_DETAILS_PAGE,
        page: () => HealthWeeklyDetailsPage()),
    GetPage(
        name: Routes.HEALTH_WEEKLY_HISTORY_PAGE,
        page: () => HealthWeeklyHistoryPage()),
    GetPage(name: Routes.AI_ASSISTANT_PAGE, page: () => AiAssistantPage()),
    GetPage(
        name: Routes.PATCH_PUMP_INDEX_PAGE,
        page: () => const PatchPumpIndexPage()),
    GetPage(name: Routes.PATCH_PUMP_PAGE, page: () => const PatchPumpPage()),
    GetPage(
        name: Routes.UTOUCH_BASAL_SETTING_PAGE,
        page: () => const UtouchBasalSettingPage()),
    GetPage(
        name: Routes.UTOUCH_BOLUS_SETTING_PAGE,
        page: () => const UtouchBolusSettingPage()),
    GetPage(
        name: Routes.UTOUCH_INSULIN_RECORD_PAGE,
        page: () => const UtouchInsulinRecordPage()),
  ];
}
