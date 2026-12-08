import 'dart:async';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_scan_filter.dart';

import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_sn.dart';
import 'package:ecare_health_flutter/pump/patch/presentation/patch_pump_view_model.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_proto_icons.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_scan_page.dart';
import 'package:ecare_health_flutter/ui/patch_pump/patch_pump_ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class PatchPumpBindSelection {
  const PatchPumpBindSelection({
    required this.sn,
    this.mac,
  });

  final String sn;
  final String? mac;
}

class _ScannedPump {
  const _ScannedPump({
    required this.mac,
    required this.sn,
    required this.name,
  });

  final String mac;
  final String sn;
  final String name;
}

/// 贴敷泵绑定弹窗，对照原型 `bindPumpModal`。
class PatchPumpBindDialog extends StatefulWidget {
  const PatchPumpBindDialog({super.key, required this.viewModel, this.now});

  final PatchPumpViewModel viewModel;
  final DateTime Function()? now;

  @override
  State<PatchPumpBindDialog> createState() => _PatchPumpBindDialogState();
}

enum _BindPhase { discovering, multi, form }

class _PatchPumpBindDialogState extends State<PatchPumpBindDialog> {
  static const String _productName = 'HesiPod 100';
  static const Duration _discoverSettle = Duration(milliseconds: 1800);

  final TextEditingController _snController = TextEditingController();
  final FocusNode _snFocus = FocusNode();
  final Map<String, _ScannedPump> _devicesByMac = {};
  StreamSubscription<Map<String, dynamic>>? _scanSub;
  Timer? _discoverTimer;
  Timer? _expiryTimer;
  final Map<String, DateTime> _lastSeen = {};
  bool _acceptScanResults = false;
  String? _scanError;
  String? _selectedMac;
  bool _scanIconEnabled = false;
  bool _openingScan = false;
  bool _retrying = false;
  _BindPhase _phase = _BindPhase.discovering;

  String? get _normalizedSn =>
      PatchPumpSn.normalize(_snController.text) ??
      PatchPumpSn.parse(_snController.text);

