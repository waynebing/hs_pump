import '../model/pump_absolute_temp_basal_status.dart';
import '../model/pump_basal_indexed_history_record.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';
import '../model/pump_basal_profile_set_result.dart';
import '../model/pump_basal_profile_modification_history_record.dart';
import '../model/pump_basal_segment_history_record.dart';
import '../model/pump_basal_segment_status.dart';
import '../model/pump_basic_status.dart';
import '../model/pump_bolus_history_record.dart';
import '../model/pump_bolus_indexed_history_record.dart';
import '../model/pump_business_data.dart';
import '../model/pump_current_basal_rate.dart';
import '../model/pump_delivery_status.dart';
import '../model/pump_history_index_summary.dart';
import '../model/pump_history_stream_ack.dart';
import '../model/pump_infusion_control_result.dart';
import '../model/pump_parser_support_models.dart';
import '../model/pump_percent_temp_basal_status.dart';
import '../model/pump_settings_modification_history_record.dart';
import '../model/pump_wall_time.dart';
import '../protocol/indexed_history_record_layout.dart';
import '../protocol/pump_constants.dart';
import '../protocol/pump_frame.dart';
import '../protocol/pump_protocol_util.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_byte_util.dart';

/// 按《uTouchpump_550S_SE通信协议》解析泵侧明文帧为业务数据对象。
abstract final class PumpBusinessParser {
  static const int _changeMedLen = 10;
  static const int _alarmHistoryLen = 10;

  /// 解析明文帧；[input] 可为 `List<int>` 或连续十六进制字符串。
  static PumpBusinessData? parse(Object? input) {
    if (input == null) {
      return null;
    }
    if (input is String) {
      return parseBytes(PumpByteUtil.hexToBytes(input));
    }
    if (input is List<int>) {
      return parseBytes(input);
    }
    throw ArgumentError('input must be List<int> or hex String');
  }

  static PumpBusinessData? parseBytes(List<int>? frame) {
    if (frame == null || frame.length < 6) {
      return null;
    }
    final instant = peekInstantAlarmStatus(frame);
    if (instant != null) {
      return null;
    }
    final cmd = PumpFrame.readCommand(frame);
    final p = PumpFrame.readPayload(frame);
    final res = PumpFrame.readResByte(frame);

    if (cmd == PumpConstants.cmdPairCode) {
      return _wrap(cmd, PumpBusinessKind.pairingResult, _parsePairing(p, frame));
    }

    if (!PumpProtocolUtil.isPumpResponseFrame(frame) &&
        res == (PumpConstants.resHost & 0xff)) {
      return null;
    }

    switch (cmd) {
      case PumpConstants.cmdHistoryLargeBolus:
        return _wrap(cmd, PumpBusinessKind.bolusHistory, _parseBolus0131(p));
      case PumpConstants.cmdHistoryRecentBolus2h:
        return _wrap(cmd, PumpBusinessKind.bolusHistory, _parseBolus0631(p));
      case PumpConstants.cmdHistoryTempBasal:
        return _wrap(cmd, PumpBusinessKind.tempBasalHistory, _parseTempBasal0A31(p));
      case PumpConstants.cmdHistoryRecentTemp5h:
        return _wrap(cmd, PumpBusinessKind.tempBasalHistory, _parseTempBasal0133(p));
      case PumpConstants.cmdHistoryChangeMed:
        return _wrap(cmd, PumpBusinessKind.changeMedHistory, _parseChangeMed(p));
      case PumpConstants.cmdHistoryDailyTotal:
        return _wrapHistoryList(
          cmd,
          PumpBusinessKind.dailyTotalHistory,
          PumpProtocolUtil.parseDailyTotalHistory(p),
        );
      case PumpConstants.cmdHistoryAlarm:
        return _wrap(cmd, PumpBusinessKind.alarmHistory, _parseAlarmHistory(p));
      case PumpConstants.cmdHistoryDone:
        return PumpBusinessData(
          cmd: cmd,
          kind: PumpBusinessKind.historyBatchDone,
          payload: PumpLegacyHistoryBatchDone(),
        );
      case PumpConstants.cmdQueryHistoryIndex:
        return _wrap(cmd, PumpBusinessKind.historyIndex, _parseHistoryIndex(p));
      case PumpConstants.cmdQueryHistoryFromIndex:
        return _parseHistoryFromIndexFrame(cmd, p);
      case PumpConstants.cmdQueryDeliveryStatus:
        return _wrap(cmd, PumpBusinessKind.deliveryStatus, _parseDeliveryStatus(p));
      case PumpConstants.cmdQueryBasicStatus:
        return _wrap(cmd, PumpBusinessKind.basicStatus, PumpBasicStatus.fromPayload(p));
      case PumpConstants.cmdQueryCurrentBasalRate:
        return _wrap(
          cmd,
          PumpBusinessKind.currentBasalRate,
          PumpCurrentBasalRate.fromPayload(p),
        );
      case PumpConstants.cmdQueryAlarmStatus:
        return _wrapAlarmStatus(cmd, p, frame.length);
      case PumpConstants.cmdQuerySquareWaveBolusStatus:
        return _wrap(
          cmd,
          PumpBusinessKind.squareWaveBolusStatus,
          _parseSquareWaveBolusStatus(p),
        );
      case PumpConstants.cmdQueryPercentTempBasalStatus:
        return _wrap(
          cmd,
          PumpBusinessKind.percentTempBasalStatus,
          _parsePercentTempBasalStatus(p),
        );
      case PumpConstants.cmdQueryAbsoluteTempBasalStatus:
        return _wrap(
          cmd,
          PumpBusinessKind.absoluteTempBasalStatus,
          _parseAbsoluteTempBasalStatus(p),
        );
      case PumpConstants.cmdQueryMaxLimits:
        return _wrap(cmd, PumpBusinessKind.maxLimits, _parseMaxLimits(p));
      case PumpConstants.cmdQueryBasalProfile:
        return _wrap(cmd, PumpBusinessKind.basalProfile, PumpBasalProfile.fromPayload(p));
      case PumpConstants.cmdQueryBasalMode:
        return _wrap(
          cmd,
          PumpBusinessKind.basalMode,
          p.isNotEmpty ? PumpBasalMode(p[0] & 0xff) : null,
        );
      case PumpConstants.cmdQueryBasalSegmentStatus:
        return _wrap(
          cmd,
          PumpBusinessKind.basalSegmentStatus,
          _parseBasalSegmentStatus(p),
        );
      case PumpConstants.cmdSetBasalProfile48:
        return _wrap(
          cmd,
          PumpBusinessKind.setBasalProfileResult,
          PumpBasalProfileSetResult.fromPayload(p),
        );
      case PumpConstants.cmdGetPresetBolus:
      case PumpConstants.cmdSetPresetBolus:
        return _wrap(cmd, PumpBusinessKind.presetBolus, _parsePresetBolus(p));
      case PumpConstants.cmdControlInfusionPause:
        return _wrap(
          cmd,
          PumpBusinessKind.infusionControlResult,
          PumpInfusionControlResult.fromPayload(p),
        );
      case PumpConstants.cmdGetPumpTime:
      case PumpConstants.cmdSetPumpTime:
        return _wrap(cmd, PumpBusinessKind.pumpClock, _parsePumpClock(p));
      default:
        if (PumpProtocolUtil.isPumpResponseFrame(frame)) {
          return PumpBusinessData(
            cmd: cmd,
            kind: PumpBusinessKind.unknown,
            payload: '{payloadLen=${p.length} hex=${PumpByteUtil.bytesToHexString(p)}}',
          );
        }
        return null;
    }
  }

