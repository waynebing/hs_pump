import 'package:flutter/material.dart';

import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';

enum Env {
  FORMAL,
  DEV,
  TEST,
  VERIFY,
  EAGLENOS,
}

class AppConfig {
  //极光推送appkey
  static String get JPUSH_APPKEY => '6efb75ecf94df65e06eb2657';
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static Env? env;

  /// 测试环境运行时覆盖的 baseUrl（优先级高于 env 默认值）
  static String? _baseUrlOverride;

  static String get baseUrl {
    final override = _baseUrlOverride;
    if (override != null && override.isNotEmpty) {
      return override;
    }
    switch (env) {
      case Env.FORMAL: //正式环境
        return 'http://libre.hesicare.cn';
      case Env.TEST: //测试环境
        return 'http://47.92.242.235:8093';
      case Env.DEV: //开发环境
        // return 'http://47.92.242.235:8090';
        return 'http://39.98.139.64:8090';
      case Env.VERIFY: //验证环境
        return 'http://192.168.110.253:8096';
      case Env.EAGLENOS: //晶捷演示环境
        return 'http://47.98.127.207:8093';
      default:
        return 'http://libre.hesicare.cn';
    }
  }

  static String get aiBaseUrl {
    switch (env) {
      case Env.DEV: //开发环境
        // return 'http://192.168.110.127:11088';
        return 'http://221.237.11.62:11088';
      case Env.TEST: //测试环境
        // return 'http://192.168.110.127:12088';
        return 'http://221.237.11.62:12088';
      case Env.FORMAL: //线上环境
        return 'http://patient.ai.hesicare.cn';
      case Env.VERIFY:
        return 'http://47.92.219.124:10088';
      default:
        return 'http://192.168.110.127:12088';
    }
  }

  /// 院内医院/科室接口地址。绑定仍使用院外 [baseUrl]。
  static String get inHospitalBaseUrl {
    switch (env) {
      case Env.DEV: //开发环境
        return 'http://39.98.139.64:8090';
      case Env.TEST: //测试环境
        return 'http://39.98.139.64:8091';
      case Env.FORMAL: //正式环境，待后端提供独立地址
        return 'http://cloud.hesicare.cn:8088';
      case Env.VERIFY:
        return 'http://192.168.110.253:8088';
      case Env.EAGLENOS:
        return 'http://39.98.139.64:8090';
      default:
        return 'http://39.98.139.64:8090';
    }
  }

  //区分打包环境
  static bool get isDev {
    return env == Env.DEV;
  }

  /// 启动时加载覆盖的 baseUrl
  static Future<void> loadBaseUrlOverride() async {
    final value = await LocalStorage.get(LocalStorageKey.BASE_URL_OVERRIDE);
    if (value != null && value.isNotEmpty) {
      _baseUrlOverride = value;
    } else {
      _baseUrlOverride = null;
    }
  }

  /// 保存覆盖的 baseUrl，并立即生效到 getter
  static Future<void> setBaseUrlOverride(String baseUrl) async {
    _baseUrlOverride = baseUrl;
    await LocalStorage.save(LocalStorageKey.BASE_URL_OVERRIDE, baseUrl);
  }

  /// 清除覆盖，回落到 env 默认 baseUrl
  static Future<void> clearBaseUrlOverride() async {
    _baseUrlOverride = null;
    await LocalStorage.remove(LocalStorageKey.BASE_URL_OVERRIDE);
  }

  // ======================== MQTT 配置 ========================

  /// MQTT Broker IP/域名
  static String get mqttServer {
    switch (env) {
      case Env.FORMAL:
        return '192.168.110.253'; // TODO: 替换为正式环境 Broker 地址
      case Env.TEST:
        return '192.168.110.253';
      case Env.DEV:
        return '192.168.110.253';
      default:
        return '192.168.110.253';
    }
  }

  /// MQTT Broker 端口
  static int get mqttPort => 1883;

  /// MQTT 登录用户名（Broker 未开启认证时可为空）
  static String get mqttUsername => '';

  /// MQTT 登录密码
  static String get mqttPassword => '';
}
