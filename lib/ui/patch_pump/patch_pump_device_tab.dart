import 'dart:async';
import 'dart:io';

import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_proto_icons.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:ecare_health_flutter/utils/login_flow_coordinator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// 贴敷泵「我的」页：账户 + 设备卡 + 服务协议 / 隐私政策。对照原型 profile。
class PatchPumpMineTab extends StatefulWidget {
  const PatchPumpMineTab({
    super.key,
    required this.snapshot,
    required this.onStartWear,
    required this.onEndWear,
  });

  final PatchPumpSnapshot snapshot;
  final VoidCallback onStartWear;
  final VoidCallback onEndWear;

  @override
  State<PatchPumpMineTab> createState() => _PatchPumpMineTabState();
}

class _PatchPumpMineTabState extends State<PatchPumpMineTab> {
  String _name = '点击登录';
  String _mobile = '';
  String _avatarPath = '';
  bool _isLoggedIn = false;
  bool _openingAccount = false;

  @override
  void initState() {
    super.initState();
    EventBus().on(EventBusName.REFRESH_LOGIN_INFO, _onLoginChanged);
    unawaited(_loadAccount());
  }

  @override
  void dispose() {
    EventBus().off(EventBusName.REFRESH_LOGIN_INFO, _onLoginChanged);
    super.dispose();
  }

  void _onLoginChanged(dynamic _) => unawaited(_loadAccount());

  Future<void> _loadAccount() async {
    final loggedIn = await LoginUtils.isLogin();
    final patient = loggedIn ? await DBUtil().getSinglePatient() : null;
    final name = patient?.patientName.trim() ?? '';
    final mobile = patient?.mobile?.trim() ?? '';
    var avatar = '';
    final patientId = patient?.patientId;
    if (patientId != null && patientId > 0) {
      avatar = await LocalStorage.get(
              '${LocalStorageKey.AVATAR_FILE_PATH}_$patientId') ??
          '';
      if (avatar.isNotEmpty && !File(avatar).existsSync()) {
        avatar = '';
      }
    }
    if (!mounted) return;
    setState(() {
      _isLoggedIn = loggedIn;
      _name = loggedIn ? (name.isNotEmpty ? name : '用户') : '点击登录';
      _mobile = mobile;
      _avatarPath = avatar;
    });
  }

