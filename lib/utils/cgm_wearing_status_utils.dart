import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';

/// CGM 佩戴/疗程状态判断，与 [GlucoseLogic._showSensorState] 保持一致。
class CgmWearingStatusUtils {
  static const int _libreWearingDays = 14;

  /// 探头已过期或已结束（cgmStatus: 4=已过期, 5=已结束）。
  static bool isSensorEnded(int? cgmStatus) {
    return cgmStatus == 4 || cgmStatus == 5;
  }

  /// 佩戴周期是否已结束（Libre/Libre2 为 14 天，晶捷按疗程秒数）。
  static bool isWearingPeriodEnded(HSPatientModelData patient) {
    final startTime = patient.cgmStartTime.trim();
    if (startTime.isEmpty) {
      return false;
    }
    if (patient.sensorType == SensorType.EAGLENOS_TYPE) {
      final diffSecond = MyDateUtil.calculateTimeDiffSecond(
        DateTime.parse(startTime),
        DateTime.now(),
      );
      return diffSecond >= EaglenosCgmConstant.TREATMENT_PERIOD;
    }
    final dayDifference = MyDateUtil.getDaysFromCurrent(startTime);
    return dayDifference < 0 || dayDifference >= _libreWearingDays;
  }

  /// 是否处于「疗程中且仍可展示实时/最新血糖」的状态。
  static bool isActiveForLiveGlucose(HSPatientModelData? patient) {
    if (patient == null || patient.cgmSn.trim().isEmpty) {
      return false;
    }
    if (patient.cgmStudyStatus != 1) {
      return false;
    }
    if (isSensorEnded(patient.cgmStatus)) {
      return false;
    }
    if (isWearingPeriodEnded(patient)) {
      return false;
    }
    return true;
  }
}
