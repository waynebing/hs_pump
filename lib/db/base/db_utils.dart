import 'package:drift/drift.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/operation_log.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/util/insulin_dosage_format.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_date_utils.dart';

class DBUtil {
  static const String TAG = 'DBUtil';
  late DataBaseManage _dataBaseManage;

  static final DBUtil _singleton = DBUtil._init();

  static DBUtil _getInstance() {
    return _singleton;
  }

  factory DBUtil() {
    return _getInstance();
  }

  DBUtil._init();

  Future initDB() async {
    LogUtil().logI(tag: TAG, msg: 'initDB()');
    _dataBaseManage = DataBaseManage();
  }

  Future closeDB() async {
    LogUtil().logI(tag: TAG, msg: 'closeDB()');
    return _dataBaseManage.close();
  }

  Future clearCgmDataDB() async {
    LogUtil().logI(tag: TAG, msg: 'clearCgmDataDB()');

    await _dataBaseManage.delete(_dataBaseManage.cgmData).go();
  }

  //新增CGM数据
  Future insertCgmData(CgmDataCompanion cgmData) async {
    LogUtil().logI(
        tag: TAG,
        msg:
            'insertCgmData: patientId =${cgmData.patientId} ,startTime = ${cgmData.startTime},cgmSN = ${cgmData.cgmSN}');
    return _dataBaseManage
        .into(_dataBaseManage.cgmData)
        .insertOnConflictUpdate(cgmData);
  }

  //获取最新的血糖数据值
  Future<CgmDataData?> getLatestGlucose(String cgmSN, int index) async {
    final query = _dataBaseManage.select(_dataBaseManage.cgmData);
    query.where((record) {
      return record.cgmSN.equals(cgmSN) &
      record.value.isBiggerThanValue(0) &
      record.index.isBiggerOrEqualValue(index) &
      record.dataType.isSmallerThanValue(3);
    });
    query.orderBy([(record) => OrderingTerm.desc(record.measureTime)]);
    List<CgmDataData> list = await query.get();
    if (list.isNotEmpty) {
      return list[0];
    }
    return null;
  }

  //获取指定序号（不包含）之前的血糖数据（条数=numLimit）
  Future<List<CgmDataData>> getCgmGlucoseLimit(String cgmSN, int numLimit, int index) async {
    final query = _dataBaseManage.select(_dataBaseManage.cgmData);
    query.where((record) {
      return record.cgmSN.equals(cgmSN) &
      record.index.isSmallerThanValue(index) &
      record.index.isBiggerOrEqualValue(index - numLimit) &
      record.dataType.isSmallerThanValue(3);
    });
    query.limit(numLimit > 0 ? numLimit : 1);
    query.orderBy([(record) => OrderingTerm.asc(record.index)]);
    List<CgmDataData> list = await query.get();
    return list;
  }

  //新增患者
  Future insertPatientData(HSPatientModelCompanion patient) async {
    LogUtil().logI(
        tag: TAG,
        msg:
            'insertPatientData: patientId =${patient.patientId} ,startTime = ${patient.cgmStartTime},cgmSN = ${patient.cgmSn}');
    return _dataBaseManage
        .into(_dataBaseManage.hSPatientModel)
        .insertOnConflictUpdate(patient);
  }

  //根据CGM号查询患者
  Future<HSPatientModelData?> getPatient(String cgmSN) async {
    final query = _dataBaseManage.select(_dataBaseManage.hSPatientModel);
    query.where((patient) {
      return patient.cgmSn.equals(cgmSN);
    });
    var list = await query.get();
    if (list.isNotEmpty) {
      return query.getSingle();
    }
    return null;
  }

  Future<HSPatientModelData?> getSinglePatient() async {
    final query = _dataBaseManage.select(_dataBaseManage.hSPatientModel);
    var list = await query.get();
    if (list.isNotEmpty) {
      return query.getSingle();
    }
    return null;
  }

  //删除患者
  Future deletePatient(int patientId) async {
    LogUtil().logI(
        tag: TAG,
        msg: 'deletePatient: patientId =${patientId}');
    return (_dataBaseManage.delete(_dataBaseManage.hSPatientModel)..where((patient) {
      return patient.patientId.equals(patientId);
    })).go();
  }

  //获取CGM数据偏移量
  Future<int> getLastCgmDataTimeOffset(String cgmSN) async {
    List<CgmDataData> list = [];
    final query = _dataBaseManage.select(_dataBaseManage.cgmData);
    query.where((record) {
      return record.cgmSN.equals(cgmSN) &
          record.dataType.isSmallerOrEqualValue(3);
    });
    query.orderBy([(record) => OrderingTerm.desc(record.index)]);
    list = await query.get();
    if (list.isEmpty) {
      return 0;
    }
    return (list[0].index + 1) * 5;
  }

  //批量添加CGM数据
  Future insertCgmDataList(List<CgmDataCompanion> cgmDataList, String cgmSN) async {
    LogUtil().logE(tag: TAG, msg: 'insertCgmDataList length = ${cgmDataList.length}, cgmSN = $cgmSN');
    List<int> indexList = _getIndexList(cgmDataList);
    for (int i = 0; i < indexList.length; i += 500) {
      if (i + 500 > indexList.length) {
        (_dataBaseManage.delete(_dataBaseManage.cgmData)
              ..where((record) {
                return record.cgmSN.equals(cgmSN) &
                    record.index.isIn(indexList.sublist(i, indexList.length));
              }))
            .go();
      } else {
        (_dataBaseManage.delete(_dataBaseManage.cgmData)
              ..where((record) {
                return record.cgmSN.equals(cgmSN) &
                    record.index.isIn(indexList.sublist(i, i + 500));
              }))
            .go();
      }
    }
    return await _dataBaseManage.batch((batch) {
      batch.insertAllOnConflictUpdate(_dataBaseManage.cgmData, cgmDataList);
    });
  }

  List<int> _getIndexList(List<CgmDataCompanion> cgmDataList) {
    List<int> indexList = [];
    for (var data in cgmDataList) {
      indexList.add(data.index.value);
    }
    return indexList;
  }

  //批量添加CGM数据
  Future<void> deleteLibre2RealtimeRows(String cgmSN) async {
    if (cgmSN.isEmpty) {
      return;
    }
    await (_dataBaseManage.delete(_dataBaseManage.cgmData)
          ..where((record) {
            return record.cgmSN.equals(cgmSN) &
                record.index.equals(HesiConstants.LIBRE2_REALTIME_CGM_INDEX) &
                record.dataType.equals(5);
          }))
        .go();
  }

  bool _isLibre2RealtimeSlot(CgmDataCompanion data) {
    return data.dataType.value == 5 &&
        data.index.value == HesiConstants.LIBRE2_REALTIME_CGM_INDEX;
  }

  CgmDataCompanion _normalizeLibre2CgmCompanion(
    CgmDataCompanion data,
    int resolvedPatientId,
  ) {
    final patientId =
        resolvedPatientId != -1 ? resolvedPatientId : data.patientId.value;
    return data.copyWith(
      measureTime: Value(
        MyDateUtil.normalizeMeasureTimeToMinute(data.measureTime.value),
      ),
      patientId: Value(patientId),
    );
  }

  Future<void> _upsertLibre2RealtimeCgm(
    CgmDataCompanion realtime,
    String cgmSN,
  ) async {
    await deleteLibre2RealtimeRows(cgmSN);
    await _dataBaseManage.into(_dataBaseManage.cgmData).insertOnConflictUpdate(
          realtime.copyWith(
            dataType: const Value(5),
            index: Value(HesiConstants.LIBRE2_REALTIME_CGM_INDEX),
          ),
        );
  }

