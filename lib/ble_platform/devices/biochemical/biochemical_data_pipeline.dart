import 'dart:convert';

import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/blue_data_entity.dart';
import 'package:ecare_health_flutter/entity/upload_ketone_entity.dart';
import 'package:ecare_health_flutter/entity/upload_lipid_entity.dart';
import 'package:ecare_health_flutter/entity/upload_uric_acid_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/byte_utils.dart';
import 'package:ecare_health_flutter/utils/net_utils.dart';

class BiochemicalDataPipeline {
  static final BiochemicalDataPipeline _instance = BiochemicalDataPipeline._();
  static BiochemicalDataPipeline get instance => _instance;

  BiochemicalDataPipeline._();

  static const String _tag = 'BiochemicalDataPipeline';

  final StringBuffer _rawBuffer = StringBuffer();

  void clearBuffer() {
    _rawBuffer.clear();
  }

  Future<void> handleNotifyHex(String hexChunk) async {
    try {
      _rawBuffer.write(hexChunk);
      final tempData = _rawBuffer.toString();
      if (tempData.length < 12) {
        LogUtil().logE(tag: _tag, msg: 'rawBuffer length error: ${tempData.length} < 12');
        return;
      }

      if (!tempData.startsWith('02') || !tempData.endsWith('03')) {
        LogUtil().logE(tag: _tag, msg: 'rawBuffer incomplete: $tempData');
        return;
      }
      _rawBuffer.clear();
      await handleCompletePacketHex(tempData);
    } catch (e) {
      LogUtil().logE(tag: _tag, msg: 'handleNotifyHex ex = ${e.toString()}');
    }
  }

  Future<void> handleCompletePacketHex(String completeHex) async {
    try {
      final dataArray = ByteUtil.hexStringToBytes(completeHex);
      final checkSum = _calculateAnalyzerCheckSum(dataArray.sublist(1, dataArray.length - 2));
      final cmd = dataArray[2];
      LogUtil().logE(
        tag: _tag,
        msg: 'cmd=$cmd, check sum=${(checkSum & 0xFF).toRadixString(16)}',
      );
      if (cmd == AnalyzerBleCMD.CMD_MEASURE_DATA) {
        await _parseMeasureData(dataArray);
      } else if (cmd == AnalyzerBleCMD.CMD_STEP) {
        await _parseStepData(dataArray);
      } else if (cmd == AnalyzerBleCMD.CMD_ABNORMAL_INFO) {
        await _parseAbnormalInfo(dataArray);
      }
    } catch (e) {
      LogUtil().logE(tag: _tag, msg: 'handleCompletePacketHex ex = ${e.toString()}');
    }
  }

  int _calculateAnalyzerCheckSum(List<int> data) {
    var count = 0;
    for (final s in data) {
      count += s;
    }
    return count;
  }

  Future<void> _parseMeasureData(List<int> data) async {
    if (data[3] == 0x01) {
      _parseBloodLipidMeasureData(data);
    } else if (data[3] == 0x02) {
      // 血脂质控结果
    } else if (data[3] == 0x03 || data[3] == 0x04) {
      _parseBGMMeasureData(data);
    } else if (data[3] == 0x05 || data[3] == 0x06) {
      _parseUricAcidMeasureData(data);
    } else if (data[3] == 0x07) {
      _parseKetoneMeasureData(data);
    }
  }

  Future<void> _parseStepData(List<int> data) async {
    if (data[3] >= 0x01 && data[3] <= 0x05) {
      // 血脂步骤
    } else if (data[3] >= 0x01 && data[3] <= 0x0A) {
      // 血糖步骤
    } else if (data[3] >= 0x0B && data[3] <= 0x0F) {
      // 尿酸步骤
    } else if (data[3] >= 0x10 && data[3] <= 0x14) {
      // 血酮步骤
    }
  }