  static PumpBusinessData? _wrapAlarmStatus(int cmd, List<int> p, int frameLen) {
    final status = _parseAlarmStatus(p, frameLen);
    if (status == null || status.instantAlarmCode >= 0) {
      return null;
    }
    return _wrap(cmd, PumpBusinessKind.alarmStatus, status);
  }

  /// §5.4 即时单字节报警：供 [UtouchPumpService] 实时处理。
  static PumpAlarmStatus? peekInstantAlarmStatus(List<int> frame) {
    if (frame.length < 6) {
      return null;
    }
    if (PumpFrame.readCommand(frame) != PumpConstants.cmdQueryAlarmStatus) {
      return null;
    }
    final res = PumpFrame.readResByte(frame);
    if (!PumpProtocolUtil.isPumpResponseFrame(frame) &&
        res == (PumpConstants.resHost & 0xff)) {
      return null;
    }
    final status = _parseAlarmStatus(PumpFrame.readPayload(frame), frame.length);
    if (status != null && status.instantAlarmCode >= 0) {
      return status;
    }
    return null;
  }

  static PumpBusinessData? _wrap(int cmd, PumpBusinessKind kind, Object? payload) {
    if (payload == null) {
      return null;
    }
    return PumpBusinessData(cmd: cmd, kind: kind, payload: payload);
  }

  static PumpBusinessData _wrapHistoryList(
    int cmd,
    PumpBusinessKind kind,
    List<Object> records,
  ) {
    return PumpBusinessData(cmd: cmd, kind: kind, payload: records);
  }

  static PumpPairingResult? _parsePairing(List<int> p, List<int> frame) {
    if (p.isNotEmpty) {
      return PumpPairingResult(p[0] & 0xff);
    }
    if (frame.length > 6) {
      return PumpPairingResult(frame[6] & 0xff);
    }
    return null;
  }

  static List<PumpBolusHistoryRecord> _parseBolus0131(List<int> p) =>
      _parseBolusList(p, false);

  static List<PumpBolusHistoryRecord> _parseBolus0631(List<int> p) =>
      _parseBolusList(p, true);

  static List<PumpBolusHistoryRecord> _parseBolusList(
    List<int> p,
    bool recent2h,
  ) {
    final out = <PumpBolusHistoryRecord>[];
    if (p.length < PumpProtocolUtil.historyRecordLen) {
      return out;
    }
    for (var off = 0;
        off + PumpProtocolUtil.historyRecordLen <= p.length;
        off += PumpProtocolUtil.historyRecordLen) {
      out.add(recent2h ? _parseBolus0631One(p, off) : _parseBolus0131One(p, off));
    }
    return out;
  }