  Future<void> _insertLibre2HistoricalCgmList(
    List<CgmDataCompanion> historicalList,
    String cgmSN, {
    required void Function(int inserted, int merged) onProgress,
  }) async {
    if (historicalList.isEmpty) {
      return;
    }

    const int batchSize = 500;
    for (int i = 0; i < historicalList.length; i += batchSize) {
      final end = (i + batchSize > historicalList.length)
          ? historicalList.length
          : i + batchSize;
      final batchData = historicalList.sublist(i, end);

      // 批内按 measureTime 去重，后写覆盖先写。
      final Map<String, CgmDataCompanion> dedupedByMeasureTime = {};
      for (final data in batchData) {
        dedupedByMeasureTime[data.measureTime.value] = data;
      }
      final uniqueBatch = dedupedByMeasureTime.values.toList();
      final measureList = uniqueBatch.map((e) => e.measureTime.value).toList();

      final Map<String, CgmDataData> existingHistoricalMap = {};
      if (measureList.isNotEmpty) {
        final query = _dataBaseManage.select(_dataBaseManage.cgmData);
        query.where((record) {
          return record.cgmSN.equals(cgmSN) &
              record.measureTime.isIn(measureList) &
              record.dataType.isSmallerThanValue(4);
        });
        final existingList = await query.get();
        for (final item in existingList) {
          existingHistoricalMap[item.measureTime] = item;
        }
      }

      final List<CgmDataCompanion> batchUpdateList = [];
      for (final data in uniqueBatch) {
        final measureTime = data.measureTime.value;
        final existing = existingHistoricalMap[measureTime];
        if (existing != null) {
          batchUpdateList.add(
            existing
                .copyWith(
                  patientId: data.patientId.value,
                  value: data.value.value,
                  startTime: Value(data.startTime.value),
                  dataType: data.dataType.value,
                  manufactor: data.manufactor.value,
                  needUpload: data.needUpload.value,
                  originalValue: Value(data.originalValue.value),
                )
                .toCompanion(false),
          );
          onProgress(0, 1);
        } else {
          batchUpdateList.add(data);
          onProgress(1, 0);
        }
      }

      if (batchUpdateList.isNotEmpty) {
        await _dataBaseManage.batch((batch) {
          batch.insertAllOnConflictUpdate(_dataBaseManage.cgmData, batchUpdateList);
        });
      }
    }
  }

  Future<void> insertLibre2CgmDataList(List<CgmDataCompanion> cgmDataList, String cgmSN) async {
    LogUtil().logI(tag: TAG, msg: 'insertLibre2CgmDataList length = ${cgmDataList.length}, cgmSN = $cgmSN');

    if (cgmDataList.isEmpty) {
      return;
    }

    try {
      final patient = await getSinglePatient();
      final resolvedPatientId = patient?.patientId ?? -1;
      final normalizedList = cgmDataList
          .map((data) => _normalizeLibre2CgmCompanion(data, resolvedPatientId))
          .toList(growable: false);

      final historicalList = <CgmDataCompanion>[];
      final realtimeList = <CgmDataCompanion>[];
      for (final data in normalizedList) {
        if (_isLibre2RealtimeSlot(data)) {
          realtimeList.add(data);
        } else {
          historicalList.add(data);
        }
      }

      var totalInserted = 0;
      var totalMerged = 0;
      void trackProgress(int inserted, int merged) {
        totalInserted += inserted;
        totalMerged += merged;
      }

      await _insertLibre2HistoricalCgmList(
        historicalList,
        cgmSN,
        onProgress: trackProgress,
      );

      if (realtimeList.isNotEmpty) {
        await _upsertLibre2RealtimeCgm(realtimeList.last, cgmSN);
        totalInserted++;
      }

      LogUtil().logI(
        tag: TAG,
        msg:
            'insertLibre2CgmDataList complete: historical=${historicalList.length}, '
            'realtime=${realtimeList.isNotEmpty ? 1 : 0}, '
            'inserted=$totalInserted, merged=$totalMerged',
      );
    } catch (e, stackTrace) {
      LogUtil().logE(tag: TAG, msg: 'insertLibre2CgmDataList error: $e, stack: $stackTrace');
      rethrow;
    }
  }

  //获取所有或者实际CGM数据
  Future<List<CgmDataData>> getCgmDataList(String cgmSN, bool allData) async {
    final query = _dataBaseManage.select(_dataBaseManage.cgmData);
    query.where((record) {
      if (allData) {
        return record.cgmSN.equals(cgmSN) &
        record.index.isBiggerOrEqualValue(11) &
        record.value.isBiggerThanValue(0) &
        record.dataType.isSmallerOrEqualValue(3);
      } else {
        return record.cgmSN.equals(cgmSN) &
        record.index.isBiggerOrEqualValue(11) &
        record.value.isBiggerThanValue(0) &
        record.dataType.isSmallerThanValue(3);
      }
    });
    query.orderBy([(record) => OrderingTerm.desc(record.index)]);
    List<CgmDataData> list = await query.get();
    if (list == null) {
      return [];
    }
    return list;
  }

  //获取CGM数据
  Future<List<CgmDataData>> getEaglenosCgmDataList(String cgmSN) async {
    final query = _dataBaseManage.select(_dataBaseManage.cgmData);
    query.where((record) {
      return record.cgmSN.equals(cgmSN) &
      record.index.isBiggerThanValue(20) &
      record.index.isSmallerOrEqualValue(EaglenosCgmConstant.totalHistoryCount) &
      record.value.isBiggerThanValue(0) &
      record.dataType.isSmallerOrEqualValue(3);
    });
    query.orderBy([(record) => OrderingTerm.desc(record.measureTime)]);
    List<CgmDataData> list = await query.get();
    return list;
  }

  //需要上传的CGM数据
  Future<List<CgmDataData>> getPatientUploadData(String cgmSN) async {
    final query = _dataBaseManage.select(_dataBaseManage.cgmData);
    query.where((record) {
      return record.cgmSN.equals(cgmSN) &
          record.needUpload;
    });
    List<CgmDataData> list = await query.get();
    if (list == null) {
      return [];
    }
    return list;
  }

  //获取实时值
  Future<CgmDataData?> getRealtimeData(String cgmSN) async {
    final query = _dataBaseManage.select(_dataBaseManage.cgmData);
    query.where((record) {
      return record.cgmSN.equals(cgmSN) &
          (record.dataType.equals(5) | record.dataType.equals(6));
    });
    query.orderBy([(record) => OrderingTerm.desc(record.measureTime)]);
    var list = await query.get();
    if (list.isNotEmpty) {
      return list[0];
    }
    return null;
  }

  /// 按测量时间与 Libre2 SN 查询已入库血糖（用于蓝牙解析修正）
  Future<double> getCgmGlucoseValueByMeasureTime(String cgmSN, String measureTime) async {
    if (cgmSN.isEmpty || measureTime.isEmpty) {
      return 0;
    }
    final query = _dataBaseManage.select(_dataBaseManage.cgmData);
    query.where((record) {
      return record.cgmSN.equals(cgmSN) &
          record.measureTime.equals(measureTime) &
          record.dataType.isSmallerThanValue(4) &
          record.value.isBiggerThanValue(0);
    });
    query.limit(1);
    final list = await query.get();
    if (list.isNotEmpty) {
      return list.first.value;
    }
    return 0;
  }

