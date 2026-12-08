import 'dart:convert';
import 'dart:io';

import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/channels/bring_to_front.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_widget/glucose_alert_dialog.dart';
import 'package:ecare_health_flutter/entity/j_push_custom_message_entity.dart';
import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/ai_login_coordinator.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/ai_assistant_logic.dart';
import 'package:ecare_health_flutter/ui/index_page/index_logic.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:jpush_flutter/jpush_flutter.dart';
import 'package:jpush_flutter/jpush_interface.dart';

class JPushManager {
  final String TAG = 'JPushManager';
  static final JPushManager _instance = JPushManager._internal();
  factory JPushManager() => _instance;
  JPushManager._internal();
  late JPushFlutterInterface jPush;
  String? _registrationId;
  final Set<String> _activeDialogs = {};
  String triggeredSOP = '';
  final String EXTRA_EXTRA_ANDROID = 'cn.jpush.android.EXTRA';
  final String EXTRA_EXTRA = 'extras';
  String? _pendingTriggeredSOP;
  bool _pendingOpenAiOnly = false;
  bool _indexPageReady = false;
  bool _isProcessingNotification = false;

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) {
      return;
    }
    _initialized = true;
    jPush = JPush.newJPush();
    jPush.setup(appKey: AppConfig.JPUSH_APPKEY, channel: '90001');
    if (Platform.isAndroid) {
      jPush.enableAutoWakeup(enable: true);
    }
    if (Platform.isIOS) {
      jPush.applyPushAuthority();
    }
    jPush.setLatestNotificationNumber(1);
    jPush.addEventHandler(
      onReceiveNotification: (message) async => _onReceiveNotification(message),
      onOpenNotification: (message) async =>
          _onOpenNotification(message, jumpToAssistant: true),
      onReceiveMessage: (message) async => _onReceiveMessage(message),
    );
    _registrationId = await getRegistrationId();
    LogUtil().logD(tag: TAG, msg: 'JPushManager init done');
  }

  void onIndexPageReady() {
    _indexPageReady = true;
    LogUtil().logD(
      tag: TAG,
      msg: 'index page ready, try consume pending notification action',
    );
    _consumePendingNotificationAction();
  }

  /// 处理接收到的通知
  void _onReceiveNotification(Map<String, dynamic> message) {
    LogUtil().logD(
      tag: TAG,
      msg: "JPushManager: Received notification: $message",
    );
    _onOpenNotification(message, jumpToAssistant: false);
  }

  /// 处理点击通知事件
  Future<void> _onOpenNotification(
    Map<String, dynamic> message, {
    bool jumpToAssistant = false,
  }) async {
    LogUtil().logD(
      tag: TAG,
      msg:
          "opened notification, jumpToAssistant=$jumpToAssistant, payload=$message",
    );
    try {
      JPushCustomMessageEntity? customMessage;
      if (Platform.isAndroid) {
        if (jumpToAssistant) {
          BringToFrontChannel().bringToFront();
        }
        final dynamic extras = message[EXTRA_EXTRA];
        Map<String, dynamic>? extraMap;
        if (extras is Map) {
          final dynamic nested = extras[EXTRA_EXTRA_ANDROID];
          if (nested is Map) {
            extraMap = Map<String, dynamic>.from(nested);
          } else if (extras['type'] != null) {
            extraMap = Map<String, dynamic>.from(extras);
          }
        }
        customMessage = JsonConvert.fromJsonAsT<JPushCustomMessageEntity>(
          extraMap,
        );
      } else if (Platform.isIOS) {
        var extras = message[EXTRA_EXTRA];
        customMessage = JsonConvert.fromJsonAsT<JPushCustomMessageEntity>(
          extras,
        );
      }
      if (customMessage != null) {
        String? messageType = customMessage.type;
        final bool openAiOnly = _isDeviceDataReminderSubType(
          customMessage.subType,
        );
        final bool shouldHandleNotification =
            messageType == MessageType.GLUCOSE_ALERT_TYPE ||
                (messageType == MessageType.SYSTEM_NOTICE_TYPE && openAiOnly);
        if (shouldHandleNotification) {
          triggeredSOP = '';
          if (customMessage.subType == MessageSubType.HYPOGLYCEMIA_SUB_TYPE ||
              customMessage.subType ==
                  MessageSubType.HYPOGLYCEMIA_TBR_SUB_TYPE) {
            triggeredSOP = TriggeredSOP.HYPOGLYCEMIA;
          } else if (customMessage.subType ==
              MessageSubType.HYPERGLYCEMIA_SUB_TYPE) {
            triggeredSOP = TriggeredSOP.HYPERGLYCEMIA;
          } else if (customMessage.subType ==
              MessageSubType.RAPID_FLUCTUATION_SUB_TYPE) {
            triggeredSOP = TriggeredSOP.GLUCOSE_FLUCTUATION;
          } else if (customMessage.subType ==
              MessageSubType.INADEQUATE_BASAL_RATE) {
            triggeredSOP = TriggeredSOP.INADEQUATE_BASAL_RATE;
          } else if (customMessage.subType ==
                  MessageSubType.PREDIABETES_RISK_SUB_TYPE ||
              customMessage.subType == 'prediabetes_risk_c1' ||
              customMessage.subType == 'prediabetes_risk_c2') {
            triggeredSOP = TriggeredSOP.PREDIABETES_RISK;
          } else if (customMessage.subType ==
                  MessageSubType.GLUCOSE_NORMAL_SUB_TYPE ||
              customMessage.subType == 'glucose_basically_normal') {
            triggeredSOP = TriggeredSOP.GLUCOSE_NORMAL;
          } else if (customMessage.subType ==
              MessageSubType.GLUCOSE_ON_TARGET_YOUNG_SUB_TYPE) {
            triggeredSOP = TriggeredSOP.GLUCOSE_ON_TARGET_YOUNG;
          } else if (customMessage.subType ==
              MessageSubType.GLUCOSE_ON_TARGET_ELDERLY_SUB_TYPE) {
            triggeredSOP = TriggeredSOP.GLUCOSE_ON_TARGET_ELDERLY;
          }
          final bool aiReady =
              await AiLoginCoordinator.instance.ensureAiLoggedIn();
          if (aiReady) {
            if (jumpToAssistant) {
              _clearAiTabBreathingHintIfPossible();
              _pendingTriggeredSOP = triggeredSOP;
              _pendingOpenAiOnly = openAiOnly;
              LogUtil().logD(
                tag: TAG,
                msg:
                    'notification action queued, sop=$triggeredSOP, openAiOnly=$openAiOnly',
              );
              _consumePendingNotificationAction();
            } else if (!_isOnAiHealthTab()) {
              if (!openAiOnly) {
                LogUtil().logD(
                  tag: TAG,
                  msg:
                      'emit SEND_SOP_MESSAGE without navigation, sop=$triggeredSOP, subType=${customMessage.subType}, messageId=${customMessage.messageId}',
                );
                EventBus().emit(EventBusName.SEND_SOP_MESSAGE, [triggeredSOP]);
              } else {
                LogUtil().logD(
                  tag: TAG,
                  msg:
                      'device reminder received in foreground, refresh history without sop event',
                );
                await _refreshAiHistoryForDeviceReminderIfPossible();
              }
              _scheduleAiTabBreathingHint();
            } else {
              LogUtil().logD(
                tag: TAG,
                msg:
                    'already on AI health tab, skip breathing hint, sop=$triggeredSOP, openAiOnly=$openAiOnly, subType=${customMessage.subType}, messageId=${customMessage.messageId}',
              );
              if (!openAiOnly) {
                LogUtil().logD(
                  tag: TAG,
                  msg:
                      'emit SEND_SOP_MESSAGE on AI health tab, sop=$triggeredSOP, subType=${customMessage.subType}, messageId=${customMessage.messageId}',
                );
                EventBus().emit(EventBusName.SEND_SOP_MESSAGE, [triggeredSOP]);
              } else {
                await _refreshAiHistoryForDeviceReminderIfPossible();
              }
            }
          }
        }
      }
    } catch (e) {
      LogUtil().logD(tag: TAG, msg: '_onOpenNotification error = $e');
    }
  }

  bool _isOnAiHealthTab() {
    if (!Get.isRegistered<IndexLogic>()) {
      return false;
    }
    return Get.find<IndexLogic>().isOnAiHealthTab;
  }

  bool _isDeviceDataReminderSubType(String? subType) {
    return subType == MessageSubType.CGM_DATA_MISSING_SUB_TYPE ||
        subType == MessageSubType.INSULIN_PUMP_DATA_MISSING_SUB_TYPE;
  }

  Future<void> _refreshAiHistoryForDeviceReminderIfPossible() async {
    if (!Get.isRegistered<AiAssistantLogic>()) {
      LogUtil().logD(
        tag: TAG,
        msg: 'skip device reminder history refresh: AiAssistantLogic not ready',
      );
      return;
    }
    // 设备缺失提醒已经写入 AI 历史，这里只刷新列表，不触发 SOP。
    await Get.find<AiAssistantLogic>().getHistoryDialogue(
      receiveNotification: true,
    );
  }

  void _clearAiTabBreathingHintIfPossible() {
    if (!Get.isRegistered<IndexLogic>()) {
      return;
    }
    Get.find<IndexLogic>().clearAiTabBreathingHint();
  }

  /// 前台通知展示结束后再点亮底栏 AI 呼吸灯（避免与系统横幅重叠）。
  void _scheduleAiTabBreathingHint() {
    Future.delayed(const Duration(milliseconds: 800), () {
      if (_isOnAiHealthTab()) {
        return;
      }
      EventBus().emit(EventBusName.AI_TAB_SOP_BREATHING);
    });
  }

  Future<void> _consumePendingNotificationAction() async {
    if (_isProcessingNotification ||
        (_pendingTriggeredSOP == null && !_pendingOpenAiOnly)) {
      if (_pendingTriggeredSOP == null && !_pendingOpenAiOnly) {
        LogUtil().logD(
          tag: TAG,
          msg: 'skip consume: no pending notification action',
        );
      } else {
        LogUtil().logD(tag: TAG, msg: 'skip consume: processing in progress');
      }
      return;
    }
    _isProcessingNotification = true;
    try {
      LogUtil().logD(
        tag: TAG,
        msg:
            'start consume pending action, sop=$_pendingTriggeredSOP, openAiOnly=$_pendingOpenAiOnly',
      );
      // 在冷启动阶段，等待首页与控制器就绪后再执行跳转和分发。
      for (int i = 0; i < 20; i++) {
        final bool navigatorReady = Get.key.currentState != null ||
            AppConfig.navigatorKey.currentContext != null;
        final bool indexLogicReady = Get.isRegistered<IndexLogic>();
        LogUtil().logD(
          tag: TAG,
          msg:
              'consume wait[$i]: navigatorReady=$navigatorReady, indexPageReady=$_indexPageReady, indexLogicReady=$indexLogicReady, currentRoute=${Get.currentRoute}',
        );
        if (navigatorReady && _indexPageReady && indexLogicReady) {
          LogUtil().logD(tag: TAG, msg: 'consume wait done at attempt=$i');
          break;
        }
        await Future.delayed(const Duration(milliseconds: 100));
      }

      if (!Get.isRegistered<IndexLogic>()) {
        LogUtil().logD(tag: TAG, msg: 'abort consume: IndexLogic not ready');
        return;
      }

      if (Get.currentRoute != Routes.INDEX_PAGE) {
        LogUtil().logD(
          tag: TAG,
          msg: 'route is ${Get.currentRoute}, navigate to ${Routes.INDEX_PAGE}',
        );
        await Get.offAllNamed(Routes.INDEX_PAGE);
        await Future.delayed(const Duration(milliseconds: 100));
      } else {
        LogUtil().logD(tag: TAG, msg: 'already at index page');
      }

      if (!Get.isRegistered<IndexLogic>()) {
        LogUtil().logD(
          tag: TAG,
          msg: 'abort consume after navigation: IndexLogic not ready',
        );
        return;
      }

      if (!Get.isRegistered<AiAssistantLogic>()) {
        LogUtil().logD(
          tag: TAG,
          msg: 'abort consume: AiAssistantLogic not ready',
        );
        return;
      }
      final AiAssistantLogic aiLogic = Get.find<AiAssistantLogic>();
      final bool hasAiToken = await aiLogic.waitForAiTokenHydrated();
      if (!hasAiToken) {
        LogUtil().logD(
          tag: TAG,
          msg:
              'abort consume: no AI token after hydrate (user not AI logged in)',
        );
        _pendingTriggeredSOP = null;
        _pendingOpenAiOnly = false;
        return;
      }

      final IndexLogic indexLogic = Get.find<IndexLogic>();
      if (indexLogic.state.selectedIndex != 1) {
        LogUtil().logD(
          tag: TAG,
          msg: 'switch tab from ${indexLogic.state.selectedIndex} to 1',
        );
        indexLogic.onItemTaped(1);
      } else {
        LogUtil().logD(tag: TAG, msg: 'already on target tab=1');
        indexLogic.clearAiTabBreathingHint();
      }

      final bool openAiOnly = _pendingOpenAiOnly;
      if (openAiOnly) {
        LogUtil().logD(tag: TAG, msg: 'refresh AI history for device reminder');
        await _refreshAiHistoryForDeviceReminderIfPossible();
      }

      final String sop = _pendingTriggeredSOP ?? '';
      if (sop.isNotEmpty) {
        LogUtil().logD(
          tag: TAG,
          msg: 'emit event ${EventBusName.SEND_SOP_MESSAGE}, sop=$sop',
        );
        EventBus().emit(EventBusName.SEND_SOP_MESSAGE, [sop]);
      } else {
        LogUtil().logD(tag: TAG, msg: 'skip emit: sop is empty');
      }
      _pendingTriggeredSOP = null;
      _pendingOpenAiOnly = false;
      LogUtil().logD(
        tag: TAG,
        msg: 'pending notification action consumed and cleared',
      );
    } catch (e) {
      LogUtil().logD(
        tag: TAG,
        msg: '_consumePendingNotificationAction error = $e',
      );
    } finally {
      _isProcessingNotification = false;
      LogUtil().logD(tag: TAG, msg: 'consume pending action finished');
    }
  }

  /// 处理接收到的自定义消息
  void _onReceiveMessage(Map<String, dynamic> message) {
    print("JPushManager: Received custom message: $message");
    String msg = message['message'];
    JPushCustomMessageEntity? customMessage =
        JsonConvert.fromJsonAsT<JPushCustomMessageEntity>(json.decode(msg));
    if (customMessage != null) {
      String? messageType = customMessage.type;
      if (messageType == MessageType.GLUCOSE_ALERT_TYPE) {
        // 血糖告警由通知分支进入 AI SOP，自定义消息不再维护弹窗状态。
        return;
      }
      // 判断该类型弹窗是否已在显示
      if (!_activeDialogs.contains(messageType)) {
        _activeDialogs.add(messageType ?? '');
        switch (messageType) {
          case MessageType.GLUCOSE_ALERT_TYPE:
            // _showGlucoseAlertDialog();
            break;
          case MessageType.MEDICATION_REMINDER_TYPE:
            // 显示用药提醒弹窗
            break;
          case MessageType.REPORT_READY_TYPE:
            // 显示报告已生成弹窗
            break;
          case MessageType.SYSTEM_NOTICE_TYPE:
            // 显示系统通知弹窗
            break;
        }
      } else {
        LogUtil().logD(
          tag: TAG,
          msg: 'Dialog of type $messageType is already active',
        );
      }
    }
  }

  /// 获取设备注册 ID
  Future<String> getRegistrationId() async {
    if (!_initialized) {
      return '';
    }
    return await jPush.getRegistrationID();
  }

  String? get registrationId => _registrationId;

  /// 设置别名
  Future<bool> setAlias(String alias) async {
    if (!_initialized) {
      return false;
    }
    try {
      await jPush.setAlias(alias);
      print('Alias set to: $alias');
      return true;
    } catch (e) {
      print('Failed to set alias: $e');
      return false;
    }
  }

  /// 删除别名
  Future<bool> deleteAlias() async {
    if (!_initialized) {
      return false;
    }
    try {
      await jPush.deleteAlias();
      print('Alias deleted.');
      return true;
    } catch (e) {
      print('Failed to delete alias: $e');
      return false;
    }
  }

  /// 添加标签
  Future<bool> addTags(List<String> tags) async {
    if (!_initialized) {
      return false;
    }
    try {
      await jPush.addTags(tags);
      print('Tags added: $tags');
      return true;
    } catch (e) {
      print('Failed to add tags: $e');
      return false;
    }
  }

  /// 删除标签
  Future<bool> deleteTags(List<String> tags) async {
    if (!_initialized) {
      return false;
    }
    try {
      await jPush.deleteTags(tags);
      print('Tags deleted: $tags');
      return true;
    } catch (e) {
      print('Failed to delete tags: $e');
      return false;
    }
  }

  /// 请求通知权限
  Future<void> applyPushAuthority() async {
    if (!_initialized) {
      return;
    }
    if (Platform.isIOS) {
      jPush.applyPushAuthority();
    }
  }

  /// 设置桌面角标（iOS 有效；Android 仅部分机型如华为支持，见极光文档）。
  /// 请使用 `await` 调用，便于确认是否执行成功。
  Future<void> setBadge(int badge) async {
    if (!_initialized) {
      return;
    }
    try {
      await jPush.setBadge(badge);
      LogUtil().logD(tag: TAG, msg: 'setBadge success, badge=$badge');
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'setBadge failed, badge=$badge, error=$e');
      rethrow;
    }
  }

  /// App 进入前台时清除 iOS 角标（与 [setBadge] 异步执行，不阻塞 UI）。
  void clearIosBadgeWhenAppResumed() {
    setBadge(0).catchError((Object e, StackTrace st) {
      LogUtil().logE(tag: TAG, msg: 'clearIosBadgeWhenAppResumed error: $e');
    });
  }

  //显示血糖警报弹窗
  void _showGlucoseAlertDialog() {
    showDialog(
      context: AppConfig.navigatorKey.currentContext!,
      barrierDismissible: false,
      builder: (context) {
        return GlucoseAlertDialog(
          title: '低血糖警告',
          content: '当前检测到低血糖事件，为了您的健康，请立即查看分析建议',
          onOkTap: () {
            _activeDialogs.remove(MessageType.GLUCOSE_ALERT_TYPE);
            Get.toNamed(
              Routes.AI_ASSISTANT_PAGE,
              parameters: {
                'fromPage': 'notification',
                'triggeredSOP': triggeredSOP,
              },
            );
          },
        );
      },
    ).then((_) {
      _activeDialogs.remove(MessageType.GLUCOSE_ALERT_TYPE);
    });
  }
}