  static PumpBolusHistoryRecord _parseBolus0131One(List<int> p, int off) {
    final t = PumpWallTime(
      p[off + 1],
      p[off + 2],
      p[off + 3],
      p[off + 4],
      p[off + 5],
      0,
    );
    final enc = PumpProtocolUtil.readUint16Be(p, off + 8);
    return PumpBolusHistoryRecord(
      code: p[off] & 0xff,
      endTime: t,
      timeByte: p[off + 6] & 0xff,
      typeByte: p[off + 7] & 0xff,
      doseUnits: PumpProtocolUtil.bolusUnitsFromEnc1000(enc),
      reserved: p[off + 11] & 0xff,
      recent2hLayout: false,
    );
  }

  static PumpBolusHistoryRecord _parseBolus0631One(List<int> p, int off) {
    final t = PumpWallTime(
      p[off + 1],
      p[off + 2],
      p[off + 3],
      p[off + 4],
      p[off + 5],
      0,
    );
    final enc = PumpProtocolUtil.readUint16Be(p, off + 10);
    return PumpBolusHistoryRecord(
      code: p[off] & 0xff,
      endTime: t,
      timeByte: p[off + 8] & 0xff,
      typeByte: p[off + 9] & 0xff,
      doseUnits: PumpProtocolUtil.bolusUnitsFromEncRecent(enc),
      reserved: p[off + 7] & 0xff,
      recent2hLayout: true,
    );
  }

  static List<PumpTempBasalHistoryRecord> _parseTempBasal0A31(List<int> p) {
    final out = <PumpTempBasalHistoryRecord>[];
    if (p.length < PumpProtocolUtil.historyRecordLen) {
      return out;
    }
    for (var off = 0;
        off + PumpProtocolUtil.historyRecordLen <= p.length;
        off += PumpProtocolUtil.historyRecordLen) {
      final t = PumpWallTime(
        p[off + 1],
        p[off + 2],
        p[off + 3],
        p[off + 4],
        p[off + 5],
        0,
      );
      final type = p[off + 7] & 0xff;
      final rateEnc = PumpProtocolUtil.readUint16Be(p, off + 8);
      final dur = PumpProtocolUtil.readUint16Be(p, off + 10);
      out.add(
        PumpTempBasalHistoryRecord(
          code: p[off] & 0xff,
          startTime: t,
          type: type,
          displayValue: PumpProtocolUtil.tempBasalDisplayValue(type, rateEnc),
          durationMinutes: dur,
          recent5hLayout: false,
        ),
      );
    }
    return out;
  }

  static List<PumpTempBasalHistoryRecord> _parseTempBasal0133(List<int> p) {
    final out = <PumpTempBasalHistoryRecord>[];
    if (p.length < PumpProtocolUtil.historyRecordLen) {
      return out;
    }
    for (var off = 0;
        off + PumpProtocolUtil.historyRecordLen <= p.length;
        off += PumpProtocolUtil.historyRecordLen) {
      final t = PumpWallTime(
        p[off + 1],
        p[off + 2],
        p[off + 3],
        p[off + 4],
        p[off + 5],
        0,
      );
      final rateEnc = PumpProtocolUtil.readUint16Be(p, off + 7);
      final dur = PumpProtocolUtil.readUint16Be(p, off + 9);
      final type = p[off + 11] & 0xff;
      out.add(
        PumpTempBasalHistoryRecord(
          code: p[off] & 0xff,
          startTime: t,
          type: type,
          displayValue: PumpProtocolUtil.tempBasalDisplayValue(type, rateEnc),
          durationMinutes: dur,
          recent5hLayout: true,
        ),
      );
    }
    return out;
  }

  static List<PumpChangeMedHistoryRecord> _parseChangeMed(List<int> p) {
    final out = <PumpChangeMedHistoryRecord>[];
    if (p.length < _changeMedLen) {
      return out;
    }
    for (var off = 0; off + _changeMedLen <= p.length; off += _changeMedLen) {
      final t = PumpWallTime(
        p[off + 1],
        p[off + 2],
        p[off + 3],
        p[off + 4],
        p[off + 5],
        p[off + 6],
      );
      out.add(
        PumpChangeMedHistoryRecord(
          code: p[off] & 0xff,
          time: t,
          doseUnits: (p[off + 7] & 0xff) / 10.0,
          type: p[off + 9] & 0xff,
        ),
      );
    }
    return out;
  }

  static List<PumpAlarmHistoryRecord> _parseAlarmHistory(List<int> p) {
    final out = <PumpAlarmHistoryRecord>[];
    if (p.length < _alarmHistoryLen) {
      return out;
    }
    for (var off = 0; off + _alarmHistoryLen <= p.length; off += _alarmHistoryLen) {
      final t = PumpWallTime(
        p[off + 1],
        p[off + 2],
        p[off + 3],
        p[off + 4],
        p[off + 5],
        p[off + 6],
      );
      out.add(
        PumpAlarmHistoryRecord(
          code: p[off] & 0xff,
          time: t,
          alarmCode: p[off + 7] & 0xff,
        ),
      );
    }
    return out;
  }

  static PumpHistoryIndexSummary? _parseHistoryIndex(List<int> p) {
    if (p.length < 22) {
      return null;
    }
    const off = 2;
    return PumpHistoryIndexSummary(
      tempBasalCount: PumpProtocolUtil.readUint32Le(p, off),
      bolusCount: PumpProtocolUtil.readUint32Le(p, off + 4),
      alarmCount: PumpProtocolUtil.readUint32Le(p, off + 8),
      dailyTotalCount: PumpProtocolUtil.readUint32Le(p, off + 12),
      resetFillCount: PumpProtocolUtil.readUint32Le(p, off + 16),
      settingsModCount:
          p.length >= 26 ? PumpProtocolUtil.readUint32Le(p, off + 20) : 0,
      basalProfileModCount:
          p.length >= 30 ? PumpProtocolUtil.readUint32Le(p, off + 24) : 0,
      basalSegmentCount:
          p.length >= 34 ? PumpProtocolUtil.readUint32Le(p, off + 28) : 0,
      hostOrderCount:
          p.length >= 38 ? PumpProtocolUtil.readUint32Le(p, off + 32) : 0,
    );
  }