  /// 按测量时间修正已入库 Libre2 分钟血糖值（仅历史通道，不影响实时槽位）
  Future<bool> correctCgmGlucoseValueByMeasureTime(
    String cgmSN,
    String measureTime,
    double correctedValue,
  ) async {
    if (cgmSN.isEmpty || measureTime.isEmpty || correctedValue <= 0) {
      return false;
    }
    final updated = await (_dataBaseManage.update(_dataBaseManage.cgmData)
          ..where((record) {
            return record.cgmSN.equals(cgmSN) &
                record.measureTime.equals(measureTime) &
                record.dataType.isSmallerThanValue(4) &
                record.value.isBiggerThanValue(0);
          }))
        .write(CgmDataCompanion(
      value: Value(correctedValue),
      needUpload: const Value(true),
    ));
    return updated > 0;
  }

  //批量新增设备列表
  Future insertDeviceList(List<DeviceCompanion> deviceList) async {
    LogUtil().logI(tag: TAG, msg: 'insertDeviceList = ${deviceList.length}');
    return await _dataBaseManage.batch((batch) {
      batch.insertAllOnConflictUpdate(_dataBaseManage.device, deviceList);
    });
  }

  //删除设备列表
  Future clearDeviceList() async {
    LogUtil().logI(tag: TAG, msg: 'clearDeviceList()');
    await _dataBaseManage.delete(_dataBaseManage.device).go();
  }

  //获取设备列表
  Future<List<DeviceData>> getDeviceList({String? categoryType}) async {
    final query = _dataBaseManage.select(_dataBaseManage.device);
    if(categoryType != null) {
      query.where((device) {
        return device.categoryType.equals(categoryType);
      });
    }
    List<DeviceData> list = await query.get();
    if (list == null) {
      return [];
    }
    return list;
  }

  //新增绑定设备
  Future insertBindDevice(BindDeviceCompanion bindDevice) async {
    LogUtil().logI(
        tag: TAG,
        msg:
            'insertBindDevice: patientId =${bindDevice.patientId} ,SN = ${bindDevice.deviceSN}');
    return _dataBaseManage
        .into(_dataBaseManage.bindDevice)
        .insertOnConflictUpdate(bindDevice);
  }

  //删除设备
  Future deleteBindDevice(String deviceSN, String categoryType) async {
    LogUtil().logI(tag: TAG, msg: 'deleteBindDevice: SN = ${deviceSN}');
    final deleteStatement = _dataBaseManage.delete(_dataBaseManage.bindDevice);
    if(deviceSN.isNotEmpty) {
      deleteStatement.where((device) {
        return device.deviceSN.equals(deviceSN);
      });
    }
    if(categoryType.isNotEmpty) {
      deleteStatement.where((device) {
        return device.categoryType.equals(categoryType);
      });
    }
    return deleteStatement.go();
  }

  //获取绑定设备列表
  Future<List<BindDeviceData>> getBindDeviceList({String? categoryType,String? status}) async {
    final query = _dataBaseManage.select(_dataBaseManage.bindDevice);
    if (categoryType != null) {
      query.where((device) {
        return device.categoryType.equals(categoryType);
      });
    }
    if(status != null) {
      query.where((device) {
        return device.status.equals(status);
      });
    }
    List<BindDeviceData> list = await query.get();
    return list;
  }

  //保存胰岛素泵基本信息（同一 SN 仅保留一条）
  Future insertPumpBaseInfo(PumpStatusInfoCompanion pumpInfo) async {
    final normalized = PumpStatusInfoCompanion(
      id: pumpInfo.id,
      pumpSN: pumpInfo.pumpSN,
      pumpBattery: pumpInfo.pumpBattery,
      pumpTime: pumpInfo.pumpTime.present
          ? Value(PumpDateUtils.formatForStorage(pumpInfo.pumpTime.value))
          : pumpInfo.pumpTime,
      pumpRemainingDosage: pumpInfo.pumpRemainingDosage,
      pumpStatus: pumpInfo.pumpStatus,
      pumpTotalDosage: pumpInfo.pumpTotalDosage,
    );
    final sn = normalized.pumpSN.value;
    LogUtil().logI(
        tag: TAG,
        msg:
            'insertPumpBaseInfo: SN =$sn ,status = ${normalized.pumpStatus}');
    if (sn.isNotEmpty) {
      await deletePumpBaseInfo(sn);
    }
    return _dataBaseManage.into(_dataBaseManage.pumpStatusInfo).insert(normalized);
  }

  //删除胰岛素泵基本信息
  Future deletePumpBaseInfo(String deviceSN) async {
    LogUtil().logI(tag: TAG, msg: 'deletePumpBaseInfo: SN = ${deviceSN}');
    final deleteStatement = _dataBaseManage.delete(_dataBaseManage.pumpStatusInfo);
    if(deviceSN.isNotEmpty) {
      deleteStatement.where((pump) {
        return pump.pumpSN.equals(deviceSN);
      });
    }
    return deleteStatement.go();
  }

  //获取胰岛素泵基本信息（同一 SN 若有多条则取最新一条）
  Future<PumpStatusInfoData?> getPumpBaseInfo(String deviceSN) async {
    final query = _dataBaseManage.select(_dataBaseManage.pumpStatusInfo);
    if (deviceSN.isNotEmpty) {
      query.where((pump) {
        return pump.pumpSN.equals(deviceSN);
      });
    }
    query.orderBy([(pump) => OrderingTerm.desc(pump.id)]);
    return query.getSingleOrNull();
  }

  //保存胰岛素泵基础率
  Future insertPumpBasal(List<PumpBasalRecordsCompanion> basalList) async{
    final normalized = basalList.map(_normalizePumpBasalCompanion).toList();
    LogUtil().logI(tag: TAG, msg:'insertPumpBasal: size =${normalized.length}');
    return await _dataBaseManage.batch((batch) {
      batch.insertAllOnConflictUpdate(_dataBaseManage.pumpBasalRecords, normalized);
    });
  }

  //删除胰岛素泵基础率
  Future deletePumpBasal(String deviceSN) async {
    LogUtil().logI(tag: TAG, msg: 'deletePumpBasal: SN = ${deviceSN}');
    final deleteStatement = _dataBaseManage.delete(_dataBaseManage.pumpBasalRecords);
    if(deviceSN.isNotEmpty) {
      deleteStatement.where((pumpBasal) {
        return pumpBasal.pumpSN.equals(deviceSN);
      });
    }
    return deleteStatement.go();
  }

  /// 删除 composeFrom 之后（含）的基础率记录，用于合成时间轴增量替换。
  Future deletePumpBasalAfter(String deviceSN, int composeFromEpochMs) async {
    if (deviceSN.isEmpty || composeFromEpochMs <= 0) return;
    LogUtil().logI(
      tag: TAG,
      msg: 'deletePumpBasalAfter sn=$deviceSN from=$composeFromEpochMs',
    );
    final existing = await getPumpBasal(deviceSN);
    final idsToDelete = <int>[];
    for (final row in existing) {
      final startMs = PumpDateUtils.parseRecordEpochMs(row.startTime);
      if (startMs > 0 &&
          startMs >= composeFromEpochMs &&
          row.id != null) {
        idsToDelete.add(row.id!);
      }
    }
    if (idsToDelete.isEmpty) return;
    await (_dataBaseManage.delete(_dataBaseManage.pumpBasalRecords)
          ..where((t) => t.id.isIn(idsToDelete)))
        .go();
  }