  bool get _canConfirm =>
      _selectedMac != null || (_normalizedSn ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    _snFocus.addListener(() {
      if (mounted) setState(() {});
    });
    _snController.addListener(() {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_startScan());
      Future<void>.delayed(const Duration(milliseconds: 400), () {
        if (mounted) setState(() => _scanIconEnabled = true);
      });
    });
  }

  @override
  void dispose() {
    _discoverTimer?.cancel();
    _expiryTimer?.cancel();
    _acceptScanResults = false;
    unawaited(_scanSub?.cancel());
    _snFocus.dispose();
    _snController.dispose();
    super.dispose();
  }

  Future<void> _startScan({bool settle = true}) async {
    _acceptScanResults = false;
    _discoverTimer?.cancel();
    _expiryTimer?.cancel();
    await _scanSub?.cancel();
    await widget.viewModel.stopScan();
    if (!mounted) return;
    setState(() {
      _devicesByMac.clear();
      _lastSeen.clear();
      _selectedMac = null;
      _scanError = null;
      _phase = _BindPhase.discovering;
    });
    _scanSub = widget.viewModel.scanResults.listen(_onScanResult);
    _acceptScanResults = true;
    try {
      final started = await widget.viewModel.startScan();
      if (!mounted || !_acceptScanResults) {
        await widget.viewModel.stopScan();
        return;
      }
      if (!started) throw StateError('scan not started');
      if (settle) _scheduleDiscoverSettle();
      _expiryTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_acceptScanResults) return;
        final cutoff = (widget.now?.call() ?? DateTime.now())
            .subtract(const Duration(seconds: 4));
        final expired = _lastSeen.keys
            .where((key) => _lastSeen[key]!.isBefore(cutoff))
            .toList();
        if (expired.isEmpty) return;
        setState(() {
          for (final key in expired) {
            _devicesByMac.remove(key);
            _lastSeen.remove(key);
            if (_selectedMac == key) _selectedMac = null;
          }
        });
        if (_phase != _BindPhase.discovering) {
          _applyNearbyCount(_devicesByMac.length);
        }
      });
    } catch (_) {
      _acceptScanResults = false;
      if (mounted) setState(() => _scanError = '扫描未能启动，请检查蓝牙后重试');
    }
  }

  void _scheduleDiscoverSettle() {
    _discoverTimer?.cancel();
    _discoverTimer = Timer(_discoverSettle, () {
      if (!mounted) return;
      _applyNearbyCount(_devicesByMac.length);
    });
  }

  void _applyNearbyCount(int count) {
    if (patchPumpHasMultipleNearbyPumps(count)) {
      setState(() => _phase = _BindPhase.multi);
      return;
    }
    if (_phase == _BindPhase.form) return;
    final only = count == 1 ? _devicesByMac.values.first : null;
    setState(() {
      _phase = _BindPhase.form;
      if (only != null && _selectedMac == null) {
        _snController.text = only.sn;
        _selectedMac = only.mac;
      }
    });
  }

  void _onScanResult(Map<String, dynamic> event) {
    if (!mounted || !_acceptScanResults) return;
    final mac = (event['mac'] as String? ?? '').trim().toUpperCase();
    if (mac.isEmpty) return;
    final name = (event['name'] as String? ?? '').trim();
    if (!const PatchPumpScanFilter().matchesScanResult(mac: mac, name: name)) {
      return;
    }
    final sn = PatchPumpSn.normalize(event['sn'] as String?) ??
        PatchPumpSn.fromBroadcastName(name) ??
        (name.isEmpty ? mac : name.toUpperCase());
    final device = _ScannedPump(
      mac: mac,
      sn: sn,
      name: name.isEmpty ? _productName : name,
    );
    _lastSeen[mac] = widget.now?.call() ?? DateTime.now();
    final existed = _devicesByMac[mac];
    if (existed != null &&
        existed.sn == device.sn &&
        existed.name == device.name) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _devicesByMac[mac] = device;
      if (_phase != _BindPhase.discovering &&
          patchPumpHasMultipleNearbyPumps(_devicesByMac.length)) {
        _discoverTimer?.cancel();
        _phase = _BindPhase.multi;
      }
    });
  }

  Future<void> _retryDiscover() async {
    if (_retrying) return;
    _retrying = true;
    try {
      _discoverTimer?.cancel();
      setState(() {
        _devicesByMac.clear();
        _selectedMac = null;
        _snController.clear();
        _phase = _BindPhase.discovering;
      });
      await widget.viewModel.stopScan();
      if (!mounted) return;
      await _startScan();
    } finally {
      _retrying = false;
    }
  }

  Future<void> _openScanPage() async {
    if (!_scanIconEnabled || _openingScan) return;
    _openingScan = true;
    try {
      _acceptScanResults = false;
      _expiryTimer?.cancel();
      _discoverTimer?.cancel();
      await widget.viewModel.stopScan();
      if (!mounted) return;
      final sn = await Navigator.of(context, rootNavigator: true).push<String>(
        MaterialPageRoute(builder: (_) => const PatchPumpScanPage()),
      );
      if (!mounted) return;
      if (sn != null && sn.isNotEmpty) {
        _snController.text = sn;
        _selectMatchingDevice(sn);
      }
      unawaited(_startScan());
    } finally {
      _openingScan = false;
    }
  }

  void _selectDevice(_ScannedPump device) {
    _snController.text = device.sn;
    setState(() => _selectedMac = device.mac);
  }

  void _selectMatchingDevice(String sn) {
    for (final device in _devicesByMac.values) {
      if (PatchPumpSn.matchesAdvertisement(
        target: sn,
        advertisedSn: device.sn,
        name: device.name,
      )) {
        setState(() => _selectedMac = device.mac);
        return;
      }
    }
    setState(() => _selectedMac = null);
  }

  Future<void> _confirm() async {
    if (_phase != _BindPhase.form || !_canConfirm) return;
    final sn = _normalizedSn ?? _snController.text.trim().toUpperCase();
    if (sn.isEmpty && _selectedMac == null) return;
    _acceptScanResults = false;
    await widget.viewModel.stopScan();
    if (!mounted) return;
    Navigator.of(context).pop(
      PatchPumpBindSelection(
        sn: sn.isNotEmpty ? sn : (_selectedMac ?? ''),
        mac: _selectedMac,
      ),
    );
  }

  Future<void> _cancel() async {
    _acceptScanResults = false;
    await widget.viewModel.stopScan();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final devices = _devicesByMac.values.toList(growable: false);
    final typedSn = _normalizedSn;
    final showMulti = _phase == _BindPhase.multi;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_cancel());
      },
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 30.w,
              right: 30.w,
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Container(
              width: 311.w,
              padding: EdgeInsets.fromLTRB(18.w, 20.w, 18.w, 18.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20.w),
              ),
              child: _phase == _BindPhase.discovering
                  ? _buildDiscoverStep()
                  : showMulti
                      ? _buildMultiStep()
                      : Stack(
                          children: [
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  '胰岛素泵绑定',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 17.sp,
                                    fontWeight: FontWeight.w700,
                                    color: patchPumpHomeTextMain,
                                  ),
                                ),
                                SizedBox(height: 4.w),
                                Text(
                                  _productName,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    color: patchPumpHomeTextSub,
                                  ),
                                ),
                                SizedBox(height: 14.w),
                                Text(
                                  '请选择胰岛素泵',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w600,
                                    color: patchPumpHomeTextMain,
                                  ),
                                ),
                                SizedBox(height: 8.w),
                                _buildSnField(),
                                SizedBox(height: 10.w),
                                _buildScanBox(devices, typedSn),
                                SizedBox(height: 16.w),
                                _BindConfirmButton(
                                  enabled: _canConfirm,
                                  onPressed: _confirm,
                                ),
                              ],
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              child: GestureDetector(
                                onTap: () => unawaited(_cancel()),
                                child: Container(
                                  width: 22.w,
                                  height: 22.w,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFC8CCD4),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.close,
                                    size: 12.w,
                                    color: Colors.white,
                                  ),
                                ),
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

  Widget _buildDiscoverStep() {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (_scanError == null) ...[
        const CircularProgressIndicator(color: patchPumpHomePrimary),
        SizedBox(height: 18.w),
      ],
      Text(_scanError ?? '正在检查附近设备',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15.sp, color: patchPumpHomeTextMain)),
      SizedBox(height: 12.w),
      if (_scanError != null)
        TextButton(
            onPressed: () => unawaited(_retryDiscover()),
            child: const Text('重试')),
      TextButton(
          onPressed: () => unawaited(_cancel()), child: const Text('取消')),
    ]);
  }

  Widget _buildMultiStep() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '发现多台泵',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17.sp,
            fontWeight: FontWeight.w700,
            color: patchPumpHomeTextMain,
          ),
        ),
        SizedBox(height: 10.w),
        Text(
          patchPumpMultiplePumpsFoundMessage(name: _productName),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.sp,
            height: 1.55,
            color: patchPumpHomeTextSub,
          ),
        ),
        SizedBox(height: 10.w),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 110.w),
          child: SingleChildScrollView(
            child: Column(children: [
              for (final device in _devicesByMac.values)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 4.w),
                  child: Text('${device.name}\nSN ${device.sn} · ${device.mac}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 11.sp, color: patchPumpHomeTextSub)),
                ),
            ]),
          ),
        ),
        SizedBox(height: 18.w),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44.w,
                child: OutlinedButton(
                  onPressed: () => unawaited(_cancel()),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: patchPumpHomeTextSub,
                    side: const BorderSide(color: Color(0xFFE6E8EE)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26.w),
                    ),
                  ),
                  child: Text(
                    '取消',
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: SizedBox(
                height: 44.w,
                child: ElevatedButton(
                  onPressed:
                      _retrying ? null : () => unawaited(_retryDiscover()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: patchPumpHomePrimary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: patchPumpHomePrimary,
                    elevation: 0,
                    shadowColor: patchPumpHomePrimary.withValues(alpha: 0.25),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26.w),
                    ),
                  ),
                  child: Text(
                    _retrying ? '扫描中…' : '重试',
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSnField() {
    final focused = _snFocus.hasFocus;
    return Container(
      height: 42.w,
      decoration: BoxDecoration(
        color: focused ? patchPumpHomePrimaryLight : Colors.white,
        borderRadius: BorderRadius.circular(8.w),
        border: Border.all(
          color: focused ? patchPumpHomePrimary : const Color(0xFFE6E8EE),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _snController,
              focusNode: _snFocus,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Za-z-]')),
                LengthLimitingTextInputFormatter(29),
              ],
              style: TextStyle(
                fontSize: 13.sp,
                color: patchPumpHomeTextMain,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: '请根据SN号选择胰岛素泵',
                hintStyle: TextStyle(
                  fontSize: 13.sp,
                  color: patchPumpHomeTextWeak,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.fromLTRB(12.w, 10.w, 4.w, 10.w),
              ),
              onChanged: _selectMatchingDevice,
            ),
          ),
          IgnorePointer(
            ignoring: !_scanIconEnabled,
            child: GestureDetector(
              onTap: () => unawaited(_openScanPage()),
              child: SizedBox(
                width: 42.w,
                height: 42.w,
                child: Center(
                  child: PatchPumpScanFrameIcon(
                    color: patchPumpHomeTextSub,
                    size: 20.w,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanBox(List<_ScannedPump> devices, String? typedSn) {
    return Container(
      constraints: BoxConstraints(minHeight: 88.w, maxHeight: 176.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.w),
        border: Border.all(color: const Color(0xFFE6E8EE)),
      ),
      clipBehavior: Clip.antiAlias,
      child: devices.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 16.w),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 18.w,
                      height: 18.w,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: patchPumpHomePrimary,
                        backgroundColor: patchPumpHomePrimaryLight2,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      '正在扫描附近设备...',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: patchPumpHomeTextSub,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              itemCount: devices.length,
              itemBuilder: (context, index) =>
                  _buildDeviceRow(devices[index], typedSn),
            ),
    );
  }

  Widget _buildDeviceRow(_ScannedPump device, String? typedSn) {
    final selected = _selectedMac == device.mac ||
        (typedSn != null &&
            PatchPumpSn.matchesAdvertisement(
              target: typedSn,
              advertisedSn: device.sn,
              name: device.name,
            ));
    return GestureDetector(
      onTap: () => _selectDevice(device),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(minHeight: 88.w),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.w),
        color: selected ? patchPumpHomePrimaryLight : Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _productName,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
                color: patchPumpHomeTextMain,
              ),
            ),
            SizedBox(height: 4.w),
            Text(
              'SN ${device.sn}',
              style: TextStyle(
                fontSize: 12.sp,
                color: patchPumpHomeTextSub,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BindConfirmButton extends StatelessWidget {
  const _BindConfirmButton({
    required this.enabled,
    required this.onPressed,
  });

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor:
              enabled ? patchPumpHomePrimary : const Color(0xFFC5C9D2),
          disabledBackgroundColor: const Color(0xFFC5C9D2),
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shadowColor: patchPumpHomePrimary.withValues(alpha: 0.25),
          padding: EdgeInsets.symmetric(vertical: 15.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26.w),
          ),
        ),
        child: Text(
          '确定',
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

Future<PatchPumpBindSelection?> showPatchPumpBindDialog({
  required BuildContext context,
  required PatchPumpViewModel viewModel,
}) {
  return showDialog<PatchPumpBindSelection>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0x730A0F1E),
    builder: (_) => PatchPumpBindDialog(viewModel: viewModel),
  );
}
