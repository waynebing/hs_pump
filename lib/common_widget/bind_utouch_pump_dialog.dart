import 'dart:async';

import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/utils/ble_scan_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

typedef UtouchPumpBindCallback = Future<bool> Function(
    String sn, String mac, int pairingCode);

typedef UtouchPumpLocalSnBindCallback = Future<bool> Function(String sn);

/// 联影 uAP_550S 泵绑定弹窗。
/// 流程：扫描 → 下拉选择设备 → 确定 → 自动连接 → 输入配对码（如需）→ 成功
///
/// 可选：[onLocalSnBind] 仅输入 SN 本地占位，不走扫描连接（泵页再按 SN 搜连）。
class BindUtouchPumpDialog extends StatefulWidget {
  final UtouchPumpBindCallback onBindSuccess;
  final UtouchPumpLocalSnBindCallback? onLocalSnBind;
  final List<Map<String, dynamic>> initialScanResults;

  const BindUtouchPumpDialog({
    super.key,
    required this.onBindSuccess,
    this.onLocalSnBind,
    this.initialScanResults = const [],
  });

  @override
  State<BindUtouchPumpDialog> createState() => _BindUtouchPumpDialogState();
}

class _BindUtouchPumpDialogState extends State<BindUtouchPumpDialog> {
  static const String _deviceSubtitle = UtouchPumpHelper.defaultEquipmentName;
  static const double _dropdownListHeight = 135;
  /// 协议 §3：读密钥至发送配对码须在 30 秒内完成（以泵侧断开为准）。
  static const Duration _pairingAuthTimeout = Duration(seconds: 30);
  /// 泵/App 计时有偏差：鉴权已进行超过该时长且收到断开，判定为配对超时。
  static const Duration _pairingAuthTimeoutDetectMin = Duration(seconds: 26);
  /// App 兜底略晚于泵 30s，优先处理 native 断开事件，避免重复提示。
  static const Duration _pairingAuthFallbackTimeout = Duration(seconds: 33);

  final List<Map<String, dynamic>> _scanResults = [];
  final Map<String, Map<String, dynamic>> _pendingScanByMac = {};
  String? _selectedMac;
  String? _selectedSn;
  String? _selectedName;
  bool _connecting = false;
  bool _needPairingCode = false;
  final TextEditingController _codeController = TextEditingController();
  final FocusNode _codeFocusNode = FocusNode();
  final TextEditingController _snController = TextEditingController();
  bool _localSnBinding = false;
  int _patientId = -1;
  Timer? _pairingAuthTimer;
  DateTime? _pairingAuthStartedAt;
  bool _pairingAuthResetInProgress = false;