  Future<void> _parseAbnormalInfo(List<int> data) async {
    if (data[3] >= 0x01 && data[3] <= 0x06) {
      // 血脂测量异常信息
    } else if (data[3] >= 0x07 && data[3] <= 0x0C) {
      // 血糖测量异常信息
    } else if (data[3] >= 0x0D && data[3] <= 0x12) {
      // 尿酸测量异常信息
    } else if (data[3] >= 0x13 && data[3] <= 0x16) {
      // 血酮测量异常信息
    } else {
      // 温度过高、温度过低、电量低、其他异常信息
    }
  }

  void _parseBGMMeasureData(List<int> data) {
    final index = data[4];
    var isQc = false;
    if (data[3] == 0x04) {
      isQc = true;
    }

    final valueInt = ByteUtil.unsignedBytesToInt(data[10], data[9]);
    double value;
    if (valueInt == 0x0000) {
      value = 990.0;
    } else if (valueInt == 0xFFFF) {
      value = 991.0;
    } else {
      value = (valueInt / 100).toDouble();
      if (value < 0.6) {
        value = 990.0;
      } else if (value > 33.3) {
        value = 991.0;
      }
    }
    LogUtil().logE(tag: _tag, msg: 'glucose index=$index, valueInt=$valueInt, value=$value, isQc=$isQc');
    if (!isQc) {
      final bleData = BleDataEntity();
      bleData.type = 1;
      bleData.index = index;
      bleData.isQC = isQc;
      bleData.value = value;
      bleData.measureTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
      EventBus().emit(EventBusName.CHARACTERISTIC_CHANGED, bleData);
    }
  }

  void _parseBloodLipidMeasureData(List<int> data) {
    final index = data[4];
    final tc = ByteUtil.unsignedBytesToInt(data[10], data[9]);
    double tcVal;
    if (tc == 0x0000) {
      tcVal = AnalyzerValue.MEASURE_LO;
    } else if (tc == 0xFFFF) {
      tcVal = AnalyzerValue.MEASURE_HI;
    } else {
      tcVal = (tc / 100).toDouble();
    }

    final tg = ByteUtil.unsignedBytesToInt(data[12], data[11]);
    double tgVal;
    if (tg == 0x0000) {
      tgVal = AnalyzerValue.MEASURE_LO;
    } else if (tg == 0xFFFF) {
      tgVal = AnalyzerValue.MEASURE_HI;
    } else {
      tgVal = (tg / 100).toDouble();
    }

    final hdlC = ByteUtil.unsignedBytesToInt(data[14], data[13]);
    double hdlCVal;
    if (hdlC == 0x0000) {
      hdlCVal = AnalyzerValue.MEASURE_LO;
    } else if (hdlC == 0xFFFF) {
      hdlCVal = AnalyzerValue.MEASURE_HI;
    } else {
      hdlCVal = (hdlC / 100).toDouble();
    }

    final ldlC = ByteUtil.unsignedBytesToInt(data[16], data[15]);
    double ldlCVal;
    if (ldlC == 0xFFFE) {
      ldlCVal = AnalyzerValue.MEASURE_OR;
    } else {
      ldlCVal = (ldlC / 100).toDouble();
    }

    double tcHdlC;
    if (tcVal == AnalyzerValue.MEASURE_LO ||
        tcVal == AnalyzerValue.MEASURE_HI ||
        hdlCVal == AnalyzerValue.MEASURE_LO ||
        hdlCVal == AnalyzerValue.MEASURE_HI) {
      tcHdlC = AnalyzerValue.MEASURE_OR;
    } else {
      tcHdlC = double.parse((tc / hdlC).toDouble().toStringAsFixed(2));
    }

    LogUtil().logE(
      tag: _tag,
      msg: 'blood lipid index=$index, tcVal:$tcVal, tgVal:$tgVal, hdlCVal:$hdlCVal, ldlCVal:$ldlCVal, tcHdlC=$tcHdlC',
    );
    final bleData = BleDataEntity();
    bleData.type = 2;
    bleData.index = index;
    bleData.isQC = false;
    bleData.tc = tcVal;
    bleData.tg = tgVal;
    bleData.hdlc = hdlCVal;
    bleData.ldlc = ldlCVal;
    bleData.tcHdlc = tcHdlC;
    bleData.measureTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
    EventBus().emit(EventBusName.CHARACTERISTIC_CHANGED, bleData);
    _saveMeasureData(bleData);
  }

