import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class BaseUrlConfigPage extends StatefulWidget {
  const BaseUrlConfigPage({super.key});

  @override
  State<BaseUrlConfigPage> createState() => _BaseUrlConfigPageState();
}

class _BaseUrlConfigPageState extends State<BaseUrlConfigPage> {
  static const String TAG = 'BaseUrlConfigPage';

  final TextEditingController _baseUrlController = TextEditingController();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    // 兜底：非测试环境不允许进入
    if (AppConfig.env != Env.TEST) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ToastUtil.showToast('仅测试环境可配置URL');
        if (mounted) Navigator.of(context).pop();
      });
      return;
    }
    _load();
  }

  Future<void> _load() async {
    final value = await LocalStorage.get(LocalStorageKey.BASE_URL_OVERRIDE);
    // 初始化输入框：优先显示已保存覆盖值
    _baseUrlController.text = value ?? '';
    if (mounted) setState(() {});
  }

  String _normalizeToBaseUrl(String raw) {
    String s = raw.trim();
    if (s.isEmpty) return '';

    // 兼容两种输入：IP:PORT 或 http://IP:PORT
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'http://$s';
    }

    // 去掉末尾多余的 /
    s = s.replaceAll(RegExp(r'/*$'), '');
    return s;
  }

  bool _isValidBaseUrl(String baseUrl) {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null) return false;
    if (uri.host.isEmpty) return false;
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;
    return true;
  }

  Future<void> _apply() async {
    final raw = _baseUrlController.text;
    final baseUrl = _normalizeToBaseUrl(raw);

    if (baseUrl.isEmpty) {
      ToastUtil.showToast('请输入 IP:PORT 或完整 http(s) 地址');
      return;
    }
    if (!_isValidBaseUrl(baseUrl)) {
      ToastUtil.showToast('baseUrl 格式不正确');
      return;
    }

    setState(() => _loading = true);
    try {
      await AppConfig.setBaseUrlOverride(baseUrl);
      HttpManager().setBaseUrl(AppConfig.baseUrl);
      LogUtil().logD(tag: TAG, msg: 'baseUrl override applied: $baseUrl');
      ToastUtil.showToast('baseUrl 已更新（当前会话生效）');

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'apply baseUrl failed: $e');
      ToastUtil.showToast('更新失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _clear() async {
    setState(() => _loading = true);
    try {
      await AppConfig.clearBaseUrlOverride();
      HttpManager().setBaseUrl(AppConfig.baseUrl);
      _baseUrlController.text = '';
      ToastUtil.showToast('已恢复当前环境默认地址');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('测试环境 BaseUrl 配置'),
        backgroundColor: COLOR_EAEDF4,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '输入格式兼容：\n1) IP:PORT（如 47.92.242.235:8093）\n2) 完整 http(s) 地址',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_14,
                  color: COLOR_7F7F7F,
                ),
              ),
              SizedBox(height: 16.w),
              TextFormField(
                controller: _baseUrlController,
                keyboardType: TextInputType.url,
                enabled: !_loading,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  color: COLOR_242424,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: COLOR_F6F7FB,
                  hintText: '例如：47.92.242.235:8093 或 http://47.92.242.235:8093',
                  hintStyle: TextStyle(color: COLOR_999999),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.w),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              SizedBox(height: 18.w),
              Row(
                children: [
                  Expanded(
                    child: CommonStyleButton(
                      style: CommonButtonStyles.backButtonStyle,
                      onPressed: _loading ? null : _clear,
                      child: Text(
                        '恢复默认',
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_16,
                          color: COLOR_666666,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: CommonStyleButton(
                      style: CommonButtonStyles.confirmButtonStyle,
                      onPressed: _loading ? null : _apply,
                      child: Text(
                        _loading ? '应用中...' : '保存并应用',
                        style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