class MessageType {
  static const GLUCOSE_ALERT_TYPE = 'GLUCOSE_ALERT'; // 血糖警报
  static const MEDICATION_REMINDER_TYPE = 'MEDICATION_REMINDER'; // 用药提醒
  static const REPORT_READY_TYPE = 'REPORT_READY'; // 报告已生成
  static const SYSTEM_NOTICE_TYPE = 'SYSTEM_NOTICE'; // 系统通知
}

class MessageSubType {
  static const HYPOGLYCEMIA_SUB_TYPE = 'HYPOGLYCEMIA'; // 低血糖
  /// CGM 低于目标范围（TBR）类低血糖告警，与 [HYPOGLYCEMIA_SUB_TYPE] 共用同一套 SOP。
  static const HYPOGLYCEMIA_TBR_SUB_TYPE = 'HYPOGLYCEMIA_TBR';
  static const HYPERGLYCEMIA_SUB_TYPE = 'HYPERGLYCEMIA'; // 高血糖
  static const RAPID_FLUCTUATION_SUB_TYPE = 'GLUCOSE_RAPID_CHANGE'; // 快速波动
  static const MISSED_MEASUREMENT_SUB_TYPE = 'MISSED_MEASUREMENT'; // 长时间无数据
  static const INADEQUATE_BASAL_RATE = 'INADEQUATE_BASAL_RATE'; // 胰岛素基础率低
  /// 多日 TIR / AGP 类 SOP：`subType` 与后端类型字典一致。
  static const PREDIABETES_RISK_SUB_TYPE =
      'prediabetes_risk'; // 四、糖尿病前期风险（多档共用）
  static const GLUCOSE_NORMAL_SUB_TYPE = 'glucose_normal'; // 五、非糖多日表现（多档共用）
  static const GLUCOSE_ON_TARGET_YOUNG_SUB_TYPE =
      'glucose_on_target_young'; // 六-1 达标（<65）
  static const GLUCOSE_ON_TARGET_ELDERLY_SUB_TYPE =
      'glucose_on_target_elderly'; // 六-2 达标（≥65）
  static const CGM_DATA_MISSING_SUB_TYPE = 'CGM_DATA_MISSING'; // CGM数据缺失
  static const INSULIN_PUMP_DATA_MISSING_SUB_TYPE =
      'INSULIN_PUMP_DATA_MISSING'; // 胰岛素泵数据未同步
}