  void _parseUricAcidMeasureData(List<int> data) {
    final index = data[4];
    var isQc = false;
    if (data[3] == 0x06) {
      isQc = true;
    }

    final valueInt = ByteUtil.unsignedBytesToInt(data[10], data[9]);
    double value;
    if (valueInt == 0x0000) {
      value = AnalyzerValue.MEASURE_LO;
    } else if (valueInt == 0xFFFF) {
      value = AnalyzerValue.MEASURE_HI;
    } else {
      value = valueInt.toDouble();
    }

    LogUtil().logE(tag: _tag, msg: 'uricAcid index=$index, valueInt=$valueInt, value=$value, isQc=$isQc');
    if (!isQc) {
      final bleData = BleDataEntity();
      bleData.type = 3;
      bleData.index = index;
      bleData.isQC = isQc;
      bleData.value = value;
      bleData.measureTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
      EventBus().emit(EventBusName.CHARACTERISTIC_CHANGED, bleData);
      _saveMeasureData(bleData);
    }
  }

  void _parseKetoneMeasureData(List<int> data) {
    final index = data[4];
    final valueInt = ByteUtil.unsignedBytesToInt(data[10], data[9]);
    double value;
    if (valueInt == 0x0000) {
      value = AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO;
    } else if (valueInt == 0xFFFF) {
      value = AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI;
    } else {
      value = (valueInt / 100).toDouble();
      if (value < 0.1) {
        value = AnalyzerValue.GLUCOSE_KETONE_MEASURE_LO;
      } else if (value > 8.0) {
        value = AnalyzerValue.GLUCOSE_KETONE_MEASURE_HI;
      }
    }
    LogUtil().logE(tag: _tag, msg: 'ketone index=$index, valueInt=$valueInt, value=$value');
    final bleData = BleDataEntity();
    bleData.type = 4;
    bleData.index = index;
    bleData.isQC = false;
    bleData.value = value;
    bleData.measureTime = MyDateUtil.formatyDateMdHmss(DateTime.now());
    EventBus().emit(EventBusName.CHARACTERISTIC_CHANGED, bleData);
    _saveMeasureData(bleData);
  }

  Future<void> _saveMeasureData(BleDataEntity bleData) async {
    final patient = await DBUtil().getSinglePatient();
    final deviceList = await DBUtil().getBindDeviceList(categoryType: DeviceCategoryType.DEVICE_ANALYZER);
    if (deviceList.isNotEmpty) {
      final device = deviceList[0];
      if (device.communicationMethod == 2) {
        if (device.status == '1') {
          if (bleData.type == 2) {
            if (!(bleData.isQC ?? false)) {
              final lipidRecordData = BloodLipidRecordData(
                isQc: bleData.isQC ?? false,
                index: bleData.index,
                measureTime: bleData.measureTime ?? MyDateUtil.formatyDateMdHmss(DateTime.now()),
                deviceSN: device.deviceSN,
                patientId: patient?.patientId ?? -1,
                mTc: bleData.tc,
                mTg: bleData.tg,
                mHdlC: bleData.hdlc,
                mLdlC: bleData.ldlc,
                mTcHdlC: bleData.tcHdlc,
                dataSource: 2,
                needUpload: true,
              );
              final companion = lipidRecordData.toCompanion(false);
              await DBUtil().insertBloodLipidRecord(companion);
              _uploadBloodLipidRecord(lipidRecordData, patient);
            }
          } else if (bleData.type == 3) {
            if (!(bleData.isQC ?? false)) {
              final uricAcidRecordData = UricAcidRecordData(
                isQc: bleData.isQC ?? false,
                index: bleData.index,
                measureTime: bleData.measureTime ?? MyDateUtil.formatyDateMdHmss(DateTime.now()),
                deviceSN: device.deviceSN,
                patientId: patient?.patientId ?? -1,
                value: bleData.value,
                dataSource: 2,
                needUpload: true,
              );
              final companion = uricAcidRecordData.toCompanion(false);
              await DBUtil().insertUricAcidRecord(companion);
              _uploadUricAcidRecord(uricAcidRecordData, patient);
            }
          } else if (bleData.type == 4) {
            final ketoneData = KetoneRecordData(
              index: bleData.index,
              measureTime: bleData.measureTime ?? MyDateUtil.formatyDateMdHmss(DateTime.now()),
              deviceSN: device.deviceSN,
              patientId: patient?.patientId ?? -1,
              value: bleData.value,
              dataSource: 2,
              needUpload: true,
            );
            final companion = ketoneData.toCompanion(false);
            await DBUtil().insertKetoneRecord(companion);
            _uploadKetoneRecord(ketoneData, patient);
          }
        }
      }
    }
  }

