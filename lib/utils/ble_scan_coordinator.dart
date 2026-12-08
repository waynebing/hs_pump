import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';
import 'package:ecare_health_flutter/ble_platform/core/ble_scan_lease.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_slot_coordinator.dart';
import 'package:ecare_health_flutter/ble_platform/devices/utouch_pump/utouch_pump_slot_coordinator.dart';
import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/ble_scan_lease.dart' as pump_scan;

/// Scan / bind exclusivity via [BleOrchestrator] scan leases and pump bind owner.
class BleScanCoordinator {
  static const String _tag = 'BleScanCoordinator';

  BleScanCoordinator._();

  static final BleScanCoordinator instance = BleScanCoordinator._();

  BleOrchestrator get _orchestrator => BleOrchestrator.shared;

  final pump_scan.BleScanLease _pumpBindLease = pump_scan.BleScanLease();

  bool get isPumpBindScanActive =>
      _pumpBindLease.isActive ||
      _orchestrator.activeScanLease == BleScanLease.utouchPumpBind;

  Future<void> prepareLegacyDiscoveryScan() async {
    if (isPumpBindScanActive) return;
    LogUtil().logI(tag: _tag, msg: 'prepareLegacyDiscoveryScan');
    await _orchestrator.acquireScanLease(BleScanLease.generalDiscovery);
    if (UtouchPumpChannel.instance.isNativeSupported) {
      await UtouchPumpChannel.instance.stopScan();
    }
    await _stopPatchPumpDiscoveryScan();
  }

  Future<void> beginPumpBindScan() async {
    if (!_pumpBindLease.acquire(pump_scan.PumpBindScanOwner.utouch)) {
      LogUtil().logW(
        tag: _tag,
        msg: 'beginPumpBindScan skipped: owner=${_pumpBindLease.owner}',
      );
      return;
    }
    LogUtil().logI(tag: _tag, msg: 'beginPumpBindScan');
    await _orchestrator.acquireScanLease(BleScanLease.utouchPumpBind);
    await BleChannel().stopScan(force: true);
    await _stopPatchPumpDiscoveryScan();
    if (UtouchPumpChannel.instance.isNativeSupported) {
      await UtouchPumpChannel.instance.waitForEventChannelReady();
      final started = await UtouchPumpChannel.instance.startScan();
      LogUtil().logI(tag: _tag, msg: 'beginPumpBindScan started=$started');
    }
  }

  Future<void> beginPumpSnPendingScan() async {
    if (isPumpBindScanActive) {
      LogUtil().logW(
        tag: _tag,
        msg: 'beginPumpSnPendingScan skipped: bind lease active',
      );
      return;
    }
    LogUtil().logI(tag: _tag, msg: 'beginPumpSnPendingScan');
    if (!UtouchPumpChannel.instance.isNativeSupported) return;
    await _orchestrator.acquireScanLease(BleScanLease.utouchPumpSnPending);
    await UtouchPumpChannel.instance.waitForEventChannelReady();
    await UtouchPumpChannel.instance.startScan();
  }

  Future<void> endPumpSnPendingScan() async {
    if (isPumpBindScanActive) return;
    LogUtil().logI(tag: _tag, msg: 'endPumpSnPendingScan');
    await _orchestrator.releaseScanLease(BleScanLease.utouchPumpSnPending);
  }

  Future<void> endPumpBindScan() async {
    if (!_pumpBindLease.release(pump_scan.PumpBindScanOwner.utouch)) return;
    LogUtil().logI(tag: _tag, msg: 'endPumpBindScan');
    await _orchestrator.releaseScanLease(BleScanLease.utouchPumpBind);
    if (UtouchPumpChannel.instance.isNativeSupported) {
      await UtouchPumpChannel.instance.stopScan();
    }
  }

  Future<void> onPumpSessionReady({String? mac}) async {
    if (!_pumpBindLease.release(pump_scan.PumpBindScanOwner.utouch)) return;
    LogUtil().logI(tag: _tag, msg: 'onPumpSessionReady mac=$mac');
    await _orchestrator.releaseScanLease(BleScanLease.utouchPumpBind);
    if (UtouchPumpChannel.instance.isNativeSupported) {
      await UtouchPumpChannel.instance.stopScan();
    }
    if (mac != null && mac.isNotEmpty) {
      UtouchPumpSlotCoordinator.instance.onSessionReady(mac: mac);
    }
  }

  /// 贴敷泵绑定阶段独占发现扫描；不影响已经建立的 BLE 连接和通知。
  Future<bool> beginPatchPumpBindScan() async {
    if (_pumpBindLease.owner == pump_scan.PumpBindScanOwner.patchPump) {
      return _startPatchPumpDiscoveryScan();
    }
    if (!_pumpBindLease.acquire(pump_scan.PumpBindScanOwner.patchPump)) {
      LogUtil().logW(
        tag: _tag,
        msg: 'beginPatchPumpBindScan skipped: owner=${_pumpBindLease.owner}',
      );
      return false;
    }
    LogUtil().logI(tag: _tag, msg: 'beginPatchPumpBindScan');
    if (!BlePlatformChannel.instance.isNativeSupported) {
      _pumpBindLease.release(pump_scan.PumpBindScanOwner.patchPump);
      return false;
    }
    try {
      await UtouchPumpChannel.instance.stopScan();
      await BleChannel().stopScan(force: true);
      await _orchestrator.waitUntilEventChannelReady();
      final started = await _startPatchPumpDiscoveryScan();
      if (!started) {
        _pumpBindLease.release(pump_scan.PumpBindScanOwner.patchPump);
        await _resumeLegacyDiscoveryIfNeeded();
      }
      LogUtil().logI(
        tag: _tag,
        msg: 'beginPatchPumpBindScan started=$started',
      );
      return started;
    } catch (_) {
      await _stopPatchPumpDiscoveryScan();
      _pumpBindLease.release(pump_scan.PumpBindScanOwner.patchPump);
      await _resumeLegacyDiscoveryIfNeeded();
      rethrow;
    }
  }

  Future<void> endPatchPumpBindScan() async {
    if (!_pumpBindLease.release(pump_scan.PumpBindScanOwner.patchPump)) return;
    LogUtil().logI(tag: _tag, msg: 'endPatchPumpBindScan');
    if (BlePlatformChannel.instance.isNativeSupported) {
      await _stopPatchPumpDiscoveryScan();
    }
    await _resumeLegacyDiscoveryIfNeeded();
  }

  Future<bool> _startPatchPumpDiscoveryScan() async {
    await PatchPumpSlotCoordinator.instance.onScanStarted();
    return _orchestrator.startScan(
      serviceUuids: [PatchPumpProtocolConstants.serviceUuid],
    );
  }

  Future<void> _stopPatchPumpDiscoveryScan() async {
    await _orchestrator.stopScan();
    await PatchPumpSlotCoordinator.instance.onScanStopped();
  }

  Future<void> _resumeLegacyDiscoveryIfNeeded() async {
    final bleChannel = BleChannel();
    if (bleChannel.connectDeviceMap.isEmpty) return;
    LogUtil().logI(tag: _tag, msg: 'resumeLegacyDiscoveryIfNeeded');
    await bleChannel.startScan();
  }
}