  /// 图表窗口内最近一条基础率 endTime（epoch ms）；无记录返回 0。
  Future<int> findLatestBasalEndMs(
    String deviceSN,
    int windowStartMs,
    int windowEndMs,
  ) async {
    if (deviceSN.isEmpty || windowEndMs <= windowStartMs) {
      return 0;
    }
    var latest = 0;
    final rows = await getPumpBasal(deviceSN);
    for (final row in rows) {
      final end = PumpDateUtils.parseRecordEpochMs(row.endTime);
      if (end <= windowStartMs || end > windowEndMs) {
        continue;
      }
      if (end > latest) {
        latest = end;
      }
    }
    return latest;
  }

  /// 本地 endTime 等于 [endMs]（分钟精度）的基础率记录（合成补点边界衔接用）。
  ///
  /// 与 cgm_dev [PumpRecordRepository.findLatestBasalRecordEndingAt] 对齐：
  /// 仅按结束时刻匹配，不按开始时间截断窗口，避免 >2h 连续标准基础率无法延长。
  Future<PumpBasalRecord?> findLatestBasalRecordEndingAt(
    String deviceSN,
    int endMs,
  ) async {
    if (deviceSN.isEmpty || endMs <= 0) {
      return null;
    }
    final targetEnd = PumpDateUtils.truncateEpochToMinute(endMs);
    final rows = await getPumpBasal(deviceSN);
    PumpBasalRecord? match;
    var matchStart = 0;
    for (final row in rows) {
      if (row.baseRate == null) {
        continue;
      }
      final end = PumpDateUtils.truncateEpochToMinute(
        PumpDateUtils.parseRecordEpochMs(row.endTime),
      );
      if (end != targetEnd) {
        continue;
      }
      final start = PumpDateUtils.parseRecordEpochMs(row.startTime);
      if (match == null || start >= matchStart) {
        match = row;
        matchStart = start;
      }
    }
    return match;
  }

  /// 按类型、速率、开始时间查找基础率（忽略结束时间，用于延长运行中分段）。
  Future<PumpBasalRecord?> findBasalByTypeRateStart(
    String deviceSN,
    String startTime,
    int basalType,
    double? baseRate,
  ) async {
    if (deviceSN.isEmpty) {
      return null;
    }
    final normalizedStart = PumpDateUtils.formatForStorage(startTime);
    if (normalizedStart.isEmpty) {
      return null;
    }
    final rateText = InsulinDosageFormat.forStorage(baseRate ?? 0);
    final rows = await getPumpBasal(deviceSN);
    PumpBasalRecord? best;
    for (final row in rows) {
      if (row.basalType != basalType) {
        continue;
      }
      if (PumpDateUtils.formatForStorage(row.startTime) != normalizedStart) {
        continue;
      }
      if (!InsulinDosageFormat.equalsForMatch(
        rateText,
        InsulinDosageFormat.forStorage(row.baseRate ?? 0),
      )) {
        continue;
      }
      if (best == null ||
          PumpDateUtils.parseRecordEpochMs(row.endTime) >
              PumpDateUtils.parseRecordEpochMs(best.endTime)) {
        best = row;
      }
    }
    return best;
  }

  /// 完全相同的基础率区间（start/end/type/rate）。
  Future<PumpBasalRecord?> findMatchingBasal(
    String deviceSN,
    String startTime,
    String endTime,
    int basalType,
    double? baseRate,
  ) async {
    if (deviceSN.isEmpty) {
      return null;
    }
    final normalizedStart = PumpDateUtils.formatForStorage(startTime);
    final normalizedEnd = PumpDateUtils.formatForStorage(endTime);
    if (normalizedStart.isEmpty || normalizedEnd.isEmpty) {
      return null;
    }
    final rateText = InsulinDosageFormat.forStorage(baseRate ?? 0);
    final rows = await getPumpBasal(deviceSN);
    for (final row in rows) {
      if (row.basalType != basalType) {
        continue;
      }
      if (PumpDateUtils.formatForStorage(row.startTime) != normalizedStart) {
        continue;
      }
      if (PumpDateUtils.formatForStorage(row.endTime) != normalizedEnd) {
        continue;
      }
      if (InsulinDosageFormat.equalsForMatch(
        rateText,
        InsulinDosageFormat.forStorage(row.baseRate ?? 0),
      )) {
        return row;
      }
    }
    return null;
  }

