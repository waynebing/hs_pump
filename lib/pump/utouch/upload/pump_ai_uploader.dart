import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/entity/bind_pump_entity.dart';
import 'package:ecare_health_flutter/entity/save_pump_alert_info_entity.dart';
import 'package:ecare_health_flutter/entity/save_pump_execution_entity.dart';
import 'package:ecare_health_flutter/entity/save_pump_info_entity.dart';
import 'package:ecare_health_flutter/entity/save_pump_preset_value_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

/// 胰岛素泵数据镜像上传到 AI 服务（[HttpManager.baseAIDioKey]）。
///
/// 使用 [CommonNetUrl.ai*] 路径（不含 ecare/v1），与 ecare 主站接口区分。
abstract final class PumpAiUploader {
  static const String _tag = 'PumpAiUploader';

  static Future<void> mirrorSavePumpInfo(SavePumpInfoEntity info) {
    return _post(
      CommonNetUrl.aiSavePumpInfo,
      info.toJson(),
      label: 'savePumpInfo sn=${info.pumpSn}',
    );
  }

  static Future<void> mirrorSavePumpAlertInfo(
    List<SavePumpAlertInfoEntity> alerts,
  ) {
    final payload = alerts.map((e) => e.toJson()).toList();
    return _post(
      CommonNetUrl.aiSavePumpAlert,
      payload,
      label: 'savePumpAlertInfo count=${alerts.length}',
    );
  }

  static Future<void> mirrorSavePumpExecution(SavePumpExecutionEntity entity) {
    final payload = entity.toJson()..remove('patientId');
    return _post(
      CommonNetUrl.aiSavePumpExecution,
      payload,
      label: 'savePumpExecution sn=${entity.pumpSn} '
          'basal=${entity.pumpBasal?.length ?? 0} '
          'bolus=${entity.pumpBolus?.length ?? 0}',
    );
  }

  static Future<void> mirrorSavePumpPresetValue(
    SavePumpPresetValueEntity entity,
  ) {
    final payload = entity.toJson()..remove('patientId');
    return _post(
      CommonNetUrl.aiSavePumpPresetValue,
      payload,
      label: 'savePresetValue sn=${entity.pumpSn} total=${entity.totalDose}',
    );
  }

  static Future<void> mirrorBindPump(List<BindPumpEntity> pumpList) {
    final payload = pumpList.map((item) {
      final json = item.toJson();
      json.remove('patientId');
      return json;
    }).toList();
    return _post(
      CommonNetUrl.aiBindPump,
      payload,
      label: 'bindPump count=${pumpList.length}',
    );
  }

  static Future<void> _post(
    String path,
    dynamic params, {
    required String label,
  }) async {
    try {
      final result = await HttpManager().post(
        path,
        params: params,
        baseKey: HttpManager.baseAIDioKey,
      );
      if (result.isSuccess()) {
        LogUtil().logI(tag: _tag, msg: 'AI $label ok');
      } else {
        LogUtil().logE(
          tag: _tag,
          msg: 'AI $label failed: ${result.message ?? 'unknown'}',
        );
      }
    } catch (e) {
      LogUtil().logE(tag: _tag, msg: 'AI $label exception: $e');
    }
  }
}