  static PumpBusinessData _parseHistoryFromIndexFrame(int cmd, List<int> p) {
    final header = _parseIndexedStreamHeader(p);
    final ack = _parseHistoryStreamWithHeader(p, header);
    return PumpBusinessData(
      cmd: cmd,
      kind: PumpBusinessKind.historyStreamAck,
      payload: ack,
    );
  }

  static PumpHistoryStreamAck _parseHistoryStreamWithHeader(
    List<int> p,
    _StreamHeader header,
  ) {
    if (p.length < 2) {
      return PumpHistoryStreamAck(
        flag: 0,
        historyType: -1,
        records: const [],
        rawDataHex: '',
      );
    }
    final data = p.length > header.dataOffset
        ? p.sublist(header.dataOffset)
        : const <int>[];
    final records = _parseIndexedRecordsForHeaderType(data, header.historyType);
    return PumpHistoryStreamAck(
      flag: header.flag,
      historyType: header.historyType,
      records: records,
      rawDataHex: PumpByteUtil.bytesToHexString(data),
    );
  }

  static _StreamHeader _parseIndexedStreamHeader(List<int>? p) {
    final h = _StreamHeader()
      ..dataOffset = IndexedHistoryRecordLayout.streamHeaderLen;
    if (p == null || p.length < IndexedHistoryRecordLayout.streamHeaderLen) {
      h.flag = 0;
      h.historyType = -1;
      h.dataOffset = p?.length ?? 0;
      return h;
    }
    h.flag = p[0] & 0xff;
    h.historyType = p[1] & 0xff;
    return h;
  }

  static List<Object> _parseIndexedRecordsForHeaderType(
    List<int> data,
    int historyType,
  ) {
    if (data.isEmpty) {
      return const [];
    }
    if (!PumpProtocolUtil.isIndexedHistoryType(historyType)) {
      return parseAllIndexedRecords(data, historyType);
    }
    final rec = _parseIndexedRecord(historyType, data);
    return rec == null ? const [] : [rec];
  }

  static List<Object> parseAllIndexedRecords(
    List<int> data, [
    int preferredType = -1,
  ]) {
    final out = <Object>[];
    if (data.isEmpty) {
      return out;
    }
    for (var off = 0; off < data.length;) {
      var sliceType = _detectIndexedTypeFromRecordBody(data, off);
      if (sliceType < 0 && PumpProtocolUtil.isIndexedHistoryType(preferredType)) {
        final len = _indexedRecordLengthAt(data, off, preferredType);
        if (len > 0) {
          sliceType = preferredType;
        }
      }
      if (sliceType < 0) {
        break;
      }
      final recordLen = _indexedRecordLengthAt(data, off, sliceType);
      if (off + recordLen > data.length) {
        break;
      }
      final slice = data.sublist(off, off + recordLen);
      final rec = _parseIndexedRecord(sliceType, slice);
      if (rec != null) {
        out.add(rec);
      }
      off += recordLen;
    }
    return out;
  }

  static int _detectIndexedTypeFromRecordBody(List<int> data, int offset) {
    final remaining = data.length - offset;
    if (remaining >= IndexedHistoryRecordLayout.basalStartTimeOff + 2 &&
        PumpProtocolUtil.looksLikeIndexedBasalRecordPrefix(data, offset)) {
      return PumpProtocolUtil.indexTypeBasalTemp;
    }
    if (remaining >= IndexedHistoryRecordLayout.alarmRecordMinLen &&
        PumpProtocolUtil.looksLikeIndexedAlarmRecord(data, offset)) {
      return PumpProtocolUtil.indexTypeAlarm;
    }
    if (remaining >= IndexedHistoryRecordLayout.basalProfileModRecordLen &&
        _isBasalProfileModRecord(data, offset)) {
      return PumpProtocolUtil.indexTypeBasalProfileMod;
    }
    if (remaining >= IndexedHistoryRecordLayout.basalSegmentRecordLen &&
        _isBasalSegmentRecord(data, offset)) {
      return PumpProtocolUtil.indexTypeBasalSegment;
    }
    if (remaining == IndexedHistoryRecordLayout.settingsModRecordLen ||
        (remaining > IndexedHistoryRecordLayout.settingsModRecordLen &&
            remaining % IndexedHistoryRecordLayout.settingsModRecordLen == 0 &&
            _isSettingsModRecord(data, offset))) {
      return PumpProtocolUtil.indexTypeSettingsMod;
    }
    if (remaining == IndexedHistoryRecordLayout.dailyTotalRecordLen) {
      return PumpProtocolUtil.indexTypeDailyTotal;
    }
    if (remaining >= IndexedHistoryRecordLayout.basalRecordLen) {
      final recType =
          data[offset + IndexedHistoryRecordLayout.basalRecordTypeOff] & 0xff;
      if (_isBasalIndexedRecordType(recType)) {
        return PumpProtocolUtil.indexTypeBasalTemp;
      }
      if (_isBolusIndexedRecordType(recType)) {
        return PumpProtocolUtil.indexTypeBolus;
      }
    }
    if (remaining == 10) {
      return PumpProtocolUtil.indexTypeResetFill;
    }
    return -1;
  }