  /// 保存一条关键操作日志。detail 建议传 JSON 字符串，便于后续扩展展示。
  Future<int> insertOperationLog({
    required String action,
    String? deviceSn,
    String? deviceType,
    String result = 'success',
    String? detail,
    DateTime? operatedAt,
  }) {
    return _dataBaseManage.transaction(() async {
      await _dataBaseManage.customStatement(
        'INSERT INTO operation_log '
        '(action, device_sn, device_type, result, detail, operated_at) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        [
          action,
          deviceSn,
          deviceType,
          result,
          detail,
          (operatedAt ?? DateTime.now()).millisecondsSinceEpoch,
        ],
      );
      final row = await _dataBaseManage
          .customSelect('SELECT last_insert_rowid() AS id')
          .getSingle();
      return row.read<int>('id');
    });
  }

  /// 业务操作已成功时使用：日志写入失败只上报调试日志，不反向改变设备操作结果。
  Future<void> recordOperationLog({
    required String action,
    String? deviceSn,
    String? deviceType,
    String result = 'success',
    String? detail,
    DateTime? operatedAt,
  }) async {
    try {
      await insertOperationLog(
        action: action,
        deviceSn: deviceSn,
        deviceType: deviceType,
        result: result,
        detail: detail,
        operatedAt: operatedAt,
      );
    } catch (error) {
      LogUtil().logE(
        tag: TAG,
        msg: 'recordOperationLog failed: action=$action, error=$error',
      );
    }
  }

  /// 查询操作日志：所有条件均可选，按操作时间从新到旧返回。
  Future<List<OperationLogRecord>> queryOperationLogs({
    String? action,
    String? deviceSn,
    String? deviceType,
    String? result,
    DateTime? startTime,
    DateTime? endTime,
    int limit = 50,
    int offset = 0,
  }) async {
    final where = <String>[];
    final variables = <Variable>[];
    void add(String sql, Object value) {
      where.add(sql);
      if (value is String) {
        variables.add(Variable<String>(value));
      } else if (value is int) {
        variables.add(Variable<int>(value));
      } else {
        throw ArgumentError.value(value, 'value', 'Unsupported log filter');
      }
    }

    if (action != null) add('action = ?', action);
    if (deviceSn != null) add('device_sn = ?', deviceSn);
    if (deviceType != null) add('device_type = ?', deviceType);
    if (result != null) add('result = ?', result);
    if (startTime != null) {
      add('operated_at >= ?', startTime.millisecondsSinceEpoch);
    }
    if (endTime != null) {
      add('operated_at <= ?', endTime.millisecondsSinceEpoch);
    }
    final safeLimit = limit.clamp(1, 500).toInt();
    final safeOffset = offset < 0 ? 0 : offset;
    variables.add(Variable<int>(safeLimit));
    variables.add(Variable<int>(safeOffset));
    final rows = await _dataBaseManage.customSelect(
      'SELECT * FROM operation_log '
      '${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')} '} '
      'ORDER BY operated_at DESC, id DESC LIMIT ? OFFSET ?',
      variables: variables,
    ).get();
    return rows
        .map((row) => OperationLogRecord(
              id: row.read<int>('id'),
              action: row.read<String>('action'),
              deviceSn: row.readNullable<String>('device_sn'),
              deviceType: row.readNullable<String>('device_type'),
              result: row.read<String>('result'),
              detail: row.readNullable<String>('detail'),
              operatedAt: DateTime.fromMillisecondsSinceEpoch(
                row.read<int>('operated_at'),
              ),
            ))
        .toList();
  }

  /// 同一条大剂量记录。贴敷泵优先使用协议生成的稳定 [recordIndex]，
  /// 旧数据或其它泵则回退到注射时刻、类型和剂量匹配。
  Future<PumpBolusRecord?> findMatchingBolus(
    String deviceSN, {
    required String recordIndex,
    required String measureTime,
    required int bolusType,
    required double? dose,
  }) async {
    if (deviceSN.isEmpty) return null;
    final normalizedTime = PumpDateUtils.formatForStorage(measureTime);
    final rows = await getPumpBolus(deviceSN);
    PumpBolusRecord? indexedMatch;
    for (final row in rows) {
      if (recordIndex.isNotEmpty && row.recordIndex == recordIndex) {
        if (indexedMatch == null || (row.id ?? -1) > (indexedMatch.id ?? -1)) {
          indexedMatch = row;
        }
        continue;
      }
      if (recordIndex.isNotEmpty || row.recordIndex.isNotEmpty) continue;
      if (row.bolusType != bolusType ||
          PumpDateUtils.formatForStorage(row.measureTime) != normalizedTime) {
        continue;
      }
      if (InsulinDosageFormat.equalsForMatch(
        InsulinDosageFormat.forStorage(dose ?? 0),
        InsulinDosageFormat.forStorage(row.dose ?? 0),
      )) {
        return row;
      }
    }
    return indexedMatch;
  }

  Future<void> updatePumpBolusRecord(
    PumpBolusRecord existing, {
    required String measureTime,
    required String? measureEndTime,
    required double? dose,
    required double? targetDosage,
    required int bolusType,
    required String recordIndex,
    required bool needUpload,
  }) async {
    if (existing.id == null) return;
    await (_dataBaseManage.update(_dataBaseManage.pumpBolusRecords)
          ..where((row) => row.id.equals(existing.id!)))
        .write(
      _normalizePumpBolusCompanion(
        PumpBolusRecordsCompanion(
          measureTime: Value(measureTime),
          measureEndTime: Value(measureEndTime),
          dose: Value(dose),
          targetDosage: Value(targetDosage),
          bolusType: Value(bolusType),
          recordIndex: Value(recordIndex),
          needUpload: Value(existing.needUpload || needUpload),
        ),
      ),
    );
  }

  /// §4.4.3.8 基础率分段在本地库中的最大泵 index。
  Future<int> getLatestBasalSegmentHistoryIndex(String deviceSN) async {
    if (deviceSN.isEmpty) {
      return -1;
    }
    final rows = await getPumpBasal(deviceSN);
    var max = -1;
    for (final row in rows) {
      final idx = int.tryParse(row.recordIndex);
      if (idx != null && idx >= 0 && idx > max) {
        max = idx;
      }
    }
    return max;
  }

  Future<void> updatePumpBasalRecord(PumpBasalRecord row) async {
    if (row.id == null) {
      return;
    }
    final companion = PumpBasalRecordsCompanion(
      id: Value(row.id!),
      pumpSN: Value(row.pumpSN),
      startTime: Value(PumpDateUtils.formatForStorage(row.startTime)),
      endTime: Value(PumpDateUtils.formatForStorage(row.endTime)),
      baseRate: Value(row.baseRate),
      basalType: Value(row.basalType),
      recordIndex: Value(row.recordIndex),
      needUpload: const Value(true),
    );
    await _dataBaseManage.into(_dataBaseManage.pumpBasalRecords).insertOnConflictUpdate(
          _normalizePumpBasalCompanion(companion),
        );
  }

  Future<void> deletePumpBasalByIds(List<int> ids) async {
    if (ids.isEmpty) {
      return;
    }
    await (_dataBaseManage.delete(_dataBaseManage.pumpBasalRecords)
          ..where((t) => t.id.isIn(ids)))
        .go();
  }

  /// 清理同结束时刻、同速率的标准基础率嵌套重复（保留开始最早的一条）。
  Future<void> dedupeStandardBasalSameEndAndRate(String deviceSN) async {
    if (deviceSN.isEmpty) {
      return;
    }
    const standardType = 1;
    final rows = await getPumpBasal(deviceSN);
    final keep = <String, PumpBasalRecord>{};
    final deleteIds = <int>[];
    for (final row in rows) {
      if (row.id == null || row.basalType != standardType) {
        continue;
      }
      final end = PumpDateUtils.formatForStorage(row.endTime);
      final rate = InsulinDosageFormat.forStorage(row.baseRate ?? 0);
      if (end.isEmpty || rate.isEmpty) {
        continue;
      }
      final key = '$end|$rate';
      final winner = keep[key];
      if (winner == null) {
        keep[key] = row;
        continue;
      }
      final winnerStart = PumpDateUtils.parseRecordEpochMs(winner.startTime);
      final rowStart = PumpDateUtils.parseRecordEpochMs(row.startTime);
      if (rowStart > 0 && (winnerStart <= 0 || rowStart < winnerStart)) {
        deleteIds.add(winner.id!);
        keep[key] = row;
      } else {
        deleteIds.add(row.id!);
      }
    }
    if (deleteIds.isEmpty) {
      return;
    }
    await deletePumpBasalByIds(deleteIds);
    LogUtil().logI(
      tag: TAG,
      msg: 'dedupeStandardBasalSameEndAndRate removed=${deleteIds.length}',
    );
  }

  //获取胰岛素泵基础率
  Future<List<PumpBasalRecord>> getPumpBasal(String deviceSN,
      {bool? needUpload}) async {
    final query = _dataBaseManage.select(_dataBaseManage.pumpBasalRecords);
    if(deviceSN.isNotEmpty) {
      query.where((device) {
        return device.pumpSN.equals(deviceSN);
      });
    }
    if (needUpload != null) {
      query.where((row) => row.needUpload.equals(needUpload));
    }
    List<PumpBasalRecord> list = await query.get();
    return list;
  }

  //保存胰岛素泵大剂量
  Future insertPumpBolus(List<PumpBolusRecordsCompanion> bolusList) async {
    final normalized = bolusList.map(_normalizePumpBolusCompanion).toList();
    LogUtil().logI(tag: TAG, msg:'insertPumpBolus: size =${normalized.length}');
    return await _dataBaseManage.batch((batch) {
      batch.insertAllOnConflictUpdate(_dataBaseManage.pumpBolusRecords, normalized);
    });
  }

  /// 删除结束时刻早于 [beforeEpochMs] 的基础率（绑泵前历史数据清理）。
  Future deletePumpBasalEndingBefore(String deviceSN, int beforeEpochMs) async {
    if (deviceSN.isEmpty || beforeEpochMs <= 0) {
      return;
    }
    final bindMinute = PumpDateUtils.truncateEpochToMinute(beforeEpochMs);
    final existing = await getPumpBasal(deviceSN);
    final idsToDelete = <int>[];
    for (final row in existing) {
      final endMs = PumpDateUtils.parseRecordEpochMs(row.endTime);
      if (endMs > 0 && endMs < bindMinute && row.id != null) {
        idsToDelete.add(row.id!);
      }
    }
    if (idsToDelete.isEmpty) {
      return;
    }
    LogUtil().logI(
      tag: TAG,
      msg: 'deletePumpBasalEndingBefore sn=$deviceSN before=$bindMinute '
          'count=${idsToDelete.length}',
    );
    await (_dataBaseManage.delete(_dataBaseManage.pumpBasalRecords)
          ..where((t) => t.id.isIn(idsToDelete)))
        .go();
  }

  /// 删除注射时刻早于 [beforeEpochMs] 的大剂量（绑泵前历史数据清理）。
  Future deletePumpBolusMeasureBefore(String deviceSN, int beforeEpochMs) async {
    if (deviceSN.isEmpty || beforeEpochMs <= 0) {
      return;
    }
    final bindMinute = PumpDateUtils.truncateEpochToMinute(beforeEpochMs);
    final existing = await getPumpBolus(deviceSN);
    final idsToDelete = <int>[];
    for (final row in existing) {
      final measureMs = PumpDateUtils.parseRecordEpochMs(row.measureTime);
      if (measureMs > 0 && measureMs < bindMinute && row.id != null) {
        idsToDelete.add(row.id!);
      }
    }
    if (idsToDelete.isEmpty) {
      return;
    }
    LogUtil().logI(
      tag: TAG,
      msg: 'deletePumpBolusMeasureBefore sn=$deviceSN before=$bindMinute '
          'count=${idsToDelete.length}',
    );
    await (_dataBaseManage.delete(_dataBaseManage.pumpBolusRecords)
          ..where((t) => t.id.isIn(idsToDelete)))
        .go();
  }

  //删除胰岛素泵大剂量
  Future deletePumpBolus(String deviceSN) async {
    LogUtil().logI(tag: TAG, msg: 'deletePumpBolus: SN = ${deviceSN}');
    final deleteStatement = _dataBaseManage.delete(_dataBaseManage.pumpBolusRecords);
    if(deviceSN.isNotEmpty) {
      deleteStatement.where((pumpBasal) {
        return pumpBasal.pumpSN.equals(deviceSN);
      });
    }
    return deleteStatement.go();
  }

  //获取胰岛素泵大剂量
  Future<List<PumpBolusRecord>> getPumpBolus(String deviceSN,
      {bool? needUpload}) async {
    final query = _dataBaseManage.select(_dataBaseManage.pumpBolusRecords);
    if(deviceSN.isNotEmpty) {
      query.where((device) {
        return device.pumpSN.equals(deviceSN);
      });
    }
    if (needUpload != null) {
      query.where((row) => row.needUpload.equals(needUpload));
    }
    List<PumpBolusRecord> list = await query.get();
    return list;
  }

  Future<void> updatePumpBasalNeedUpload(int id, bool needUpload) async {
    await (_dataBaseManage.update(_dataBaseManage.pumpBasalRecords)
          ..where((row) => row.id.equals(id)))
        .write(PumpBasalRecordsCompanion(needUpload: Value(needUpload)));
  }

  Future<void> updatePumpBolusNeedUpload(int id, bool needUpload) async {
    await (_dataBaseManage.update(_dataBaseManage.pumpBolusRecords)
          ..where((row) => row.id.equals(id)))
        .write(PumpBolusRecordsCompanion(needUpload: Value(needUpload)));
  }

  //保存胰岛素泵报警记录
  Future insertPumpAlert(PumpAlertCompanion alertInfo) {
    final normalized = PumpAlertCompanion(
      id: alertInfo.id,
      pumpSN: alertInfo.pumpSN,
      alertTime: alertInfo.alertTime.present
          ? Value(PumpDateUtils.formatForStorage(alertInfo.alertTime.value))
          : alertInfo.alertTime,
      alertType: alertInfo.alertType,
      alarmStatus: alertInfo.alarmStatus,
      needUpload: alertInfo.needUpload,
    );
    LogUtil().logI(tag: TAG, msg:'insertPumpAlert: SN =${normalized.pumpSN}');
    return _dataBaseManage
        .into(_dataBaseManage.pumpAlert)
        .insertOnConflictUpdate(normalized);
  }

  //删除胰岛素泵报警记录
  Future deletePumpAlert(String deviceSN) async {
    LogUtil().logI(tag: TAG, msg: 'deletePumpAlert: SN = $deviceSN');
    final deleteStatement = _dataBaseManage.delete(_dataBaseManage.pumpAlert);
    if(deviceSN.isNotEmpty) {
      deleteStatement.where((pumpAlert) {
        return pumpAlert.pumpSN.equals(deviceSN);
      });
    }
    return deleteStatement.go();
  }

  //获取胰岛素泵报警记录
  Future<List<PumpAlertData>> getPumpAlert(String deviceSN, {bool? needUpload}) async {
    final query = _dataBaseManage.select(_dataBaseManage.pumpAlert);
    if(deviceSN.isNotEmpty) {
      query.where((device) {
        return device.pumpSN.equals(deviceSN);
      });
    }
    if (needUpload != null) {
      query.where((alert) => alert.needUpload.equals(needUpload));
    }
    List<PumpAlertData> list = await query.get();
    return list;
  }

  Future<void> updatePumpAlertNeedUpload(int id, bool needUpload) async {
    await (_dataBaseManage.update(_dataBaseManage.pumpAlert)
          ..where((alert) => alert.id.equals(id)))
        .write(PumpAlertCompanion(needUpload: Value(needUpload)));
  }

  ///6.1.2新增
  //保存血脂测量结果
  Future insertBloodLipidRecord(BloodLipidRecordCompanion lipidCompanion) async{
    LogUtil().logI(tag: TAG, msg:'insertBloodLipidRecord: SN =${lipidCompanion.deviceSN}, mTc = ${lipidCompanion.mTc}, mTg = ${lipidCompanion.mTg}, mHdlC = ${lipidCompanion.mHdlC}, mLdlC = ${lipidCompanion.mLdlC}');
    return _dataBaseManage.into(_dataBaseManage.bloodLipidRecord)
        .insertOnConflictUpdate(lipidCompanion);
  }

  //批量保存血脂记录
  Future insertBloodLipidDataList(List<BloodLipidRecordCompanion> lipidDataList, int patientId) async {
    List<String> indexList = [];
    for (var data in lipidDataList) {
      indexList.add(data.measureTime.value);
    }
    for (int i = 0; i < indexList.length; i += 500) {
      if (i + 500 > indexList.length) {
        (_dataBaseManage.delete(_dataBaseManage.bloodLipidRecord)
          ..where((record) {
            return record.patientId.equals(patientId) &
            record.measureTime.isIn(indexList.sublist(i, indexList.length));
          })).go();
      } else {
        (_dataBaseManage.delete(_dataBaseManage.bloodLipidRecord)
          ..where((record) {
            return record.patientId.equals(patientId) &
            record.measureTime.isIn(indexList.sublist(i, i + 500));
          })).go();
      }
    }
    return await _dataBaseManage.batch((batch) {
      batch.insertAllOnConflictUpdate(_dataBaseManage.bloodLipidRecord, lipidDataList);
    });
  }

  //删除血脂记录
  Future deleteBloodLipidRecord(int patientId, {String? deviceSN}) async {
    LogUtil().logI(tag: TAG, msg: 'deleteBloodLipidRecord: patientId = $patientId, deviceSN = $deviceSN');
    final deleteStatement = _dataBaseManage.delete(_dataBaseManage.bloodLipidRecord);
    if(deviceSN != null && deviceSN.isNotEmpty) {
      deleteStatement.where((bloodLipidRecord) {
        return bloodLipidRecord.deviceSN.equals(deviceSN);
      });
    }
    deleteStatement.where((bloodLipidRecord) {
      return bloodLipidRecord.patientId.equals(patientId);
    });
    return deleteStatement.go();
  }

  //获取血脂记录
  Future<List<BloodLipidRecordData>> getBloodLipidRecord(int patientId, {String? deviceSN, bool? needUpload}) async {
    final query = _dataBaseManage.select(_dataBaseManage.bloodLipidRecord);
    query.where((bloodLipidRecord) {
      return bloodLipidRecord.patientId.equals(patientId);
    });
    if(deviceSN != null && deviceSN.isNotEmpty) {
      query.where((bloodLipidRecord) {
        return bloodLipidRecord.deviceSN.equals(deviceSN);
      });
    }
    if(needUpload != null) {
      query.where((bloodLipidRecord) {
        return bloodLipidRecord.needUpload.equals(needUpload);
      });
    }
    List<BloodLipidRecordData> list = await query.get();
    LogUtil().logI(tag: TAG, msg: 'getBloodLipidRecord: size = ${list.length}');
    return list;
  }

  //保存尿酸测量记录
  Future insertUricAcidRecord(UricAcidRecordCompanion uricAcidCompanion) async{
    LogUtil().logI(tag: TAG, msg:'insertUricAcidRecord: SN =${uricAcidCompanion.deviceSN}, value = ${uricAcidCompanion.value}');
    return _dataBaseManage.into(_dataBaseManage.uricAcidRecord)
        .insertOnConflictUpdate(uricAcidCompanion);
  }

  //批量保存尿酸记录
  Future insertUricAcidDataList(List<UricAcidRecordCompanion> uricAcidDataList, int patientId) async {
    List<String> indexList = [];
    for (var data in uricAcidDataList) {
      indexList.add(data.measureTime.value);
    }
    for (int i = 0; i < indexList.length; i += 500) {
      if (i + 500 > indexList.length) {
        (_dataBaseManage.delete(_dataBaseManage.uricAcidRecord)
          ..where((record) {
            return record.patientId.equals(patientId) &
            record.measureTime.isIn(indexList.sublist(i, indexList.length));
          })).go();
      } else {
        (_dataBaseManage.delete(_dataBaseManage.uricAcidRecord)
          ..where((record) {
            return record.patientId.equals(patientId) &
            record.measureTime.isIn(indexList.sublist(i, i + 500));
          })).go();
      }
    }
    return await _dataBaseManage.batch((batch) {
      batch.insertAllOnConflictUpdate(_dataBaseManage.uricAcidRecord, uricAcidDataList);
    });
  }

  //删除尿酸记录
  Future deleteUricAcidRecord(int patientId, {String? deviceSN}) async {
    LogUtil().logI(tag: TAG, msg: 'deleteUricAcidRecord: patientId = $patientId, deviceSN = $deviceSN');
    final deleteStatement = _dataBaseManage.delete(_dataBaseManage.uricAcidRecord);
    if(deviceSN != null && deviceSN.isNotEmpty) {
      deleteStatement.where((bloodLipidRecord) {
        return bloodLipidRecord.deviceSN.equals(deviceSN);
      });
    }
    deleteStatement.where((bloodLipidRecord) {
      return bloodLipidRecord.patientId.equals(patientId);
    });
    return deleteStatement.go();
  }

  //获取尿酸记录
  Future<List<UricAcidRecordData>> getUricAcidRecord(int patientId, {String? deviceSN, bool? needUpload}) async {
    final query = _dataBaseManage.select(_dataBaseManage.uricAcidRecord);
    query.where((uricAcidRecord) {
      return uricAcidRecord.patientId.equals(patientId);
    });
    if(deviceSN != null && deviceSN.isNotEmpty) {
      query.where((uricAcidRecord) {
        return uricAcidRecord.deviceSN.equals(deviceSN);
      });
    }
    if(needUpload != null) {
      query.where((uricAcidRecord) {
        return uricAcidRecord.needUpload.equals(needUpload);
      });
    }
    List<UricAcidRecordData> list = await query.get();
    LogUtil().logI(tag: TAG, msg: 'getUricAcidRecord: size = ${list.length}');
    return list;
  }

  //保存血酮测量结果
  Future insertKetoneRecord(KetoneRecordCompanion kentoneCompanion) async{
    LogUtil().logI(tag: TAG, msg:'insertKetoneRecord: SN =${kentoneCompanion.deviceSN}, value = ${kentoneCompanion.value}');
    return _dataBaseManage.into(_dataBaseManage.ketoneRecord)
        .insertOnConflictUpdate(kentoneCompanion);
  }

  //批量保存血酮记录
  Future insertKetoneDataList(List<KetoneRecordCompanion> ketoneDataList, int patientId) async {
    List<String> indexList = [];
    for (var data in ketoneDataList) {
      indexList.add(data.measureTime.value);
    }
    for (int i = 0; i < indexList.length; i += 500) {
      if (i + 500 > indexList.length) {
        (_dataBaseManage.delete(_dataBaseManage.ketoneRecord)
          ..where((record) {
            return record.patientId.equals(patientId) &
            record.measureTime.isIn(indexList.sublist(i, indexList.length));
          })).go();
      } else {
        (_dataBaseManage.delete(_dataBaseManage.ketoneRecord)
          ..where((record) {
            return record.patientId.equals(patientId) &
            record.measureTime.isIn(indexList.sublist(i, i + 500));
          })).go();
      }
    }
    return await _dataBaseManage.batch((batch) {
      batch.insertAllOnConflictUpdate(_dataBaseManage.ketoneRecord, ketoneDataList);
    });
  }

  //删除血酮记录
  Future deleteKetoneRecord(int patientId, {String? deviceSN}) async {
    LogUtil().logI(tag: TAG, msg: 'deleteKetoneRecord: patientId = $patientId, deviceSN = $deviceSN');
    final deleteStatement = _dataBaseManage.delete(_dataBaseManage.ketoneRecord);
    if(deviceSN != null && deviceSN.isNotEmpty) {
      deleteStatement.where((ketone) {
        return ketone.deviceSN.equals(deviceSN);
      });
    }
    deleteStatement.where((ketone) {
      return ketone.patientId.equals(patientId);
    });
    return deleteStatement.go();
  }

  //获取血酮记录
  Future<List<KetoneRecordData>> getKetoneRecord(int patientId, {String? deviceSN, bool? needUpload}) async {
    final query = _dataBaseManage.select(_dataBaseManage.ketoneRecord);
    query.where((ketoneRecord) {
      return ketoneRecord.patientId.equals(patientId);
    });
    if(deviceSN != null && deviceSN.isNotEmpty) {
      query.where((ketoneRecord) {
        return ketoneRecord.deviceSN.equals(deviceSN);
      });
    }
    if(needUpload != null) {
      query.where((ketoneRecord) {
        return ketoneRecord.needUpload.equals(needUpload);
      });
    }
    List<KetoneRecordData> list = await query.get();
    LogUtil().logI(tag: TAG, msg: 'getKetoneRecord: size = ${list.length}');
    return list;
  }

  //保存血糖测量结果
  Future insertBloodGlucoseRecord(BloodGlucoseRecordCompanion glucoseCompanion) async{
    LogUtil().logI(tag: TAG, msg:'insertBloodGlucoseRecord: SN =${glucoseCompanion.deviceSN}, value = ${glucoseCompanion.value}');
    return _dataBaseManage.into(_dataBaseManage.bloodGlucoseRecord)
        .insertOnConflictUpdate(glucoseCompanion);
  }

  //批量添加BGM记录
  Future insertBGMDataList(List<BloodGlucoseRecordCompanion> bgmDataList, int patientId) async {
    List<String> indexList = [];
    for (var data in bgmDataList) {
      indexList.add(data.measureTime.value);
    }
    for (int i = 0; i < indexList.length; i += 500) {
      if (i + 500 > indexList.length) {
        (_dataBaseManage.delete(_dataBaseManage.bloodGlucoseRecord)
          ..where((record) {
            return record.patientId.equals(patientId) &
            record.measureTime.isIn(indexList.sublist(i, indexList.length));
          })).go();
      } else {
        (_dataBaseManage.delete(_dataBaseManage.bloodGlucoseRecord)
          ..where((record) {
            return record.patientId.equals(patientId) &
            record.measureTime.isIn(indexList.sublist(i, i + 500));
          })).go();
      }
    }
    return await _dataBaseManage.batch((batch) {
      batch.insertAllOnConflictUpdate(_dataBaseManage.bloodGlucoseRecord, bgmDataList);
    });
  }

  //删除血糖记录
  Future deleteBloodGlucoseRecord(int patientId, {String? deviceSN}) async {
    LogUtil().logI(tag: TAG, msg: 'deleteBloodGlucoseRecord: patientId = $patientId, deviceSN = $deviceSN');
    final deleteStatement = _dataBaseManage.delete(_dataBaseManage.bloodGlucoseRecord);
    if(deviceSN != null && deviceSN.isNotEmpty) {
      deleteStatement.where((bloodGlucoseRecord) {
        return bloodGlucoseRecord.deviceSN.equals(deviceSN);
      });
    }
    deleteStatement.where((bloodGlucoseRecord) {
      return bloodGlucoseRecord.patientId.equals(patientId);
    });
    return deleteStatement.go();
  }

  //获取血糖记录
  Future<List<BloodGlucoseRecordData>> getGlucoseRecord(int patientId, {String? deviceSN, bool? needUpload}) async {
    final query = _dataBaseManage.select(_dataBaseManage.bloodGlucoseRecord);
    query.where((bloodGlucoseRecord) {
      return bloodGlucoseRecord.patientId.equals(patientId);
    });
    if(deviceSN != null && deviceSN.isNotEmpty) {
      query.where((bloodGlucoseRecord) {
        return bloodGlucoseRecord.deviceSN.equals(deviceSN);
      });
    }
    if(needUpload != null) {
      query.where((bloodGlucoseRecord) {
        return bloodGlucoseRecord.needUpload.equals(needUpload);
      });
    }
    List<BloodGlucoseRecordData> list = await query.get();
    LogUtil().logI(tag: TAG, msg: 'getGlucoseRecord: size = ${list.length}');
    return list;
  }

  //保存血糖时段
  Future insertMeasurePeriod(List<MeasurePeriodModelCompanion> periodCompanion) async{
    LogUtil().logI(tag: TAG, msg:'insertMeasurePeriod: length =${periodCompanion.length}');
    return await _dataBaseManage.batch((batch) {
      batch.insertAllOnConflictUpdate(_dataBaseManage.measurePeriodModel, periodCompanion);
    });
  }

  //删除血糖时段
  Future deleteMeasurePeriod() async {
    LogUtil().logI(tag: TAG, msg: 'deleteMeasurePeriod');
    return _dataBaseManage.delete(_dataBaseManage.measurePeriodModel).go();
  }

  //获取血糖时段
  Future<List<MeasurePeriodModelData>> getMeasurePeriod() async {
    final query = _dataBaseManage.select(_dataBaseManage.measurePeriodModel);
    List<MeasurePeriodModelData> list = await query.get();
    return list;
  }

  /// 保存贴敷泵植入成功时刻（同一 SN 仅保留一条，已有记录不覆盖）。
  Future<void> savePatchPumpInsertedAtIfAbsent(
    String pumpSN,
    DateTime insertedAt,
  ) async {
    if (pumpSN.isEmpty) return;
    final existing = await getPatchPumpInsertedAt(pumpSN);
    if (existing != null) return;
    final timeText = PumpDateUtils.formatEpochToSecondStorage(
      insertedAt.millisecondsSinceEpoch,
    );
    if (timeText.isEmpty) return;
    LogUtil().logI(
      tag: TAG,
      msg: 'savePatchPumpInsertedAtIfAbsent: SN=$pumpSN time=$timeText',
    );
    await _dataBaseManage.into(_dataBaseManage.patchPumpWear).insert(
          PatchPumpWearCompanion.insert(
            pumpSN: pumpSN,
            insertedAt: timeText,
          ),
        );
  }

  Future<DateTime?> getPatchPumpInsertedAt(String pumpSN) async {
    if (pumpSN.isEmpty) return null;
    final query = _dataBaseManage.select(_dataBaseManage.patchPumpWear)
      ..where((row) => row.pumpSN.equals(pumpSN))
      ..orderBy([(row) => OrderingTerm.desc(row.id)])
      ..limit(1);
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    final ms = PumpDateUtils.parseRecordEpochMs(row.insertedAt);
    if (ms <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> deletePatchPumpInsertedAt(String pumpSN) async {
    if (pumpSN.isEmpty) return;
    LogUtil().logI(tag: TAG, msg: 'deletePatchPumpInsertedAt: SN=$pumpSN');
    await (_dataBaseManage.delete(_dataBaseManage.patchPumpWear)
          ..where((row) => row.pumpSN.equals(pumpSN)))
        .go();
  }

  ///清空数据库内容
  Future<void> clearAllTables() async {
    await _dataBaseManage.delete(_dataBaseManage.cgmData).go();
    await _dataBaseManage.delete(_dataBaseManage.hSPatientModel).go();
    await _dataBaseManage.delete(_dataBaseManage.device).go();
    await _dataBaseManage.delete(_dataBaseManage.pumpStatusInfo).go();
    await _dataBaseManage.delete(_dataBaseManage.bindDevice).go();
    await _dataBaseManage.delete(_dataBaseManage.pumpBasalRecords).go();
    await _dataBaseManage.delete(_dataBaseManage.pumpBolusRecords).go();
    await _dataBaseManage.delete(_dataBaseManage.pumpAlert).go();
    await _dataBaseManage.delete(_dataBaseManage.ketoneRecord).go();
    await _dataBaseManage.delete(_dataBaseManage.bloodLipidRecord).go();
    await _dataBaseManage.delete(_dataBaseManage.uricAcidRecord).go();
    await _dataBaseManage.delete(_dataBaseManage.bloodGlucoseRecord).go();
    await _dataBaseManage.delete(_dataBaseManage.measurePeriodModel).go();
    await _dataBaseManage.delete(_dataBaseManage.patchPumpWear).go();
  }

  static PumpBasalRecordsCompanion _normalizePumpBasalCompanion(
    PumpBasalRecordsCompanion row,
  ) {
    return PumpBasalRecordsCompanion(
      id: row.id,
      pumpSN: row.pumpSN,
      startTime: row.startTime.present
          ? Value(PumpDateUtils.formatForStorage(row.startTime.value))
          : row.startTime,
      endTime: row.endTime.present
          ? Value(PumpDateUtils.formatForStorage(row.endTime.value))
          : row.endTime,
      baseRate: row.baseRate,
      basalType: row.basalType,
      recordIndex: row.recordIndex,
      needUpload: row.needUpload,
    );
  }

  static PumpBolusRecordsCompanion _normalizePumpBolusCompanion(
    PumpBolusRecordsCompanion row,
  ) {
    return PumpBolusRecordsCompanion(
      id: row.id,
      pumpSN: row.pumpSN,
      measureTime: row.measureTime.present
          ? Value(PumpDateUtils.formatForStorage(row.measureTime.value))
          : row.measureTime,
      dose: row.dose,
      measureEndTime: row.measureEndTime.present
          ? Value(
              row.measureEndTime.value == null
                  ? null
                  : PumpDateUtils.formatForStorage(row.measureEndTime.value),
            )
          : row.measureEndTime,
      targetDosage: row.targetDosage,
      bolusType: row.bolusType,
      recordIndex: row.recordIndex,
      needUpload: row.needUpload,
    );
  }
}
