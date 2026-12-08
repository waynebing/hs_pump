import 'dart:async';

import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/core/ble_orchestrator.dart';

import 'package:ecare_health_flutter/ble_platform/core/device_kind.dart';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_frame_codec.dart';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_frame_decoder.dart';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_payload_cipher.dart';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol.dart';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_protocol_constants.dart';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_scan_filter.dart';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_security_context.dart';

import 'package:ecare_health_flutter/ble_platform/devices/patch_pump/patch_pump_slot_coordinator.dart';

import 'package:ecare_health_flutter/ble_platform/transport/ble_platform_channel.dart';

import 'package:ecare_health_flutter/logcat/log_util.dart';

import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_sn.dart';

import 'package:ecare_health_flutter/pump/patch/data/patch_pump_transport.dart';

/// Patch pump transport: raw GATT via [BlePlatformChannel], protocol in Flutter.

class PatchPumpBleTransport implements PatchPumpTransport {
  static const String _logTag = 'PatchPumpBleTransport';

  PatchPumpBleTransport({
    BleOrchestrator? orchestrator,
    BlePlatformChannel? channel,
    PatchPumpSecurityContext? securityContext,
  })  : _orchestrator = orchestrator ?? BleOrchestrator.shared,
        _channel = channel ?? BlePlatformChannel.instance,
        _securityContext = securityContext ?? PatchPumpSecurityContext() {
    _nativeSubscription = _channel.events.listen(_onNativeEvent);
  }

  final BleOrchestrator _orchestrator;

  final BlePlatformChannel _channel;

  PatchPumpSecurityContext _securityContext;

  final StreamController<Map<String, dynamic>> _eventsController =
      StreamController<Map<String, dynamic>>.broadcast(sync: true);

  final PatchPumpFrameDecoder _frameDecoder = PatchPumpFrameDecoder();

  final PatchPumpFrameCodec _frameCodec = const PatchPumpFrameCodec();

  final PatchPumpProtocol _protocol = const PatchPumpProtocol();

  final PatchPumpScanFilter _scanFilter = const PatchPumpScanFilter();

  late final StreamSubscription<Map<String, dynamic>> _nativeSubscription;

  String _sessionId = '';

  String _mac = '';

  String _sn = '';
  bool _scanActive = false;

  int _seq = 1;

  int? _lastWriteSeq;

  int? _lastWriteCmd;

  @override
  PatchPumpSecurityContext get securityContext => _securityContext;

  @override
  Stream<Map<String, dynamic>> get events => _eventsController.stream;

  @override
  void configureEncryptedCipher(PatchPumpPayloadCipher? cipher) {
    _securityContext = PatchPumpSecurityContext(
      plaintextCipher: _securityContext.plaintextCipher,
      encryptedCipher:
          cipher == null ? null : PatchPumpEncryptedPayloadCipher(cipher),
    );
  }

  @override
  Future<bool> startScan() async {
    await PatchPumpSlotCoordinator.instance.onScanStarted();

    _scanActive = true;
    try {
      final started = await _orchestrator.startScan(
        serviceUuids: [PatchPumpProtocolConstants.serviceUuid],
      );
      _scanActive = started;
      return started;
    } catch (_) {
      _scanActive = false;
      rethrow;
    }
  }

  @override
  Future<bool> stopScan() async {
    _scanActive = false;
    final ok = await _orchestrator.stopScan();

    await PatchPumpSlotCoordinator.instance.onScanStopped();

    return ok;
  }

  @override
  Future<bool> connect({required String mac, required String sn}) async {
    await waitUntilEventChannelReady();

    _mac = mac.trim().toUpperCase();

    _sn = PatchPumpSn.normalize(sn) ?? sn.trim().toUpperCase();

    _sessionId = BleOrchestrator.buildSessionId(DeviceKind.patchPump, _mac);

    _seq = 1;

    _frameDecoder.reset();

    return _orchestrator.connect(
      deviceKind: DeviceKind.patchPump,
      mac: _mac,
      sn: _sn,
      serviceUuid: PatchPumpProtocolConstants.serviceUuid,
      notifyUuid: PatchPumpProtocolConstants.notifyCharacteristic,
      writeUuid: PatchPumpProtocolConstants.writeCharacteristic,
    );
  }

  @override
  Future<bool> disconnect() async {
    if (_sessionId.isEmpty) return true;

    final result = await _orchestrator.disconnect(_sessionId);

    _sessionId = '';

    return result;
  }

  @override
  Future<bool> isSessionReady() {
    if (_sessionId.isEmpty) return Future.value(false);

    return _orchestrator.isSessionReady(_sessionId);
  }

  @override
  Future<void> waitUntilEventChannelReady() =>
      _orchestrator.waitUntilEventChannelReady();