  static int _indexedRecordLengthAt(List<int> data, int offset, int type) {
    final remaining = data.length - offset;
    final fixed = PumpProtocolUtil.indexedHistoryRecordLength(type);
    if (fixed <= 0 || remaining <= 0) {
      return 0;
    }
    if (type == PumpProtocolUtil.indexTypeAlarm &&
        remaining < IndexedHistoryRecordLayout.alarmRecordLen &&
        remaining >= IndexedHistoryRecordLayout.alarmRecordMinLen &&
        PumpProtocolUtil.looksLikeIndexedAlarmRecord(data, offset)) {
      return remaining;
    }
    if (type == PumpProtocolUtil.indexTypeBasalTemp &&
        remaining < IndexedHistoryRecordLayout.basalRecordLen &&
        remaining >= IndexedHistoryRecordLayout.basalStartTimeOff + 2 &&
        PumpProtocolUtil.looksLikeIndexedBasalRecordPrefix(data, offset)) {
      return remaining;
    }
    return offset + fixed <= data.length ? fixed : 0;
  }

  static bool _hasIndexedRecordYearByte(List<int> data, int offset) {
    if (offset < 0 || offset >= data.length) {
      return false;
    }
    final yearByte = data[offset] & 0xff;
    return yearByte >= 0x14 && yearByte <= 0x3f;
  }

  static bool _isBasalProfileModRecord(List<int> data, int offset) {
    final mode =
        data[offset + IndexedHistoryRecordLayout.basalProfileModModeOff] & 0xff;
    return mode >= 0 && mode <= 3 && _hasIndexedRecordYearByte(data, offset);
  }

  static bool _isBasalSegmentRecord(List<int> data, int offset) {
    if (offset + IndexedHistoryRecordLayout.basalSegmentRecordTypeOff + 1 >
        data.length) {
      return false;
    }
    final recType =
        data[offset + IndexedHistoryRecordLayout.basalSegmentRecordTypeOff] &
            0xff;
    return recType >= PumpBasalSegmentHistoryRecord.recordTypePause &&
        recType <= PumpBasalSegmentHistoryRecord.recordTypePercentTemp;
  }

  static PumpBasalSegmentHistoryRecord? _parseIndexedBasalSegment(List<int> d) {
    if (d.length < IndexedHistoryRecordLayout.basalSegmentRecordLen) {
      return null;
    }
    final fields = _readBasalSegmentFields(d, 0);
    final index = PumpProtocolUtil.readUint16Le(
      d,
      IndexedHistoryRecordLayout.basalSegmentIndexOff,
    );
    return PumpBasalSegmentHistoryRecord(
      startTime: fields.startTime,
      recordType: fields.recordType,
      rateUnitsPerHour: fields.rateUnitsPerHour,
      percent: fields.percent,
      runStatus: fields.runStatus,
      endTime: fields.endTime,
      historyIndex: index,
    );
  }

  static PumpBasalSegmentStatus? _parseBasalSegmentStatus(List<int> p) {
    if (p.length < IndexedHistoryRecordLayout.basalSegmentStatusLen) {
      return null;
    }
    final fields = _readBasalSegmentFields(p, 0);
    return PumpBasalSegmentStatus(
      startTime: fields.startTime,
      recordType: fields.recordType,
      rateUnitsPerHour: fields.rateUnitsPerHour,
      percent: fields.percent,
      runStatus: fields.runStatus,
      endTime: fields.endTime,
    );
  }

  static _BasalSegmentFields _readBasalSegmentFields(List<int> d, int off) {
    return _BasalSegmentFields(
      startTime: _readIndexedWallTime6(
        d,
        off + IndexedHistoryRecordLayout.basalSegmentStartTimeOff,
      ),
      recordType:
          d[off + IndexedHistoryRecordLayout.basalSegmentRecordTypeOff] & 0xff,
      rateUnitsPerHour: PumpProtocolUtil.basalRateFromEnc1000Uint16(
        PumpProtocolUtil.readUint16Le(
          d,
          off + IndexedHistoryRecordLayout.basalSegmentRateOff,
        ),
      ),
      percent: PumpProtocolUtil.readUint16Le(
        d,
        off + IndexedHistoryRecordLayout.basalSegmentPercentOff,
      ),
      runStatus:
          d[off + IndexedHistoryRecordLayout.basalSegmentRunStatusOff] & 0xff,
      endTime: _readIndexedWallTime6(
        d,
        off + IndexedHistoryRecordLayout.basalSegmentEndTimeOff,
      ),
    );
  }

  static bool _isSettingsModRecord(List<int> data, int offset) {
    return _hasIndexedRecordYearByte(data, offset);
  }

  static bool _isBasalIndexedRecordType(int recType) {
    return recType >= PumpBasalIndexedHistoryRecord.recordTypeStandardBasal &&
        recType <= PumpBasalIndexedHistoryRecord.recordTypeBasalResume;
  }

