import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';
import 'package:ecare_health_flutter/pump/patch/data/patch_pump_runtime_policy_loader.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_runtime_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PatchPumpRuntimePolicy', () {
    test('assets JSON 与 current 策略一致，便于切回正式流程', () {
      final json = jsonDecode(
        File(PatchPumpRuntimePolicy.assetPath).readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(
        PatchPumpRuntimePolicy.fromJson(json),
        PatchPumpRuntimePolicy.current,
      );
      expect(PatchPumpRuntimePolicy.current.forceStopOnCriticalAlarm, isFalse);
      expect(
        PatchPumpRuntimePolicy.current.requireInsertHardwareComplete,
        isTrue,
      );
      expect(PatchPumpRuntimePolicy.official.forceStopOnCriticalAlarm, isTrue);
      expect(
        PatchPumpRuntimePolicy.official.requireInsertHardwareComplete,
        isTrue,
      );
    });

    test('正式流程：紧急报警强制进 07 并拦截控制', () {
      const policy = PatchPumpRuntimePolicy.official;
      expect(policy.shouldForceLifecycleStop(hasCriticalAlarm: true), isTrue);
      expect(policy.shouldBlockControl(hasCriticalAlarm: true), isTrue);
      expect(policy.shouldForceLifecycleStop(hasCriticalAlarm: false), isFalse);
    });

    test('临时放开：紧急报警不进 07、不拦截控制', () {
      const policy = PatchPumpRuntimePolicy.current;
      expect(policy.shouldForceLifecycleStop(hasCriticalAlarm: true), isFalse);
      expect(policy.shouldBlockControl(hasCriticalAlarm: true), isFalse);
    });

    test('临时放开时忽略紧急报警导致的设备 07，结束佩戴仍进 07', () {
      const policy = PatchPumpRuntimePolicy.current;
      expect(
        policy.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusStopped,
          stopReasonEventCode: PatchPumpProtocolConstants.eventReservoirEmpty,
        ),
        isFalse,
      );
      expect(
        policy.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusStopped,
          stopReasonEventCode: PatchPumpProtocolConstants.eventBatteryDepleted,
        ),
        isFalse,
      );
      expect(
        policy.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusStopped,
          stopReasonEventCode:
              PatchPumpProtocolConstants.eventDeviceChipAbnormal,
        ),
        isFalse,
      );
      expect(
        policy.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusStopped,
          stopReasonEventCode:
              PatchPumpProtocolConstants.eventDriveCumulativeAbnormal,
        ),
        isFalse,
      );
      expect(
        policy.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusStopped,
          batteryPercent: 3,
        ),
        isFalse,
      );
      expect(
        policy.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusStopped,
          stopReasonEventCode: PatchPumpProtocolConstants.eventStopDevice,
        ),
        isTrue,
      );
      expect(
        policy.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusStopped,
        ),
        isFalse,
      );
      expect(
        policy.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusStopped,
          hasCriticalAlarm: true,
        ),
        isFalse,
      );
      expect(
        policy.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusStopped,
          endWearInProgress: true,
        ),
        isTrue,
      );
      expect(
        policy.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusInfusing,
          stopReasonEventCode: PatchPumpProtocolConstants.eventReservoirEmpty,
        ),
        isTrue,
      );
    });

    test('正式流程始终接受设备 07', () {
      expect(
        PatchPumpRuntimePolicy.official.shouldApplyStoppedDeviceStatus(
          statusCode: PatchPumpProtocolConstants.deviceStatusStopped,
          stopReasonEventCode: PatchPumpProtocolConstants.eventReservoirEmpty,
        ),
        isTrue,
      );
    });
  });

  test('loader 读取 JSON 资产', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final policy = await const PatchPumpRuntimePolicyLoader().load(
      bundle: _MemoryAssetBundle({
        PatchPumpRuntimePolicy.assetPath: jsonEncode({
          'forceStopOnCriticalAlarm': true,
        }),
      }),
    );
    expect(policy, PatchPumpRuntimePolicy.official);
  });
}

class _MemoryAssetBundle extends CachingAssetBundle {
  _MemoryAssetBundle(this._values);

  final Map<String, String> _values;

  @override
  Future<ByteData> load(String key) async {
    final value = _values[key];
    if (value == null) {
      throw FlutterError('missing asset $key');
    }
    return ByteData.view(Uint8List.fromList(utf8.encode(value)).buffer);
  }
}