  Future<void> _openAccount() async {
    if (_openingAccount) return;
    _openingAccount = true;
    try {
      final loggedIn = await LoginUtils.isLogin();
      if (!mounted) return;
      if (loggedIn) {
        await Get.toNamed<void>(Routes.PATIENT_EDIT_PAGE, arguments: 0);
      } else {
        await LoginFlowCoordinator.instance.login();
      }
      if (mounted) await _loadAccount();
    } finally {
      _openingAccount = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const ColoredBox(
          color: patchPumpTitleBarBg,
          child: SafeArea(
            bottom: false,
            child: SizedBox(width: double.infinity, height: 0),
          ),
        ),
        ColoredBox(
          color: patchPumpTitleBarBg,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: patchPumpHomeBorder),
              ),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 50.w,
              child: Center(
                child: Text(
                  '我的',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_17,
                    fontWeight: FontWeight.w600,
                    color: patchPumpHomeTextMain,
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(16.w, 4.w, 16.w, 24.w),
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const ValueKey('patch_pump_account_entry'),
                  onTap: _openAccount,
                  borderRadius: BorderRadius.circular(12.w),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(2.w, 8.w, 2.w, 16.w),
                    child: Row(
                      children: [
                        _Avatar(path: _avatarPath),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isLoggedIn ? _name : '点击登录',
                                style: TextStyle(
                                  fontSize: 17.w,
                                  fontWeight: FontWeight.w700,
                                  color: patchPumpHomeTextMain,
                                ),
                              ),
                              if (_mobile.isNotEmpty) ...[
                                SizedBox(height: 3.w),
                                Text(
                                  _mobile,
                                  style: TextStyle(
                                    fontSize: 12.5.w,
                                    color: patchPumpHomeTextSub,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          size: 20.w,
                          color: patchPumpHomeTextSub,
                          semanticLabel: _isLoggedIn ? '个人资料' : '登录',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // _ProfileDeviceCard(
              //   snapshot: widget.snapshot,
              //   onStartWear: widget.onStartWear,
              //   onEndWear: widget.onEndWear,
              // ),
              SizedBox(height: 24.w),
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.w),
                  boxShadow: patchPumpHomeCardShadows(),
                ),
                child: Column(
                  children: [
                    _SettingsLinkRow(
                      leading: PatchPumpDocIcon(
                        color: patchPumpHomeTextMain,
                        size: 16.w,
                      ),
                      title: '服务协议',
                      onTap: () => Get.toNamed(Routes.SERVICE_AGREEMENT_PAGE),
                    ),
                    Container(height: 1, color: patchPumpHomeBorder),
                    _SettingsLinkRow(
                      leading: PatchPumpShieldIcon(
                        color: patchPumpHomeTextMain,
                        size: 16.w,
                      ),
                      title: '隐私政策',
                      onTap: () => Get.toNamed(Routes.PRIVACY_POLICY_PAGE),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final size = 46.w;
    if (path.isNotEmpty) {
      return ClipOval(
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: patchPumpHomePrimaryLight,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.person_outline,
        size: 24.w,
        color: patchPumpHomePrimary,
      ),
    );
  }
}

class _ProfileDeviceCard extends StatelessWidget {
  const _ProfileDeviceCard({
    required this.snapshot,
    required this.onStartWear,
    required this.onEndWear,
  });

  final PatchPumpSnapshot snapshot;
  final VoidCallback onStartWear;
  final VoidCallback onEndWear;

  @override
  Widget build(BuildContext context) {
    final bound = snapshot.isBound;
    return Material(
      color: const Color(0xFFEEF1F6),
      borderRadius: BorderRadius.circular(16.w),
      child: InkWell(
        onTap: bound ? null : onStartWear,
        borderRadius: BorderRadius.circular(16.w),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.w),
          child: bound ? _boundBody() : _emptyBody(),
        ),
      ),
    );
  }

  Widget _emptyBody() {
    return Column(
      children: [
        Text(
          '暂无绑定设备',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_12,
            color: patchPumpHomeTextSub,
          ),
        ),
        SizedBox(height: 10.w),
        SizedBox(
          height: 32.w,
          child: ElevatedButton(
            onPressed: onStartWear,
            style: ElevatedButton.styleFrom(
              backgroundColor: patchPumpHomePrimary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.w),
              ),
            ),
            child: Text(
              '开始佩戴',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _boundBody() {
    return Column(
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                snapshot.sn.isEmpty ? '--' : snapshot.sn,
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_12,
                  color: patchPumpHomeTextSub,
                ),
              ),
            ),
            SizedBox(width: 8.w),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6.w),
              ),
              child: Text(
                '胰岛素泵',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_11,
                  color: patchPumpHomeTextSub,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 10.w),
        Row(
          children: [
            Expanded(
              child: Text(
                'HesiPod 100',
                style: TextStyle(
                  fontSize: CommonTextStyles.TEXT_SIZE_16,
                  fontWeight: FontWeight.w700,
                  color: patchPumpHomeTextMain,
                ),
              ),
            ),
            GestureDetector(
              onTap: onEndWear,
              child: SizedBox(
                width: 30.w,
                height: 30.w,
                child: Icon(
                  Icons.delete_outline,
                  size: 18.w,
                  color: patchPumpHomeTextSub,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SettingsLinkRow extends StatelessWidget {
  const _SettingsLinkRow({
    required this.leading,
    required this.title,
    required this.onTap,
  });

  final Widget leading;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.w),
        child: Row(
          children: [
            leading,
            SizedBox(width: 10.w),
            Expanded(
              child: Text(title,
                  style: TextStyle(
                      fontSize: 14.5.w, color: patchPumpHomeTextMain)),
            ),
            SizedBox(width: 6.w),
            Icon(Icons.chevron_right, size: 16.w, color: patchPumpHomeTextSub),
          ],
        ),
      ),
    );
  }
}