  @override
  void initState() {
    super.initState();
    for (final item in widget.initialScanResults) {
      _ingestScanResult(item);
    }
    if (UtouchPumpChannel.instance.isNativeSupported) {
      UtouchPumpChannel.instance.setEventHandler(_onPumpEvent);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _loadSavedPairingCode();
      });
    }
  }

  @override
  void dispose() {
    _endPairingAuthWindow();
    BleScanCoordinator.instance.endPumpBindScan();
    _codeFocusNode.dispose();
    _codeController.dispose();
    _snController.dispose();
    super.dispose();
  }

  Future<void> _onLocalSnBindTap() async {
    final callback = widget.onLocalSnBind;
    if (callback == null || _localSnBinding || _connecting || _needPairingCode) {
      return;
    }
    final sn = _snController.text.trim();
    if (sn.isEmpty) {
      ToastUtil.showToast('请输入设备 SN');
      return;
    }
    setState(() => _localSnBinding = true);
    try {
      final ok = await callback(sn);
      if (!mounted) return;
      if (ok) {
        _endPairingAuthWindow();
        await UtouchPumpChannel.instance.stopScan();
        if (!mounted) return;
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) {
        setState(() => _localSnBinding = false);
      }
    }
  }

  void _cancelPairingAuthTimer() {
    _pairingAuthTimer?.cancel();
    _pairingAuthTimer = null;
  }

  void _endPairingAuthWindow() {
    _pairingAuthStartedAt = null;
    _cancelPairingAuthTimer();
  }

  bool get _isPairingAuthInProgress =>
      _pairingAuthStartedAt != null && (_connecting || _needPairingCode);

  Duration? get _pairingAuthElapsed {
    final started = _pairingAuthStartedAt;
    if (started == null) return null;
    return DateTime.now().difference(started);
  }

  /// 是否更像泵侧 30s 鉴权超时断开（而非早期连接失败）。
  bool _isLikelyPumpAuthTimeoutDisconnect() {
    final elapsed = _pairingAuthElapsed;
    if (elapsed == null || !_isPairingAuthInProgress) {
      return false;
    }
    if (elapsed >= _pairingAuthTimeout) {
      return true;
    }
    // 已进入配对码阶段且耗时接近 30s：与泵主动断开时间窗对齐
    return _needPairingCode && elapsed >= _pairingAuthTimeoutDetectMin;
  }

  void _beginPairingAuthWindow({bool restartDeadline = true}) {
    if (restartDeadline || _pairingAuthStartedAt == null) {
      _pairingAuthStartedAt = DateTime.now();
    }
    _schedulePairingAuthFallbackTimer();
  }

  /// 兜底：若未收到泵断开事件，略晚于 30s 后仍回到设备列表。
  void _schedulePairingAuthFallbackTimer() {
    _cancelPairingAuthTimer();
    final started = _pairingAuthStartedAt;
    if (started == null) return;
    final elapsed = DateTime.now().difference(started);
    var delay = _pairingAuthFallbackTimeout - elapsed;
    if (delay.isNegative) {
      delay = Duration.zero;
    }
    _pairingAuthTimer = Timer(delay, () {
      if (!mounted || !_isPairingAuthInProgress) return;
      _handlePairingAuthTimeoutFallback();
    });
  }

  Future<void> _handlePairingAuthTimeoutFallback() async {
    if (_pairingAuthResetInProgress) return;
    await _resetToDeviceSelection(toast: '绑定失败，请重新连接');
  }

  Future<void> _handlePairingDisconnectOrError({String? nativeMessage}) async {
    if (_pairingAuthResetInProgress || !_isPairingAuthInProgress) {
      return;
    }
    final toast = _isLikelyPumpAuthTimeoutDisconnect()
        ? '绑定失败，请重新连接'
        : _pairingConnectFailureToast(nativeMessage);
    await _resetToDeviceSelection(toast: toast);
  }

  String _pairingConnectFailureToast(String? nativeMessage) {
    final msg = (nativeMessage ?? '').trim();
    if (msg.isEmpty) return '连接失败';
    return msg;
  }

  /// 回到设备选择列表：断开连接、清空选中与配对码输入，并恢复扫描。
  Future<void> _resetToDeviceSelection({required String toast}) async {
    if (_pairingAuthResetInProgress) return;
    _pairingAuthResetInProgress = true;
    _endPairingAuthWindow();
    _codeFocusNode.unfocus();
    try {
      await UtouchPumpChannel.instance.disconnect();
    } catch (_) {}
    await _clearPairingCodeIfNotBound();
    if (!mounted) {
      _pairingAuthResetInProgress = false;
      return;
    }
    setState(() {
      _connecting = false;
      _needPairingCode = false;
      _selectedMac = null;
      _selectedSn = null;
      _selectedName = null;
    });
    ToastUtil.showToast(toast);
    if (UtouchPumpChannel.instance.isNativeSupported) {
      await BleScanCoordinator.instance.beginPumpBindScan();
    }
    _pairingAuthResetInProgress = false;
  }

  void _requestPairingCodeFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_needPairingCode || _connecting) return;
      _codeFocusNode.requestFocus();
    });
  }

  Future<void> _loadSavedPairingCode() async {
    final patient = await DBUtil().getSinglePatient();
    _patientId = patient?.patientId ?? -1;
    final saved = await LocalStorage.get(
        UtouchPumpHelper.pairingCodeStorageKey(_patientId));
    if ((saved ?? '').isNotEmpty && mounted) {
      _codeController.text = saved!;
    }
  }

  Future<void> _finishBindAfterSessionReady(
    String sn,
    String mac,
    int code,
    Map<String, dynamic> event,
  ) async {
    _endPairingAuthWindow();
    UtouchPumpConnectionCoordinator.instance.installEventHandler();
    final bound = await widget.onBindSuccess(sn, mac, code);
    if (!bound) {
      if (!mounted) return;
      await _resetToDeviceSelection(toast: '请重新选择设备');
      return;
    }
    await UtouchPumpConnectionCoordinator.instance.forwardEvent({
      ...event,
      'sn': sn,
      'mac': mac,
      'pairingCode': code,
    });
    if (mounted) Navigator.of(context).pop(true);
  }

  void _onPumpEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final type = '${event['type'] ?? ''}';
    switch (type) {
      case 'scanResult':
        setState(() => _ingestScanResult(event));
        break;

      case 'pairingCodeRequired':
        setState(() {
          _needPairingCode = true;
          _connecting = false;
        });
        // 鉴权窗口从点击连接开始；此处仅刷新兜底计时，不重置泵侧 30s 起点。
        _beginPairingAuthWindow(restartDeadline: false);
        _requestPairingCodeFocus();
        break;

      case 'sessionReady':
        _endPairingAuthWindow();
        final sn = _bindSnForSession(event);
        final mac = _selectedMac ?? '${event['mac'] ?? ''}';
        final code = int.tryParse(_codeController.text) ??
            (event['pairingCode'] as int? ?? 0);
        _finishBindAfterSessionReady(sn, mac, code, event);
        break;

      case 'pairingCodeResult':
        final result = event['result'];
        if (result == 1) {
          _endPairingAuthWindow();
          return;
        }
        _handlePairingCodeFailure(result == 2);
        break;

      case 'connectionState':
        final state = '${event['state'] ?? ''}';
        if (state == 'DISCONNECTED') {
          _handlePairingDisconnectOrError();
        }
        break;

      case 'error':
        if (_isPairingAuthInProgress) {
          _handlePairingDisconnectOrError(
            nativeMessage: '${event['message'] ?? ''}',
          );
          return;
        }
        setState(() {
          _connecting = false;
          _selectedMac = null;
          _selectedSn = null;
          _selectedName = null;
        });
        ToastUtil.showToast('${event['message'] ?? '连接失败'}');
        _clearPairingCodeIfNotBound();
        break;

      default:
        break;
    }
  }

  String _displaySn(Map<String, dynamic> item) {
    final sn = '${item['sn'] ?? ''}'.trim();
    if (UtouchPumpHelper.isHardwarePumpSn(sn)) return sn;
    return '';
  }

  /// 列表/选择框展示：优先 SN，无 SN 时用广播名，最后用 MAC。
  String _displayLabel(Map<String, dynamic> item) {
    final sn = _displaySn(item);
    if (sn.isNotEmpty) return sn;
    final name = '${item['name'] ?? ''}'.trim();
    if (name.isNotEmpty) return name;
    return '${item['mac'] ?? ''}'.trim();
  }

  String? get _selectedDisplayLabel {
    final sn = _selectedSn?.trim();
    if (sn != null && sn.isNotEmpty && UtouchPumpHelper.isHardwarePumpSn(sn)) {
      return sn;
    }
    final name = _selectedName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return _selectedMac;
  }

  String _bindSnForSession(Map<String, dynamic> event) {
    final selected = _selectedSn?.trim() ?? '';
    if (UtouchPumpHelper.isHardwarePumpSn(selected)) return selected;
    final fromEvent = '${event['sn'] ?? ''}'.trim();
    if (UtouchPumpHelper.isHardwarePumpSn(fromEvent)) return fromEvent;
    return '';
  }

  /// 缓存扫描包；无 SN 时以设备名展示，仍可连接绑定。
  void _ingestScanResult(Map<String, dynamic> event) {
    final mac = '${event['mac'] ?? ''}';
    if (mac.isEmpty) return;
    final label = _displayLabel(event);
    if (label.isEmpty) return;
    _pendingScanByMac[mac] = event;

    final idx = _scanResults.indexWhere((e) => e['mac'] == mac);
    if (idx >= 0) {
      _scanResults[idx] = event;
    } else {
      _scanResults.add(event);
    }
    if (_selectedMac == mac) {
      final sn = _displaySn(event);
      _selectedSn = sn.isNotEmpty ? sn : null;
      _selectedName = '${event['name'] ?? ''}'.trim();
      if (_selectedName?.isEmpty ?? true) {
        _selectedName = null;
      }
    }
  }

  void _onDeviceSelected(Map<String, dynamic> item) {
    if (_connecting || _needPairingCode) return;
    final mac = '${item['mac']}';
    final sn = _displaySn(item);
    final name = '${item['name'] ?? ''}'.trim();
    setState(() {
      _selectedMac = mac;
      _selectedSn = sn.isNotEmpty ? sn : null;
      _selectedName = name.isNotEmpty ? name : null;
      if (sn.isNotEmpty) {
        _snController.text = sn;
      }
    });
  }

  Future<void> _startConnect() async {
    if (_connecting || _needPairingCode || _localSnBinding) return;
    // 未选扫描设备但已输入 SN：走本地占位绑定。
    if (_selectedMac == null &&
        widget.onLocalSnBind != null &&
        _snController.text.trim().isNotEmpty) {
      await _onLocalSnBindTap();
      return;
    }
    if (_selectedMac == null || (_selectedDisplayLabel ?? '').isEmpty) {
      ToastUtil.showToast('请选择胰岛素泵或输入SN号');
      return;
    }
    setState(() => _connecting = true);
    _beginPairingAuthWindow(restartDeadline: true);
    await UtouchPumpChannel.instance.stopScan();
    final savedCode = int.tryParse(_codeController.text);
    await UtouchPumpChannel.instance.connect(
      mac: _selectedMac!,
      sn: _selectedSn ?? _snController.text.trim(),
      pairingCode: savedCode != null && savedCode > 0 ? savedCode : null,
    );
  }

  Future<void> _submitCode() async {
    final code = int.tryParse(_codeController.text);
    if (code == null || code <= 0 || code > 999999) {
      ToastUtil.showToast('请输入正确的配对码');
      return;
    }
    setState(() => _connecting = true);
    _cancelPairingAuthTimer();
    await UtouchPumpChannel.instance.submitPairingCode(code);
  }

  Future<void> _onConfirmTap() async {
    if (_needPairingCode) {
      await _submitCode();
      return;
    }
    await _startConnect();
  }

  Future<void> _clearPairingCodeIfNotBound() async {
    if (_patientId <= 0) {
      return;
    }
    final bound = await DBUtil().getBindDeviceList(
      categoryType: DeviceCategoryType.DEVICE_PUMP,
      status: '1',
    );
    final hasUtouch = bound.any(UtouchPumpHelper.isUtouchPump);
    if (!hasUtouch) {
      await UtouchPumpHelper.clearPairingCode(_patientId);
      if (mounted) {
        _codeController.clear();
      }
    }
  }

  Future<void> _handlePairingCodeFailure(bool canRetry) async {
    if (canRetry) {
      ToastUtil.showToast('配对码错误，请重试');
    } else {
      // 提前结束鉴权窗口，避免紧随其后的 DISCONNECTED 再次弹 Toast。
      _endPairingAuthWindow();
    }
    await _clearPairingCodeIfNotBound();
    if (!mounted) return;
    if (canRetry) {
      setState(() {
        _needPairingCode = true;
        _connecting = false;
      });
      _schedulePairingAuthFallbackTimer();
      _requestPairingCodeFocus();
      return;
    }
    await _resetToDeviceSelection(toast: '配对失败，请重新绑定');
  }

  Future<void> _onCancel() async {
    _endPairingAuthWindow();
    if (UtouchPumpChannel.instance.isNativeSupported &&
        _selectedMac != null &&
        (_needPairingCode || _connecting)) {
      await UtouchPumpChannel.instance.disconnect();
    }
    await UtouchPumpChannel.instance.stopScan();
    await _clearPairingCodeIfNotBound();
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onCancel();
      },
      child: Center(
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Container(
              width: 311.w,
              decoration: ShapeDecoration(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12.w)),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: _onCancel,
                    child: Container(
                      alignment: Alignment.centerRight,
                      padding: EdgeInsets.only(
                        left: 24.w,
                        right: 26.w,
                        top: 24.w,
                      ),
                      child: Image.asset(
                        ImageConfig.iconClearEdit,
                        width: 24.w,
                        height: 24.w,
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(left: 16.w, right: 16.w, bottom: 20.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Text(
                            '胰岛素泵绑定',
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_18,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        SizedBox(height: 2.w),
                        Center(
                          child: Text(
                            _deviceSubtitle,
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_16,
                              color: COLOR_666666,
                            ),
                          ),
                        ),
                        SizedBox(height: 6.w),
                        _buildDeviceInfoCard(),
                        SizedBox(height: 14.w),
                        Text(
                          '请选择胰岛素泵',
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_16,
                            color: Colors.black,
                          ),
                        ),
                        SizedBox(height: 10.w),
                        _buildSelectorRow(),
                        if (!_needPairingCode && !_connecting) ...[
                          SizedBox(height: 8.w),
                          _buildDropdownList(),
                        ],
                        if (_needPairingCode) ...[
                          SizedBox(height: 16.w),
                          _buildPairingCodeSection(),
                        ] else if (_connecting) ...[
                          SizedBox(height: 16.w),
                          _buildConnectingHint(),
                        ],
                        SizedBox(height: 18.w),
                        _buildConfirmButton(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceInfoCard() {
    return Container(
      height: 164.w,
      padding: EdgeInsets.only(left: 12.w, right: 12.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(8.w)),
        border: Border.all(color: COLOR_DCDEE0, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 10.w),
                _buildInfoLine('(01) GTIN:'),
                SizedBox(height: 3.w),
                _buildInfoLine('06XXXXXXXXXX'),
                SizedBox(height: 3.w),
                _buildInfoLine('(240) Material No:'),
                SizedBox(height: 3.w),
                _buildInfoLine('88XXXXXX'),
                SizedBox(height: 3.w),
                _buildInfoLine('(11) MFG:'),
                SizedBox(height: 3.w),
                _buildInfoLine('26XXXX'),
                SizedBox(height: 3.w),
                Text(
                  '(21) Serial No:',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    color: COLOR_333333,
                  ),
                ),
                Text(
                  '64FRXXXXXXXXXXX',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    color: COLOR_333333,
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              SizedBox(height: 23.w),
              Image.asset(
                ImageConfig.imgBindPumpCode,
                width: 100.w,
                height: 100.w,
                ),
              SizedBox(height: 4.w),
              Text('（×××××）',style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_10, color: COLOR_999999,)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoLine(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: CommonTextStyles.TEXT_SIZE_10,
        color: COLOR_999999,
      ),
    );
  }

  Widget _buildSelectorRow() {
    final selectorEnabled =
        !_connecting && !_needPairingCode && !_localSnBinding;
    return Container(
      height: 44.w,
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(8.w)),
        color: selectorEnabled ? Colors.white : COLOR_F6F7FB,
        border: Border.all(
          color: COLOR_DCDEE0,
          width: 1.w,
        ),
      ),
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: _snController,
        enabled: selectorEnabled,
        textInputAction: TextInputAction.done,
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_14,
          color: COLOR_333333,
        ),
        decoration: InputDecoration(
          isDense: true,
          hintText: '请根据SN号选择胰岛素泵',
          hintStyle: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: COLOR_999999,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
        onChanged: (value) {
          // 手动改 SN 时清掉已选扫描设备，便于走本地占位绑定。
          final selected = _selectedSn?.trim() ?? '';
          if (_selectedMac != null && value.trim() != selected) {
            setState(() {
              _selectedMac = null;
              _selectedSn = null;
              _selectedName = null;
            });
          }
        },
        onSubmitted: (_) {
          if (_selectedMac == null) {
            _onLocalSnBindTap();
          }
        },
      ),
    );
  }

  Widget _buildDropdownList() {
    return SizedBox(
      height: _dropdownListHeight.w,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(8.w)),
          color: Colors.white,
          border: Border.all(color: COLOR_DDDDDD, width: 1.w),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: _scanResults.isEmpty
            ? Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 14.w,
                      height: 14.w,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: COLOR_PRIMARY,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      '正在扫描附近设备...',
                      style: TextStyle(
                        fontSize: CommonTextStyles.TEXT_SIZE_14,
                        color: COLOR_999999,
                      ),
                    ),
                  ],
                ),
              )
            : ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: _scanResults.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1.w,
                  thickness: 1.w,
                  color: COLOR_F5F5F5,
                ),
                itemBuilder: (context, index) {
                  final item = _scanResults[index];
                  final mac = '${item['mac']}';
                  final label = _displayLabel(item);
                  final selected = _selectedMac == mac;
                  return InkWell(
                    onTap: () => _onDeviceSelected(item),
                    child: Container(
                      height: 44.w,
                      padding: EdgeInsets.symmetric(horizontal: 12.w),
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: CommonTextStyles.TEXT_SIZE_14,
                                color: selected
                                    ? COLOR_PRIMARY
                                    : COLOR_333333,
                              ),
                              overflow: TextOverflow.ellipsis,
                            )
                          ),
                          if (selected)
                            Icon(Icons.check, color: COLOR_PRIMARY, size: 18.w),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _buildPairingCodeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '配对码 ',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_15,
                color: COLOR_8B8B8B,
              ),
            ),
            Text(
              '*',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_15,
                color: COLOR_E03336,
              ),
            ),
          ],
        ),
        SizedBox(height: 8.w),
        Container(
          height: 44.w,
          padding: EdgeInsets.only(left: 10.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(8.w)),
            color: COLOR_F6F7FB,
          ),
          child: TextField(
            controller: _codeController,
            focusNode: _codeFocusNode,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            readOnly: _connecting,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_242424,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: '请输入配对码',
              hintStyle: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_A9A9A9,
              ),
              filled: true,
              fillColor: COLOR_F6F7FB,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildConnectingHint() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 14.w,
          height: 14.w,
          child: CircularProgressIndicator(
            strokeWidth: 1.5,
            color: COLOR_PRIMARY,
          ),
        ),
        SizedBox(width: 8.w),
        Text(
          '正在连接...',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: COLOR_PRIMARY,
          ),
        ),
      ],
    );
  }

  Widget _buildConfirmButton() {
    final disabled = _connecting && !_needPairingCode;
    return SizedBox(
      height: 44.w,
      width: double.infinity,
      child: CommonStyleButton(
        style: CommonButtonStyles.mainButtonStyle,
        onPressed: disabled ? null : _onConfirmTap,
        child: Text(
          _needPairingCode ? '绑定' : '确定',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_14,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
