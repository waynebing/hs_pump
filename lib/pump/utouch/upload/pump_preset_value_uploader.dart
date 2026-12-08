import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/entity/save_pump_preset_value_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_profile.dart';
import 'package:ecare_health_flutter/pump/utouch/storage/pump_live_status_store.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_basal_segment.dart';
import 'package:ecare_health_flutter/pump/common/model/pump_bolus_meal_setting.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_basal_profile_mapper.dart';
import 'package:ecare_health_flutter/pump/common/util/pump_preset_bolus_mapper.dart';

/// 预设基础率/大剂量 HTTP 上报（2.4.9 savePresetValue）。
abstract final class PumpPresetValueUploader {
  static const String _tag = 'PumpPresetValueUploader';

  /// 连接同步后：从本地泵缓存读取预设基础率/大剂量并上报后台。
  static Future<bool> uploadFromLiveCache(String pumpSn) async {
    if (pumpSn.isEmpty) {
      return false;
    }

    final profile = await PumpLiveStatusStore.getBasalProfile(pumpSn);
    final presetBolus = await PumpLiveStatusStore.getPresetBolus(pumpSn);

    List<SavePumpPresetBasalItem>? basalItems;
    List<SavePumpPresetBolusItem>? bolusItems;
    var totalDose = 0.0;

    if (profile != null &&
        profile.segmentsUnitsPerHour.length >= PumpBasalProfile.segmentCount) {
      final segments = PumpBasalProfileMapper.segmentsFromProfile48(
        profile.segmentsUnitsPerHour,
      );
      if (segments.isNotEmpty) {
        basalItems = segments
            .map(
              (seg) => SavePumpPresetBasalItem(
                startTime: PumpBasalSegment.formatMinutes(seg.startMinutes),
                endTime: PumpBasalSegment.formatMinutes(seg.endMinutes),
                baseRate: seg.rateUph,
              ),
            )
            .toList();
        for (final seg in segments) {
          totalDose += seg.doseUnits;
        }
      }
    }

    if (presetBolus != null && presetBolus.meals.isNotEmpty) {
      final meals = PumpPresetBolusMapper.mealsFromPumpConfig(presetBolus);
      if (meals.isNotEmpty) {
        bolusItems = meals.map(_bolusItemFromMeal).toList();
        for (final meal in meals) {
          totalDose += meal.chartUnits;
        }
      }
    }

    if ((basalItems == null || basalItems.isEmpty) &&
        (bolusItems == null || bolusItems.isEmpty)) {
      LogUtil().logI(
        tag: _tag,
        msg: 'uploadFromLiveCache skip: no cached preset sn=$pumpSn',
      );
      return false;
    }

    final entity = SavePumpPresetValueEntity(
      pumpSn: pumpSn,
      patientId: await _resolvePatientId(),
      totalDose: totalDose,
      pumpBasal: basalItems,
      pumpBolus: bolusItems,
    );
    return _upload(entity);
  }

  static Future<bool> uploadBasalPreset({
    required String pumpSn,
    required List<PumpBasalSegment> segments,
    required double totalDose,
  }) async {
    if (pumpSn.isEmpty || segments.isEmpty) {
      return false;
    }
    final entity = SavePumpPresetValueEntity(
      pumpSn: pumpSn,
      patientId: await _resolvePatientId(),
      totalDose: totalDose,
      pumpBasal: segments
          .map(
            (seg) => SavePumpPresetBasalItem(
              startTime: PumpBasalSegment.formatMinutes(seg.startMinutes),
              endTime: PumpBasalSegment.formatMinutes(seg.endMinutes),
              baseRate: seg.rateUph,
            ),
          )
          .toList(),
    );
    return _upload(entity);
  }

  static Future<bool> uploadBolusPreset({
    required String pumpSn,
    required List<PumpBolusMealSetting> meals,
    required double totalDose,
  }) async {
    if (pumpSn.isEmpty || meals.isEmpty) {
      return false;
    }
    final entity = SavePumpPresetValueEntity(
      pumpSn: pumpSn,
      patientId: await _resolvePatientId(),
      totalDose: totalDose,
      pumpBolus: meals.map(_bolusItemFromMeal).toList(),
    );
    return _upload(entity);
  }

  static SavePumpPresetBolusItem _bolusItemFromMeal(PumpBolusMealSetting meal) {
    final apiType = meal.type.protocolValue + 1;
    return SavePumpPresetBolusItem(
      bolusType: apiType,
      dose: meal.totalUnits,
      duration: meal.type == PumpBolusPresetType.normal
          ? null
          : meal.durationHours,
      squareDosage: meal.type == PumpBolusPresetType.normal
          ? null
          : meal.type == PumpBolusPresetType.square
              ? meal.totalUnits
              : meal.squareUnits,
    );
  }

  static Future<String?> _resolvePatientId() async {
    final patient = await DBUtil().getSinglePatient();
    final id = patient?.patientId;
    if (id == null || id <= 0) {
      return null;
    }
    return '$id';
  }

  static Future<bool> _upload(SavePumpPresetValueEntity entity) async {
    final ok = await HttpRequestManager().savePumpPresetValue(entity);
    LogUtil().logI(
      tag: _tag,
      msg: 'savePresetValue sn=${entity.pumpSn} total=${entity.totalDose} '
          'basal=${entity.pumpBasal?.length ?? 0} bolus=${entity.pumpBolus?.length ?? 0} ok=$ok',
    );
    return ok;
  }
}