  static bool _isBolusIndexedRecordType(int recType) {
    if (recType >= PumpBolusIndexedHistoryRecord.recordTypeNormal &&
        recType <= PumpBolusIndexedHistoryRecord.recordTypeDual) {
      return true;
    }
    if (recType == 0xA0) {
      return true;
    }
    if ((recType & 0xC0) == 0xC0) {
      return true;
    }
    return (recType & 0x80) == 0x80;
  }

  static Object? _parseIndexedRecord(int type, List<int> data) {
    if (data.isEmpty) {
      return null;
    }
    switch (type) {
      case PumpProtocolUtil.indexTypeAlarm:
        return _parseIndexedAlarm(data);
      case PumpProtocolUtil.indexTypeBasalTemp:
        return _parseIndexedBasal(data);
      case PumpProtocolUtil.indexTypeBolus:
        return _parseIndexedBolus(data);
      case PumpProtocolUtil.indexTypeDailyTotal:
        return _parseIndexedDailyTotal(data);
      case PumpProtocolUtil.indexTypeResetFill:
        return _parseIndexedResetFill(data);
      case PumpProtocolUtil.indexTypeSettingsMod:
        return _parseIndexedSettingsMod(data);
      case PumpProtocolUtil.indexTypeBasalProfileMod:
        return _parseIndexedBasalProfileMod(data);
      case PumpProtocolUtil.indexTypeBasalSegment:
        return _parseIndexedBasalSegment(data);
      default:
        return 'rawLen=${data.length}';
    }
  }

  static PumpAlarmIndexedHistoryRecord? _parseIndexedAlarm(List<int> d) {
    if (d.length < IndexedHistoryRecordLayout.alarmRecordMinLen) {
      return null;
    }
    if (!PumpProtocolUtil.looksLikeIndexedAlarmRecord(d, 0)) {
      return null;
    }
    final t = _readIndexedWallTime6(d, IndexedHistoryRecordLayout.alarmTimeOff);
    final alarm = d[IndexedHistoryRecordLayout.alarmCodeOff] & 0xff;
    final index =
        PumpProtocolUtil.readUint16Le(d, IndexedHistoryRecordLayout.alarmIndexOff);
    return PumpAlarmIndexedHistoryRecord(
      time: t,
      alarmCode: alarm,
      historyIndex: index,
    );
  }

  static PumpSettingsModificationHistoryRecord? _parseIndexedSettingsMod(
    List<int> d,
  ) {
    if (d.length < IndexedHistoryRecordLayout.settingsModRecordLen) {
      return null;
    }
    final t = _readIndexedWallTime6Sec(
      d,
      IndexedHistoryRecordLayout.settingsModTimeOff,
    );
    final flag = d[IndexedHistoryRecordLayout.settingsModFlagOff] & 0xff;
    final control = d[IndexedHistoryRecordLayout.settingsModControlOff] & 0xff;
    final value =
        PumpProtocolUtil.readUint32Le(d, IndexedHistoryRecordLayout.settingsModValueOff);
    final index =
        PumpProtocolUtil.readUint32Le(d, IndexedHistoryRecordLayout.settingsModIndexOff);
    return PumpSettingsModificationHistoryRecord(
      time: t,
      flag: flag,
      controlAction: control,
      value: value,
      historyIndex: index,
    );
  }

  static PumpBasalProfileModificationHistoryRecord? _parseIndexedBasalProfileMod(
    List<int> d,
  ) {
    if (d.length < IndexedHistoryRecordLayout.basalProfileModRecordLen) {
      return null;
    }
    final t = _readIndexedWallTime6Sec(
      d,
      IndexedHistoryRecordLayout.basalProfileModTimeOff,
    );
    final mode = d[IndexedHistoryRecordLayout.basalProfileModModeOff] & 0xff;
    final rates = List<double>.generate(
      PumpProtocolUtil.basalProfileSegments,
      (i) {
        final enc = PumpProtocolUtil.readUint16Le(
          d,
          IndexedHistoryRecordLayout.basalProfileModRatesOff + i * 2,
        );
        return enc / 1000.0;
      },
    );
    final index = PumpProtocolUtil.readUint16Le(
      d,
      IndexedHistoryRecordLayout.basalProfileModIndexOff,
    );
    return PumpBasalProfileModificationHistoryRecord(
      time: t,
      basalModeIndex: mode,
      segmentRatesUnitsPerHour: rates,
      historyIndex: index,
    );
  }

  static PumpBasalIndexedHistoryRecord? _parseIndexedBasal(List<int> d) {
    if (d.length < IndexedHistoryRecordLayout.basalRecordLen) {
      return null;
    }
    final end = _readIndexedWallTime6(d, IndexedHistoryRecordLayout.basalEndTimeOff);
    final start =
        _readIndexedWallTime6(d, IndexedHistoryRecordLayout.basalStartTimeOff);
    final recType = d[IndexedHistoryRecordLayout.basalRecordTypeOff] & 0xff;
    if (!_isBasalIndexedRecordType(recType)) {
      return null;
    }
    final tempMethod = d[IndexedHistoryRecordLayout.basalTempMethodOff] & 0xff;
    final rate = PumpProtocolUtil.readFloatLe(
      d,
      IndexedHistoryRecordLayout.basalRateFloatOff,
    );
    final dur =
        PumpProtocolUtil.readUint16Le(d, IndexedHistoryRecordLayout.basalDurationOff);
    final index =
        PumpProtocolUtil.readUint32Le(d, IndexedHistoryRecordLayout.basalIndexOff);
    return PumpBasalIndexedHistoryRecord(
      endTime: end,
      startTime: start,
      recordType: recType,
      tempBasalMethod: tempMethod,
      rateUnitsPerHour: rate,
      durationMinutes: dur,
      historyIndex: index,
    );
  }