  @override
  Future<int?> sendPlainFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
  }) =>
      _sendFrameWithSeq(
        cmd: cmd,
        payloadHex: payloadHex,
        seq: seq,
        encrypted: false,
      );

  @override
  Future<int?> sendEncryptedFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
  }) =>
      _sendFrameWithSeq(
        cmd: cmd,
        payloadHex: payloadHex,
        seq: seq,
        encrypted: true,
      );

  @override
  Future<int?> sendFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
    PatchPumpFrameMode mode = PatchPumpFrameMode.plain,
  }) {
    switch (mode) {
      case PatchPumpFrameMode.plain:
        return sendPlainFrameWithSeq(
          cmd: cmd,
          payloadHex: payloadHex,
          seq: seq,
        );
      case PatchPumpFrameMode.encrypted:
        return sendEncryptedFrameWithSeq(
          cmd: cmd,
          payloadHex: payloadHex,
          seq: seq,
        );
    }
  }

  Future<int?> _sendFrameWithSeq({
    required int cmd,
    String? payloadHex,
    int? seq,
    required bool encrypted,
  }) async {
    if (_sessionId.isEmpty || !await isSessionReady()) return null;

    final useSeq = seq ?? _allocateSeq();

    final data = payloadHex == null || payloadHex.isEmpty
        ? Uint8List(0)
        : PatchPumpFrameCodec.hexToBytes(payloadHex);

    final frame = encrypted
        ? _frameCodec.buildEncrypted(
            useSeq,
            cmd,
            data,
            _securityContext.cipherFor(encrypted: true),
          )
        : _frameCodec.buildPlain(useSeq, cmd, data);

    final requestId =
        '${useSeq}_${cmd}_${DateTime.now().microsecondsSinceEpoch}';

    _lastWriteSeq = useSeq;

    _lastWriteCmd = cmd;

    final accepted = await _channel.writeCharacteristic(
      sessionId: _sessionId,
      serviceUuid: PatchPumpProtocolConstants.serviceUuid,
      characteristicUuid: PatchPumpProtocolConstants.writeCharacteristic,
      payloadHex: PatchPumpFrameCodec.bytesToHex(frame),
      requestId: requestId,
    );

    LogUtil().logI(
      tag: _logTag,
      msg:
          'write cmd=0x${cmd.toRadixString(16)} seq=$useSeq hex=${PatchPumpFrameCodec.bytesToHex(frame)} accepted=$accepted',
    );

    return accepted ? useSeq : null;
  }

  int _allocateSeq() {
    final value = _seq;

    _seq++;

    if (_seq > 0xffff) _seq = 1;

    return value;
  }

  void _onNativeEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;

    if (type == 'scanResult') {
      _handleScanResult(event);
      return;
    }

    if (_sessionId.isNotEmpty &&
        event['sessionId'] != null &&
        event['sessionId'] != _sessionId) {
      return;
    }

    switch (type) {
      case 'connectionState':
        _eventsController.add({
          'type': 'connectionState',
          'state': event['state'],
          'mac': event['mac'] ?? _mac,
          'sn': _sn,
        });

      case 'sessionReady':
        _eventsController.add({
          'type': 'sessionReady',
          'mac': event['mac'] ?? _mac,
          'sn': _sn,
        });

      case 'notify':
        _handleNotify(event);

      case 'writeResult':
        _eventsController.add({
          'type': 'writeResult',
          'seq': _lastWriteSeq,
          'cmd': _lastWriteCmd,
          'success': event['success'] == true,
          'message': event['message'] ?? '',
          'mac': _mac,
          'sn': _sn,
        });

      case 'error':
        _eventsController.add({
          'type': 'error',
          'message': event['message'] ?? '',
        });
    }
  }

  void _handleScanResult(Map<String, dynamic> event) {
    if (!_scanActive) return;
    final mac = (event['mac'] as String?)?.toUpperCase() ?? '';

    final name = _preferredAdvertisedName(event);

    final serviceDataRaw = event['serviceData'];

    final serviceData = <String, String>{};

    if (serviceDataRaw is Map) {
      serviceDataRaw.forEach((key, value) {
        serviceData['$key'] = '$value';
      });
    }

    if (!_scanFilter.matchesScanResult(
      mac: mac,
      name: name,
      serviceData: serviceData,
      serviceUuids:
          (event['serviceUuids'] as List?)?.map((value) => '$value') ??
              const [],
    )) {
      return;
    }

    final sn = _scanFilter.parseDisplaySn(name: name, serviceData: serviceData);

    _eventsController.add({
      'type': 'scanResult',
      'mac': mac,
      'sn': sn,
      'name': name,
      'rssi': event['rssi'],
    });
  }

  String _preferredAdvertisedName(Map<String, dynamic> event) {
    for (final key in ['name', 'advName', 'platformName']) {
      final value = (event[key] as String? ?? '').trim();
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  void _handleNotify(Map<String, dynamic> event) {
    final payloadHex = event['payloadHex'] as String? ?? '';

    if (payloadHex.isEmpty) return;

    final chunk = PatchPumpFrameCodec.hexToBytes(payloadHex);

    final frames = _frameDecoder.append(chunk);

    LogUtil().logI(
        tag: _logTag, msg: 'notify raw=$payloadHex frames=${frames.length}');

    for (final frame in frames) {
      final encrypted = _frameCodec.isEncryptedWireFrame(frame);

      final cipher = _securityContext.cipherFor(encrypted: encrypted);

      final parsed = _protocol.parseFrame(
        frame: frame,
        mac: _mac,
        sn: _sn,
        cipher: cipher,
      );

      if (parsed['sn'] is String && (parsed['sn'] as String).isNotEmpty) {
        _sn = PatchPumpSn.normalize(parsed['sn'] as String) ??
            (parsed['sn'] as String).trim().toUpperCase();
      }

      LogUtil().logI(tag: _logTag, msg: _formatParsedLog(parsed));

      _eventsController.add(parsed);
    }
  }

  String _formatParsedLog(Map<String, dynamic> parsed) {
    final cmd = parsed['cmd'];
    final cmdHex = parsed['cmdHex'] ??
        (cmd is int ? '0x${cmd.toRadixString(16).padLeft(2, '0')}' : '?');
    final cmdName = parsed['cmdName'] ?? 'unknown';
    final seq = parsed['seq'];
    final frameType = parsed['frameType'] ?? 'unknown';
    final initiated = parsed['deviceInitiated'] == true ? 'uplink' : 'response';
    final buffer = StringBuffer(
      'parsed $initiated cmd=$cmdHex($cmdName) seq=$seq frameType=$frameType',
    );

    void append(String key, Object? value) {
      if (value != null) buffer.write(' $key=$value');
    }

    switch (frameType) {
      case 'invalid':
        append('frameHex', parsed['frameHex']);
      case 'error':
        append('errorCode', parsed['errorCodeHex'] ?? parsed['errorCode']);
        append('errorName', parsed['errorName']);
      case 'deviceInfo':
      case 'deviceStatus':
        append('battery', parsed['batteryPercent']);
        append(
            'status', parsed['deviceStatusName'] ?? parsed['deviceStatusCode']);
        append(
            'reservoir', parsed['reservoirValue'] ?? parsed['reservoirX100']);
        append('totalInfused',
            parsed['totalInfusedValue'] ?? parsed['totalInfusedX100']);
        append('infusing', parsed['infusionRunning']);
        append('edition',
            parsed['personalEdition'] == true ? 'personal' : 'hospital');
        append('event', parsed['eventCodeHex'] ?? parsed['eventCode']);
        append('eventName', parsed['eventName']);
        append('stopReason',
            parsed['stopReasonEventName'] ?? parsed['stopReasonEventCode']);
      case 'deviceEvent':
        append('event', parsed['eventCodeHex'] ?? parsed['eventCode']);
        append('eventName', parsed['eventName']);
        append('raised', parsed['eventRaised']);
        append('emergency', parsed['emergency']);
      case 'battery':
        append('battery', parsed['batteryPercent']);
      case 'querySn':
        append('sn', parsed['sn']);
      case 'firmware':
        if (parsed['payloadHex'] is String &&
            (parsed['payloadHex'] as String).isNotEmpty) {
          append('payloadHex', parsed['payloadHex']);
        }
      case 'reservoir':
        append(
            'reservoir', parsed['reservoirValue'] ?? parsed['reservoirX100']);
        append('unknown', parsed['reservoirUnknown']);
      case 'totalInfused':
        append('totalInfused',
            parsed['totalInfusedValue'] ?? parsed['totalInfusedX100']);
      case 'primeStatus':
      case 'insertStatus':
      case 'tempBasalStatus':
      case 'bolusStatus':
        append('status', parsed['statusName'] ?? parsed['statusCode']);
      case 'infusionControl':
        append('running', parsed['infusionRunning']);
      case 'bolusParam':
        append('mode', parsed['bolusMode']);
        append('doseX100', parsed['doseX100']);
      case 'tempBasalParam':
        append('rateX100', parsed['rateX100']);
        append('start', parsed['startTimestamp']);
        append('end', parsed['endTimestamp']);
      case 'deviceEventHistory':
      case 'infusionHistory':
        final records = parsed['records'];
        append('records', records is List ? records.length : 0);
      case 'response':
        if (parsed['sn'] is String && (parsed['sn'] as String).isNotEmpty) {
          append('sn', parsed['sn']);
        }
        if (parsed['payloadHex'] is String &&
            (parsed['payloadHex'] as String).isNotEmpty) {
          append('payloadHex', parsed['payloadHex']);
        }
      default:
        if (parsed['payloadHex'] is String &&
            (parsed['payloadHex'] as String).isNotEmpty) {
          append('payloadHex', parsed['payloadHex']);
        }
    }

    return buffer.toString();
  }

  Future<void> dispose() async {
    await _nativeSubscription.cancel();

    await _eventsController.close();
  }
}
