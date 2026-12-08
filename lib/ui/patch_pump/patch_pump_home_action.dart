import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';

enum PatchPumpHomeActionKind {
  bind,
  connecting,
  waitFill,
  confirmFill,
  prime,
  insert,
  setBasal,
  startInfusion,
  hidden,
  stopped,
  reconcile,
}

enum PatchPumpHomeBannerTone { warn, ok }

/// 首页提示条左侧图标。对照原型：警告用 info，04 已植入成功用对勾。
enum PatchPumpHomeBannerIcon { info, check }

class PatchPumpHomeAction {
  const PatchPumpHomeAction({
    required this.kind,
    required this.label,
    this.enabled = true,
    this.bannerText,
    this.bannerActionLabel,
    this.bannerTone,
    this.bannerIcon,
  });

  final PatchPumpHomeActionKind kind;
  final String label;
  final bool enabled;
  final String? bannerText;
  final String? bannerActionLabel;
  final PatchPumpHomeBannerTone? bannerTone;
  final PatchPumpHomeBannerIcon? bannerIcon;
}

/// 对照原型 `isHomeSetupFlow`：01/02（含未绑定）用佩戴准备清单。
bool patchPumpShowsHomeSetup(PatchPumpSnapshot snapshot) {
  switch (snapshot.lifecycleStage) {
    case PatchPumpLifecycleStage.disconnected:
    case PatchPumpLifecycleStage.initializing:
    case PatchPumpLifecycleStage.awaitingFill:
    case PatchPumpLifecycleStage.filled:
    case PatchPumpLifecycleStage.priming:
    case PatchPumpLifecycleStage.primed:
    case PatchPumpLifecycleStage.inserting:
      return true;
    default:
      return false;
  }
}

/// 对照原型 `homeSetupCurrentStep`：灌药完成（>02）后「下一步」才可点。
bool patchPumpHomeSetupFillDone(PatchPumpSnapshot snapshot) {
  if (snapshot.filled == true) return true;
  switch (snapshot.lifecycleStage) {
    case PatchPumpLifecycleStage.filled:
    case PatchPumpLifecycleStage.priming:
    case PatchPumpLifecycleStage.primed:
    case PatchPumpLifecycleStage.inserting:
      return true;
    default:
      return false;
  }
}

/// 首页底部主按钮：01/02 用清单「去绑定」；04–07 由仪表盘承接，不展示主按钮。
PatchPumpHomeAction resolvePatchPumpHomeAction(PatchPumpSnapshot snapshot) {
  if (snapshot.isWearing || patchPumpShowsHomeSetup(snapshot)) {
    return const PatchPumpHomeAction(
      kind: PatchPumpHomeActionKind.hidden,
      label: '',
      enabled: false,
    );
  }

  switch (snapshot.lifecycleStage) {
    case PatchPumpLifecycleStage.disconnected:
    case PatchPumpLifecycleStage.initializing:
    case PatchPumpLifecycleStage.awaitingFill:
    case PatchPumpLifecycleStage.filled:
    case PatchPumpLifecycleStage.priming:
    case PatchPumpLifecycleStage.primed:
    case PatchPumpLifecycleStage.inserting:
    case PatchPumpLifecycleStage.inserted:
    case PatchPumpLifecycleStage.stopped:
    case PatchPumpLifecycleStage.infusing:
    case PatchPumpLifecycleStage.paused:
      return const PatchPumpHomeAction(
        kind: PatchPumpHomeActionKind.hidden,
        label: '',
        enabled: false,
      );
    case PatchPumpLifecycleStage.reconciliationRequired:
      return const PatchPumpHomeAction(
        kind: PatchPumpHomeActionKind.reconcile,
        label: '同步设备状态',
      );
  }
}