  Future<void> _uploadBloodLipidRecord(BloodLipidRecordData lipidRecordData, HSPatientModelData? patient) async {
    if (await NetUtils.isNetWorkConnected()) {
      final uploadList = <UploadLipidEntity>[];
      final uploadEntity = UploadLipidEntity();
      uploadEntity.patientId = (patient?.patientId ?? -1) == -1 ? null : '${patient?.patientId}';
      uploadEntity.measureTime = lipidRecordData.measureTime;
      uploadEntity.tc = lipidRecordData.mTc;
      uploadEntity.tg = lipidRecordData.mTg;
      uploadEntity.hdlC = lipidRecordData.mHdlC;
      uploadEntity.ldlC = lipidRecordData.mLdlC;
      uploadEntity.tcHdlC = lipidRecordData.mTcHdlC;
      uploadEntity.equipmentSn = lipidRecordData.deviceSN;
      uploadEntity.equipmentType = lipidRecordData.equipmentType;
      uploadEntity.dataSource = lipidRecordData.dataSource;
      uploadEntity.remark = '';
      uploadList.add(uploadEntity);
      HttpManager().post(CommonNetUrl.uploadBloodLipid, params: json.encode(uploadList));
    }
  }

  Future<void> _uploadUricAcidRecord(UricAcidRecordData uricAcidRecordData, HSPatientModelData? patient) async {
    final uploadList = <UploadUricAcidEntity>[];
    final uploadEntity = UploadUricAcidEntity();
    uploadEntity.patientId = (patient?.patientId ?? -1) == -1 ? null : '${patient?.patientId}';
    uploadEntity.measureTime = uricAcidRecordData.measureTime;
    uploadEntity.measureValue = (uricAcidRecordData.value ?? 0).toInt();
    uploadEntity.equipmentSn = uricAcidRecordData.deviceSN;
    uploadEntity.equipmentType = uricAcidRecordData.equipmentType;
    uploadEntity.dataSource = uricAcidRecordData.dataSource;
    uploadEntity.remark = '';
    uploadList.add(uploadEntity);
    HttpManager().post(CommonNetUrl.uploadUricAcid, params: json.encode(uploadList));
  }

  Future<void> _uploadKetoneRecord(KetoneRecordData ketoneRecordData, HSPatientModelData? patient) async {
    final uploadList = <UploadKetoneEntity>[];
    final uploadEntity = UploadKetoneEntity();
    uploadEntity.patientId = (patient?.patientId ?? -1) == -1 ? null : '${patient?.patientId}';
    uploadEntity.measureTime = ketoneRecordData.measureTime;
    uploadEntity.measureValue = '${ketoneRecordData.value}';
    uploadEntity.equipmentSn = ketoneRecordData.deviceSN;
    uploadEntity.equipmentType = ketoneRecordData.equipmentType;
    uploadEntity.dataSource = ketoneRecordData.dataSource;
    uploadEntity.remark = '';
    uploadList.add(uploadEntity);
    HttpManager().post(CommonNetUrl.uploadBloodKetone, params: json.encode(uploadList));
  }
}