  static PumpBolusIndexedHistoryRecord? _parseIndexedBolus(List<int> d) {
    if (d.length < IndexedHistoryRecordLayout.bolusRecordLen) {
      return null;
    }
    final end = _readIndexedWallTime6(d, IndexedHistoryRecordLayout.bolusEndTimeOff);
    final start =
        _readIndexedWallTime6(d, IndexedHistoryRecordLayout.bolusStartTimeOff);
    final recType = d[IndexedHistoryRecordLayout.bolusRecordTypeOff] & 0xff;
    if (!_isBolusIndexedRecordType(recType)) {
      return null;
    }
    const targetOff = IndexedHistoryRecordLayout.bolusTargetFloatOff;
    const actualOff = IndexedHistoryRecordLayout.bolusActualFloatOff;
    var target = PumpProtocolUtil.readFloatLe(d, targetOff);
    var actual = PumpProtocolUtil.readFloatLe(d, actualOff);
    if (target <= 0) {
      target = PumpProtocolUtil.bolusUnitsFromEnc1000(
        PumpProtocolUtil.readUint16Le(d, targetOff),
      );
    }
    if (actual <= 0) {
      actual = PumpProtocolUtil.bolusUnitsFromEnc1000(
        PumpProtocolUtil.readUint16Le(d, actualOff),
      );
    }
    final index =
        PumpProtocolUtil.readUint32Le(d, IndexedHistoryRecordLayout.bolusIndexOff);
    return PumpBolusIndexedHistoryRecord(
      endTime: end,
      startTime: start,
      recordType: recType,
      targetUnits: target,
      actualUnits: actual,
      historyIndex: index,
    );
  }

  static PumpDailyTotalIndexedHistoryRecord? _parseIndexedDailyTotal(List<int> d) {
    if (d.length < IndexedHistoryRecordLayout.dailyTotalRecordLen) {
      return null;
    }
    final t = _readIndexedWallTime6(d, IndexedHistoryRecordLayout.dailyDateTimeOff);
    final total =
        PumpProtocolUtil.readFloatLe(d, IndexedHistoryRecordLayout.dailyTotalFloatOff);
    final normal = PumpProtocolUtil.readFloatLe(
      d,
      IndexedHistoryRecordLayout.dailyNormalBolusFloatOff,
    );
    final square = PumpProtocolUtil.readFloatLe(
      d,
      IndexedHistoryRecordLayout.dailySquareBolusFloatOff,
    );
    final dual = PumpProtocolUtil.readFloatLe(
      d,
      IndexedHistoryRecordLayout.dailyDualBolusFloatOff,
    );
    final basal =
        PumpProtocolUtil.readFloatLe(d, IndexedHistoryRecordLayout.dailyBasalFloatOff);
    final index =
        PumpProtocolUtil.readUint16Le(d, IndexedHistoryRecordLayout.dailyIndexOff);
    return PumpDailyTotalIndexedHistoryRecord(
      date: t,
      totalUnits: total,
      normalBolusUnits: normal,
      squareBolusUnits: square,
      dualBolusUnits: dual,
      basalUnits: basal,
      historyIndex: index,
    );
  }

  static PumpWallTime _readIndexedWallTime6(List<int> d, int off) {
    return PumpWallTime(d[off], d[off + 1], d[off + 2], d[off + 4], d[off + 5], 0);
  }

  static PumpWallTime _readIndexedWallTime6Sec(List<int> d, int off) {
    return PumpWallTime(
      d[off],
      d[off + 1],
      d[off + 2],
      d[off + 3],
      d[off + 4],
      d[off + 5],
    );
  }

  static String _parseIndexedResetFill(List<int> d) {
    if (d.length < 10) {
      return 'ResetFillIndexed{short}';
    }
    final t = PumpWallTime(d[0], d[1], d[2], d[4], d[5], 0);
    final type = d[7] & 0xff;
    final dose = (d[8] & 0xff) / 10.0;
    final index = PumpProtocolUtil.readUint16Le(d, 9);
    return 'ResetFillIndexed{time=$t, '
        'type=${PumpProtocolUtil.changeMedTypeLabel(type)}, '
        'dose=${dose.toStringAsFixed(1)}U, index=$index}';
  }

  static PumpDeliveryStatus? _parseDeliveryStatus(List<int> p) {
    if (p.isEmpty) {
      return null;
    }
    final status = p[0] & 0xff;
    final sq = p.length > 3 ? (p[3] & 0xff) : 0;
    return PumpDeliveryStatus(status: status, squareWaveSwitch: sq);
  }

  static PumpAlarmStatus? _parseAlarmStatus(List<int> p, int frameLen) {
    if (p.isEmpty) {
      return null;
    }
    if (p.length == 1 || (frameLen <= 12 && p.length <= 2)) {
      return PumpAlarmStatus(
        batteryAlarm: 0,
        insulinAlarm: 0,
        tubeAlarm: 0,
        motorAlarm: 0,
        instantAlarmCode: p[0] & 0xff,
      );
    }
    return PumpAlarmStatus(
      batteryAlarm: p[0] & 0xff,
      insulinAlarm: p[1] & 0xff,
      tubeAlarm: p[2] & 0xff,
      motorAlarm: p[3] & 0xff,
      instantAlarmCode: -1,
    );
  }