class MessageLevel {
  static const INFO_LEVEL = 'INFO'; // 普通级别
  static const MEDIUM_LEVEL = 'MEDIUM'; // 警告级别
  static const CRITICAL_LEVEL = 'CRITICAL'; // 严重级别
}

class TriggeredSOP {
  static const HYPOGLYCEMIA = 'hypoglycemia'; // 低血糖
  static const HYPERGLYCEMIA = 'hyperglycemia'; // 高血糖
  static const GLUCOSE_FLUCTUATION = 'glucose_fluctuation'; // 快速波动
  static const INADEQUATE_BASAL_RATE = 'inadequate_basal_rate'; // 胰岛素基础率低
  /// 与 [MessageSubType]、会话 `sopType` 类型字典一致。
  static const PREDIABETES_RISK = 'prediabetes_risk';
  static const GLUCOSE_NORMAL = 'glucose_normal';
  static const GLUCOSE_ON_TARGET_YOUNG = 'glucose_on_target_young';
  static const GLUCOSE_ON_TARGET_ELDERLY = 'glucose_on_target_elderly';
}

class MessageQuestion {
  static const HYPOGLYCEMIA_STRING = '我的低血糖'; // 低血糖
  static const HYPERGLYCEMIA_STRING = '我的高血糖'; // 我的高血糖
  static const RAPID_FLUCTUATION_STRING = '血糖快速波动'; // 血糖快速波动
  static const INADEQUATE_BASAL_STRING = '我的基础率低，请帮我分析一下'; // 胰岛素基础率低
  static const PREDIABETES_RISK_STRING = '请帮我解读糖尿病前期风险'; // prediabetes_risk
  static const GLUCOSE_NORMAL_STRING = '请帮我解读多日血糖表现'; // glucose_normal
  static const GLUCOSE_ON_TARGET_YOUNG_STRING =
      '请帮我解读血糖达标情况'; // glucose_on_target_young
  static const GLUCOSE_ON_TARGET_ELDERLY_STRING =
      '请帮我解读血糖达标情况（高龄）'; // glucose_on_target_elderly
}