  static PumpSquareWaveBolusStatus? _parseSquareWaveBolusStatus(List<int> p) {
    if (p.length < 7) {
      return null;
    }
    return PumpSquareWaveBolusStatus(
      running: (p[0] & 0xff) == 1,
      durationHalfHours: p[1] & 0xff,
      doseUnits: PumpProtocolUtil.unitsFromEnc100HiLo(p[2], p[3]),
      elapsedSeconds: PumpProtocolUtil.readUint24Le(p, 4),
    );
  }

  static PumpPercentTempBasalStatus? _parsePercentTempBasalStatus(List<int> p) {
    if (p.isEmpty) {
      return null;
    }
    final running = (p[0] & 0xff) == 1;
    if (!running) {
      return const PumpPercentTempBasalStatus(
        running: false,
        percent: 0,
        durationHalfHours: 0,
        elapsedSeconds: 0,
      );
    }
    if (p.length < 7) {
      return null;
    }
    return PumpPercentTempBasalStatus(
      running: true,
      percent: PumpProtocolUtil.percentFromHiLo(p[1], p[2]),
      durationHalfHours: p[3] & 0xff,
      elapsedSeconds: PumpProtocolUtil.readUint24Le(p, 4),
    );
  }

  static PumpAbsoluteTempBasalStatus? _parseAbsoluteTempBasalStatus(List<int> p) {
    if (p.isEmpty) {
      return null;
    }
    final running = (p[0] & 0xff) == 1;
    if (!running) {
      return const PumpAbsoluteTempBasalStatus(
        running: false,
        rateUnitsPerHour: 0,
        durationHalfHours: 0,
        elapsedSeconds: 0,
      );
    }
    if (p.length < 9) {
      return null;
    }
    return PumpAbsoluteTempBasalStatus(
      running: true,
      rateUnitsPerHour: PumpProtocolUtil.basalRateFromEnc1000Bytes(
        p[1],
        p[2],
        p[3],
        p[4],
      ),
      durationHalfHours: p[5] & 0xff,
      elapsedSeconds: PumpProtocolUtil.readUint24Le(p, 6),
    );
  }

  static PumpMaxLimits? _parseMaxLimits(List<int> p) {
    if (p.length < 4) {
      return null;
    }
    final bolusEnc = PumpProtocolUtil.readUint16Be(p, 0);
    final basalEnc = PumpProtocolUtil.readUint16Be(p, 2);
    return PumpMaxLimits(
      maxBolusUnits: bolusEnc / 100.0,
      maxBasalUnitsPerHour: basalEnc / 100.0,
    );
  }

  static PumpPresetBolusConfig? _parsePresetBolus(List<int> p) {
    if (p.length < 8) {
      return null;
    }
    final options = p[0] & 0xff;
    final result = p.length > 1 ? (p[1] & 0xff) : 0;
    final off = p.length >= 34 ? 2 : 0;
    final meals = <PumpPresetBolusMeal>[];
    for (var i = 0; i < 4; i++) {
      final slot = off + i * 8;
      if (slot + 8 <= p.length) {
        final meal = _parsePresetMealSlot(
          p,
          slot,
          PumpPresetBolusConfig.mealNames[i],
        );
        if (meal != null) {
          meals.add(meal);
        }
      }
    }
    return PumpPresetBolusConfig(
      setOptionsFlag: options,
      setResultFlag: result,
      meals: meals,
    );
  }

  static PumpPresetBolusMeal? _parsePresetMealSlot(
    List<int> p,
    int off,
    String name,
  ) {
    if (off + 8 > p.length) {
      return null;
    }
    final totalEnc = PumpProtocolUtil.readUint16Le(p, off);
    final squareEnc = PumpProtocolUtil.readUint16Le(p, off + 2);
    final duration = PumpProtocolUtil.readUint16Le(p, off + 4);
    final type = PumpProtocolUtil.readUint16Le(p, off + 6);
    return PumpPresetBolusMeal(
      name: name,
      totalUnits: totalEnc / 1000.0,
      squareUnits: squareEnc / 1000.0,
      durationMinutes: duration,
      type: type,
    );
  }

  static PumpWallTime? _parsePumpClock(List<int> p) {
    if (p.length < 6) {
      return null;
    }
    return PumpWallTime(p[5], p[4], p[3], p[2], p[1], p[0]);
  }

  static bool isPumpOriginFrame(List<int> frame) {
    return PumpProtocolUtil.isPumpResponseFrame(frame);
  }
}

class _StreamHeader {
  int flag = 0;
  int historyType = -1;
  int dataOffset = 0;
}

class _BasalSegmentFields {
  _BasalSegmentFields({
    required this.startTime,
    required this.recordType,
    required this.rateUnitsPerHour,
    required this.percent,
    required this.runStatus,
    required this.endTime,
  });

  final PumpWallTime startTime;
  final int recordType;
  final double rateUnitsPerHour;
  final int percent;
  final int runStatus;
  final PumpWallTime endTime;
}
