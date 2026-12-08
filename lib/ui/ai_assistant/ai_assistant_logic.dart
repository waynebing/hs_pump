import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/api/http_request_manager.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_widget/custom_camera.dart';
import 'package:ecare_health_flutter/common_widget/custom_image_picker.dart';
import 'package:ecare_health_flutter/common_widget/text_error_correct.dart';
import 'package:ecare_health_flutter/common_widget/volc_asr_manager.dart';
import 'package:ecare_health_flutter/common_widget/volume_wave_painter.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/entity/ai_history_dialogue_entity.dart';
import 'package:ecare_health_flutter/entity/ai_history_dialogue_page_entity.dart';
import 'package:ecare_health_flutter/entity/upload_entity.dart';
import 'package:ecare_health_flutter/entity/ai_chat_stream_chunk.dart';
import 'package:ecare_health_flutter/entity/glucose_overview_entity.dart';
import 'package:ecare_health_flutter/entity/sop_session_entity.dart';
import 'package:ecare_health_flutter/entity/upload_file_entity.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/utils/ai_login_coordinator.dart';
import 'package:ecare_health_flutter/utils/image_upload_compress.dart';
import 'package:ecare_health_flutter/utils/linechart_utils.dart';
import 'package:ecare_health_flutter/utils/login_prompt_utils.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/chat_image_diagnostics.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/nfc_scan_overview_cooldown.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'ai_assistant_state.dart';

// AI 助手：会话、流式回复、告警问卷与上传等
class AiAssistantLogic extends GetxController {
  static const String TAG = 'AiAssistantLogic';
  final AiAssistantState state = AiAssistantState();
  // 图片选择器
  final ImagePicker imagePicker = ImagePicker();

  /// 同帧内合并多次滚动请求。
  bool _scrollToBottomScheduled = false;

  /// 递增后取消尚未执行的 [_scheduleJumpToBottomResidualPasses]。
  int _scrollBottomToken = 0;

  /// 递增后取消键盘/视口收缩期间的延迟贴底。
  int _viewportPinToken = 0;

  /// 距底部在此范围内视为「贴底」，流式输出时继续自动滚到底。
  static const double _chatAutoScrollThreshold = 80.0;

  /// 流式贴底节流，避免每帧 animateTo 与用户拖拽抢滚动。
  static const Duration _streamAutoScrollInterval = Duration(milliseconds: 80);

  /// 历史消息只插入展示用时间条：跨天或间隔超过 5 分钟时提示一次，避免每条消息都占一行。
  static const Duration _chatTimeDividerInterval = Duration(minutes: 5);
  static const int _historyPageSize = 20;
  static const int _sopNotificationHistoryMaxAttempts = 5;
  static const Duration _sopNotificationHistoryRetryDelay =
      Duration(milliseconds: 700);
  static const int _sopNotificationWaitSendingMaxTicks = 120;
  static const Duration _sopNotificationWaitSendingDelay =
      Duration(milliseconds: 500);

  /// 用户未主动上滑时为 true；回到底部附近后恢复自动贴底。
  bool _chatFollowBottom = true;

  /// 是否已从 LocalStorage 获取 [AiAssistantState.aiToken]（含空 token）。
  bool _aiTokenHydrated = false;
  Future<void>? _hydrateAiTokenFuture;

  void _syncChatFollowBottomFromPosition(ScrollMetrics metrics) {
    final bool near =
        metrics.maxScrollExtent - metrics.pixels <= _chatAutoScrollThreshold;
    if (near == _chatFollowBottom) return;
    _chatFollowBottom = near;
    update();
  }

  bool get hasStreamingMessage => _hasStreamingMessage();

  bool get isChatFollowingBottom => _chatFollowBottom;

  double? _lastChatScrollPixels;
  int? _lastStreamAutoScrollMs;

  void _pauseChatFollowBottom() {
    if (!_chatFollowBottom && !_scrollToBottomScheduled) return;
    _chatFollowBottom = false;
    _scrollToBottomScheduled = false;
    _scrollBottomToken++;
    _viewportPinToken++;
    update();
  }

  /// 上滑查看历史时是否显示「回到最新」按钮。
  bool get shouldShowJumpToLatestButton =>
      !_chatFollowBottom && state.chatMessages.isNotEmpty;

  /// 点击圆形箭头：强制回到当前最新消息并恢复自动贴底。
  void jumpToLatestMessages() {
    _chatFollowBottom = true;
    update();
    scrollToBottom(force: true);
  }

  /// 软键盘弹起前：是否应贴底补滚。不在底部（含正在看历史）时一律 false。
  bool shouldPinOnKeyboardRise() {
    if (!_chatFollowBottom) return false;
    if (!state.chatScrollController.hasClients) return true;
    final ScrollPosition pos = state.chatScrollController.position;
    final double distance = pos.maxScrollExtent - pos.pixels;
    // 标志与位置不同步时，以实际位置为准，避免误滚到底。
    if (distance > _chatAutoScrollThreshold) {
      _chatFollowBottom = false;
      update();
      return false;
    }
    return true;
  }

  /// 键盘弹起 / 底栏抬升导致视口变矮时：仅当当前在底部才逐帧贴底。
  ///
  /// 用连续 post-frame 贴底替代固定延时 jumpTo，避免与抬升动画不同步造成顿挫。
  void pinChatToBottomForViewportShrink({
    Duration hold = attachAnimDuration,
  }) {
    if (!shouldPinOnKeyboardRise()) return;
    final int token = ++_viewportPinToken;
    // 略长于抬升动画，覆盖键盘尾帧与展开 AnimatedPadding 收尾。
    final DateTime deadline =
        DateTime.now().add(hold + const Duration(milliseconds: 80));

    void pinFrame(Duration _) {
      if (token != _viewportPinToken) return;
      if (!_chatFollowBottom) return;
      if (state.chatScrollController.hasClients) {
        final ScrollController c = state.chatScrollController;
        final double max = c.position.maxScrollExtent;
        if ((max - c.position.pixels).abs() > 0.5) {
          c.jumpTo(max);
        }
      }
      if (DateTime.now().isBefore(deadline)) {
        WidgetsBinding.instance.addPostFrameCallback(pinFrame);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback(pinFrame);
  }

  // 发送锁，防止快速点击重复发送
  bool isSending = false;
  bool _sopNotificationRefreshInFlight = false;
  bool _hasPendingSopNotificationRefresh = false;
  String? _pendingSopNotificationType;

  /// 普通对话发送代际：新消息会使旧代际的流式回调失效。
  int _generalSendGeneration = 0;

  /// 记录尚未收到 SSE done 帧的 assistant 消息；用于区分「正常无视频/推荐问题」与「done 帧丢失」。
  final Set<ChatMessage> _doneFramePendingMsgs = <ChatMessage>{};

  /// done 帧丢失后兜底刷新历史的 pageSize，取较小值减少流量与合并开销。
  static const int _doneFrameHistoryPageSize = 5;

  // 流订阅管理
  StreamSubscription<Map<String, String>>? currentStreamSub;
  late Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _networkWasUnavailable = false;
  bool _networkListenerBootstrapped = false;
  bool _reloadingAfterNetworkRestore = false;
  // 流获取超时时间
  static const Duration streamTimeout = Duration(seconds: 60);

  /// AI「+」附件区与首页底栏共用动画参数（时长 / 曲线）。
  static const Duration attachAnimDuration = Duration(milliseconds: 280);
  static const Curve attachAnimCurve = Curves.easeOutCubic;

  /// 按住说话长按阈值：缩短以降低开麦前空窗。
  static Duration get voiceLongPressDuration => Platform.isIOS
      ? Duration(milliseconds: 150)
      : Duration(milliseconds: 200);
  // 当前选中的对话类型
  String chatType = 'General_Chat';
  static const String _defaultChat = 'General_Chat';

  /// 快捷入口临时 chatType（取消拍照/上传后恢复默认）。
  String? _entryChatType;

  bool _overviewAdviceInFlight = false;

  /// 用户点击快捷入口后视为 SOP 已结束，此后发送均走 `/v1/chat`，直至收到下一条 SOP。
  bool _sopDismissedByQuickEntry = false;

  /// 快捷入口：3 秒内只响应一次点击。
  static const Duration _quickTapGuard = Duration(seconds: 3);
  DateTime? _lastQuickTapAt;
  // 火山引擎语音识别相关
  late VolcASRManager asrManager;
  // 来源页面
  String fromPage = '';
  final Map<ChatMessage, String> _streamPendingTokenByMsg =
      <ChatMessage, String>{};

  /// 打字机：开场慢、平方曲线渐快；队列积压时加大每 tick 字数。
  static const int _generalTypingStartMs = 70;
  static const int _generalTypingMinMs = 18;
  static const int _generalTypingRampChars = 40;
  static const int _generalBacklogMedium = 80;
  static const int _generalBacklogHeavy = 200;

  static const int _sopTypingStartMs = 60;
  static const int _sopTypingMinMs = 14;
  static const int _sopTypingRampChars = 30;
  static const int _sopBacklogMedium = 80;
  static const int _sopBacklogHeavy = 100;

  static const int _typingAccelAfterChars = 30;
  static const int _typingPunctuationPauseMs = 100;
  static final RegExp _typingPunctuationPause = RegExp(r'[。！？\n]$');

  ChatMessage? _generalStreamBufferMsg;
  String _generalStreamPending = '';
  int _generalStreamDisplayedCount = 0;
  Timer? _generalStreamFlushTimer;

  /// 普通对话 SSE 已结束，待队列按字吐完后再 [handleStreamEnd] 收尾。
  ChatMessage? _generalStreamAwaitingEndMsg;

  // 告警问卷状态
  int alertQuestionIndex = 0;
  final List<Map<String, dynamic>> alertQuestionAnswers =
      <Map<String, dynamic>>[];
  String? alertSingleChoice;
  final Set<String> alertMultiChoices = <String>{};
  final Map<String, String> alertNumberInputs = <String, String>{};

  static const Duration _glucoseOverviewFetchInterval = Duration(hours: 1);

  /// NFC 扫描上传成功后触发的概览冷却（与常规进 Tab 概览窗口分离，同为 1 小时但独立计时）。
  static const Duration _nfcScanOverviewFetchInterval = Duration(hours: 1);

  /// 合并并发 GET `/v1/glucose/overview` 请求，避免启动/历史加载/切 Tab 叠加重复调用。
  Future<void>? _glucoseOverviewInFlight;

  /// NFC 扫描触发的概览请求（独立 in-flight，避免与常规概览互相复用/混淆）。
  Future<void>? _nfcScanOverviewInFlight;

  /// NFC 扫描分析中的助手气泡（「正在分析您的血糖数据…」）。
  ChatMessage? _nfcScanAnalyzingMsg;

  late BuildContext context;
  void setContext(BuildContext context) {
    this.context = context;
  }

  /// 是否应以 SOP 题卡（_buildAgentStateCard）渲染该助手消息。
  bool isSopQuestionnaireCardMessage(AgentStateEntity? a) {
    if (a == null) return false;
    if (a.overviewAdvice == true) return false;
    if (a.basicInfoQuestion == true) {
      _hydrateOverviewQuestionsOnAgentState(a);
      return _agentStateHasOverviewQuestions(a);
    }
    if (a.triggeredByAlert == true || a.triggeredByGlucoseOverview == true) {
      return true;
    }
    // 历史跟题：sopQuestion + agentState.question（已完成时 status 可能不是 ongoing）。
    if (a.sopQuestion != true) return false;
    return _agentStateHasOverviewQuestions(a);
  }

  bool _agentStateHasOverviewQuestions(AgentStateEntity a) {
    return (a.questions?.isNotEmpty ?? false) ||
        a.firstQuestion != null ||
        a.question != null;
  }

  bool _isGlucoseOverviewQuestionnaireAgent(AgentStateEntity a) {
    return a.triggeredByGlucoseOverview == true || a.basicInfoQuestion == true;
  }

  /// 仅用于「当前可交互」的概览题：有 [overviewExpiresAt] 且当前时间 >= 该时间。
  bool isOverviewQuestionnaireExpired(AgentStateEntity? a) {
    if (a == null) return false;
    if (!_isGlucoseOverviewQuestionnaireAgent(a)) return false;
    return a.isOverviewExpired;
  }

  /// 只关闭当前待答的那条概览（历史只读题不动）。
  /// 过期仅隐藏问题，不视为答完，禁止后续续拉 advice。
  void _dismissActiveOverviewQuestionnaireIfExpired() {
    final ChatMessage? latest = _findLatestPendingOverviewQuestionnaireMessage(
      includeExpired: true,
    );
    if (latest == null) return;
    final AgentStateEntity? a = latest.agentState;
    if (a == null || !a.isOverviewExpired) return;

    LogUtil().logD(
      tag: TAG,
      msg:
          '_dismissActiveOverviewQuestionnaireIfExpired: 关闭过期概览题 '
          'roundId=${a.overviewRoundId}',
    );
    final String rid = (a.overviewRoundId ?? '').trim();
    final bool hasOverviewChart = a.triggeredByGlucoseOverview == true &&
        (a.glucosePoints?.isNotEmpty ?? false);

    a.questions = null;
    a.firstQuestion = null;
    a.question = null;
    a.sopCompleted = true;
    a.status = 'done';
    a.doneReason = 'expired';

    if (rid.isNotEmpty && rid == (state.overviewRoundId ?? '').trim()) {
      state.overviewRoundId = null;
    }

    // 无曲线的纯补问气泡过期后直接移除，避免留下空白助手气泡。
    if (!hasOverviewChart && a.basicInfoQuestion == true) {
      a.hidden = true;
      latest.content.value = '';
      _removeChatMessagesEverywhere((ChatMessage m) => identical(m, latest));
      syncAlertQuestionnaireState();
      update();
      return;
    }

    syncAlertQuestionnaireState();
    update();
  }

  String? _resolveOverviewRoundId(AgentStateEntity? agent) {
    final String fromAgent = (agent?.overviewRoundId ?? '').trim();
    if (fromAgent.isNotEmpty) return fromAgent;
    final String fromState = (state.overviewRoundId ?? '').trim();
    if (fromState.isNotEmpty) return fromState;
    return null;
  }

  void _hydrateOverviewQuestionsOnAgentState(AgentStateEntity? a) {
    if (a == null) return;
    if (_agentStateHasOverviewQuestions(a)) return;
    final QuestionEntity? q = a.question;
    if (q == null) return;
    a.questions = <QuestionEntity>[q];
    a.firstQuestion ??= q;
  }

  /// 概览基础信息补问：`status` 缺省视为进行中（历史兼容）。
  bool _isOverviewBasicInfoOngoing(AgentStateEntity a) {
    if (a.sopCompleted == true) return false;
    final String status = (a.status ?? '').trim();
    if (status == 'done') return false;
    return status.isEmpty || status == 'ongoing';
  }

  /// 纯展示概览卡（无 [basicInfoQuestion]）不应挂载可交互题目。
  void _stripQuestionsFromGlucoseOverviewDisplayCards() {
    for (final ChatMessage m in state.chatMessages) {
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null || a.overviewAdvice == true) continue;
      if (a.basicInfoQuestion == true) continue;
      if (a.triggeredByGlucoseOverview != true) continue;
      if (!_agentStateHasOverviewQuestions(a)) continue;
      a.questions = null;
      a.firstQuestion = null;
      a.question = null;
    }
  }

  /// 从后往前：最新一条仍待答的概览补问（含历史 basicInfo / 旧版 GET 题壳）。
  /// [includeExpired] 为 true 时不过滤过期（供关闭当前可答题使用）。
  ChatMessage? _findLatestPendingOverviewQuestionnaireMessage({
    bool includeExpired = false,
  }) {
    for (int i = state.chatMessages.length - 1; i >= 0; i--) {
      final ChatMessage m = state.chatMessages[i];
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null || a.overviewAdvice == true || a.sopCompleted == true) {
        continue;
      }
      if (!includeExpired && a.isOverviewExpired) continue;
      if (a.basicInfoQuestion == true) {
        _hydrateOverviewQuestionsOnAgentState(a);
        if (!_isOverviewBasicInfoOngoing(a)) continue;
        if (!_agentStateHasOverviewQuestions(a)) continue;
        return m;
      }
      if (a.triggeredByGlucoseOverview == true &&
          _agentStateHasOverviewQuestions(a)) {
        return m;
      }
    }
    return null;
  }

  ChatMessage? _findOverviewQuestionnaireMessageByRoundId(String roundId) {
    final String target = roundId.trim();
    if (target.isEmpty) return null;
    for (int i = state.chatMessages.length - 1; i >= 0; i--) {
      final ChatMessage m = state.chatMessages[i];
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null || a.overviewAdvice == true) continue;
      if ((a.overviewRoundId ?? '').trim() != target) continue;
      if (a.basicInfoQuestion == true ||
          (a.triggeredByGlucoseOverview == true &&
              _agentStateHasOverviewQuestions(a))) {
        _hydrateOverviewQuestionsOnAgentState(a);
        return m;
      }
    }
    return null;
  }

  /// 多轮概览补问：仅保留最新一轮可答，过往轮次本地标记为只读。
  void _finalizeOverviewQuestionnaireRounds({String? activeRoundId}) {
    _stripQuestionsFromGlucoseOverviewDisplayCards();
    for (final ChatMessage m in state.chatMessages) {
      if (m.role != 'assistant') continue;
      _hydrateOverviewQuestionsOnAgentState(m.agentState);
    }

    final ChatMessage? latest =
        _findLatestPendingOverviewQuestionnaireMessage(includeExpired: true);
    final String keepRoundId = (activeRoundId ?? '').trim().isNotEmpty
        ? activeRoundId!.trim()
        : (latest?.agentState?.overviewRoundId ?? '').trim();

    for (final ChatMessage m in state.chatMessages) {
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null || a.overviewAdvice == true) continue;
      final bool isQuestionnaire = a.basicInfoQuestion == true ||
          (a.triggeredByGlucoseOverview == true &&
              _agentStateHasOverviewQuestions(a));
      if (!isQuestionnaire) continue;
      if (a.sopCompleted == true || (a.status ?? '').trim() == 'done') {
        continue;
      }
      if (latest != null && identical(m, latest)) continue;
      a.sopCompleted = true;
      a.status = 'done';
    }

    if (keepRoundId.isNotEmpty) {
      state.overviewRoundId = keepRoundId;
    } else if (latest?.agentState?.overviewRoundId?.trim().isNotEmpty ??
        false) {
      state.overviewRoundId = latest!.agentState!.overviewRoundId!.trim();
    }
    // 仅关闭当前可点的那条；历史只读概览题不做过期处理。
    _dismissActiveOverviewQuestionnaireIfExpired();
  }

  /// 告警 SOP 或血糖概览问卷：未完成题库气泡。
  bool _isIncompleteQuestionnaireAssistant(AgentStateEntity? a) {
    if (a == null) return false;
    if (a.sopCompleted == true) return false;
    if (a.triggeredByAlert == true) return true;
    if (a.basicInfoQuestion == true) {
      if (a.isOverviewExpired) return false;
      _hydrateOverviewQuestionsOnAgentState(a);
      return _isOverviewBasicInfoOngoing(a) &&
          _agentStateHasOverviewQuestions(a);
    }
    if (a.triggeredByGlucoseOverview == true) {
      return false;
    }
    return a.sopQuestion == true && (a.status ?? '') == 'ongoing';
  }

  ChatMessage? get _activeAlertMessage {
    final ChatMessage? latestOverviewQ =
        _findLatestPendingOverviewQuestionnaireMessage();
    if (latestOverviewQ != null) {
      final int idx = state.chatMessages.indexOf(latestOverviewQ);
      if (idx >= 0 && !_isAlertQuestionAnsweredByFollowingUser(idx)) {
        return latestOverviewQ;
      }
    }

    // 告警 SOP 等：从后往前找第一条未完成且尚未作答的消息。
    for (int i = state.chatMessages.length - 1; i >= 0; i--) {
      final ChatMessage m = state.chatMessages[i];
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a != null &&
          (a.basicInfoQuestion == true ||
              (a.triggeredByGlucoseOverview == true &&
                  _agentStateHasOverviewQuestions(a)))) {
        continue;
      }
      if (_isIncompleteQuestionnaireAssistant(a)) {
        if (_isAlertQuestionAnsweredByFollowingUser(i)) {
          continue;
        }
        return m;
      }
    }
    return null;
  }

  bool _isSameAsLastAssistantMessage(String content,
      {List<ChatMessage>? source}) {
    final String text = content.trim();
    if (text.isEmpty) return false;
    final List<ChatMessage> list = source ?? state.chatMessages;
    for (int i = list.length - 1; i >= 0; i--) {
      final ChatMessage m = list[i];
      if (m.role != 'assistant') continue;
      return m.content.value.trim() == text;
    }
    return false;
  }

  String _sanitizeStreamText(String text) {
    // 去掉 ANSI 控制序列与不可见控制字符，避免 UI 出现异常色块。
    final String noAnsi = text.replaceAll(RegExp(r'\x1B\[[0-9;]*[A-Za-z]'), '');
    return noAnsi.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '');
  }

  bool _isSopTypingProfile(_TypingProfile profile) =>
      profile == _TypingProfile.sop;

  Duration _typingDelayForIndex(int displayedIndex, _TypingProfile profile) {
    final int startMs = _isSopTypingProfile(profile)
        ? _sopTypingStartMs
        : _generalTypingStartMs;
    final int minMs =
        _isSopTypingProfile(profile) ? _sopTypingMinMs : _generalTypingMinMs;
    final int rampChars = _isSopTypingProfile(profile)
        ? _sopTypingRampChars
        : _generalTypingRampChars;
    final double t = (displayedIndex / rampChars).clamp(0.0, 1.0);
    final double eased = t * t;
    final int ms =
        (startMs - (startMs - minMs) * eased).round().clamp(minMs, startMs);
    return Duration(milliseconds: ms);
  }

  int _typingCharsPerTick(
    int pendingLen,
    int displayedIndex,
    _TypingProfile profile,
  ) {
    if (_isSopTypingProfile(profile)) {
      if (pendingLen > _sopBacklogHeavy) return 8;
      if (pendingLen > _sopBacklogMedium) return 4;
    } else {
      if (pendingLen > _generalBacklogHeavy) return 6;
      if (pendingLen > _generalBacklogMedium) return 3;
    }
    if (displayedIndex > _typingAccelAfterChars) return 2;
    return 1;
  }

  Duration _typingDelayAfterSlice(
    String slice,
    int displayedIndexAfter,
    _TypingProfile profile,
  ) {
    Duration delay = _typingDelayForIndex(displayedIndexAfter, profile);
    if (_typingPunctuationPause.hasMatch(slice)) {
      delay += const Duration(milliseconds: _typingPunctuationPauseMs);
    }
    return delay;
  }

  /// SOP 健康建议：渐快打字 + 积压追赶，listen 侧再 append。
  Stream<Map<String, String>> _yieldAnswerAsChunkedTyping(
      String answer) async* {
    final String clean = _sanitizeStreamText(answer);
    if (clean.isEmpty) return;
    int displayed = 0;
    int i = 0;
    while (i < clean.length) {
      final int pendingLeft = clean.length - i;
      final int chars = _typingCharsPerTick(
        pendingLeft,
        displayed,
        _TypingProfile.sop,
      );
      final int end = math.min(i + chars, clean.length);
      final String slice = clean.substring(i, end);
      yield <String, String>{'text': slice};
      displayed += end - i;
      i = end;
      if (i < clean.length) {
        await Future.delayed(
          _typingDelayAfterSlice(slice, displayed, _TypingProfile.sop),
        );
      }
    }
  }

  void _resetGeneralStreamBuffer(ChatMessage msg) {
    if (_generalStreamBufferMsg != msg) {
      _cancelGeneralStreamFlushTimer();
      _generalStreamBufferMsg = msg;
      _generalStreamPending = '';
      _generalStreamDisplayedCount = 0;
    }
  }

  void _cancelGeneralStreamFlushTimer() {
    _generalStreamFlushTimer?.cancel();
    _generalStreamFlushTimer = null;
  }

  void _scheduleGeneralTypingDrain() {
    if (_generalStreamFlushTimer != null) return;
    if (_generalStreamBufferMsg == null || _generalStreamPending.isEmpty) {
      return;
    }
    final Duration delay = _typingDelayForIndex(
      _generalStreamDisplayedCount,
      _TypingProfile.general,
    );
    _generalStreamFlushTimer = Timer(delay, _tickGeneralTypingDrain);
  }

  void _tickGeneralTypingDrain() {
    _generalStreamFlushTimer = null;
    final ChatMessage? msg = _generalStreamBufferMsg;
    if (msg == null) {
      _tryFinalizeGeneralStreamAfterDrain();
      return;
    }

    if (_generalStreamPending.isNotEmpty) {
      final int pendingLen = _generalStreamPending.length;
      final int charsPerTick = _typingCharsPerTick(
        pendingLen,
        _generalStreamDisplayedCount,
        _TypingProfile.general,
      );
      final int take = math.min(charsPerTick, pendingLen);
      final String slice = _generalStreamPending.substring(0, take);
      _generalStreamPending = _generalStreamPending.substring(take);
      _generalStreamDisplayedCount += take;
      _appendStreamingText(msg, slice);
      scrollToBottom();

      if (_generalStreamPending.isNotEmpty) {
        final Duration delay = _typingDelayAfterSlice(
          slice,
          _generalStreamDisplayedCount,
          _TypingProfile.general,
        );
        _generalStreamFlushTimer = Timer(delay, _tickGeneralTypingDrain);
        return;
      }
    }

    _tryFinalizeGeneralStreamAfterDrain();
  }

  void _tryFinalizeGeneralStreamAfterDrain() {
    final ChatMessage? endMsg = _generalStreamAwaitingEndMsg;
    if (endMsg == null) return;
    _generalStreamAwaitingEndMsg = null;
    _generalStreamBufferMsg = null;
    _generalStreamPending = '';
    _generalStreamDisplayedCount = 0;
    _finalizeStreamEnd(endMsg);
  }

  bool _generalStreamHasPendingFor(ChatMessage msg) {
    return identical(_generalStreamBufferMsg, msg) &&
        _generalStreamPending.isNotEmpty;
  }

  /// 普通对话：先入队，定时按字吐出（与 SSE 包大小解耦）。
  void _enqueueGeneralStreamingText(ChatMessage msg, String incoming) {
    if (incoming.isEmpty) return;
    _resetGeneralStreamBuffer(msg);
    _generalStreamPending += incoming;
    _scheduleGeneralTypingDrain();
  }

  /// 页面销毁等场景：不再逐字，一次性清空队列。
  void _forceFinishGeneralStreamingBuffer() {
    _cancelGeneralStreamFlushTimer();
    _generalStreamAwaitingEndMsg = null;
    final ChatMessage? target = _generalStreamBufferMsg;
    if (target != null && _generalStreamPending.isNotEmpty) {
      _appendStreamingText(target, _generalStreamPending);
    }
    _generalStreamBufferMsg = null;
    _generalStreamPending = '';
    _generalStreamDisplayedCount = 0;
  }

  void _appendStreamingText(ChatMessage msg, String incoming) {
    if (incoming.isEmpty) return;
    final String pending = _streamPendingTokenByMsg[msg] ?? '';
    final String data = pending + incoming;
    final StringBuffer out = StringBuffer();
    int i = 0;
    while (i < data.length) {
      if (data[i] == '<') {
        final String rest = data.substring(i);
        if (rest.startsWith('<br>')) {
          out.write('<br>');
          i += 4;
          continue;
        }
        if (rest.startsWith('<br/>')) {
          out.write('<br>');
          i += 5;
          continue;
        }
        if ('<br>'.startsWith(rest) || '<br/>'.startsWith(rest)) {
          _streamPendingTokenByMsg[msg] = rest;
          final String emit = out.toString();
          if (emit.isNotEmpty) {
            msg.content.value += emit;
          }
          return;
        }
      }
      out.write(data[i]);
      i++;
    }
    _streamPendingTokenByMsg.remove(msg);
    final String emit = out.toString();
    if (emit.isNotEmpty) {
      msg.content.value += emit;
    }
  }

  /// 判断告警题目消息后是否已有用户作答。
  bool _isAlertQuestionAnsweredByFollowingUser(int questionMsgIndex) {
    if (questionMsgIndex < 0 ||
        questionMsgIndex >= state.chatMessages.length - 1) {
      return false;
    }
    for (int i = questionMsgIndex + 1; i < state.chatMessages.length; i++) {
      final ChatMessage m = state.chatMessages[i];
      if (m.role == 'user') {
        return true;
      }
      if (m.role == 'assistant') {
        final AgentStateEntity? a = m.agentState;
        if (_isIncompleteQuestionnaireAssistant(a)) {
          return false;
        }
      }
    }
    return false;
  }

  /// 将所有告警消息标记为已完成。
  void _markAllAlertSopCompleted() {
    for (final ChatMessage m in state.chatMessages) {
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a != null && a.triggeredByAlert == true) {
        a.sopCompleted = true;
      }
    }
  }

  void _clearSopDismissedByQuickEntry() {
    _sopDismissedByQuickEntry = false;
  }

  /// 仅 [handleQuickEntryClick] 调用：本地 SOP 视为 `done`，后续发送走 `/v1/chat`。
  void _dismissSopViaQuickEntry() {
    _sopDismissedByQuickEntry = true;
    if (isAlertQuestionnairePending) {
      _markActiveSopAsDoneLocally();
    }
  }

  /// 快捷入口打断进行中的 SOP：仅本地视为 `done`（`sopCompleted` + `status`），不调 answer / complete / advice。
  void _markActiveSopAsDoneLocally() {
    for (final ChatMessage m in state.chatMessages) {
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null) continue;
      final bool isSopLike = a.triggeredByAlert == true ||
          a.triggeredByGlucoseOverview == true ||
          a.basicInfoQuestion == true ||
          a.sopQuestion == true;
      if (!isSopLike) continue;
      a.sopCompleted = true;
      if (a.sopQuestion == true || a.basicInfoQuestion == true) {
        a.status = 'done';
      }
    }
    state.overviewRoundId = null;
    resetAlertQuestionnaireState();
    update();
  }

  String _quickEntryDefaultQuestion(String entryType) {
    switch (entryType) {
      case 'Glucose_Analysis':
        return '请根据我最近的血糖数据进行全面分析';
      case 'Dietary_Assessment':
        return '请帮我分析这份饮食';
      case 'Report_Analysis':
        return '报告解读';
      default:
        return '';
    }
  }

  /// 快捷入口发普通对话（调用前须已 [_dismissSopViaQuickEntry]）。
  Future<void> _sendQuickEntryChat(String question) async {
    await sendMessage(question);
  }

  String _questionIdFromAgentState(AgentStateEntity? a) {
    if (a == null) return '';
    final List<QuestionEntity> qs = a.questions ?? <QuestionEntity>[];
    if (qs.isNotEmpty) return qs.first.id ?? '';
    return a.firstQuestion?.id ?? '';
  }

  bool _hasUserBubbleAfterIndexBeforeNextAlertQuestion(int anchorIndex) {
    for (int i = anchorIndex + 1; i < state.chatMessages.length; i++) {
      final ChatMessage m = state.chatMessages[i];
      if (m.role == 'assistant') {
        final AgentStateEntity? a = m.agentState;
        if (_isIncompleteQuestionnaireAssistant(a)) {
          return false;
        }
      }
      if (m.role == 'user') return true;
    }
    return false;
  }

  int _findAlertQuestionMessageIndexByQuestionId(String questionId) {
    if (questionId.isEmpty) return -1;
    for (int i = 0; i < state.chatMessages.length; i++) {
      final ChatMessage m = state.chatMessages[i];
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null || a.triggeredByAlert != true || a.sopCompleted == true)
        continue;
      if (_questionIdFromAgentState(a) == questionId) return i;
    }
    return -1;
  }

  String _fileNameFromUrl(String url) {
    final String pure = url.split('?').first;
    final String name = path.basename(pure);
    return name == pure ? '' : name;
  }

  DateTime? _parseChatCreateTime(String? rawTime) {
    final String raw = (rawTime ?? '').trim();
    if (raw.isEmpty) return null;
    final DateTime? parsed = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (parsed == null) return null;
    return parsed.isUtc ? parsed.toLocal() : parsed;
  }

  bool _isSameChatDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _shouldShowChatTimeDivider(
      DateTime? previousTime, DateTime currentTime) {
    if (previousTime == null) return true;
    if (!_isSameChatDay(previousTime, currentTime)) return true;
    return currentTime.difference(previousTime) >= _chatTimeDividerInterval;
  }

  String _chatWeekdayName(int weekday) {
    const List<String> names = <String>[
      '星期一',
      '星期二',
      '星期三',
      '星期四',
      '星期五',
      '星期六',
      '星期日',
    ];
    if (weekday < DateTime.monday || weekday > DateTime.sunday) return '';
    return names[weekday - 1];
  }

  String _formatChatTimeDivider(DateTime time) {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime messageDay = DateTime(time.year, time.month, time.day);
    final int dayDiff = today.difference(messageDay).inDays;
    final String hm = DateFormat('HH:mm').format(time);

    if (dayDiff == 0) return '今天 $hm';
    if (dayDiff == 1) return '昨天 $hm';
    if (dayDiff > 1 && dayDiff < 7) {
      return '${_chatWeekdayName(time.weekday)} $hm';
    }
    if (time.year == now.year) {
      return DateFormat('M月d日 HH:mm').format(time);
    }
    return DateFormat('yyyy年M月d日 HH:mm').format(time);
  }

  void _appendChatTimeDividerIfNeeded(
    List<ChatMessage> messages,
    DateTime? previousTime,
    DateTime currentTime,
  ) {
    if (!_shouldShowChatTimeDivider(previousTime, currentTime)) return;
    messages.add(ChatMessage(
      role: 'time',
      content: _formatChatTimeDivider(currentTime),
      isStreaming: false,
    ));
  }

  bool isVisibleChatMessageForTimeDivider(ChatMessage msg) {
    if (msg.role == 'time') return false;
    if (msg.agentState?.hidden == true) return false;
    if (msg.glucoseOverviewSnapshot != null) {
      return !msg.glucoseOverviewSnapshot!.dataInsufficient &&
          msg.glucoseOverviewSnapshot!.points.isNotEmpty;
    }
    if (msg.role == 'user') {
      return msg.content.value.trim().isNotEmpty;
    }
    if (msg.role == 'assistant') {
      // 带 SOP/概览 agentState 的助手消息会被页面强制交给 _buildAgentStateCard；
      // 该组件不会兜底渲染普通 content，所以这里也不能用 content 判定可见。
      if (isSopQuestionnaireCardMessage(msg.agentState)) {
        return _isVisibleSopQuestionnaireCardMessage(msg);
      }
      return msg.content.value.trim().isNotEmpty ||
          msg.isStreaming.value ||
          msg.deviceVideos.isNotEmpty;
    }
    return msg.content.value.trim().isNotEmpty;
  }

  bool _isVisibleSopQuestionnaireCardMessage(ChatMessage msg) {
    final AgentStateEntity? agent = msg.agentState;
    if (!isSopQuestionnaireCardMessage(agent) || agent == null) return false;
    if (msg.isStreaming.value) return true;
    if (_agentStateHasOverviewQuestions(agent)) return true;

    final List<GlucosePointsEntity> points =
        agent.glucosePoints ?? <GlucosePointsEntity>[];
    final bool isGlucoseOverviewHistory =
        agent.triggeredByGlucoseOverview == true &&
            agent.triggeredByAlert != true;
    if (agent.triggeredByAlert == true && points.isNotEmpty) return true;
    if (isGlucoseOverviewHistory && points.isNotEmpty) return true;

    return false;
  }

  bool hasVisibleChatMessageAfter(int index) {
    for (int i = index + 1; i < state.chatMessages.length; i++) {
      final ChatMessage msg = state.chatMessages[i];
      if (msg.role == 'time') return false;
      if (isVisibleChatMessageForTimeDivider(msg)) return true;
    }
    return false;
  }

  List<ChatMessage> _removeDanglingTimeDividers(List<ChatMessage> messages) {
    final List<ChatMessage> cleaned = <ChatMessage>[];
    ChatMessage? pendingTimeDivider;
    for (final ChatMessage msg in messages) {
      if (msg.role == 'time') {
        pendingTimeDivider = msg;
        continue;
      }
      if (!isVisibleChatMessageForTimeDivider(msg)) {
        continue;
      }
      if (pendingTimeDivider != null) {
        cleaned.add(pendingTimeDivider);
        pendingTimeDivider = null;
      }
      cleaned.add(msg);
    }
    return cleaned;
  }

  String _historyMessageDedupeKey(ChatMessage msg) {
    final String id = (msg.id ?? '').trim();
    final String doc = msg.documentName?.value ?? '';
    if (id.isNotEmpty) return 'id:$id|${msg.role}|${msg.content.value}|$doc';
    final String time = msg.createTime?.toIso8601String() ?? '';
    if (time.isEmpty) return 'local:${identityHashCode(msg)}';
    return 'fallback:${msg.role}|$time|${msg.content.value}|$doc';
  }

  bool _hasServerHistoryIdentity(ChatMessage msg) {
    return (msg.id ?? '').trim().isNotEmpty || msg.createTime != null;
  }

  List<ChatMessage> _currentRawMessagesForNotificationMerge() {
    final List<ChatMessage> retained = <ChatMessage>[];
    int dropped = 0;
    for (final ChatMessage msg in state.rawChatMessages) {
      if (_hasServerHistoryIdentity(msg) || msg.isStreaming.value) {
        retained.add(msg);
      } else {
        dropped++;
      }
    }
    if (dropped > 0) {
      LogUtil().logD(
        tag: TAG,
        msg:
            'notification history merge: dropped $dropped local transient messages',
      );
    }
    return retained;
  }

  List<ChatMessage> _mergeHistoryRawMessages(
    List<ChatMessage> current,
    List<ChatMessage> incoming,
  ) {
    final Map<String, ChatMessage> byKey = <String, ChatMessage>{};
    final Map<String, int> orderByKey = <String, int>{};
    int order = 0;
    for (final ChatMessage msg in <ChatMessage>[...current, ...incoming]) {
      final String key = _historyMessageDedupeKey(msg);
      byKey[key] = msg;
      orderByKey.putIfAbsent(key, () => order);
      order++;
    }
    final List<ChatMessage> merged = byKey.values.toList();
    merged.sort((ChatMessage a, ChatMessage b) {
      final DateTime? at = a.createTime;
      final DateTime? bt = b.createTime;
      if (at == null && bt == null) {
        return (orderByKey[_historyMessageDedupeKey(a)] ?? 0)
            .compareTo(orderByKey[_historyMessageDedupeKey(b)] ?? 0);
      }
      if (at == null) return 1;
      if (bt == null) return -1;
      final int timeCompare = at.compareTo(bt);
      if (timeCompare != 0) return timeCompare;
      return (orderByKey[_historyMessageDedupeKey(a)] ?? 0)
          .compareTo(orderByKey[_historyMessageDedupeKey(b)] ?? 0);
    });
    return merged;
  }

  void _refreshHistoryCursorFromRawMessages() {
    ChatMessage? firstHistoryMessage;
    for (final ChatMessage msg in state.rawChatMessages) {
      if ((msg.id ?? '').trim().isEmpty || msg.createTime == null) continue;
      firstHistoryMessage = msg;
      break;
    }
    state.historyBeforeId = firstHistoryMessage?.id;
    state.historyBeforeCreateTime =
        firstHistoryMessage?.createTime?.toIso8601String();
  }

  void _replaceDisplayedMessagesFromRaw() {
    state.chatMessages
        .assignAll(_removeDanglingTimeDividers(_buildDisplayMessagesFromRaw()));
  }

  bool _isSameChatMessage(ChatMessage a, ChatMessage b) {
    return identical(a, b) ||
        _historyMessageDedupeKey(a) == _historyMessageDedupeKey(b);
  }

  void _removeChatMessageEverywhere(ChatMessage msg) {
    state.chatMessages
        .removeWhere((ChatMessage item) => _isSameChatMessage(item, msg));
    state.rawChatMessages
        .removeWhere((ChatMessage item) => _isSameChatMessage(item, msg));
    _refreshHistoryCursorFromRawMessages();
  }

  void _removeChatMessagesEverywhere(bool Function(ChatMessage msg) test) {
    state.chatMessages.removeWhere(test);
    state.rawChatMessages.removeWhere(test);
    _refreshHistoryCursorFromRawMessages();
  }

  int _rawInsertIndexForDisplayIndex(int displayIndex) {
    int rawIndex = 0;
    final int end = displayIndex.clamp(0, state.chatMessages.length);
    for (int i = 0; i < end; i++) {
      if (state.chatMessages[i].role != 'time') {
        rawIndex++;
      }
    }
    return rawIndex.clamp(0, state.rawChatMessages.length);
  }

  void _insertChatMessageEverywhere(int displayIndex, ChatMessage msg) {
    final int rawIndex = _rawInsertIndexForDisplayIndex(displayIndex);
    state.chatMessages.insert(displayIndex, msg);
    if (msg.role != 'time') {
      state.rawChatMessages.insert(rawIndex, msg);
      _refreshHistoryCursorFromRawMessages();
    }
  }

  List<ChatMessage> _buildDisplayMessagesFromRaw() {
    final List<ChatMessage> displayMessages = <ChatMessage>[];
    DateTime? previousMessageTime;
    for (final ChatMessage msg in state.rawChatMessages) {
      if (!isVisibleChatMessageForTimeDivider(msg)) continue;
      final DateTime? currentMessageTime = msg.createTime;
      if (currentMessageTime != null) {
        _appendChatTimeDividerIfNeeded(
          displayMessages,
          previousMessageTime,
          currentMessageTime,
        );
        previousMessageTime = currentMessageTime;
      }
      displayMessages.add(msg);
    }
    return displayMessages;
  }

  List<ChatMessage> _convertHistoryRecordsToRawMessages(
    List<AiHistoryDialogueEntity> historyDialogueList,
  ) {
    final List<ChatMessage> rawMessages = <ChatMessage>[];
    for (AiHistoryDialogueEntity item in historyDialogueList) {
      if (item.agentState?.hidden == true) {
        continue;
      }
      rawMessages.addAll(_convertHistoryRecordToRawMessages(item));
    }
    return rawMessages;
  }

  List<ChatMessage> _convertHistoryRecordToRawMessages(
    AiHistoryDialogueEntity item,
  ) {
    final DateTime? currentMessageTime = _parseChatCreateTime(item.createTime);
    final List<ChatMessage> recordMessages = <ChatMessage>[];
    if (item.files.isNotEmpty) {
      final List<Map<String, dynamic>> imageFiles =
          item.files.where((fileItem) {
        final String type = (fileItem['type'] ?? '').toString().toLowerCase();
        final String url = (fileItem['url'] ?? '').toString();
        return url.isNotEmpty && (type == 'image' || type.isEmpty);
      }).toList();
      final bool allImageFiles = imageFiles.length == item.files.length;
      if (allImageFiles && imageFiles.length > 1) {
        final List<String> imageUrls = imageFiles
            .map((fileItem) => (fileItem['url'] ?? '').toString())
            .where((url) => url.isNotEmpty)
            .toList();
        if (imageUrls.isNotEmpty) {
          recordMessages.add(
            ChatMessage(
              id: item.id,
              createTime: currentMessageTime,
              role: item.role ?? '',
              content: jsonEncode(imageUrls),
              isStreaming: false,
              continueQuestions: [],
            ),
          );
        }
      } else {
        for (final Map<String, dynamic> fileItem in item.files) {
          final String fileUrl = fileItem['url'] ?? '';
          if (fileUrl.isEmpty) continue;
          String fileName = fileItem['name'] ?? '';
          recordMessages.add(ChatMessage(
            id: item.id,
            createTime: currentMessageTime,
            role: item.role ?? '',
            content: fileUrl,
            isStreaming: false,
            continueQuestions: [],
            docName: fileName,
          ));
        }
      }
    }
    if ((item.role ?? '') == 'user' && item.files.isEmpty) {
      final List<String> urls =
          _extractUrlListFromContentString(item.content ?? '');
      if (urls.isNotEmpty) {
        for (final String url in urls) {
          recordMessages.add(
            ChatMessage(
              id: item.id,
              createTime: currentMessageTime,
              role: 'user',
              content: url,
              isStreaming: false,
              continueQuestions: [],
              docName: _fileNameFromUrl(url),
            ),
          );
        }
        return recordMessages;
      }
    }
    final ChatMessage msg = ChatMessage(
      id: item.id,
      createTime: currentMessageTime,
      role: item.role ?? '',
      content: item.content ?? '',
      isStreaming: false,
      continueQuestions: item.suggestedQuestions ?? [],
      deviceVideos: item.deviceVideos,
      agentState: item.agentState,
    );
    if (msg.content.value.trim().isNotEmpty ||
        msg.agentState != null ||
        msg.deviceVideos.isNotEmpty) {
      recordMessages.add(msg);
    }
    return recordMessages;
  }

  String fileNameFromUrl(String url) => _fileNameFromUrl(url);

  List<String> _extractUrlListFromContentString(String content) {
    final String raw = content.trim();
    if (!(raw.startsWith('[') && raw.endsWith(']'))) return <String>[];
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List) return <String>[];
      return decoded
          .map((e) => e?.toString() ?? '')
          .where((u) => u.isNotEmpty && u.startsWith('http'))
          .toList();
    } catch (_) {
      return <String>[];
    }
  }

  List<String> extractUrlListFromContentString(String content) {
    return _extractUrlListFromContentString(content);
  }

  /// content 整段是否为单个 http(s) URL（非「句子里的链接」）。
  bool isStandaloneHttpUrl(String raw) {
    final String t = raw.trim();
    if (!t.startsWith('http://') && !t.startsWith('https://')) return false;
    return !RegExp(r'\s').hasMatch(t);
  }

  static const Set<String> _imageFileExtensions = <String>{
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.bmp',
    '.heic',
    '.heif',
  };

  bool _pathEndsWithExtension(String path, Set<String> extensions) {
    final String lower = path.toLowerCase();
    for (final String ext in extensions) {
      if (lower.endsWith(ext)) return true;
    }
    return false;
  }

  bool _urlPathLooksLikePdf(String url) {
    final String path = url.split('?').first.split('#').first.trim();
    return _pathEndsWithExtension(path, const <String>{'.pdf'});
  }

  bool _urlPathLooksLikeImage(String url) {
    final String path = url.split('?').first.split('#').first.trim();
    return _pathEndsWithExtension(path, _imageFileExtensions);
  }

  bool _fileNameLooksLikeImage(String name) {
    return _pathEndsWithExtension(name.trim(), _imageFileExtensions);
  }

  /// 用户 PDF 附件：独立 PDF URL 或带 .pdf 的 [ChatMessage.documentName]。
  bool isUserPdfAttachmentMessage(ChatMessage msg) {
    if (msg.role != 'user') return false;
    final String raw = msg.content.value.trim();
    if (raw.isEmpty) return false;
    final String? docName = msg.documentName?.value?.trim();
    if (docName != null &&
        docName.isNotEmpty &&
        docName.toLowerCase().endsWith('.pdf')) {
      return true;
    }
    return isStandaloneHttpUrl(raw) && _urlPathLooksLikePdf(raw);
  }

  /// 用户图片附件：JSON 多图 URL 数组，或 URL/文件名带图片扩展名（纯链接如 http://baidu.com 不算）。
  bool isUserImageAttachmentMessage(ChatMessage msg) {
    if (msg.role != 'user') return false;
    if (isUserPdfAttachmentMessage(msg)) return false;
    final String raw = msg.content.value.trim();
    if (raw.isEmpty) return false;
    if (_extractUrlListFromContentString(raw).isNotEmpty) return true;
    if (!isStandaloneHttpUrl(raw)) return false;
    final String? docName = msg.documentName?.value?.trim();
    if (docName != null && docName.isNotEmpty) {
      return _fileNameLooksLikeImage(docName);
    }
    return _urlPathLooksLikeImage(raw);
  }

  void _insertRecoveredAnswerBubbles({
    required int anchorIndex,
    required List<String> answeredIds,
    required Map<String, dynamic> collected,
    required Map<String, QuestionEntity> questionById,
  }) {
    if (anchorIndex < 0 || anchorIndex >= state.chatMessages.length) return;
    for (final String id in answeredIds) {
      final dynamic ans = collected[id];
      if (ans == null) continue;
      int questionIndex = _findAlertQuestionMessageIndexByQuestionId(id);
      if (questionIndex < 0) continue;
      final int baseIndex = questionIndex;
      if (_hasUserBubbleAfterIndexBeforeNextAlertQuestion(baseIndex)) {
        continue;
      }
      int insertIndex = baseIndex + 1;
      if (ans is List) {
        for (final dynamic u in ans) {
          final String url = u?.toString() ?? '';
          if (url.isEmpty) continue;
          _insertChatMessageEverywhere(
            insertIndex++,
            ChatMessage(
              role: 'user',
              content: url,
              continueQuestions: <String>[],
              isStreaming: false,
              docName: _fileNameFromUrl(url),
            ),
          );
        }
      } else if (ans is Map) {
        final dynamic photos = ans['photos'];
        if (photos is List) {
          for (final dynamic u in photos) {
            final String url = u?.toString() ?? '';
            if (url.isEmpty) continue;
            _insertChatMessageEverywhere(
              insertIndex++,
              ChatMessage(
                role: 'user',
                content: url,
                continueQuestions: <String>[],
                isStreaming: false,
                docName: _fileNameFromUrl(url),
              ),
            );
          }
        }
      }
      final bool onlyPhotos = ans is List ||
          (ans is Map &&
              Map<String, dynamic>.from(ans)
                  .keys
                  .where((k) => k != 'photos')
                  .isEmpty);
      String text = '';
      if (!onlyPhotos) {
        final QuestionEntity? q = questionById[id];
        if (q != null) {
          final Map<String, Map<String, dynamic>> answersById =
              <String, Map<String, dynamic>>{};
          for (final Map<String, dynamic> a in alertQuestionAnswers) {
            final String qid = a['id']?.toString() ?? '';
            if (qid.isNotEmpty) {
              answersById[qid] = a;
            }
          }
          text = _buildAnswerTextForQuestion(q, answersById).trim();
        }
      }
      if (text.isNotEmpty) {
        _insertChatMessageEverywhere(
          insertIndex++,
          ChatMessage(
            role: 'user',
            content: text,
            continueQuestions: <String>[],
            isStreaming: false,
          ),
        );
      }
    }
  }

  /// 进入「健康」Tab 后对齐 SOP 状态。
  Future<void> maybeSyncSopSessionOnHealthEntry({
    AiHistoryDialogueEntity? latestHistoryRecord,
  }) async {
    if (!await ensureAiLogin()) return;
    if (!state.healthTabSelected) return;
    if (isSending) return;
    await _syncSopFromLatestHistoryRecord(
        latestHistoryRecord: latestHistoryRecord);
  }

  /// 使用 `/v1/chats` 最后一条记录对齐 SOP。
  Future<void> _syncSopFromLatestHistoryRecord({
    AiHistoryDialogueEntity? latestHistoryRecord,
  }) async {
    try {
      final AiHistoryDialogueEntity? latest =
          latestHistoryRecord ?? _latestHistoryRecordFromMessages();
      if (latest == null) {
        _markAllAlertSopCompleted();
        resetAlertQuestionnaireState();
        update();
        return;
      }
      if (_applyLatestOverviewBasicInfoHistory(latest)) {
        return;
      }
      _applyLatestSopHistory(latest);
    } catch (e, st) {
      LogUtil().logE(tag: TAG, msg: 'SOP history 同步异常: $e\n$st');
    }
  }

  bool _chatHasSupplementaryGlucoseOverviewMessage() {
    return state.chatMessages
        .any((ChatMessage m) => m.isSupplementaryGlucoseOverviewMessage);
  }

  Future<bool> _isWithinPersistedGlucoseOverviewFetchWindow() async {
    final String? raw =
        await LocalStorage.get(LocalStorageKey.GLUCOSE_OVERVIEW_LAST_FETCH_MS);
    if (raw == null || raw.trim().isEmpty) return false;
    final int? ms = int.tryParse(raw.trim());
    if (ms == null) return false;
    return DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms)) <
        _glucoseOverviewFetchInterval;
  }

  Future<void> _persistGlucoseOverviewFetchSuccess() async {
    await LocalStorage.save(
      LocalStorageKey.GLUCOSE_OVERVIEW_LAST_FETCH_MS,
      '${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  Future<void> _clearPersistedGlucoseOverviewFetch() async {
    await LocalStorage.remove(LocalStorageKey.GLUCOSE_OVERVIEW_LAST_FETCH_MS);
  }

  Future<bool> _isWithinNfcScanOverviewFetchWindow(String cgmSn) async {
    final String? storedSnRaw =
        await LocalStorage.get(LocalStorageKey.NFC_SCAN_OVERVIEW_LAST_SN);
    final String? raw =
        await LocalStorage.get(LocalStorageKey.NFC_SCAN_OVERVIEW_LAST_FETCH_MS);
    final int? ms =
        (raw == null || raw.trim().isEmpty) ? null : int.tryParse(raw.trim());
    return isNfcScanOverviewCooledDown(
      currentSn: cgmSn,
      storedSn: storedSnRaw,
      lastFetchMs: ms,
      now: DateTime.now(),
      interval: _nfcScanOverviewFetchInterval,
    );
  }

  Future<void> _persistNfcScanOverviewFetchSuccess(String cgmSn) async {
    final String sn = cgmSn.trim();
    await LocalStorage.save(
      LocalStorageKey.NFC_SCAN_OVERVIEW_LAST_FETCH_MS,
      '${DateTime.now().millisecondsSinceEpoch}',
    );
    if (sn.isNotEmpty) {
      await LocalStorage.save(LocalStorageKey.NFC_SCAN_OVERVIEW_LAST_SN, sn);
    } else {
      await LocalStorage.remove(LocalStorageKey.NFC_SCAN_OVERVIEW_LAST_SN);
    }
  }

  Future<void> _clearPersistedNfcScanOverviewFetch() async {
    await LocalStorage.remove(LocalStorageKey.NFC_SCAN_OVERVIEW_LAST_FETCH_MS);
    await LocalStorage.remove(LocalStorageKey.NFC_SCAN_OVERVIEW_LAST_SN);
  }

  Future<String> _resolveNfcScanOverviewCgmSn() async {
    final patient = await DBUtil().getSinglePatient();
    return (patient?.cgmSn ?? '').trim();
  }

  /// LibreH/Libre2 NFC 扫描：上传 AI 成功后拉概览（同接口、按 SN 独立 1 小时冷却与 in-flight）。
  Future<void> fetchGlucoseOverviewAfterNfcScan() async {
    await hydrateAiTokenFromStorage();
    if (!await ensureAiLogin()) {
      LogUtil().logD(tag: TAG, msg: 'fetchGlucoseOverviewAfterNfcScan: 跳过（未 AI 登录）');
      return;
    }
    final String cgmSn = await _resolveNfcScanOverviewCgmSn();
    if (await _isWithinNfcScanOverviewFetchWindow(cgmSn)) {
      LogUtil().logD(
        tag: TAG,
        msg:
            'fetchGlucoseOverviewAfterNfcScan: 跳过（1 小时内已成功拉取扫描概览） sn=$cgmSn',
      );
      return;
    }
    if (_nfcScanOverviewInFlight != null) {
      return _nfcScanOverviewInFlight!;
    }
    _nfcScanOverviewInFlight =
        _runNfcScanOverviewFetch(cgmSn).whenComplete(() {
      _nfcScanOverviewInFlight = null;
    });
    return _nfcScanOverviewInFlight!;
  }

  Future<void> _runNfcScanOverviewFetch(String cgmSn) async {
    if (await _isWithinNfcScanOverviewFetchWindow(cgmSn)) {
      LogUtil().logD(
        tag: TAG,
        msg: '_runNfcScanOverviewFetch: 跳过（1 小时内已成功拉取） sn=$cgmSn',
      );
      return;
    }
    try {
      final GlucoseOverviewCardData? card =
          await HttpRequestManager().getGlucoseOverview();
      if (card != null) {
        await _persistNfcScanOverviewFetchSuccess(cgmSn);
        if (_shouldShowOverviewChart(card)) {
          _appendSupplementaryGlucoseSnapshotToChatList(card);
        }
        if (_shouldShowOverviewQuestion(card)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (isClosed) return;
            _syncGlucoseOverviewQuestionnaireIntoChat(card);
          });
        }
        LogUtil().logD(
          tag: TAG,
          msg: '_runNfcScanOverviewFetch: sn=$cgmSn points=${card.points.length} '
              'showChart=${_shouldShowOverviewChart(card)} '
              'showQuestion=${_shouldShowOverviewQuestion(card)}',
        );
      } else {
        LogUtil().logD(
          tag: TAG,
          msg: '_runNfcScanOverviewFetch: 接口返回 null sn=$cgmSn',
        );
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '_runNfcScanOverviewFetch: $e');
    } finally {
      update();
      scrollToBottom(force: true);
    }
  }

  void _onNfcScanAiAnalyze(dynamic arg) {
    final Map<String, dynamic> payload = arg is Map
        ? Map<String, dynamic>.from(arg)
        : <String, dynamic>{};
    final String phase = '${payload['phase'] ?? ''}';
    if (phase == 'start') {
      _beginNfcScanAnalyzingUi();
      return;
    }
    if (phase == 'uploadDone') {
      final bool success = payload['success'] == true;
      unawaited(_finishNfcScanAnalyzingAndMaybeFetchOverview(success: success));
    }
  }

  void _beginNfcScanAnalyzingUi() {
    if (_nfcScanAnalyzingMsg != null) {
      _removeChatMessageEverywhere(_nfcScanAnalyzingMsg!);
      _nfcScanAnalyzingMsg = null;
    }
    final ChatMessage msg = ChatMessage(
      role: 'assistant',
      content: '',
      continueQuestions: <String>[],
      isStreaming: true,
    );
    msg.message.value = '正在分析您的血糖数据...';
    _nfcScanAnalyzingMsg = msg;
    addMessageToList(msg);
    update();
    scrollToBottom(force: true);
  }

  Future<void> _finishNfcScanAnalyzingAndMaybeFetchOverview({
    required bool success,
  }) async {
    if (_nfcScanAnalyzingMsg != null) {
      _removeChatMessageEverywhere(_nfcScanAnalyzingMsg!);
      _nfcScanAnalyzingMsg = null;
      update();
    }
    if (!success) {
      LogUtil().logD(
        tag: TAG,
        msg: '_finishNfcScanAnalyzing: AI 上传未成功，跳过扫描概览',
      );
      return;
    }
    await fetchGlucoseOverviewAfterNfcScan();
  }

  /// 佩戴 CGM 且满 12 小时、有曲线数据（与旧逻辑一致）。
  bool _overviewCgmDataReady(GlucoseOverviewCardData card) {
    return !card.dataInsufficient && card.points.isNotEmpty;
  }

  /// 12 小时趋势图：仅佩戴 CGM 且 pendingQuestion + 数据充足时展示。
  bool _shouldShowOverviewChart(GlucoseOverviewCardData card) {
    if (!card.isDeviceBound) return false;
    return _overviewCgmDataReady(card);
  }

  /// 未佩戴 CGM：有 pendingQuestion 即展示；佩戴 CGM：与趋势图同一套条件。
  /// [overviewExpiresAt] 已过期时不展示题目。
  bool _shouldShowOverviewQuestion(GlucoseOverviewCardData card) {
    if (card.pendingQuestion == null) return false;
    if (card.isOverviewExpired) return false;
    if (!card.isDeviceBound) return true;
    return _overviewCgmDataReady(card);
  }

  /// 将本次 GET `/v1/glucose/overview` 的响应写入 [state.chatMessages] 末尾（唯一展示来源，不用内存 Rx 缓存渲染）。
  /// 不删除、不更新已有补充概览行。
  void _appendSupplementaryGlucoseSnapshotToChatList(
      GlucoseOverviewCardData card) {
    if (!_shouldShowOverviewChart(card)) return;

    state.hasDialogue.value = true;
    addMessageToList(
      ChatMessage(
        role: 'assistant',
        content: '',
        isStreaming: false,
        continueQuestions: const <String>[],
        glucoseOverviewSnapshot: card,
        isSupplementaryGlucoseOverviewMessage: true,
      ),
    );
    update();
    scrollToBottom();
  }

  /// 健康 Tab：按本地持久化的 1 小时窗口决定是否请求 `/v1/glucose/overview`；展示仅依赖接口写入的消息行。
  Future<void> maybeFetchGlucoseOverviewOnHealthEntry() async {
    await hydrateAiTokenFromStorage();
    LogUtil().logD(
      tag: TAG,
      msg:
          'maybeFetchGlucoseOverviewOnHealthEntry: healthTab=${state.healthTabSelected} '
          'alertPending=$isAlertQuestionnairePending tokenLen=${state.aiToken.length}',
    );
    if (!await ensureAiLogin()) {
      LogUtil().logD(
          tag: TAG, msg: 'maybeFetchGlucoseOverviewOnHealthEntry: 跳过（未 AI 登录）');
      return;
    }
    if (!state.healthTabSelected) {
      LogUtil().logD(
          tag: TAG, msg: 'maybeFetchGlucoseOverviewOnHealthEntry: 跳过（非健康 Tab）');
      return;
    }
    if (isAlertQuestionnairePending) {
      final AgentStateEntity? activeAgent = _activeAlertMessage?.agentState;
      final bool glucoseQuestionnaireActive = activeAgent != null &&
          _isGlucoseOverviewQuestionnaireAgent(activeAgent);
      if (!glucoseQuestionnaireActive) {
        LogUtil().logD(
            tag: TAG,
            msg: 'maybeFetchGlucoseOverviewOnHealthEntry: 跳过（非血糖类告警问卷进行中）');
        return;
      }
    }
    if (await _isWithinPersistedGlucoseOverviewFetchWindow()) {
      LogUtil().logD(
          tag: TAG,
          msg: 'maybeFetchGlucoseOverviewOnHealthEntry: 跳过网络请求（持久化 1 小时内已成功拉取）；'
              '列表补充概览行=${_chatHasSupplementaryGlucoseOverviewMessage()}');
      return;
    }
    await _loadGlucoseOverviewFromServer();
  }

  /// [bypassPersistedWindow] 为 true 时跳过 1 小时窗口（如概览问卷答完后主动刷新）。
  Future<void> _loadGlucoseOverviewFromServer({
    bool bypassPersistedWindow = false,
  }) {
    if (_glucoseOverviewInFlight != null) {
      LogUtil().logD(
        tag: TAG,
        msg:
            '_loadGlucoseOverviewFromServer: 复用进行中的概览请求 bypassWindow=$bypassPersistedWindow',
      );
      return _glucoseOverviewInFlight!;
    }
    _glucoseOverviewInFlight =
        _runGlucoseOverviewFetch(bypassPersistedWindow: bypassPersistedWindow)
            .whenComplete(() {
      _glucoseOverviewInFlight = null;
    });
    return _glucoseOverviewInFlight!;
  }

  Future<void> _runGlucoseOverviewFetch({
    required bool bypassPersistedWindow,
  }) async {
    if (!bypassPersistedWindow &&
        await _isWithinPersistedGlucoseOverviewFetchWindow()) {
      LogUtil().logD(
        tag: TAG,
        msg: '_runGlucoseOverviewFetch: 跳过（持久化 1 小时内已成功拉取）',
      );
      return;
    }
    state.glucoseOverviewLoading.value = true;
    update();
    try {
      final GlucoseOverviewCardData? card =
          await HttpRequestManager().getGlucoseOverview();
      if (card != null) {
        // 1 小时内不重复请求：成功拿到 data 即写入时间戳（与是否展示曲线/问卷无关）。
        await _persistGlucoseOverviewFetchSuccess();
        if (_shouldShowOverviewChart(card)) {
          _appendSupplementaryGlucoseSnapshotToChatList(card);
        }
        if (_shouldShowOverviewQuestion(card)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (isClosed) return;
            _syncGlucoseOverviewQuestionnaireIntoChat(card);
          });
        }
        LogUtil().logD(
          tag: TAG,
          msg: '_runGlucoseOverviewFetch: points=${card.points.length} '
              'isDeviceBound=${card.isDeviceBound} '
              'dataInsufficient=${card.dataInsufficient} '
              'showChart=${_shouldShowOverviewChart(card)} '
              'showQuestion=${_shouldShowOverviewQuestion(card)} '
              'supplementaryCount=${state.chatMessages.where((m) => m.isSupplementaryGlucoseOverviewMessage).length}',
        );
      } else {
        LogUtil().logD(
          tag: TAG,
          msg: '_runGlucoseOverviewFetch: 接口返回 null（无可用 data 或请求失败），'
              '保留列表内已有概览行',
        );
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '_runGlucoseOverviewFetch: $e');
    } finally {
      state.glucoseOverviewLoading.value = false;
      _ensureGuessQuestionWhenDialogueEmpty();
      update();
    }
  }

  /// `/v1/glucose/overview` 返回 `pendingQuestion` 时写入对话：按 [overviewRoundId] 对齐补问气泡。
  void _syncGlucoseOverviewQuestionnaireIntoChat(GlucoseOverviewCardData card) {
    if (!_shouldShowOverviewQuestion(card)) return;
    final QuestionEntity? pq = card.pendingQuestion;
    if (pq == null) return;
    // 文档 §5.3：无 overviewRoundId 的 pendingQuestion 不进入 C1 补问（历史 basicInfo 恢复不受影响）。
    final String roundId = (card.overviewRoundId ?? '').trim();
    if (roundId.isEmpty) {
      LogUtil().logD(
        tag: TAG,
        msg:
            '_syncGlucoseOverviewQuestionnaireIntoChat: 跳过（pendingQuestion 无 overviewRoundId）',
      );
      return;
    }

    state.overviewRoundId = roundId;

    ChatMessage? target = _findOverviewQuestionnaireMessageByRoundId(roundId);

    final String expiresAt = (card.overviewExpiresAt ?? '').trim();

    if (target?.agentState != null) {
      final AgentStateEntity a = target!.agentState!;
      a.basicInfoQuestion = true;
      a.triggeredByGlucoseOverview = false;
      a.overviewRoundId = roundId;
      if (expiresAt.isNotEmpty) {
        a.overviewExpiresAt = expiresAt;
      }
      a.sopCompleted = false;
      a.status = 'ongoing';
      final List<QuestionEntity> qs =
          List<QuestionEntity>.from(a.questions ?? <QuestionEntity>[]);
      final String pid = pq.id ?? '';
      if (qs.isEmpty) {
        a.questions = <QuestionEntity>[pq];
        a.firstQuestion = pq;
        a.question ??= pq;
      } else if (!qs.any((QuestionEntity x) => (x.id ?? '') == pid)) {
        qs.add(pq);
        a.questions = qs;
        a.firstQuestion ??= qs.first;
      }
      _finalizeOverviewQuestionnaireRounds(activeRoundId: roundId);
      _clearSopDismissedByQuickEntry();
      syncAlertQuestionnaireState();
      update();
      return;
    }

    _finalizeOverviewQuestionnaireRounds(activeRoundId: roundId);

    final AgentStateEntity shell = AgentStateEntity()
      ..basicInfoQuestion = true
      ..triggeredByGlucoseOverview = false
      ..triggeredByAlert = false
      ..sopCompleted = false
      ..status = 'ongoing'
      ..questions = <QuestionEntity>[pq]
      ..firstQuestion = pq
      ..question = pq
      ..overviewRoundId = roundId
      ..overviewExpiresAt = expiresAt.isNotEmpty ? expiresAt : null;

    final ChatMessage msg = ChatMessage(
      role: 'assistant',
      content: pq.question ?? '',
      continueQuestions: <String>[],
      isStreaming: false,
      agentState: shell,
    );
    state.hasDialogue.value = true;
    addMessageToList(msg);
    _clearSopDismissedByQuickEntry();
    syncAlertQuestionnaireState();
    update();
  }

  /// 历史 `/v1/chats` 中带概览题目时，补齐 `question` → `questions` 并恢复 `overviewRoundId`。
  void _hydrateBasicInfoOverviewFromHistoryMessages() {
    for (final ChatMessage m in state.chatMessages) {
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null) continue;
      if (a.basicInfoQuestion != true && a.triggeredByGlucoseOverview != true) {
        continue;
      }
      _hydrateOverviewQuestionsOnAgentState(a);
    }
    _restoreOverviewRoundIdFromChatMessages();
    _finalizeOverviewQuestionnaireRounds();
  }

  void _restoreOverviewRoundIdFromChatMessages() {
    for (int i = state.chatMessages.length - 1; i >= 0; i--) {
      final AgentStateEntity? a = state.chatMessages[i].agentState;
      if (a == null) continue;
      if (a.basicInfoQuestion != true && a.triggeredByGlucoseOverview != true) {
        continue;
      }
      if (a.sopCompleted == true) continue;
      if (a.isOverviewExpired) continue;
      if (a.basicInfoQuestion == true && !_isOverviewBasicInfoOngoing(a)) {
        continue;
      }
      final String? rid = a.overviewRoundId;
      if (rid != null && rid.trim().isNotEmpty) {
        state.overviewRoundId = rid.trim();
        return;
      }
    }
  }

  /// 历史 `/v1/chats` 中带 `agentState.triggeredByGlucoseOverview` 或 `basicInfoQuestion` 时，用 `collected` 或紧随的用户气泡恢复选题态（只读题卡）。
  void _hydrateGlucoseOverviewAnswersFromChatMessages() {
    final List<ChatMessage> list = state.chatMessages;
    for (int i = 0; i < list.length; i++) {
      final ChatMessage m = list[i];
      if (m.role != 'assistant') continue;
      final AgentStateEntity? aNullable = m.agentState;
      if (aNullable == null) continue;
      if (aNullable.triggeredByGlucoseOverview != true &&
          aNullable.basicInfoQuestion != true) {
        continue;
      }
      final AgentStateEntity a = aNullable;
      final List<QuestionEntity> qs = a.questions ?? <QuestionEntity>[];
      if (qs.isEmpty) continue;

      final Map<String, String> qTypeById = <String, String>{};
      for (final QuestionEntity q in qs) {
        final String id = q.id ?? '';
        if (id.isNotEmpty) qTypeById[id] = q.type ?? '';
      }

      final Map<String, dynamic>? coll = a.collected;
      if (coll != null && coll.isNotEmpty) {
        _hydrateAlertAnswersFromCollected(
            Map<String, dynamic>.from(coll), qTypeById);
        continue;
      }

      int u = i + 1;
      int qIdx = 0;
      while (u < list.length && qIdx < qs.length) {
        final ChatMessage um = list[u];
        // 时间条不属于业务回答，恢复题卡答案时需要跳过，避免打断“题卡 -> 用户答案”的相邻关系。
        if (um.role == 'time') {
          u++;
          continue;
        }
        if (um.role != 'user') break;
        _hydrateGlucoseSingleAnswerFromUserBubble(qs[qIdx], um.content.value);
        qIdx++;
        u++;
      }
    }
  }

  void _hydrateGlucoseSingleAnswerFromUserBubble(
      QuestionEntity q, String userText) {
    final String trimmed = userText.trim();
    if (trimmed.isEmpty) return;
    final String t = (q.type ?? 'single_choice').trim();
    if (t == 'single_choice' || t == 'drug_dose_select' || t.isEmpty) {
      String value = trimmed;
      for (final OptionsEntity o in q.options ?? <OptionsEntity>[]) {
        final String lbl = (o.label ?? '').trim();
        if (lbl.isNotEmpty && trimmed == lbl) {
          value = (o.value ?? lbl).trim();
          break;
        }
        final String ov = (o.value ?? '').trim();
        if (ov.isNotEmpty && trimmed == ov) {
          value = ov;
          break;
        }
      }
      _upsertAlertAnswer(<String, dynamic>{
        'id': q.id ?? '',
        'type': t.isEmpty ? 'single_choice' : t,
        'value': value,
      });
      return;
    }
    _upsertAlertAnswer(
        <String, dynamic>{'id': q.id ?? '', 'type': t, 'value': trimmed});
  }

  String _overviewAnswerParamForGlucoseApi(
    QuestionEntity q, {
    bool includeInputBarText = true,
  }) {
    final Map<String, dynamic> p =
        Map<String, dynamic>.from(_buildAlertAnswerPayload(q));
    final String t = q.type ?? '';
    if (t == 'single_choice' || t == 'drug_dose_select') {
      final String input =
          includeInputBarText ? state.questionController.text.trim() : '';
      if (input.isNotEmpty && _isOtherChoiceSelectedForQuestion(q)) {
        return input;
      }
      return p['value']?.toString() ?? '';
    }
    return _buildSopApiAnswerString(
      q,
      includeInputBarText: includeInputBarText,
    ).trim();
  }

  Future<void> _submitGlucoseOverviewQuestionnaireAnswer(
    ChatMessage alertMsg,
    QuestionEntity q, {
    bool includeInputBarText = true,
  }) async {
    final AgentStateEntity? shell = alertMsg.agentState;
    if (shell == null ||
        shell.sopCompleted == true ||
        !_isGlucoseOverviewQuestionnaireAgent(shell)) {
      return;
    }
    final AgentStateEntity agent = shell;
    final String? overviewRoundId = _resolveOverviewRoundId(agent);
    final String sessionId = state.sessionId.value.trim();
    if (overviewRoundId == null || overviewRoundId.isEmpty) {
      ToastUtil.showToast('提交失败，请稍后重试');
      return;
    }
    if (sessionId.isEmpty) {
      ToastUtil.showToast('提交失败，请稍后重试');
      return;
    }

    isSending = true;
    update();
    try {
      _upsertAlertAnswer(_buildAlertAnswerPayload(q));
      if (includeInputBarText) {
        _appendSopUserFileBubbles();
      }
      final String userBubbleText = _buildSopUserBubbleText(
        q,
        includeInputBarText: includeInputBarText,
      ).trim();
      if (userBubbleText.isNotEmpty) {
        addMessageToList(
          ChatMessage(
            role: 'user',
            content: userBubbleText,
            continueQuestions: <String>[],
            isStreaming: false,
          ),
        );
      }

      final String answerParam = _overviewAnswerParamForGlucoseApi(
        q,
        includeInputBarText: includeInputBarText,
      ).trim();
      if ((q.id ?? '').isEmpty || answerParam.isEmpty) {
        ToastUtil.showToast('提交失败，请稍后重试');
        return;
      }

      final GlucoseOverviewAnswerResult? res =
          await HttpRequestManager().postGlucoseOverviewAnswer(
        overviewRoundId: overviewRoundId,
        sessionId: sessionId,
        questionId: q.id ?? '',
        answer: answerParam,
      );

      if (res == null) {
        ToastUtil.showToast('提交失败，请稍后重试');
        return;
      }

      if ((res.overviewRoundId ?? '').trim().isNotEmpty) {
        state.overviewRoundId = res.overviewRoundId;
        agent.overviewRoundId = res.overviewRoundId;
      }

      if (res.businessCode == 409 || res.doneReason == 'new_overview') {
        state.overviewRoundId = null;
        agent.sopCompleted = true;
        agent.status = 'done';
        _dismissGlucoseOverviewQuestionnaire();
        await _loadGlucoseOverviewFromServer(bypassPersistedWindow: true);
        _clearAlertTempInputs();
        state.questionController.clear();
        state.fileUrl.clear();
        syncAlertQuestionnaireState();
        scrollToBottom(force: true);
        return;
      }

      if (res.done) {
        agent.sopCompleted = true;
        agent.status = 'done';
        if (res.collected != null && res.collected!.isNotEmpty) {
          agent.collected = Map<String, dynamic>.from(res.collected!);
        }
        await _handleOverviewAnswerDone(
          res,
          fallbackRoundId: overviewRoundId,
        );
        return;
      }

      final QuestionEntity? nq = res.nextQuestion;
      if (nq != null) {
        // 与告警 SOP 一致：一问一答沿时间轴排列。勿在同一助手气泡内堆叠下一题，否则下一题会出现在
        // 本题用户气泡之上（ListView 中助手行在用户行之前）。
        final List<QuestionEntity> prevQs =
            List<QuestionEntity>.from(agent.questions ?? <QuestionEntity>[]);
        final String qid = q.id ?? '';
        final int answeredIdx = qid.isEmpty
            ? -1
            : prevQs.indexWhere((QuestionEntity x) => (x.id ?? '') == qid);
        if (answeredIdx >= 0) {
          agent.questions = prevQs.sublist(0, answeredIdx + 1);
        } else {
          agent.questions = <QuestionEntity>[q];
        }
        if (agent.questions!.isNotEmpty) {
          agent.firstQuestion = agent.questions!.first;
        }
        final AgentStateEntity nextShell = AgentStateEntity()
          ..triggeredByGlucoseOverview = agent.basicInfoQuestion != true
          ..basicInfoQuestion = agent.basicInfoQuestion == true
          ..triggeredByAlert = false
          ..sopCompleted = false
          ..status = 'ongoing'
          ..questions = <QuestionEntity>[nq]
          ..firstQuestion = nq
          ..question = nq
          ..overviewRoundId = _resolveOverviewRoundId(agent);
        addMessageToList(
          ChatMessage(
            role: 'assistant',
            content: '',
            continueQuestions: <String>[],
            isStreaming: false,
            agentState: nextShell,
          ),
        );
      } else {
        await _loadGlucoseOverviewFromServer(bypassPersistedWindow: true);
      }
      _clearAlertTempInputs();
      if (nq != null) {
        _initAlertTempForQuestion(nq);
      }
      state.questionController.clear();
      state.fileUrl.clear();
      syncAlertQuestionnaireState();
      scrollToBottom(force: true);
    } catch (e) {
      ToastUtil.showToast('提交失败，请稍后重试');
      LogUtil()
          .logE(tag: TAG, msg: '_submitGlucoseOverviewQuestionnaireAnswer: $e');
    } finally {
      isSending = false;
      update();
    }
  }

  /// 关闭进行中的概览补问（不清除已落库的 C1 建议消息）。
  void _dismissGlucoseOverviewQuestionnaire() {
    state.overviewRoundId = null;
    for (final ChatMessage m in state.chatMessages) {
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null || a.overviewAdvice == true) continue;
      final bool isPendingQuestionnaire = a.basicInfoQuestion == true ||
          (_isGlucoseOverviewQuestionnaireAgent(a) &&
              _agentStateHasOverviewQuestions(a));
      if (!isPendingQuestionnaire) continue;
      if (a.sopCompleted == true) continue;
      a.sopCompleted = true;
      a.status = 'done';
    }
    resetAlertQuestionnaireState();
    update();
  }

  Future<void> _handleOverviewAnswerDone(
    GlucoseOverviewAnswerResult res, {
    required String fallbackRoundId,
  }) async {
    _clearAlertTempInputs();
    state.questionController.clear();
    state.fileUrl.clear();
    syncAlertQuestionnaireState();

    final String doneReason = res.doneReason ?? '';
    if (doneReason == 'sop_interrupted') {
      _dismissGlucoseOverviewQuestionnaire();
      scrollToBottom(force: true);
      return;
    }
    if (doneReason == 'expired') {
      _dismissGlucoseOverviewQuestionnaire();
      ToastUtil.showToast('概览已过期，请重新打开');
      scrollToBottom(force: true);
      return;
    }

    final String roundId = ((res.overviewRoundId ?? '').trim().isNotEmpty
            ? (res.overviewRoundId ?? '')
            : fallbackRoundId)
        .trim();

    if (res.adviceRequired && roundId.isNotEmpty) {
      state.overviewRoundId = roundId;
      await _requestOverviewC1Advice(overviewRoundId: roundId);
      return;
    }

    state.overviewRoundId = null;
    scrollToBottom(force: true);
  }

  bool _chatHasOverviewAdviceForRound(String roundId) {
    final String target = roundId.trim();
    if (target.isEmpty) return false;
    for (final ChatMessage m in state.chatMessages) {
      final AgentStateEntity? a = m.agentState;
      if (a?.overviewAdvice != true) continue;
      if ((a?.overviewRoundId ?? '').trim() == target) return true;
    }
    return false;
  }

  bool _hasPendingBasicInfoOverviewQuestion() {
    for (int i = state.chatMessages.length - 1; i >= 0; i--) {
      final ChatMessage m = state.chatMessages[i];
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null || a.overviewAdvice == true) continue;
      if (a.isOverviewExpired) continue;
      if (a.basicInfoQuestion == true && _isOverviewBasicInfoOngoing(a)) {
        return a.sopCompleted != true;
      }
      if (_isGlucoseOverviewQuestionnaireAgent(a) &&
          _agentStateHasOverviewQuestions(a) &&
          a.sopCompleted != true) {
        return true;
      }
    }
    return false;
  }

  /// 历史加载后：补问已结束但同轮次尚无 C1 消息时，续拉 `/v1/glucose/overview/advice`。
  /// 过期关闭的补问不算「答完待出建议」，禁止续拉。
  void _tryResumePendingOverviewAdviceFromHistory() {
    if (isSending || _overviewAdviceInFlight) return;
    if (_hasPendingBasicInfoOverviewQuestion()) return;
    // 与 maybeFetchGlucoseOverviewOnHealthEntry 一致：高低血糖等告警 SOP 进行中不续拉 C1
    if (isAlertQuestionnairePending) {
      final AgentStateEntity? activeAgent = _activeAlertMessage?.agentState;
      final bool glucoseQuestionnaireActive = activeAgent != null &&
          _isGlucoseOverviewQuestionnaireAgent(activeAgent);
      if (!glucoseQuestionnaireActive) {
        LogUtil().logD(
          tag: TAG,
          msg:
              '_tryResumePendingOverviewAdviceFromHistory: 跳过（非血糖类告警问卷进行中）',
        );
        return;
      }
    }

    String roundId = (state.overviewRoundId ?? '').trim();
    if (roundId.isEmpty) {
      for (int i = state.chatMessages.length - 1; i >= 0; i--) {
        final AgentStateEntity? a = state.chatMessages[i].agentState;
        if (a == null) continue;
        final String candidate = (a.overviewRoundId ?? '').trim();
        if (candidate.isEmpty) continue;
        if (a.overviewAdvice == true) return;
        // 过期轮次：只隐藏问题，不进入 advice。
        if (a.doneReason == 'expired' || a.isOverviewExpired) continue;
        if (a.basicInfoQuestion == true ||
            (_isGlucoseOverviewQuestionnaireAgent(a) &&
                _agentStateHasOverviewQuestions(a))) {
          if (a.sopCompleted == true || (a.status ?? '') == 'done') {
            roundId = candidate;
            break;
          }
        }
      }
    } else if (_isOverviewRoundExpiredInChat(roundId)) {
      LogUtil().logD(
        tag: TAG,
        msg:
            '_tryResumePendingOverviewAdviceFromHistory: 跳过（overviewRoundId 已过期） roundId=$roundId',
      );
      return;
    }
    if (roundId.isEmpty) return;
    if (_chatHasOverviewAdviceForRound(roundId)) return;

    unawaited(_requestOverviewC1Advice(overviewRoundId: roundId));
  }

  /// 对话中该 overviewRoundId 对应的概览补问是否已过期。
  bool _isOverviewRoundExpiredInChat(String roundId) {
    final String target = roundId.trim();
    if (target.isEmpty) return false;
    for (int i = state.chatMessages.length - 1; i >= 0; i--) {
      final AgentStateEntity? a = state.chatMessages[i].agentState;
      if (a == null) continue;
      if ((a.overviewRoundId ?? '').trim() != target) continue;
      if (a.overviewAdvice == true) continue;
      return a.doneReason == 'expired' || a.isOverviewExpired;
    }
    return false;
  }

  bool _looksLikeOverviewAdviceProgressLine(String text) {
    final String t = text.trim();
    if (t.isEmpty) return false;
    return t.endsWith('…') ||
        t.endsWith('...') ||
        t.endsWith('。。') ||
        t.contains('正在');
  }

  /// 概览 C1 SSE：进度句 → `message`；正文 → `content`；结束帧读 `full_answer`。
  Stream<Map<String, String>> _mapOverviewAdviceChunksToUi(
    Stream<AiChatStreamChunk> source,
    ChatMessage aiMsg,
  ) async* {
    await for (final AiChatStreamChunk chunk in source) {
      if (chunk.error != null) {
        final String f = _friendlyAiStreamError(chunk.error);
        if (f.isNotEmpty) {
          yield <String, String>{'text': f};
        }
        continue;
      }
      final String answer = chunk.answer;
      final String type = chunk.type;

      if (chunk.done) {
        yield <String, String>{'status': ''};
        final String full = chunk.fullAnswer.trim().isNotEmpty
            ? _sanitizeStreamText(chunk.fullAnswer)
            : _sanitizeStreamText(answer);
        if (full.isNotEmpty) {
          final String existing = aiMsg.content.value;
          if (full.startsWith(existing) && full.length > existing.length) {
            yield* _yieldAnswerAsChunkedTyping(
              full.substring(existing.length),
            );
          } else if (existing.isEmpty) {
            yield* _yieldAnswerAsChunkedTyping(full);
          }
        }
        _applyDoneFrameDisplayFields(aiMsg, chunk);
        continue;
      }

      if (type == 'status' && answer.isNotEmpty) {
        yield <String, String>{'status': _sanitizeStreamText(answer)};
        continue;
      }

      if (answer.isEmpty) continue;

      if (_looksLikeOverviewAdviceProgressLine(answer)) {
        yield <String, String>{'status': _sanitizeStreamText(answer)};
      } else {
        yield <String, String>{'status': ''};
        yield* _yieldAnswerAsChunkedTyping(_sanitizeStreamText(answer));
      }
    }
  }

  Future<void> _requestOverviewC1Advice({
    required String overviewRoundId,
  }) async {
    if (_overviewAdviceInFlight) return;
    final String roundId = overviewRoundId.trim();
    final String sessionId = state.sessionId.value.trim();
    if (roundId.isEmpty || sessionId.isEmpty) {
      ToastUtil.showToast('生成建议失败，请稍后重试');
      return;
    }
    if (!await _ensureNetworkBeforeAiRequest()) return;

    _overviewAdviceInFlight = true;
    final ChatMessage aiMsg = ChatMessage(
      role: 'assistant',
      content: '',
      continueQuestions: <String>[],
      isStreaming: true,
      cancelToken: CancelToken(),
      agentState: AgentStateEntity()
        ..overviewAdvice = true
        ..adviceType = 'overview_c1'
        ..overviewRoundId = roundId,
    );
    aiMsg.message.value = '正在结合您的血糖数据生成分析建议…';
    addMessageToList(aiMsg);
    isSending = true;
    update();
    scrollToBottom(force: true);

    try {
      final Stream<AiChatStreamChunk> source =
          HttpRequestManager().sendGlucoseOverviewAdvice(
        overviewRoundId: roundId,
        sessionId: sessionId,
        cancelToken: aiMsg.cancelToken,
      );
      await _subscribeOverviewAdviceStream(
        _mapOverviewAdviceChunksToUi(source, aiMsg),
        aiMsg,
      );
    } catch (e, st) {
      LogUtil().logE(tag: TAG, msg: '_requestOverviewC1Advice 异常: $e\n$st');
      if (aiMsg.content.value.trim().isEmpty) {
        aiMsg.content.value = '分析建议获取失败，请稍后重试';
      }
      _finalizeStreamEnd(aiMsg);
    } finally {
      _overviewAdviceInFlight = false;
      state.overviewRoundId = null;
      isSending = false;
      update();
      scrollToBottom(force: true);
    }
  }

  Future<void> _subscribeOverviewAdviceStream(
    Stream<Map<String, String>> mapped,
    ChatMessage aiMsg,
  ) async {
    if (currentStreamSub != null && !currentStreamSub!.isPaused) {
      await currentStreamSub!.cancel();
    }
    currentStreamSub = mapped.timeout(streamTimeout,
        onTimeout: (EventSink<Map<String, String>> sink) {
      throw TimeoutException('服务器繁忙');
    }).listen(
      (Map<String, String> chunk) {
        chunk.forEach((String key, String value) {
          if (key == 'status') {
            aiMsg.message.value = value;
          } else if (key == 'text') {
            if (aiMsg.message.value.isNotEmpty) {
              aiMsg.message.value = '';
            }
            _appendStreamingText(aiMsg, value);
          }
        });
        scrollToBottom();
      },
      onDone: () {
        if (aiMsg.content.value.trim().isEmpty) {
          aiMsg.content.value = '暂未生成分析建议，请稍后重试';
        }
        aiMsg.message.value = '';
        _finalizeStreamEnd(aiMsg);
      },
      onError: (Object e, StackTrace stack) {
        LogUtil().logE(tag: TAG, msg: '概览 C1 advice 流接收错误: $e\n$stack');
        _applyAiStreamError(aiMsg, e);
        if (aiMsg.content.value.trim().isEmpty) {
          aiMsg.content.value = '分析建议获取失败，请稍后重试';
        }
        aiMsg.message.value = '';
        _finalizeStreamEnd(aiMsg);
      },
      cancelOnError: true,
    );
    await currentStreamSub!.asFuture();
    state.chatMessages.refresh();
  }

  AiHistoryDialogueEntity? _latestHistoryRecordFromMessages() {
    if (state.chatMessages.isEmpty) return null;
    final ChatMessage last = state.chatMessages.last;
    return AiHistoryDialogueEntity()
      ..sessionId = state.sessionId.value
      ..role = last.role
      ..content = last.content.value
      ..agentState = last.agentState;
  }

  /// `/v1/chats` 最后一条为概览基础信息补问时恢复进行态（对标 SOP 的 `sopQuestion + ongoing`）。
  bool _isOverviewBasicInfoHistoryAgentState(AgentStateEntity a) {
    if (a.basicInfoQuestion == true) return true;
    if ((a.overviewRoundId ?? '').trim().isEmpty) return false;
    if ((a.status ?? '') != 'ongoing') return false;
    if (a.question == null) return false;
    if (a.triggeredByAlert == true || a.sopQuestion == true) return false;
    return true;
  }

  ChatMessage? _findLatestBasicInfoOverviewAssistantMessage({
    String? overviewRoundId,
    String? questionId,
  }) {
    final String roundId = (overviewRoundId ?? '').trim();
    final String qid = (questionId ?? '').trim();
    for (int i = state.chatMessages.length - 1; i >= 0; i--) {
      final ChatMessage m = state.chatMessages[i];
      if (m.role != 'assistant') continue;
      final AgentStateEntity? agent = m.agentState;
      if (agent == null) continue;
      final bool roundMatched =
          roundId.isNotEmpty && (agent.overviewRoundId ?? '').trim() == roundId;
      if (agent.basicInfoQuestion != true && !roundMatched) continue;
      if (qid.isNotEmpty) {
        final String currentQid = agent.question?.id ?? '';
        final bool inQuestions =
            agent.questions?.any((QuestionEntity q) => (q.id ?? '') == qid) ??
                false;
        if (currentQid != qid && !inQuestions) continue;
      }
      return m;
    }
    return null;
  }

  bool _applyLatestOverviewBasicInfoHistory(AiHistoryDialogueEntity record) {
    final AgentStateEntity? agentStateNullable = record.agentState;
    if (agentStateNullable == null) return false;
    final AgentStateEntity historyAgent = agentStateNullable;

    if (!_isOverviewBasicInfoHistoryAgentState(historyAgent)) {
      return false;
    }

    final String status = historyAgent.status ?? '';
    if (historyAgent.sopCompleted == true || status == 'done') {
      state.overviewRoundId = null;
      resetAlertQuestionnaireState();
      update();
      return true;
    }

    if (status != 'ongoing' || historyAgent.question == null) {
      return false;
    }

    final QuestionEntity currentQuestion = historyAgent.question!;
    final String roundId = (historyAgent.overviewRoundId ?? '').trim();
    if (roundId.isNotEmpty) {
      state.overviewRoundId = roundId;
    }

    _clearSopDismissedByQuickEntry();
    _hydrateOverviewQuestionsOnAgentState(historyAgent);

    final Map<String, QuestionEntity> questionById =
        _collectQuestionEntityMapFromMessages();
    final Map<String, String> qTypeById = <String, String>{};
    questionById.forEach((id, q) => qTypeById[id] = q.type ?? '');
    final String currentId = currentQuestion.id ?? '';
    if (currentId.isNotEmpty) {
      questionById[currentId] = currentQuestion;
      qTypeById[currentId] = currentQuestion.type ?? '';
    }

    if (historyAgent.collected != null && historyAgent.collected!.isNotEmpty) {
      alertQuestionAnswers.clear();
      _hydrateAlertAnswersFromCollected(
        Map<String, dynamic>.from(historyAgent.collected!),
        qTypeById,
      );
    }

    final ChatMessage? target = _findLatestBasicInfoOverviewAssistantMessage(
      overviewRoundId: roundId.isEmpty ? null : roundId,
      questionId: currentId.isEmpty ? null : currentId,
    );
    if (target?.agentState != null) {
      final AgentStateEntity chatAgent = target!.agentState!;
      chatAgent.basicInfoQuestion = true;
      chatAgent.sopCompleted = false;
      chatAgent.status = 'ongoing';
      if (roundId.isNotEmpty) {
        chatAgent.overviewRoundId = roundId;
      }
      chatAgent.question ??= currentQuestion;
      _hydrateOverviewQuestionsOnAgentState(chatAgent);
    }

    _finalizeOverviewQuestionnaireRounds(
        activeRoundId: roundId.isEmpty ? null : roundId);
    syncAlertQuestionnaireState();
    update();
    return true;
  }

  void _applyLatestSopHistory(AiHistoryDialogueEntity record) {
    final AgentStateEntity? a = record.agentState;
    if (a == null) {
      _markAllAlertSopCompleted();
      resetAlertQuestionnaireState();
      update();
      return;
    }

    final bool triggeredByAlert = a.triggeredByAlert == true;
    final bool sopQuestion = a.sopQuestion == true;
    final String status = a.status ?? '';
    final bool sopCompleted = a.sopCompleted == true;
    final String sopType = a.sopType ?? '';

    if (triggeredByAlert && sopType.isNotEmpty) {
      _dismissGlucoseOverviewQuestionnaire();
    }

    // 已结束状态：清理进行态。
    final bool treatedAsDone =
        sopCompleted || (sopQuestion && status == 'done');
    if (treatedAsDone) {
      _markAllAlertSopCompleted();
      resetAlertQuestionnaireState();
      update();
      return;
    }

    // 前置：告警 SOP（triggeredByAlert）且无 firstQuestion、无 current question 时拉 /v1/sop/advice（不走进下方 ongoing+无 question 分支）。
    // 若仍带有当前题 question，则交给后续「进行中」逻辑恢复，不在此拉建议。
    if (triggeredByAlert &&
        sopType.isNotEmpty &&
        a.firstQuestion == null &&
        a.question == null) {
      _markAllAlertSopCompleted();
      resetAlertQuestionnaireState();
      update();
      isSending = true;
      unawaited(
        _runSopHealthAdviceForChatsOngoingNoQuestion(
          sopType: sopType,
        ),
      );
      return;
    }

    // 告警入口：使用 firstQuestion 渲染。
    if (triggeredByAlert) {
      _clearSopDismissedByQuickEntry();
      _markAllAlertSopCompleted();
      final ChatMessage? anchor =
          _resolveLatestAlertAnchorBySopType(sopType, alertAt: a.alertAt);
      if (anchor?.agentState != null) {
        anchor!.agentState!.sopCompleted = false;
        // 用历史记录中的 firstQuestion 覆盖当前题目。
        final QuestionEntity? q = a.firstQuestion;
        if (q != null) {
          anchor.agentState!.firstQuestion = q;
          anchor.agentState!.questions = <QuestionEntity>[q];
        }
      }
      syncAlertQuestionnaireState();
      update();
      return;
    }

    // 进行中状态：使用 question + collected 恢复当前题。
    if (sopQuestion && status == 'ongoing') {
      _clearSopDismissedByQuickEntry();
      _markAllAlertSopCompleted();
      final QuestionEntity? current = a.question;
      if (current == null) {
        resetAlertQuestionnaireState();
        update();
        return;
      }
      final List<String> answeredIds =
          List<String>.from(a.answeredIds ?? <String>[]);
      final Map<String, dynamic> collected =
          Map<String, dynamic>.from(a.collected ?? <String, dynamic>{});

      final Map<String, QuestionEntity> questionById =
          _collectQuestionEntityMapFromMessages();
      final Map<String, String> qTypeById = <String, String>{};
      questionById.forEach((id, q) => qTypeById[id] = q.type ?? '');
      if ((current.id ?? '').isNotEmpty) {
        questionById[current.id!] = current;
        qTypeById[current.id!] = current.type ?? '';
      }

      alertQuestionAnswers.clear();
      _hydrateAlertAnswersFromCollected(collected, qTypeById);

      final ChatMessage? anchor =
          _resolveLatestAlertAnchorBySopType(sopType, alertAt: null);
      if (anchor?.agentState == null) {
        final AgentStateEntity shell = AgentStateEntity()
          ..triggeredByAlert = true
          ..sopCompleted = false
          ..sopType = sopType
          ..firstQuestion = current
          ..questions = <QuestionEntity>[current];
        addMessageToList(
          ChatMessage(
            role: 'assistant',
            content: '',
            continueQuestions: <String>[],
            isStreaming: false,
            agentState: shell,
          ),
        );
        final int anchorIndex = state.chatMessages.length - 1;
        _insertRecoveredAnswerBubbles(
          anchorIndex: anchorIndex,
          answeredIds: answeredIds,
          collected: collected,
          questionById: questionById,
        );
      } else {
        final AgentStateEntity ag = anchor!.agentState!;
        ag.sopCompleted = false;
        // 保留告警入口 [6] 上的首题，勿用 current（跟题）覆盖。
        if (ag.questions == null || ag.questions!.isEmpty) {
          if (ag.firstQuestion != null) {
            ag.questions = <QuestionEntity>[ag.firstQuestion!];
          }
        }
        final int anchorIndex = state.chatMessages.indexOf(anchor);
        if (anchorIndex >= 0) {
          _insertRecoveredAnswerBubbles(
            anchorIndex: anchorIndex,
            answeredIds: answeredIds,
            collected: collected,
            questionById: questionById,
          );
        }
        final ChatMessage? ongoingMsg = _resolveOngoingSopQuestionMessage(
          sopType,
          current.id,
          exclude: anchor,
        );
        if (ongoingMsg?.agentState != null) {
          final AgentStateEntity og = ongoingMsg!.agentState!;
          og.triggeredByAlert = true;
          og.sopCompleted = false;
          og.sopType = sopType;
          og.firstQuestion = current;
          og.questions = <QuestionEntity>[current];
        } else {
          // 无独立跟题消息时，在锚点消息上串联已答题 + 当前题。
          final List<QuestionEntity> chain =
              List<QuestionEntity>.from(ag.questions ?? <QuestionEntity>[]);
          if (ag.firstQuestion != null &&
              !chain.any((QuestionEntity q) =>
                  (q.id ?? '') == (ag.firstQuestion!.id ?? ''))) {
            chain.insert(0, ag.firstQuestion!);
          }
          final String currentId = current.id ?? '';
          if (currentId.isNotEmpty &&
              !chain.any((QuestionEntity q) => (q.id ?? '') == currentId)) {
            chain.add(current);
          }
          ag.questions = chain;
          ag.firstQuestion ??= chain.isNotEmpty ? chain.first : null;
        }
      }

      syncAlertQuestionnaireState();
      update();
      return;
    }

    // 其它状态：不阻塞输入。
    _markAllAlertSopCompleted();
    resetAlertQuestionnaireState();
    update();
  }

  ChatMessage? _resolveLatestAlertAnchorBySopType(String sopType,
      {String? alertAt}) {
    for (int i = state.chatMessages.length - 1; i >= 0; i--) {
      final ChatMessage m = state.chatMessages[i];
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null) continue;
      if (a.triggeredByAlert != true) continue;
      if ((a.sopType ?? '') != sopType) continue;
      if (alertAt != null &&
          alertAt.isNotEmpty &&
          (a.alertAt ?? '') != alertAt) {
        continue;
      }
      return m;
    }
    return null;
  }

  /// 历史中 `sopQuestion + ongoing` 的跟题助手消息（非告警入口锚点 [6]）。
  ChatMessage? _resolveOngoingSopQuestionMessage(
    String sopType,
    String? questionId, {
    ChatMessage? exclude,
  }) {
    for (int i = state.chatMessages.length - 1; i >= 0; i--) {
      final ChatMessage m = state.chatMessages[i];
      if (exclude != null && identical(m, exclude)) continue;
      if (m.role != 'assistant') continue;
      final AgentStateEntity? a = m.agentState;
      if (a == null) continue;
      if ((a.sopType ?? '') != sopType) continue;
      final bool ongoing =
          a.sopQuestion == true && (a.status ?? '') == 'ongoing';
      final String qid = a.question?.id ?? '';
      if (!ongoing && a.triggeredByAlert == true) continue;
      if (!ongoing && qid.isEmpty) continue;
      if (questionId != null &&
          questionId.isNotEmpty &&
          qid.isNotEmpty &&
          qid != questionId) {
        continue;
      }
      return m;
    }
    return null;
  }

  Map<String, QuestionEntity> _collectQuestionEntityMapFromMessages() {
    final Map<String, QuestionEntity> out = <String, QuestionEntity>{};
    for (final ChatMessage msg in state.chatMessages) {
      final AgentStateEntity? a = msg.agentState;
      if (a == null) continue;
      for (final QuestionEntity q in a.questions ?? <QuestionEntity>[]) {
        final String id = q.id ?? '';
        if (id.isEmpty) continue;
        out[id] = q;
      }
      final QuestionEntity? fq = a.firstQuestion;
      if (fq != null && (fq.id ?? '').isNotEmpty) {
        out[fq.id!] = fq;
      }
      final QuestionEntity? cq = a.question;
      if (cq != null && (cq.id ?? '').isNotEmpty) {
        out[cq.id!] = cq;
      }
    }
    return out;
  }

  /// 历史会话：合并各条助手消息上的 `collected`，用于只读题卡展示已选项。
  void _hydrateAlertAnswersFromHistoryMessages() {
    final Map<String, QuestionEntity> questionById =
        _collectQuestionEntityMapFromMessages();
    final Map<String, String> qTypeById = <String, String>{};
    questionById.forEach((id, q) => qTypeById[id] = q.type ?? '');
    for (final ChatMessage m in state.chatMessages) {
      final AgentStateEntity? a = m.agentState;
      if (a == null) continue;
      final Map<String, dynamic>? coll = a.collected;
      if (coll == null || coll.isEmpty) continue;
      _hydrateAlertAnswersFromCollected(
        Map<String, dynamic>.from(coll),
        qTypeById,
      );
    }
  }

  void _hydrateAlertAnswersFromCollected(
      Map<String, dynamic> collected, Map<String, String> qTypeById) {
    for (final MapEntry<String, dynamic> e in collected.entries) {
      final String id = e.key;
      final dynamic ans = e.value;
      if (id.isEmpty) continue;
      final String knownType = qTypeById[id] ?? '';
      if (ans is Map) {
        final Map<String, dynamic> m = Map<String, dynamic>.from(ans);
        if (knownType == 'single_choice') {
          final dynamic selections = m['selections'];
          final String value = (selections is List && selections.isNotEmpty)
              ? selections.first?.toString() ?? ''
              : '';
          _upsertAlertAnswer(
              <String, dynamic>{'id': id, 'type': knownType, 'value': value});
          continue;
        }
        if (knownType == 'multi_choice' ||
            knownType == 'multi_choice_with_upload') {
          final List<String> values = (m['selections'] is List)
              ? (m['selections'] as List)
                  .map((v) => v?.toString() ?? '')
                  .where((s) => s.isNotEmpty)
                  .take(1)
                  .toList()
              : <String>[];
          final List<Map<String, String>> files = (m['photos'] is List)
              ? (m['photos'] as List)
                  .map((v) => v?.toString() ?? '')
                  .where((u) => u.isNotEmpty)
                  .map((u) => <String, String>{'url': u, 'name': ''})
                  .toList()
              : <Map<String, String>>[];
          _upsertAlertAnswer(<String, dynamic>{
            'id': id,
            'type': knownType.isNotEmpty ? knownType : 'multi_choice',
            'values': values,
            if (files.isNotEmpty) 'files': files,
          });
          continue;
        }
        if (knownType == 'multi_number_input') {
          final Map<String, String> values = <String, String>{};
          m.forEach((k, v) {
            values[k.toString()] = v?.toString() ?? '';
          });
          _upsertAlertAnswer(
              <String, dynamic>{'id': id, 'type': knownType, 'values': values});
          continue;
        }
        if (knownType == 'photo_upload') {
          final List<Map<String, String>> files = (m['photos'] is List)
              ? (m['photos'] as List)
                  .map((v) => v?.toString() ?? '')
                  .where((u) => u.isNotEmpty)
                  .map((u) => <String, String>{'url': u, 'name': ''})
                  .toList()
              : <Map<String, String>>[];
          _upsertAlertAnswer(<String, dynamic>{
            'id': id,
            'type': knownType,
            'files': files,
            'text': m['text']?.toString() ?? '',
          });
          continue;
        }
        // 按结构推断答案类型
        if (m.containsKey('selections')) {
          final List<String> sels = (m['selections'] is List)
              ? (m['selections'] as List)
                  .map((v) => v?.toString() ?? '')
                  .where((s) => s.isNotEmpty)
                  .toList()
              : <String>[];
          _upsertAlertAnswer(<String, dynamic>{
            'id': id,
            'type': 'single_choice',
            'value': sels.isNotEmpty ? sels.first : ''
          });
        } else if (m.containsKey('photos')) {
          final List<Map<String, String>> files = (m['photos'] is List)
              ? (m['photos'] as List)
                  .map((v) => v?.toString() ?? '')
                  .where((u) => u.isNotEmpty)
                  .map((u) => <String, String>{'url': u, 'name': ''})
                  .toList()
              : <Map<String, String>>[];
          _upsertAlertAnswer(<String, dynamic>{
            'id': id,
            'type': 'photo_upload',
            'files': files,
            'text': m['text']?.toString() ?? '',
          });
        } else {
          final Map<String, String> values = <String, String>{};
          m.forEach((k, v) {
            values[k.toString()] = v?.toString() ?? '';
          });
          _upsertAlertAnswer(<String, dynamic>{
            'id': id,
            'type': 'multi_number_input',
            'values': values
          });
        }
        continue;
      }
      if (ans is List) {
        final List<Map<String, String>> files = ans
            .map((v) => v?.toString() ?? '')
            .where((u) => u.isNotEmpty)
            .map((u) => <String, String>{'url': u, 'name': ''})
            .toList();
        _upsertAlertAnswer(<String, dynamic>{
          'id': id,
          'type': 'photo_upload',
          'files': files
        });
      }
    }
  }

  /// 当前是否为“正在作答”的那条告警题目消息
  bool isActiveAlertMessage(ChatMessage msg) {
    final ChatMessage? active = _activeAlertMessage;
    if (active == null) return false;
    return identical(active, msg);
  }

  bool get _isMedicationNoneSelected {
    for (final Map<String, dynamic> ans in alertQuestionAnswers) {
      if ((ans['id']?.toString() ?? '') == 'medication_type') {
        final dynamic v = ans['values'];
        if (v is List) {
          return v.map((e) => e?.toString() ?? '').contains('none');
        }
        if (v is String) return v == 'none';
      }
    }
    return false;
  }

  List<QuestionEntity> get activeAlertQuestions => (() {
        final AgentStateEntity? ag = _activeAlertMessage?.agentState;
        if (ag == null) return <QuestionEntity>[];
        List<QuestionEntity> base =
            List<QuestionEntity>.from(ag.questions ?? <QuestionEntity>[]);
        if (base.isEmpty && ag.firstQuestion != null) {
          base = <QuestionEntity>[ag.firstQuestion!];
        }
        final List<QuestionEntity> result = List<QuestionEntity>.from(base);
        // 规则：药物题选“无”（none）时，后续“具体用几种药/多少剂量”的题不展示。
        if (_isMedicationNoneSelected) {
          result.removeWhere((q) => (q.id ?? '') == 'medication_dose');
        }
        return result;
      })();

  bool get isAlertQuestionnairePending => activeAlertQuestions.isNotEmpty;

  bool _hasUploadedFilesForAnswer() {
    return state.fileUrl.any((UploadFileEntity f) => (f.url ?? '').isNotEmpty);
  }

  /// 当前题是否已有可提交内容（底栏文字/附件、题卡点选、数字题默认值等）。
  bool _hasAnyAnswerForQuestion(QuestionEntity q) {
    final String inputText = state.questionController.text.trim();
    if (inputText.isNotEmpty) return true;
    if (_hasUploadedFilesForAnswer()) return true;

    final String type = q.type ?? '';
    if (type == 'single_choice' || type == 'drug_dose_select') {
      return (alertSingleChoice ?? '').isNotEmpty;
    }
    if (type == 'multi_choice' || type == 'multi_choice_with_upload') {
      return alertMultiChoices.isNotEmpty;
    }
    if (type == 'multi_number_input') {
      for (final MultiInputsEntity input
          in q.multi_inputs ?? <MultiInputsEntity>[]) {
        final String key = input.key ?? '';
        if (key.isEmpty) continue;
        final String typed = (alertNumberInputs[key] ?? '').trim();
        if (typed.isNotEmpty) continue;
        final String placeholder = (input.placeholder ?? '').trim();
        if (placeholder.isEmpty) return false;
      }
      return true;
    }
    return false;
  }

  /// 将底栏文字匹配到选项 value（与历史回填逻辑一致）。
  String? _matchOptionValueFromText(QuestionEntity q, String trimmed) {
    for (final OptionsEntity o in getDisplayOptionsForQuestion(q)) {
      final String lbl = (o.label ?? '').trim();
      if (lbl.isNotEmpty && trimmed == lbl) {
        return (o.value ?? lbl).trim();
      }
      final String ov = (o.value ?? '').trim();
      if (ov.isNotEmpty && trimmed == ov) {
        return ov;
      }
    }
    return null;
  }

  /// 底栏文字是否与当前题某一选项的 label/value 一致。
  bool _inputTextMatchesQuestionOption(QuestionEntity q, String text) {
    return text.isNotEmpty && _matchOptionValueFromText(q, text) != null;
  }

  /// 提交前：把底栏输入同步到题卡临时作答状态（未点选项时也可提交）。
  /// 若文字已匹配选项，则按点选处理并清空输入框，避免与选项文案重复提交。
  void _syncInputBarToAlertTempState(QuestionEntity q) {
    final String text = state.questionController.text.trim();
    final String type = q.type ?? '';
    if (type == 'single_choice' || type == 'drug_dose_select') {
      if (text.isNotEmpty) {
        if ((alertSingleChoice ?? '').isEmpty) {
          alertSingleChoice = _matchOptionValueFromText(q, text) ?? text;
        }
        if (_inputTextMatchesQuestionOption(q, text)) {
          state.questionController.clear();
        }
      }
      return;
    }
    if (type == 'multi_choice' || type == 'multi_choice_with_upload') {
      if (text.isNotEmpty) {
        if (alertMultiChoices.isEmpty) {
          alertMultiChoices
            ..clear()
            ..add(_matchOptionValueFromText(q, text) ?? text);
        }
        if (_inputTextMatchesQuestionOption(q, text)) {
          state.questionController.clear();
        }
      }
    }
  }

  bool canProceedAlertQuestion(QuestionEntity q) {
    if (_hasUploadingFiles()) return false;
    if (_hasAnyAnswerForQuestion(q)) return true;
    return !(q.required ?? false);
  }

  QuestionEntity? get currentAlertQuestion {
    final List<QuestionEntity> qs = activeAlertQuestions;
    if (qs.isEmpty) return null;
    if (alertQuestionIndex < 0 || alertQuestionIndex >= qs.length) return null;
    return qs[alertQuestionIndex];
  }

  void resetAlertQuestionnaireState() {
    alertQuestionIndex = 0;
    alertQuestionAnswers.clear();
    _clearAlertTempInputs();
  }

  void syncAlertQuestionnaireState() {
    alertQuestionIndex = 0;
    _clearAlertTempInputs();
    final List<QuestionEntity> qs = activeAlertQuestions;
    if (qs.isEmpty) return;
    int idx = 0;
    for (int i = 0; i < qs.length; i++) {
      if (getAlertAnswerForQuestion(qs[i]) != null) {
        idx = i + 1;
      } else {
        break;
      }
    }
    if (idx >= qs.length) idx = qs.length - 1;
    alertQuestionIndex = idx;
    final QuestionEntity? q = currentAlertQuestion;
    if (q != null) {
      _initAlertTempForQuestion(q);
    }
  }

  void _clearAlertTempInputs() {
    alertSingleChoice = null;
    alertMultiChoices.clear();
    alertNumberInputs.clear();
  }

  void _initAlertTempForQuestion(QuestionEntity q) {
    _clearAlertTempInputs();
    if ((q.type ?? '') == 'multi_number_input') {
      final Map<String, dynamic>? existing = getAlertAnswerForQuestion(q);
      final dynamic ev = existing?['values'];
      final Map<String, String> fromAnswer = <String, String>{};
      if (ev is Map) {
        for (final MapEntry<dynamic, dynamic> e in ev.entries) {
          fromAnswer[e.key.toString()] = e.value?.toString() ?? '';
        }
      }
      for (final MultiInputsEntity input
          in q.multi_inputs ?? <MultiInputsEntity>[]) {
        final String key = input.key ?? '';
        if (key.isEmpty) continue;
        String v = (fromAnswer[key] ?? '').trim();
        if (v.isEmpty) {
          v = defaultNumberStringForInput(input);
        }
        alertNumberInputs[key] = v;
      }
    }
  }

  /// 身高/体重数字题默认值。
  String defaultNumberStringForInput(MultiInputsEntity input) {
    if (isHeightNumberInput(input)) return '172';
    if (isWeightNumberInput(input)) return '65';
    return (input.placeholder ?? '').trim();
  }

  bool isHeightNumberInput(MultiInputsEntity input) {
    final String k = (input.key ?? '').toLowerCase();
    final String l = input.label ?? '';
    return k.contains('height') || k == 'h' || l.contains('身高');
  }

  bool isWeightNumberInput(MultiInputsEntity input) {
    final String k = (input.key ?? '').toLowerCase();
    final String l = input.label ?? '';
    return k.contains('weight') || k == 'w' || l.contains('体重');
  }

  int minNumForInput(MultiInputsEntity input) {
    if (isHeightNumberInput(input)) return 1;
    if (isWeightNumberInput(input)) return 1;
    return 1;
  }

  int maxNumForInput(MultiInputsEntity input) {
    if (isHeightNumberInput(input)) return 250;
    if (isWeightNumberInput(input)) return 500;
    return 99999;
  }

  int intFromAlertNumberString(
      String raw, MultiInputsEntity input, int fallback) {
    final String s = raw.trim();
    if (s.isEmpty) return fallback;
    final int? i = int.tryParse(s.split('.').first);
    return i ?? fallback;
  }

  bool _hasUploadingFiles() {
    for (final UploadFileEntity f in state.fileUrl) {
      if (f.status == 1 || (f.url ?? '').isEmpty) return true;
    }
    return false;
  }

  void _requestFocusBottomInput() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      state.questionFocusNode.requestFocus();
    });
  }

  /// 已选“其他”且底栏未填补充说明。
  bool _otherChoiceNeedsBottomText(QuestionEntity q) {
    if (state.questionController.text.trim().isNotEmpty) return false;
    final String qType = q.type ?? '';
    if (qType == 'single_choice' || qType == 'drug_dose_select') {
      final String selected = alertSingleChoice ?? '';
      return selected.isNotEmpty && _isOtherChoiceForQuestion(q, selected);
    }
    if (qType == 'multi_choice' || qType == 'multi_choice_with_upload') {
      if (alertMultiChoices.isEmpty) return false;
      return _isOtherChoiceForQuestion(q, alertMultiChoices.first);
    }
    return false;
  }

  void _focusBottomInputIfOtherNeedsDetail(QuestionEntity q) {
    if (_otherChoiceNeedsBottomText(q)) {
      _requestFocusBottomInput();
    }
  }

  Map<String, dynamic> _buildAlertAnswerPayload(QuestionEntity q) {
    final String qType = q.type ?? '';
    final Map<String, dynamic> payload = <String, dynamic>{
      'id': q.id ?? '',
      'type': qType,
    };
    if (qType == 'single_choice' || qType == 'drug_dose_select') {
      payload['value'] = alertSingleChoice ?? '';
    } else if (qType == 'multi_choice' || qType == 'multi_choice_with_upload') {
      payload['values'] = alertMultiChoices.isNotEmpty
          ? <String>[alertMultiChoices.first]
          : <String>[];
      if (qType == 'multi_choice_with_upload') {
        payload['files'] = state.fileUrl
            .where((e) => (e.url ?? '').isNotEmpty)
            .map((e) =>
                <String, String>{'url': e.url ?? '', 'name': e.name ?? ''})
            .toList();
      }
    } else if (qType == 'multi_number_input') {
      final Map<String, String> values = <String, String>{};
      // placeholder 视作“未填写时的默认值”
      for (final MultiInputsEntity input
          in q.multi_inputs ?? <MultiInputsEntity>[]) {
        final String key = input.key ?? '';
        if (key.isEmpty) continue;
        final String typed = (alertNumberInputs[key] ?? '').trim();
        if (typed.isNotEmpty) {
          values[key] = typed;
          continue;
        }
        final String placeholder = (input.placeholder ?? '').trim();
        if (placeholder.isNotEmpty) {
          values[key] = placeholder;
        }
      }
      payload['values'] = values;
    } else if (qType == 'photo_upload') {
      payload['files'] = state.fileUrl
          .where((e) => (e.url ?? '').isNotEmpty)
          .map(
              (e) => <String, String>{'url': e.url ?? '', 'name': e.name ?? ''})
          .toList();
      payload['text'] = state.questionController.text.trim();
    } else if (qType == 'voice_input') {
      payload['text'] = state.questionController.text.trim();
    } else {
      final String text = state.questionController.text.trim();
      if (text.isNotEmpty) {
        payload['text'] = text;
      }
      final List<Map<String, String>> files = state.fileUrl
          .where((e) => (e.url ?? '').isNotEmpty)
          .map(
              (e) => <String, String>{'url': e.url ?? '', 'name': e.name ?? ''})
          .toList();
      if (files.isNotEmpty) {
        payload['files'] = files;
      }
    }
    return payload;
  }

  /// 修改已答单选题并提交。
  Future<void> onAlertSingleChoiceSelectedForAnswered(
      QuestionEntity q, String value, int questionIndex) async {
    final String qType = q.type ?? 'single_choice';
    alertQuestionIndex = questionIndex;
    _clearAlertTempInputs();
    alertSingleChoice = value;
    _upsertAlertAnswer(<String, dynamic>{
      'id': q.id ?? '',
      'type': qType,
      'value': value,
    });
    if (_isOtherChoiceForQuestion(q, value)) {
      update();
      _requestFocusBottomInput();
      return;
    }
    await _submitSopAnswerFromOptionChip(questionIndexOverride: questionIndex);
  }

  /// 修改已答多选题并提交。
  Future<void> onAlertMultiChoiceToggleForAnswered(
      QuestionEntity q, String value, int questionIndex) async {
    alertQuestionIndex = questionIndex;
    final String qType = q.type ?? '';

    final List<OptionsEntity> opts = q.options ?? <OptionsEntity>[];
    final String noneValue =
        (opts.where((o) => (o.value ?? '').toLowerCase() == 'none').isNotEmpty)
            ? (opts
                    .firstWhere((o) => (o.value ?? '').toLowerCase() == 'none')
                    .value ??
                'none')
            : '';

    final bool hasNone = noneValue.isNotEmpty;

    final String nextValue = value;
    final bool isNoneTap = hasNone && nextValue.toLowerCase() == 'none';

    // 含「其他」：点选项即提交（单选式选中）
    if (_questionHasOtherOption(q) &&
        (qType == 'multi_choice' || qType == 'multi_choice_with_upload')) {
      if (isNoneTap) {
        alertMultiChoices
          ..clear()
          ..add(noneValue);
      } else {
        alertMultiChoices
          ..clear()
          ..add(nextValue);
      }
      update();
      _upsertAlertAnswer(_buildAlertAnswerPayload(q));
      _syncAlertAnswersToInput();
      if (_isOtherChoiceForQuestion(q, nextValue)) {
        _requestFocusBottomInput();
        return;
      }
      await _submitSopAnswerFromOptionChip(
          questionIndexOverride: questionIndex);
      return;
    }

    final Set<String> selected = getAlertMultiAnswerValues(q);
    final Set<String> prevSelected = Set<String>.from(selected);

    if (isNoneTap) {
      selected
        ..clear()
        ..add(noneValue);
    } else {
      if (selected.contains(nextValue) && selected.length <= 1) return;
      if (hasNone) {
        selected.remove(noneValue);
      }
      if (selected.contains(nextValue)) {
        selected.remove(nextValue);
      } else {
        selected.add(nextValue);
      }
    }

    // 项目无多选题：统一按单选处理，只保留一个值。
    if (selected.isNotEmpty) {
      final String single = selected.first;
      selected
        ..clear()
        ..add(single);
    }

    final Map<String, dynamic> payload = <String, dynamic>{
      'id': q.id ?? '',
      'type': qType,
      'values': selected.toList(),
    };
    _upsertAlertAnswer(payload);
    _syncAlertAnswersToInput();
    update();

    final bool selectionChanged = selected.length != prevSelected.length ||
        !prevSelected.containsAll(selected);
    if (qType == 'multi_choice_with_upload' && selectionChanged) {
      final List<QuestionEntity> qs = activeAlertQuestions;
      final int startIndex = qs.indexWhere((e) => (e.id ?? '') == (q.id ?? ''));
      if (startIndex >= 0) {
        alertQuestionIndex = startIndex;

        final Set<String> keepIds = qs
            .take(startIndex + 1)
            .map((e) => e.id ?? '')
            .where((id) => id.isNotEmpty)
            .toSet();
        alertQuestionAnswers.removeWhere((a) {
          final String id = a['id']?.toString() ?? '';
          return id.isNotEmpty && !keepIds.contains(id);
        });

        _clearAlertTempInputs();
        alertMultiChoices
          ..clear()
          ..addAll(selected);

        update();
        scrollToBottom(force: true);

        if (hasNone && selected.contains(noneValue)) {
          await _submitSopAnswerFromOptionChip(
              questionIndexOverride: questionIndex);
        }
      }
    }
  }

  /// 修改已答多数字段答案并提交。
  /// 未填写时用 placeholder 作为默认值。
  void onAlertNumberInputChangedForAnswered(
      QuestionEntity q, String key, String value) {
    final String qType = q.type ?? 'multi_number_input';

    final Map<String, dynamic>? existing = getAlertAnswerForQuestion(q);
    final dynamic existingValues = existing?['values'];

    final Map<String, String> values = <String, String>{};
    if (existingValues is Map) {
      for (final MapEntry<dynamic, dynamic> e in existingValues.entries) {
        if (e.key == null) continue;
        values[e.key.toString()] = (e.value?.toString() ?? '');
      }
    }

    final String placeholder = (q.multi_inputs ?? <MultiInputsEntity>[])
            .firstWhere((i) => (i.key ?? '') == key,
                orElse: () => MultiInputsEntity())
            .placeholder
            ?.trim() ??
        '';

    final String typed = value.trim();
    final String stored = typed.isNotEmpty ? typed : placeholder;
    if (stored.isEmpty) {
      values.remove(key);
    } else {
      values[key] = stored;
    }

    _upsertAlertAnswer(<String, dynamic>{
      'id': q.id ?? '',
      'type': qType,
      'values': values,
    });
    _syncAlertAnswersToInput();
    update();
  }

  void _upsertAlertAnswer(Map<String, dynamic> answer) {
    final String id = answer['id']?.toString() ?? '';
    final int idx =
        alertQuestionAnswers.indexWhere((e) => e['id']?.toString() == id);
    if (idx == -1) {
      alertQuestionAnswers.add(answer);
    } else {
      alertQuestionAnswers[idx] = answer;
    }
  }

  Map<String, dynamic>? getAlertAnswerForQuestion(QuestionEntity q) {
    final String id = q.id ?? '';
    if (id.isEmpty) return null;
    for (final Map<String, dynamic> a in alertQuestionAnswers) {
      if ((a['id']?.toString() ?? '') == id) return a;
    }
    return null;
  }

  String getAlertSingleAnswerValue(QuestionEntity q) {
    final Map<String, dynamic>? a = getAlertAnswerForQuestion(q);
    return a?['value']?.toString() ?? '';
  }

  Set<String> getAlertMultiAnswerValues(QuestionEntity q) {
    final Map<String, dynamic>? a = getAlertAnswerForQuestion(q);
    final dynamic v = a?['values'];
    if (v is List) {
      final List<String> values =
          v.map((e) => e?.toString() ?? '').where((s) => s.isNotEmpty).toList();
      if (values.isEmpty) return <String>{};
      return <String>{values.first};
    }
    return <String>{};
  }

  String getAlertNumberAnswerValue(QuestionEntity q, String key) {
    final Map<String, dynamic>? a = getAlertAnswerForQuestion(q);
    final dynamic v = a?['values'];
    if (v is Map) {
      return v[key]?.toString() ?? '';
    }
    return '';
  }

  String getAlertAnswerSummaryByQuestionId(String questionId) {
    if (questionId.isEmpty) return '';
    final Map<String, dynamic>? a = alertQuestionAnswers
        .cast<Map<String, dynamic>?>()
        .firstWhere((e) => (e?['id']?.toString() ?? '') == questionId,
            orElse: () => null);
    if (a == null) return '';
    final dynamic v = a['value'];
    if (v != null && v.toString().isNotEmpty) return v.toString();
    final dynamic vs = a['values'];
    if (vs is List && vs.isNotEmpty) {
      return vs
          .map((e) => e?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .join('、');
    }
    if (vs is Map && vs.isNotEmpty) {
      return vs.entries.map((e) => '${e.key}:${e.value}').join('，');
    }
    final dynamic fs = a['files'];
    if (fs is List && fs.isNotEmpty) {
      final List<String> names = <String>[];
      for (final dynamic f in fs) {
        if (f is Map) {
          final String name = f['name']?.toString() ?? '';
          final String url = f['url']?.toString() ?? '';
          if (name.isNotEmpty) {
            names.add(name);
          } else if (url.isNotEmpty) {
            names.add(url);
          }
        } else if (f != null) {
          names.add(f.toString());
        }
      }
      if (names.isNotEmpty) return names.join('、');
      return '已上传附件';
    }
    return '';
  }

  Future<void> onAlertSingleChoiceSelected(
      QuestionEntity q, String value) async {
    alertSingleChoice = value;
    _upsertAlertAnswer(_buildAlertAnswerPayload(q));
    _syncAlertAnswersToInput();
    update();
    if (_isOtherChoiceForQuestion(q, value)) {
      if (state.isVoiceMode.value) {
        state.isVoiceMode.value = false;
      }
      _requestFocusBottomInput();
      return;
    }
    await _submitSopAnswerFromOptionChip();
  }

  Future<void> onAlertMultiChoiceToggle(QuestionEntity q, String value) async {
    final String qType = q.type ?? '';

    final bool hasNoneOption = (q.options ?? <OptionsEntity>[])
        .any((o) => (o.value ?? '').toLowerCase() == 'none');
    final String noneValue = (q.options ?? <OptionsEntity>[])
            .firstWhere(
              (o) => (o.value ?? '').toLowerCase() == 'none',
              orElse: () => OptionsEntity()..value = 'none',
            )
            .value ??
        'none';

    final bool isNoneTap = hasNoneOption && value.toLowerCase() == 'none';

    // 选中“其他”时先唤起输入框填写。
    if (_questionHasOtherOption(q) &&
        (qType == 'multi_choice' || qType == 'multi_choice_with_upload')) {
      if (isNoneTap) {
        alertMultiChoices
          ..clear()
          ..add(noneValue);
      } else {
        alertMultiChoices
          ..clear()
          ..add(value);
      }
      update();
      _upsertAlertAnswer(_buildAlertAnswerPayload(q));
      _syncAlertAnswersToInput();
      if (_isOtherChoiceForQuestion(q, value)) {
        if (state.isVoiceMode.value) {
          state.isVoiceMode.value = false;
        }
        _requestFocusBottomInput();
        return;
      }
      await _submitSopAnswerFromOptionChip();
      return;
    }

    // multi_choice_with_upload：如果选了“无”，直接只保留 noneValue。
    if (isNoneTap) {
      alertMultiChoices
        ..clear()
        ..add(noneValue);
      update();
    } else {
      // 项目无多选题：按单选处理。
      if (hasNoneOption) {
        // 选择具体药物时，取消“无”
        alertMultiChoices.remove(noneValue);
      }
      alertMultiChoices
        ..clear()
        ..add(value);
      update();
    }

    // 选择“无”后：无需点击“继续”，自动提交下一题
    if (qType == 'multi_choice_with_upload' &&
        hasNoneOption &&
        alertMultiChoices.contains(noneValue)) {
      await _submitSopAnswerFromOptionChip();
      return;
    }
    _upsertAlertAnswer(_buildAlertAnswerPayload(q));
    _syncAlertAnswersToInput();
  }

  void onAlertNumberInputChanged(String key, String value) {
    alertNumberInputs[key] = value;
    final QuestionEntity? q = currentAlertQuestion;
    if (q != null && (q.type ?? '') == 'multi_number_input') {
      _upsertAlertAnswer(_buildAlertAnswerPayload(q));
      _syncAlertAnswersToInput();
    }
    update();
  }

  /// 标尺滑动中只缓存当前值，不触发页面重建；提交前会用这份最新值组装答案。
  void cacheAlertNumberInput(String key, String value) {
    alertNumberInputs[key] = value;
  }

  Future<void> onAlertQuestionNextOrSubmit() async {
    await _submitSopAnswerForCurrentQuestion();
  }

  String _buildAlertQuestionsNaturalLanguage() {
    final Map<String, Map<String, dynamic>> answersById =
        <String, Map<String, dynamic>>{};
    for (final Map<String, dynamic> a in alertQuestionAnswers) {
      final String id = a['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      answersById[id] = a;
    }

    final List<QuestionEntity> qs = activeAlertQuestions;
    final List<String> segments = <String>[];
    for (final QuestionEntity q in qs) {
      if (!answersById.containsKey(q.id ?? '')) continue;
      final String answerText = _buildAnswerTextForQuestion(q, answersById);
      if (answerText.isEmpty) continue;
      segments.add(answerText);
    }

    // 发送给后端的自然语言摘要
    final String joined = segments.join('，');
    return joined;
  }

  void _syncAlertAnswersToInput() {
    final AgentStateEntity? a = _activeAlertMessage?.agentState;
    if (a != null &&
        ((a.triggeredByAlert == true) ||
            (a.triggeredByGlucoseOverview == true) ||
            (a.basicInfoQuestion == true)) &&
        a.sopCompleted == false) {
      // 逐题接口提交
      return;
    }
    final String draft = _buildAlertQuestionsNaturalLanguage();
    state.questionController.text = draft;
    state.questionController.selection = TextSelection.fromPosition(
      TextPosition(offset: state.questionController.text.length),
    );
    update();
  }

  bool _questionHasOtherOption(QuestionEntity q) {
    for (final OptionsEntity o in getDisplayOptionsForQuestion(q)) {
      final String v = (o.value ?? '').toLowerCase();
      final String lbl = o.label ?? '';
      if (v == 'other' ||
          v == 'others' ||
          lbl.contains('其他') ||
          lbl.contains('其它')) {
        return true;
      }
    }
    return false;
  }

  bool _isOtherChoiceForQuestion(QuestionEntity q, String value) {
    final String target = value.toLowerCase().trim();
    if (target.isEmpty) return false;
    for (final OptionsEntity o in getDisplayOptionsForQuestion(q)) {
      final String ov = (o.value ?? '').toLowerCase().trim();
      if (ov != target) continue;
      final String lbl = o.label ?? '';
      if (ov == 'other' ||
          ov == 'others' ||
          lbl.contains('其他') ||
          lbl.contains('其它')) {
        return true;
      }
      return false;
    }
    return false;
  }

  /// 当前题是否已点选「其他/其它」项。
  bool _isOtherChoiceSelectedForQuestion(QuestionEntity q) {
    final String qType = q.type ?? '';
    if (qType == 'single_choice' || qType == 'drug_dose_select') {
      final String v = alertSingleChoice ?? '';
      return v.isNotEmpty && _isOtherChoiceForQuestion(q, v);
    }
    if (qType == 'multi_choice' || qType == 'multi_choice_with_upload') {
      if (alertMultiChoices.isEmpty) return false;
      return _isOtherChoiceForQuestion(q, alertMultiChoices.first);
    }
    return false;
  }

  /// 底部输入栏始终展示。
  bool get sopBlocksFreeformInput => false;

  static bool _optionListsEqual(
    List<OptionsEntity> a,
    List<OptionsEntity> b,
  ) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if ((a[i].value ?? '') != (b[i].value ?? '')) return false;
    }
    return true;
  }

  /// 是否按剂量题 2×2（4 个选项）布局；药名列表等仍走默认三列。
  bool usesDoseOptionGridLayout(
    QuestionEntity q,
    List<OptionsEntity> displayOptions,
  ) {
    final String type = (q.type ?? '').trim();
    final String id = (q.id ?? '').trim();
    final List<OptionsEntity> root = q.options ?? <OptionsEntity>[];
    final Map<String, List<OptionsEntity>> map =
        q.dose_options_map ?? <String, List<OptionsEntity>>{};

    if (type == 'drug_dose_select') {
      if (map.isNotEmpty) {
        for (final List<OptionsEntity> doseList in map.values) {
          if (_optionListsEqual(doseList, displayOptions)) {
            return true;
          }
        }
        if (_optionListsEqual(root, displayOptions)) {
          return false;
        }
      } else {
        return true;
      }
    }

    if (id == 'medication_dose') {
      return true;
    }

    if (map.isNotEmpty) {
      for (final List<OptionsEntity> doseList in map.values) {
        if (_optionListsEqual(doseList, displayOptions)) {
          return true;
        }
      }
    }

    final String qText = (q.question ?? '').trim();
    if (displayOptions.length == 4 &&
        (qText.contains('剂量') || qText.contains('用药剂量'))) {
      return true;
    }

    return false;
  }

  List<OptionsEntity> getDisplayOptionsForQuestion(QuestionEntity q) {
    final List<OptionsEntity> rootOptions = q.options ?? <OptionsEntity>[];
    if ((q.type ?? '') != 'drug_dose_select') {
      return rootOptions;
    }
    final Map<String, List<OptionsEntity>> map =
        q.dose_options_map ?? <String, List<OptionsEntity>>{};
    if (map.isEmpty) {
      return rootOptions;
    }
    final String sourceId = q.source_question_id ?? '';
    if (sourceId.isEmpty) {
      return rootOptions;
    }
    final Map<String, dynamic>? sourceAnswer = alertQuestionAnswers
        .cast<Map<String, dynamic>?>()
        .firstWhere((e) => (e?['id']?.toString() ?? '') == sourceId,
            orElse: () => null);
    String selectedDrug = sourceAnswer?['value']?.toString() ?? '';
    if (selectedDrug.isEmpty) {
      final dynamic vs = sourceAnswer?['values'];
      if (vs is List && vs.isNotEmpty) {
        selectedDrug = vs.first?.toString() ?? '';
      }
    }
    // 上游未选药名时仍展示题干自带的 options；有映射时再切换为分药选项
    if (sourceAnswer == null || selectedDrug.isEmpty) {
      return rootOptions;
    }
    final List<OptionsEntity> mapped = map[selectedDrug] ?? <OptionsEntity>[];
    if (mapped.isNotEmpty) {
      return mapped;
    }
    return rootOptions;
  }

  Future<String?> _readAiUserId() async {
    final patient = await DBUtil().getSinglePatient();
    return patient?.aiUserId;
  }

  /// 点选展示文案；[includeInputBarText] 为 false 时仅展示题卡点选（点选项提交，丢弃底栏草稿）。
  String _composedSopAnswerTextForDisplay(
    QuestionEntity q, {
    bool includeInputBarText = true,
  }) {
    final Map<String, Map<String, dynamic>> answersById =
        <String, Map<String, dynamic>>{};
    for (final Map<String, dynamic> a in alertQuestionAnswers) {
      final String id = a['id']?.toString() ?? '';
      if (id.isNotEmpty) {
        answersById[id] = a;
      }
    }
    final String selectionPart =
        _buildAnswerTextForQuestion(q, answersById).trim();
    final String typed =
        includeInputBarText ? state.questionController.text.trim() : '';
    if (selectionPart.isEmpty) {
      return typed;
    }
    if (typed.isEmpty) {
      return selectionPart;
    }
    // 「其他/其它」+ 补充说明：只展示输入框内容，不带选项文案。
    if (_isOtherChoiceSelectedForQuestion(q)) {
      return typed;
    }
    if (_inputTextMatchesQuestionOption(q, typed) || typed == selectionPart) {
      return selectionPart;
    }
    return '$selectionPart $typed';
  }

  /// SOP 提交 `answer` 的拼接规则；点选项提交时 [includeInputBarText] 为 false。
  String _buildSopApiAnswerString(
    QuestionEntity q, {
    bool includeInputBarText = true,
  }) {
    final String qType = q.type ?? '';
    final Map<String, Map<String, dynamic>> answersById =
        <String, Map<String, dynamic>>{};
    for (final Map<String, dynamic> a in alertQuestionAnswers) {
      final String id = a['id']?.toString() ?? '';
      if (id.isNotEmpty) {
        answersById[id] = a;
      }
    }

    final String inputText =
        includeInputBarText ? state.questionController.text.trim() : '';

    String partSelection = '';
    String partInput = '';
    if (qType == 'multi_number_input') {
      final String nums = _buildAnswerTextForQuestion(q, answersById).trim();
      if (nums.isNotEmpty && inputText.isNotEmpty) {
        partInput = '$nums $inputText';
      } else {
        partInput = nums.isNotEmpty ? nums : inputText;
      }
    } else if (qType == 'photo_upload') {
      partInput = inputText;
    } else {
      partSelection = _buildAnswerTextForQuestion(q, answersById).trim();
      partInput = inputText;
      if (partInput.isNotEmpty && _isOtherChoiceSelectedForQuestion(q)) {
        partSelection = '';
      } else if (partInput.isNotEmpty &&
          partSelection.isNotEmpty &&
          (_inputTextMatchesQuestionOption(q, partInput) ||
              partInput == partSelection)) {
        partInput = '';
      }
    }

    final String partUrls = includeInputBarText
        ? state.fileUrl
            .map((e) => e.url ?? '')
            .where((u) => u.isNotEmpty)
            .join('\n---\n')
        : '';

    final List<String> segments = <String>[];
    if (partSelection.isNotEmpty) {
      segments.add(partSelection);
    }
    if (partInput.isNotEmpty) {
      segments.add(partInput);
    }
    if (partUrls.isNotEmpty) {
      segments.add(partUrls);
    }
    return segments.join('\n---\n');
  }

  Future<void> submitSopAnswerFromInputBar() async {
    if (isSending) return;
    final QuestionEntity? q = currentAlertQuestion;
    if (q == null) return;
    _syncInputBarToAlertTempState(q);
    if (!canProceedAlertQuestion(q)) {
      ToastUtil.showToast('请输入或选择答案');
      _focusBottomInputIfOtherNeedsDetail(q);
      return;
    }
    await _submitSopAnswerForCurrentQuestion();
  }

  /// 本题提交成功后展示在用户气泡中的文案（可读摘要；接口 `answer` 见 [_buildSopApiAnswerString]）
  String _buildSopUserBubbleText(
    QuestionEntity q, {
    bool includeInputBarText = true,
  }) {
    return _composedSopAnswerTextForDisplay(
      q,
      includeInputBarText: includeInputBarText,
    ).trim();
  }

  /// 题卡点选项提交：丢弃底栏未发送草稿，仅提交点选内容。
  Future<void> _submitSopAnswerFromOptionChip({int? questionIndexOverride}) {
    return _submitSopAnswerForCurrentQuestion(
      questionIndexOverride: questionIndexOverride,
      submitFromOptionChip: true,
    );
  }

  void _appendSopUserFileBubbles() {
    final List<UploadFileEntity> files = state.fileUrl
        .where((e) => (e.url ?? '').isNotEmpty)
        .toList(growable: false);
    _appendUserFileMessages(files);
  }

  void _appendUserFileMessages(List<UploadFileEntity> files) {
    if (files.isEmpty) return;
    final List<UploadFileEntity> imageFiles = files.where((file) {
      final String url = (file.url ?? '').trim();
      final String type = (file.type ?? '').toLowerCase();
      return url.isNotEmpty && type == 'image';
    }).toList(growable: false);
    if (imageFiles.isNotEmpty) {
      final List<String> imageUrls = imageFiles
          .map((file) => (file.url ?? '').trim())
          .where((url) => url.isNotEmpty)
          .toList(growable: false);
      addMessageToList(
        ChatMessage(
          role: 'user',
          content:
              imageUrls.length > 1 ? jsonEncode(imageUrls) : imageUrls.first,
          continueQuestions: <String>[],
          isStreaming: false,
          docName:
              imageFiles.length == 1 ? (imageFiles.first.name ?? '') : null,
        ),
      );
    }
    final List<UploadFileEntity> nonImageFiles = files.where((file) {
      final String url = (file.url ?? '').trim();
      final String type = (file.type ?? '').toLowerCase();
      return url.isNotEmpty && type != 'image';
    }).toList(growable: false);
    for (final UploadFileEntity file in nonImageFiles) {
      addMessageToList(
        ChatMessage(
          role: 'user',
          content: file.url ?? '',
          continueQuestions: <String>[],
          isStreaming: false,
          docName: file.name ?? '',
        ),
      );
    }
  }

  Future<void> _submitSopAnswerForCurrentQuestion({
    int? questionIndexOverride,
    bool submitFromOptionChip = false,
  }) async {
    if (!await ensureAiReadyForRequest()) return;
    if (questionIndexOverride != null) {
      alertQuestionIndex = questionIndexOverride;
    }
    final QuestionEntity? q = currentAlertQuestion;
    if (q == null) return;
    final bool includeInputBarText = !submitFromOptionChip;
    if (submitFromOptionChip) {
      state.questionController.clear();
      update();
    } else {
      _syncInputBarToAlertTempState(q);
    }
    if (!canProceedAlertQuestion(q)) {
      _focusBottomInputIfOtherNeedsDetail(q);
      return;
    }
    final ChatMessage? alertMsg = _activeAlertMessage;
    final AgentStateEntity? agent = alertMsg?.agentState;
    if (agent == null) return;

    if (_hasUploadingFiles()) {
      return;
    }

    if (agent.triggeredByGlucoseOverview == true ||
        agent.basicInfoQuestion == true) {
      await _submitGlucoseOverviewQuestionnaireAnswer(
        alertMsg!,
        q,
        includeInputBarText: includeInputBarText,
      );
      return;
    }

    final String? userId = await _readAiUserId();
    if (userId == null || userId.isEmpty) {
      return;
    }

    final String sopType = agent.sopType ?? '';
    if (sopType.isEmpty) {
      return;
    }

    isSending = true;
    update();
    ChatMessage? loadingAssistantMsg;
    bool keepAssistantQuestionMessage = false;
    try {
      _upsertAlertAnswer(_buildAlertAnswerPayload(q));
      if (includeInputBarText) {
        _appendSopUserFileBubbles();
      }
      final String userBubbleText = _buildSopUserBubbleText(
        q,
        includeInputBarText: includeInputBarText,
      ).trim();
      if (userBubbleText.isNotEmpty) {
        addMessageToList(
          ChatMessage(
            role: 'user',
            content: userBubbleText,
            continueQuestions: <String>[],
            isStreaming: false,
          ),
        );
      }
      // 占位消息保留告警 agentState。
      loadingAssistantMsg = ChatMessage(
        role: 'assistant',
        content: '',
        continueQuestions: <String>[],
        isStreaming: true,
        cancelToken: CancelToken(),
        agentState: agent.copyWith(
          firstQuestion: q,
          questions: <QuestionEntity>[q],
          alertAt: null,
          stats: null,
          glucosePoints: <GlucosePointsEntity>[],
          analysis: null,
          sopCompleted: false,
        ),
      );
      addMessageToList(loadingAssistantMsg);

      final SopSessionAnswerResult? data =
          await HttpRequestManager().submitSopSessionAnswer(
        sessionId: state.sessionId.value,
        sopType: sopType,
        questionId: q.id ?? '',
        questionText: q.question ?? '',
        answer: _buildSopApiAnswerString(
          q,
          includeInputBarText: includeInputBarText,
        ),
      );
      if (data == null) {
        ToastUtil.showToast('提交失败，请稍后重试');
        return;
      }
      if (data.isOngoing) {
        final QuestionEntity? next = data.nextQuestion;
        if (next != null) {
          // 复用加载气泡为下一题。
          final AgentStateEntity nextAgentState = agent.copyWith(
            firstQuestion: next,
            questions: <QuestionEntity>[next],
            // 后续题不展示告警概览。
            alertAt: null,
            stats: null,
            glucosePoints: <GlucosePointsEntity>[],
            analysis: null,
            sopCompleted: false,
          );
          loadingAssistantMsg.agentState = nextAgentState;
          loadingAssistantMsg.content.value = '';
          loadingAssistantMsg.isStreaming.value = false;
          keepAssistantQuestionMessage = true;
        }
        alertQuestionIndex = 0;
        // 清空当前题临时输入状态。
        _clearAlertTempInputs();
        final QuestionEntity? nxt = currentAlertQuestion;
        if (nxt != null) {
          _initAlertTempForQuestion(nxt);
        }
        state.questionController.clear();
        state.fileUrl.clear();
        scrollToBottom(force: true);
      } else if (data.isDone) {
        final String doneReason = data.doneReason;
        final Map<String, dynamic> collected = data.collected;
        LogUtil().logD(
            tag: TAG,
            msg:
                'SOP done: sopType=$sopType, doneReason=$doneReason, collected.keys=${collected.keys.toList()}');

        _markAllAlertSopCompleted();
        _removeChatMessageEverywhere(loadingAssistantMsg);
        loadingAssistantMsg = null;
        resetAlertQuestionnaireState();
        state.fileUrl.clear();
        state.questionController.clear();
        update();
        scrollToBottom(force: true);

        LogUtil().logD(
            tag: TAG,
            msg:
                'SOP done 清理完毕, isAlertQuestionnairePending=$isAlertQuestionnairePending, activeAlertMsg=${_activeAlertMessage?.agentState?.sopType}');

        Future<bool> handleSopCompleteResult(
            SopCompleteResult? completeData) async {
          if (completeData == null) {
            LogUtil().logE(
                tag: TAG, msg: 'SOP done: sop/complete 未成功，取消后续 /v1/chat');
            ToastUtil.showToast('同步问卷结果失败，请稍后下拉刷新或重试');
            return false;
          }
          final SopThanksMessage? thanks = completeData.thanksMessage;
          if (thanks == null) {
            return true;
          }
          if (thanks.hidden ||
              thanks.content.trim().isEmpty ||
              _isSameAsLastAssistantMessage(thanks.content)) {
            return true;
          }
          addMessageToList(
            ChatMessage(
              role: thanks.role,
              content: thanks.content,
              continueQuestions: <String>[],
              isStreaming: false,
              agentState: thanks.agentState,
              isTemporaryThanksMessage: true,
            ),
          );
          scrollToBottom(force: true);
          return true;
        }

        final SopCompleteResult? sopCompleteData =
            await HttpRequestManager().sopComplete(
          sopType: sopType,
          sessionId: state.sessionId.value,
          collected: collected,
        );
        final bool completeOk = await handleSopCompleteResult(sopCompleteData);
        if (!completeOk) {
          return;
        }
        await Future.delayed(const Duration(milliseconds: 500));
        await _requestSopHealthAdvice(
          collected: collected,
          sopType: sopType,
          doneReason: doneReason,
        );
        LogUtil().logD(
            tag: TAG,
            msg:
                'SOP done: 健康建议请求结束, isAlertQuestionnairePending=$isAlertQuestionnairePending');
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'SOP 提交异常: $e');
      ToastUtil.showToast('提交失败，请稍后重试');
    } finally {
      if (loadingAssistantMsg != null && !keepAssistantQuestionMessage) {
        _removeChatMessageEverywhere(loadingAssistantMsg);
      }
      LogUtil().logD(
          tag: TAG,
          msg:
              '_submitSopAnswer finally: 设置 isSending=false, isAlertPending=$isAlertQuestionnairePending');
      isSending = false;
      update();
    }
  }

  /// chunk 中 error 字段的提示文案。
  String _friendlyAiStreamError(dynamic error) {
    if (error == null) return '';
    if (error is String) {
      return error.trim().isEmpty ? '' : '服务异常，请稍后重试';
    }
    if (error is Map) {
      final Map<dynamic, dynamic> m = error;
      if (m['error'] != null) {
        return _friendlyAiStreamError(m['error']);
      }
      final String msg = (m['message'] ?? m['msg'])?.toString() ?? '';
      if (msg.contains('System message must be at the beginning')) {
        return '对话上下文异常，请新开会话或联系客服。';
      }
      if (msg.isNotEmpty) {
        return '服务暂不可用，请稍后重试。';
      }
    }
    return '';
  }

  void _applyDeviceVideosFromChunk(
    ChatMessage aiMsg,
    AiChatStreamChunk chunk,
  ) {
    if (chunk.deviceVideos.isEmpty) return;
    aiMsg.deviceVideos.assignAll(chunk.deviceVideos);
  }

  /// 把 SSE done 帧中的展示字段（推荐问题 + 设备视频）统一应用到消息上。
  /// 用于普通对话、SOP 健康建议、概览建议等所有走 SSE 的 done 分支，避免重复代码。
  void _applyDoneFrameDisplayFields(
    ChatMessage aiMsg,
    AiChatStreamChunk chunk,
  ) {
    aiMsg.continueQuestions.assignAll(
      chunk.suggestedQuestions
          .map((String item) => _sanitizeStreamText(item))
          .toList(),
    );
    _applyDeviceVideosFromChunk(aiMsg, chunk);
  }

  /// answer 异常文本的替换文案。
  String? _friendlyTextIfModelErrorPayload(String text) {
    final String t = text.trim();
    if (t.isEmpty) return null;
    if (t.contains('System message must be at the beginning')) {
      return '对话上下文异常，请新开会话或联系客服。';
    }
    if (t.startsWith('[Error:') &&
        (t.contains('BadRequestError') || t.contains('Error code:'))) {
      return '服务暂不可用，请稍后重试。';
    }
    return null;
  }

  /// 将已解析的 SSE chunk 映射为 UI 用的 `status` / `text` 事件。
  Stream<Map<String, String>> _mapAiSseChunksToUi(
    Stream<AiChatStreamChunk> source,
    ChatMessage aiMsg,
  ) async* {
    await for (final AiChatStreamChunk chunk in source) {
      if (chunk.error != null) {
        final String f = _friendlyAiStreamError(chunk.error);
        if (f.isNotEmpty) {
          yield <String, String>{'text': f};
        }
        continue;
      }
      final String answer = chunk.answer;
      final String type = chunk.type;

      if (type == 'status' && answer.isNotEmpty) {
        yield <String, String>{'status': answer};
      }

      if (chunk.done) {
        if (type == 'text' && answer.isNotEmpty) {
          final String? ferr = _friendlyTextIfModelErrorPayload(answer);
          if (ferr != null) {
            yield <String, String>{'text': ferr};
          } else if (aiMsg.content.value.trim().isEmpty) {
            yield* _yieldAnswerAsChunkedTyping(answer);
          }
        }
        _applyDoneFrameDisplayFields(aiMsg, chunk);
        continue;
      }

      _applyDeviceVideosFromChunk(aiMsg, chunk);

      if (answer.isNotEmpty && type != 'finish' && type != 'status') {
        final String? ferr = _friendlyTextIfModelErrorPayload(answer);
        if (ferr != null) {
          yield <String, String>{'text': ferr};
        } else {
          yield* _yieldAnswerAsChunkedTyping(answer);
        }
      }
    }
  }

  /// 由 [_applyLatestSopHistory] 前置条件触发：告警（triggeredByAlert）且无 [AgentStateEntity.firstQuestion] 且无 [AgentStateEntity.question] 时拉取（collected 空、无 sop/complete）。
  Future<void> _runSopHealthAdviceForChatsOngoingNoQuestion({
    required String sopType,
  }) async {
    try {
      await _requestSopHealthAdvice(
        collected: <String, dynamic>{},
        sopType: sopType,
        doneReason: 'completed',
      );
    } catch (e, st) {
      LogUtil().logE(
        tag: TAG,
        msg: 'SOP /v1/chats 告警无题: 健康建议流异常: $e\n$st',
      );
    } finally {
      isSending = false;
      update();
    }
  }

  /// SOP 结束后请求健康建议。
  Future<void> _subscribeSopAdviceStream(
    Stream<Map<String, String>> mapped,
    ChatMessage aiMsg,
  ) async {
    if (currentStreamSub != null && !currentStreamSub!.isPaused) {
      await currentStreamSub!.cancel();
    }
    currentStreamSub = mapped.timeout(streamTimeout,
        onTimeout: (EventSink<Map<String, String>> sink) {
      throw TimeoutException('服务器繁忙');
    }).listen(
      (Map<String, String> chunk) {
        chunk.forEach((String key, String value) {
          if (key == 'status') {
            aiMsg.message.value = value;
          } else if (key == 'text') {
            _appendStreamingText(aiMsg, value);
          }
        });
        scrollToBottom();
      },
      onDone: () {
        if (aiMsg.content.value.trim().isEmpty) {
          aiMsg.content.value = '暂未生成健康建议内容，请稍后重试；若多次出现请联系客服。';
        }
        // SOP 健康建议走 _appendStreamingText，不经通用打字队列；直接收尾并隐藏 thanks。
        _finalizeStreamEnd(aiMsg);
      },
      onError: (Object e, StackTrace stack) {
        LogUtil().logE(tag: TAG, msg: 'SOP 健康建议流接收错误: $e\n$stack');
        _applyAiStreamError(aiMsg, e);
        if (aiMsg.content.value.trim().isEmpty) {
          aiMsg.content.value = '健康建议获取失败，请稍后重试';
        }
        _finalizeStreamEnd(aiMsg);
      },
      cancelOnError: true,
    );
    await currentStreamSub!.asFuture();
    _removeTemporaryThanksMessages();
    state.chatMessages.refresh();
  }

  Future<void> _requestSopHealthAdvice({
    required Map<String, dynamic> collected,
    required String sopType,
    String doneReason = 'completed',
  }) async {
    if (!await _ensureNetworkBeforeAiRequest()) return;
    final ChatMessage aiMsg = ChatMessage(
      role: 'assistant',
      content: '',
      continueQuestions: <String>[],
      isStreaming: true,
      cancelToken: CancelToken(),
    );
    addMessageToList(aiMsg);
    final List<Map<String, String>> files = <Map<String, String>>[];
    for (final MapEntry<String, dynamic> entry in collected.entries) {
      final String val = entry.value?.toString() ?? '';
      if (val.startsWith('http')) {
        final String name = val.split('/').last;
        files.add(<String, String>{'url': val, 'type': 'image', 'name': name});
      }
    }
    final Map<String, dynamic> params = <String, dynamic>{
      'sessionId': state.sessionId.value,
      'collected': collected,
      'sopType': sopType,
    };
    LogUtil().logD(
        tag: TAG,
        msg:
            '_requestSopHealthAdvice: 发起 /v1/chat, params.keys=${params.keys.toList()}, files.length=${files.length}');
    try {
      await _subscribeSopAdviceStream(
        _mapAiSseChunksToUi(
          HttpRequestManager().sendMessage(true, params, aiMsg.cancelToken),
          aiMsg,
        ),
        aiMsg,
      );
      LogUtil().logD(
          tag: TAG,
          msg:
              '_requestSopHealthAdvice: 流结束, content.length=${aiMsg.content.value.length}');
    } catch (e) {
      if (e is DioException && e.response != null) {
        LogUtil().logE(
          tag: TAG,
          msg:
              'SOP 健康建议 /v1/chat 失败 HTTP ${e.response?.statusCode}: ${e.response?.data}',
        );
      } else {
        LogUtil().logE(tag: TAG, msg: 'SOP 健康建议 /v1/chat 异常: $e');
      }
      _applyAiStreamError(aiMsg, e);
      if (aiMsg.content.value.trim().isEmpty) {
        aiMsg.content.value = '健康建议获取失败，请稍后重试';
      }
      _finalizeStreamEnd(aiMsg);
    } finally {
      currentStreamSub = null;
    }
  }

  /// 旧入口：转发到逐题提交。
  Future<void> submitAlertQuestionsAsJson() async {
    if (isAlertQuestionnairePending) {
      await _submitSopAnswerForCurrentQuestion();
    }
  }

  bool _hasStreamingMessage() {
    for (final ChatMessage m in state.chatMessages) {
      if (m.isStreaming.value) return true;
    }
    return false;
  }

  /// 收起键盘 / 失焦时调用：取消残留贴底 jumpTo，不改变 [_chatFollowBottom]（仍由滚动位置决定）。
  void onInputDismissed() {
    _scrollBottomToken++;
    _viewportPinToken++;
    _scrollToBottomScheduled = false;
  }

  bool onChatListUserScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification.metrics.pixels <= 48.w &&
        state.historyHasMoreBefore &&
        !state.historyLoadingOlder.value &&
        state.rawChatMessages.isNotEmpty) {
      unawaited(loadOlderHistoryDialogue());
    }
    if (notification is ScrollUpdateNotification) {
      final double delta = notification.scrollDelta ?? 0;
      // 用户主动往历史方向拖动时，立即暂停流式自动贴底；否则底部 80px 阈值内会继续 jumpTo 抢手势。
      if (notification.dragDetails != null && delta < -0.5) {
        _pauseChatFollowBottom();
        return false;
      }
      _syncChatFollowBottomFromPosition(notification.metrics);
    } else if (notification is ScrollEndNotification) {
      _syncChatFollowBottomFromPosition(notification.metrics);
    }
    return false;
  }

  void _onChatScrollChanged() {
    final ScrollController c = state.chatScrollController;
    if (!c.hasClients) return;
    final ScrollPosition pos = c.position;
    final double pixels = pos.pixels;
    if (_lastChatScrollPixels != null &&
        pixels < _lastChatScrollPixels! - 0.5 &&
        pos.isScrollingNotifier.value) {
      _lastChatScrollPixels = pixels;
      _pauseChatFollowBottom();
      return;
    }
    _lastChatScrollPixels = pos.pixels;
    _syncChatFollowBottomFromPosition(pos);
  }

  @override
  void onInit() {
    super.onInit();
    state.chatScrollController.addListener(_onChatScrollChanged);
    asrManager = VolcASRManager();
    _initNetworkListener();
    unawaited(refreshMainLoginState());
    initPage();
    initEventBus();
  }

  void _initNetworkListener() {
    _connectivity = Connectivity();
    unawaited(_bootstrapNetworkUnavailableFlag());
    _connectivitySubscription =
        _connectivity.onConnectivityChanged.listen(_onConnectivityChanged);
  }

  Future<void> _bootstrapNetworkUnavailableFlag() async {
    _networkWasUnavailable = !await _hasUsableNetwork();
    _networkListenerBootstrapped = true;
  }

  bool _connectivityResultsHaveNetwork(List<ConnectivityResult> results) {
    if (results.isEmpty) return false;
    return !results
        .every((ConnectivityResult r) => r == ConnectivityResult.none);
  }

  void _onConnectivityChanged(List<ConnectivityResult> result) {
    if (!_networkListenerBootstrapped) return;
    final bool hasNetwork = _connectivityResultsHaveNetwork(result);
    if (!hasNetwork) {
      _networkWasUnavailable = true;
      LogUtil().logD(tag: TAG, msg: '对话页网络断开');
      return;
    }
    if (_networkWasUnavailable) {
      _networkWasUnavailable = false;
      LogUtil().logD(tag: TAG, msg: '对话页网络恢复，重新加载会话数据');
      unawaited(_reloadPageDataOnNetworkRestored());
      if (state.isVoiceMode.value) {
        unawaited(warmUpAsrWebSocketIfNeeded());
      }
    }
  }

  /// 网络从不可用恢复后，与首次进入一致：会话 ID + 历史消息 + SOP/概览等。
  Future<void> _reloadPageDataOnNetworkRestored() async {
    if (!await ensureAiLogin() || _reloadingAfterNetworkRestore) return;
    _reloadingAfterNetworkRestore = true;
    try {
      if (currentStreamSub != null) {
        await currentStreamSub!.cancel();
        currentStreamSub = null;
      }
      isSending = false;
      for (final ChatMessage chatMessage in state.chatMessages) {
        final CancelToken? token = chatMessage.cancelToken;
        if (token != null && !token.isCancelled) {
          token.cancel('Network restored reload');
        }
      }
      await initPage();
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '网络恢复后重新加载失败: $e');
    } finally {
      _reloadingAfterNetworkRestore = false;
    }
  }

  @override
  Future<void> onClose() async {
    _forceFinishGeneralStreamingBuffer();
    state.chatScrollController.removeListener(_onChatScrollChanged);
    await _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    unInitEventBus();
    // 释放资源
    try {
      if (currentStreamSub != null) {
        await currentStreamSub!.cancel();
        currentStreamSub = null;
      }
      asrManager.destroyASR();
      state.chatMessages.clear();
      state.rawChatMessages.clear();
      state.historyHasMoreBefore = true;
      state.historyBeforeCreateTime = null;
      state.historyBeforeId = null;
      state.fileUrl.clear();
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '释放资源失败，原因：$e');
    }
    if (state.fileUrl.isNotEmpty) {
      for (var uploadFile in state.fileUrl) {
        if (!(uploadFile.cancelToken?.isCancelled ?? true)) {
          uploadFile.cancelToken?.cancel();
        }
      }
    }
    super.onClose();
  }

  void initEventBus() {
    EventBus().on(EventBusName.SEND_SOP_MESSAGE, _sendSopMessage);
    EventBus().on(EventBusName.LOGIN_REFRESH_ASSISTANT, _refreshView);
    EventBus().on(EventBusName.REFRESH_LOGIN_INFO, _onMainLoginInfoChanged);
    EventBus().on(EventBusName.REFRESH_GLU_LOGININFO, _onCgmChanged);
    EventBus().on(EventBusName.REFRESH_GLU_CGMINFO, _onCgmChanged);
    EventBus().on(EventBusName.EAGLENOS_CGM_FINISH, _onCgmChanged);
    EventBus().on(EventBusName.SENSOR_STATUS, _onCgmChanged);
    EventBus().on(EventBusName.NFC_SCAN_AI_ANALYZE, _onNfcScanAiAnalyze);
  }

  void unInitEventBus() {
    EventBus().off(EventBusName.SEND_SOP_MESSAGE, _sendSopMessage);
    EventBus().off(EventBusName.LOGIN_REFRESH_ASSISTANT, _refreshView);
    EventBus().off(EventBusName.REFRESH_LOGIN_INFO, _onMainLoginInfoChanged);
    EventBus().off(EventBusName.REFRESH_GLU_LOGININFO, _onCgmChanged);
    EventBus().off(EventBusName.REFRESH_GLU_CGMINFO, _onCgmChanged);
    EventBus().off(EventBusName.EAGLENOS_CGM_FINISH, _onCgmChanged);
    EventBus().off(EventBusName.SENSOR_STATUS, _onCgmChanged);
    EventBus().off(EventBusName.NFC_SCAN_AI_ANALYZE, _onNfcScanAiAnalyze);
  }

  /// CGM 绑定/解绑/结束佩戴后，刷新趋势图断线间隔并重绘。
  Future<void> _onCgmChanged([dynamic arg]) async {
    await syncChartGap();
  }

  Future<void> _sendSopMessage(sopArg) async {
    final String sopType = _sopTypeFromEventArg(sopArg);
    LogUtil().logD(
      tag: TAG,
      msg:
          '_sendSopMessage: received, sopArg=$sopArg, sopType=$sopType, isSending=$isSending, inFlight=$_sopNotificationRefreshInFlight, chatMessages=${state.chatMessages.length}, rawMessages=${state.rawChatMessages.length}',
    );
    if (!await ensureAiLogin()) {
      LogUtil().logD(
        tag: TAG,
        msg: '_sendSopMessage: skip, no AI token after ensure',
      );
      return;
    }
    _pendingSopNotificationType = sopType;
    _hasPendingSopNotificationRefresh = true;
    if (_sopNotificationRefreshInFlight) {
      LogUtil().logD(
        tag: TAG,
        msg:
            '_sendSopMessage: queued while refresh in flight, pendingSopType=$_pendingSopNotificationType',
      );
      return;
    }
    _sopNotificationRefreshInFlight = true;
    try {
      while (_hasPendingSopNotificationRefresh) {
        final String targetSopType = _pendingSopNotificationType ?? '';
        _hasPendingSopNotificationRefresh = false;
        _pendingSopNotificationType = null;
        LogUtil().logD(
          tag: TAG,
          msg:
              '_sendSopMessage: start refresh cycle, targetSopType=$targetSopType',
        );
        await _refreshHistoryForSopNotification(targetSopType);
      }
    } finally {
      _sopNotificationRefreshInFlight = false;
      LogUtil().logD(
        tag: TAG,
        msg:
            '_sendSopMessage: refresh finished, chatMessages=${state.chatMessages.length}, rawMessages=${state.rawChatMessages.length}',
      );
    }
  }

  String _sopTypeFromEventArg(dynamic sopArg) {
    if (sopArg is String) return sopArg.trim();
    if (sopArg is List && sopArg.isNotEmpty) {
      return sopArg.first?.toString().trim() ?? '';
    }
    return '';
  }

  Future<void> _refreshHistoryForSopNotification(String sopType) async {
    final bool canRefresh = await _waitForSopNotificationRefreshWindow();
    if (!canRefresh) {
      LogUtil().logD(
        tag: TAG,
        msg: '_sendSopMessage: refresh history while still sending',
      );
    }
    _dismissGlucoseOverviewQuestionnaire();
    _clearSopDismissedByQuickEntry();
    for (int i = 0; i < _sopNotificationHistoryMaxAttempts; i++) {
      await _syncDialogueSessionForSopNotification();
      LogUtil().logD(
        tag: TAG,
        msg:
            '_refreshHistoryForSopNotification: attempt=${i + 1}/$_sopNotificationHistoryMaxAttempts, sopType=$sopType, sessionId=${state.sessionId.value}, before chatMessages=${state.chatMessages.length}, rawMessages=${state.rawChatMessages.length}',
      );
      await getHistoryDialogue(
        receiveNotification: true,
        forceScrollToBottom: true,
        replaceOnNotification: true,
      );
      final bool matched = _hasActivePendingSopFromNotification(sopType);
      LogUtil().logD(
        tag: TAG,
        msg:
            '_refreshHistoryForSopNotification: attempt=${i + 1} done, matched=$matched, isSending=$isSending, chatMessages=${state.chatMessages.length}, rawMessages=${state.rawChatMessages.length}, activeSop=${_activeAlertMessage?.agentState?.sopType}, activeCompleted=${_activeAlertMessage?.agentState?.sopCompleted}',
      );
      if (matched) {
        return;
      }
      if (i < _sopNotificationHistoryMaxAttempts - 1) {
        await Future.delayed(_sopNotificationHistoryRetryDelay);
      }
    }
  }

  Future<void> _syncDialogueSessionForSopNotification() async {
    final String before = state.sessionId.value.trim();
    try {
      await getDialogueList();
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'SOP notification sync session failed: $e');
      return;
    }
    final String after = state.sessionId.value.trim();
    if (after.isEmpty || before == after) return;

    LogUtil().logD(
      tag: TAG,
      msg:
          'SOP notification switched session, before=$before, after=$after, clear old chat messages',
    );
    state.chatMessages.clear();
    state.rawChatMessages.clear();
    state.historyHasMoreBefore = true;
    state.historyBeforeCreateTime = null;
    state.historyBeforeId = null;
    resetAlertQuestionnaireState();
    state.overviewRoundId = null;
    _chatFollowBottom = true;
    update();
  }

  Future<bool> _waitForSopNotificationRefreshWindow() async {
    for (int i = 0; i < _sopNotificationWaitSendingMaxTicks; i++) {
      if (!isSending) {
        if (i > 0) {
          LogUtil().logD(
            tag: TAG,
            msg:
                '_waitForSopNotificationRefreshWindow: sending released after ${i * _sopNotificationWaitSendingDelay.inMilliseconds}ms',
          );
        }
        return true;
      }
      await Future.delayed(_sopNotificationWaitSendingDelay);
    }
    LogUtil().logD(
      tag: TAG,
      msg:
          '_waitForSopNotificationRefreshWindow: timeout, still sending after ${_sopNotificationWaitSendingMaxTicks * _sopNotificationWaitSendingDelay.inMilliseconds}ms',
    );
    return !isSending;
  }

  bool _isPendingSopNotificationMatch(
      AgentStateEntity a, String targetSopType) {
    if (a.sopCompleted == true) return false;
    if (targetSopType.isNotEmpty && (a.sopType ?? '') != targetSopType) {
      return false;
    }
    if (a.triggeredByAlert == true) return true;
    return a.sopQuestion == true && (a.status ?? '') == 'ongoing';
  }

  bool _hasActivePendingSopFromNotification(String sopType) {
    final ChatMessage? active = _activeAlertMessage;
    final AgentStateEntity? activeAgent = active?.agentState;
    if (activeAgent != null &&
        _isPendingSopNotificationMatch(activeAgent, sopType)) {
      LogUtil().logD(
        tag: TAG,
        msg:
            '_hasActivePendingSopFromNotification: matched active sop, target=$sopType, sopType=${activeAgent.sopType}, alertAt=${activeAgent.alertAt}, questionId=${activeAgent.question?.id ?? activeAgent.firstQuestion?.id}',
      );
      return true;
    }

    LogUtil().logD(
      tag: TAG,
      msg:
          '_hasActivePendingSopFromNotification: no active match, target=$sopType, activeSop=${activeAgent?.sopType}, chatMessages=${state.chatMessages.length}',
    );
    return false;
  }

  //登录/退出登录 刷新界面
  Future<void> _refreshView(arg) async {
    state.aiToken = await LocalStorage.get(LocalStorageKey.AI_TOKEN_KEY) ?? '';
    _aiTokenHydrated = true;
    await refreshMainLoginState();
    String action = arg;
    if (action == EventArgs.LOGIN_ARG) {
      initPage();
    } else if (action == EventArgs.LOGOUT_ARG) {
      _aiTokenHydrated = false;
      _hydrateAiTokenFuture = null;
      mainLoggedIn.value = false;
      for (var uploadFile in state.fileUrl) {
        if (!(uploadFile.cancelToken?.isCancelled ?? true)) {
          uploadFile.cancelToken?.cancel();
        }
      }
      for (var chatMessage in state.chatMessages) {
        if (chatMessage.cancelToken != null &&
            !(chatMessage.cancelToken?.isCancelled ?? true)) {
          chatMessage.cancelToken?.cancel();
        }
      }
      state.chatMessages.clear();
      state.rawChatMessages.clear();
      state.historyHasMoreBefore = true;
      state.historyBeforeCreateTime = null;
      state.historyBeforeId = null;
      state.fileUrl.clear();
      state.questionController.clear();
      state.questionFocusNode.unfocus();
      state.glucoseOverviewLoading.value = false;
      state.overviewRoundId = null;
      await _clearPersistedGlucoseOverviewFetch();
      await _clearPersistedNfcScanOverviewFetch();
      _endEntryChat();
      _clearSopDismissedByQuickEntry();
      chatType = _defaultChat;
      update();
    }
  }

  // 初始化页面
  Future<void> initPage() async {
    try {
      // 设置页面正在初始化
      state.isPageIniting.value = true;
      await hydrateAiTokenFromStorage();
      await syncChartGap();
      String isVoiceMode =
          await LocalStorage.get(LocalStorageKey.IS_VOICEMODE) ?? 'false';
      state.isVoiceMode.value = isVoiceMode == 'true';
      if (await ensureAiLogin()) {
        await getDialogueList();
        await getHistoryDialogue(receiveNotification: true);
      }
      if (state.isVoiceMode.value) {
        // 进页不主动申请麦克风；已授权则静默准备，未授权等用户长按开录再弹说明+系统框
        unawaited(asrManager.prepareMicSession());
        unawaited(warmUpAsrWebSocketIfNeeded());
      }
    } catch (e) {
      await _toastPageLoadFailure(e);
      LogUtil().logE(tag: TAG, msg: '初始化页面失败，原因：$e');
    } finally {
      state.isPageIniting.value = false;
      update();
    }
  }

  /// 从本地患者 CGM 信息同步 [AiAssistantState.chartGapMin]；变化时触发重绘。
  Future<void> syncChartGap() async {
    final patient = await DBUtil().getSinglePatient();
    final int next = GlucoseAlertLineChart.maxGapMin(patient);
    if (next == state.chartGapMin) return;
    state.chartGapMin = next;
    update();
  }

  /// 页面/历史加载失败：无网或网络类异常用 [AiAssistantState.networkUnavailableToast]。
  Future<void> _toastPageLoadFailure(
    Object e, {
    String defaultMessage = '页面初始化失败',
  }) async {
    final bool noNetwork = !await _hasUsableNetwork();
    if (noNetwork || _isNetworkRelatedError(e)) {
      ToastUtil.showToast(state.networkUnavailableToast);
    } else {
      ToastUtil.showToast(defaultMessage);
    }
  }

  // 获取猜你想问的数据
  Future<void> getGuessQuestion() async {
    try {
      List<String> questionArray =
          await HttpRequestManager().getGuessQuestionData();
      state.guessAskRotating.value = false;
      state.guessQuestion.assignAll(questionArray);
      update();
    } catch (e) {
      state.guessAskRotating.value = false;
      ToastUtil.showToast('获取猜你想问数据失败');
      LogUtil().logE(tag: TAG, msg: '获取猜你想问数据失败，原因：$e');
    }
  }

  // 创建会话
  Future<void> createDialogue() async {
    try {
      Map<String, String> params = {};
      params['name'] = '小e助手';
      String sessionId = await HttpRequestManager().createDialogue(params);
      print('会话ID：$sessionId');
      state.sessionId.value = sessionId;
      LocalStorage.save(LocalStorageKey.AI_SESSION_ID, sessionId);
    } catch (e) {
      ToastUtil.showToast('请先登录');
      LogUtil().logE(tag: TAG, msg: '初始化会话环境失败，原因：$e');
    }
  }

  //获取对话列表
  Future<void> getDialogueList() async {
    Completer completer = Completer();
    String sessionId = await HttpRequestManager().getDialogueList();
    completer.complete();
    print('会话ID：$sessionId');
    if (sessionId.isNotEmpty) {
      state.sessionId.value = sessionId;
      LocalStorage.save(LocalStorageKey.AI_SESSION_ID, sessionId);
      state.hasDialogue.value = true;
    } else {
      state.hasDialogue.value = false;
    }
    return completer.future;
  }

  /// 从后台回前台：轻量合并拉对话历史（不强制贴底）。发送中则跳过。
  Future<void> trySoftRefreshHistoryForResumeSop() async {
    if (!await ensureAiLogin()) {
      LogUtil().logD(
        tag: TAG,
        msg: 'trySoftRefreshHistoryForResumeSop: skip, no AI login',
      );
      return;
    }
    if (isSending || _sopNotificationRefreshInFlight) {
      LogUtil().logD(
        tag: TAG,
        msg:
            'trySoftRefreshHistoryForResumeSop: skip busy isSending=$isSending inFlight=$_sopNotificationRefreshInFlight',
      );
      return;
    }
    await getHistoryDialogue(receiveNotification: true);
  }

  // 获取对话历史
  Future getHistoryDialogue({
    bool receiveNotification = false,
    bool forceScrollToBottom = false,
    bool replaceOnNotification = false,
  }) async {
    final Stopwatch historyStopwatch = Stopwatch()..start();
    final String historyMode =
        receiveNotification ? 'notification' : 'page_entry';
    logChatImagePerformance('event=history_start mode=$historyMode');
    try {
      final bool shouldKeepHistoryPosition =
          receiveNotification && !forceScrollToBottom && !_chatFollowBottom;
      final Map<String, String> params = <String, String>{
        'sessionId': state.sessionId.value,
        'pageSize': _historyPageSize.toString(),
      };
      AiHistoryDialoguePageEntity? historyPage =
          await HttpRequestManager().getHistoryDialoguePage(params);
      final List<AiHistoryDialogueEntity>? historyDialogueList =
          historyPage?.items;
      logChatImagePerformance(
        'event=history_response mode=$historyMode '
        'elapsedMs=${historyStopwatch.elapsedMilliseconds} '
        'records=${historyDialogueList?.length ?? 0}',
      );
      final AiHistoryDialogueEntity? latestHistoryRecord =
          (historyDialogueList != null && historyDialogueList.isNotEmpty)
              ? historyDialogueList.last
              : null;
      if (historyDialogueList != null && historyDialogueList.isNotEmpty) {
        alertQuestionAnswers.clear();
        final List<ChatMessage> historyRaw =
            _convertHistoryRecordsToRawMessages(historyDialogueList);
        if (receiveNotification &&
            !replaceOnNotification &&
            state.rawChatMessages.isNotEmpty) {
          final List<ChatMessage> mergedRaw = _mergeHistoryRawMessages(
            _currentRawMessagesForNotificationMerge(),
            historyRaw,
          );
          state.rawChatMessages
            ..clear()
            ..addAll(mergedRaw);
        } else {
          state.rawChatMessages
            ..clear()
            ..addAll(historyRaw);
          state.historyHasMoreBefore =
              historyDialogueList.length >= _historyPageSize;
        }
        _refreshHistoryCursorFromRawMessages();
        _replaceDisplayedMessagesFromRaw();
        _hydrateBasicInfoOverviewFromHistoryMessages();
        syncAlertQuestionnaireState();
        update();
        _scrollToBottomAfterHistoryLoaded(
          receiveNotification: receiveNotification,
          keepCurrentPosition: shouldKeepHistoryPosition,
        );
      } else {
        if (state.aiToken.isNotEmpty && state.chatMessages.isEmpty) {
          getGuessQuestion();
        }
      }
      int imageCount = 0;
      for (final ChatMessage message in state.chatMessages) {
        if (!isUserImageAttachmentMessage(message)) continue;
        final List<String> imageUrls =
            _extractUrlListFromContentString(message.content.value);
        imageCount += imageUrls.isEmpty ? 1 : imageUrls.length;
      }
      logChatImagePerformance(
        'event=history_render_ready mode=$historyMode '
        'elapsedMs=${historyStopwatch.elapsedMilliseconds} '
        'messages=${state.chatMessages.length} images=$imageCount',
      );
      // 在健康 Tab 下按最后一条历史记录对齐 SOP。
      if (historyDialogueList != null) {
        await maybeSyncSopSessionOnHealthEntry(
            latestHistoryRecord: latestHistoryRecord);
      }
      _hydrateGlucoseOverviewAnswersFromChatMessages();
      _hydrateAlertAnswersFromHistoryMessages();
      syncAlertQuestionnaireState();
      _tryResumePendingOverviewAdviceFromHistory();
      update();
      unawaited(maybeFetchGlucoseOverviewOnHealthEntry());
    } catch (e) {
      await _toastPageLoadFailure(e, defaultMessage: '获取对话历史失败');
      LogUtil().logE(
        tag: TAG,
        msg: '获取对话历史失败，elapsedMs='
            '${historyStopwatch.elapsedMilliseconds}，原因：$e',
      );
    }
  }

  Future<void> loadOlderHistoryDialogue() async {
    if (state.historyLoadingOlder.value || !state.historyHasMoreBefore) return;
    final String beforeCreateTime =
        (state.historyBeforeCreateTime ?? '').trim();
    if (state.sessionId.value.isEmpty || beforeCreateTime.isEmpty) return;

    final ScrollController c = state.chatScrollController;
    final bool hasScroll = c.hasClients;
    final double beforeMax = hasScroll ? c.position.maxScrollExtent : 0;
    final double beforeOffset = hasScroll ? c.offset : 0;

    state.historyLoadingOlder.value = true;
    try {
      final Map<String, String> params = <String, String>{
        'sessionId': state.sessionId.value,
        'pageSize': _historyPageSize.toString(),
        'beforeCreateTime': beforeCreateTime,
      };
      final String beforeId = (state.historyBeforeId ?? '').trim();
      if (beforeId.isNotEmpty) {
        params['beforeId'] = beforeId;
      }

      final AiHistoryDialoguePageEntity? page =
          await HttpRequestManager().getHistoryDialoguePage(params);
      final List<AiHistoryDialogueEntity> items =
          page?.items ?? <AiHistoryDialogueEntity>[];
      if (items.isEmpty) {
        state.historyHasMoreBefore = false;
        return;
      }

      final List<ChatMessage> olderRaw =
          _convertHistoryRecordsToRawMessages(items);
      final List<ChatMessage> mergedRaw = _mergeHistoryRawMessages(
        List<ChatMessage>.from(state.rawChatMessages),
        olderRaw,
      );
      state.rawChatMessages
        ..clear()
        ..addAll(mergedRaw);
      _refreshHistoryCursorFromRawMessages();
      state.historyHasMoreBefore = items.length >= _historyPageSize;
      _replaceDisplayedMessagesFromRaw();
      update();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!c.hasClients || !hasScroll) return;
        final double delta = c.position.maxScrollExtent - beforeMax;
        final double target = (beforeOffset + delta)
            .clamp(c.position.minScrollExtent, c.position.maxScrollExtent);
        c.jumpTo(target);
      });
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '加载更早对话历史失败，原因：$e');
    } finally {
      state.historyLoadingOlder.value = false;
    }
  }

  // 处理选择猜你想问的条目
  void handleSelectQuestion(String question) {
    unawaited(_handleSelectQuestion(question));
  }

  Future<void> _handleSelectQuestion(String question) async {
    if (!await ensureAiReadyForRequest()) {
      return;
    }
    if (state.fileUrl.isNotEmpty) {
      UploadFileEntity? uploadFile;
      for (var file in state.fileUrl) {
        if (file.status == 1) {
          uploadFile = file;
          break;
        }
      }
      if (uploadFile != null) {
        if (uploadFile.type == 'image') {
          ToastUtil.showToast('图片正在上传中');
        } else {
          ToastUtil.showToast('文件正在上传中');
        }
        return;
      }
    }
    if (question.isNotEmpty) {
      chatType = _defaultChat;
      _endEntryChat();
      sendMessage(question);
    }
  }

  /// 返回 `true` 表示需要保留底栏输入焦点（例如选中「其它」待补充说明），发送按钮侧勿立即 unfocus。
  Future<bool> handleSendBtnClick() async {
    try {
      if (!await ensureAiReadyForRequest()) {
        return false;
      }
      if (state.fileUrl.isNotEmpty) {
        UploadFileEntity? uploadFile;
        for (var file in state.fileUrl) {
          if (file.status == 1) {
            uploadFile = file;
            break;
          }
        }
        if (uploadFile != null) {
          if (uploadFile.type == 'image') {
            ToastUtil.showToast('图片正在上传中');
          } else {
            ToastUtil.showToast('文件正在上传中');
          }
          return false;
        }
      }
      final String message =
          _clampChatInputText(state.questionController.text.trim());
      if (message != state.questionController.text) {
        state.questionController.text = message;
        state.questionController.selection = TextSelection.collapsed(
          offset: message.length,
        );
      }
      // 未完成 SOP 时优先走 SOP 提交（快捷入口已 dismiss 则一律 `/v1/chat`）。
      if (isAlertQuestionnairePending && !_sopDismissedByQuickEntry) {
        final QuestionEntity? sq = currentAlertQuestion;
        final ChatMessage? am = _activeAlertMessage;
        LogUtil().logD(
          tag: TAG,
          msg:
              '发送按钮: isAlertPending=true, activeMsg.sopType=${am?.agentState?.sopType}, '
              'activeMsg.sopCompleted=${am?.agentState?.sopCompleted}, '
              'question.id=${sq?.id}, question.type=${sq?.type}, '
              'isSending=$isSending, message="$message"',
        );
        if (sq == null) return false;
        await submitSopAnswerFromInputBar();
        return false;
      }
      // 如果会话内容/图片/文件有一项有值，则发送消息（底栏清空在 sendMessage 内乐观执行）
      if (message.isNotEmpty || state.fileUrl.isNotEmpty) {
        await sendMessage(message);
      }
      return false;
    } catch (e) {
      ToastUtil.showToast('发送消息失败');
      LogUtil().logE(tag: TAG, msg: '发送消息失败，原因：$e');
      return false;
    }
  }

  String _clampChatInputText(String text) {
    if (text.length <= AiAssistantState.maxChatInputLength) return text;
    return text.substring(0, AiAssistantState.maxChatInputLength);
  }

  /// 发送前检测：无可用网络时 Toast 提示，不发起请求。
  Future<bool> _ensureNetworkBeforeAiRequest({bool showToast = true}) async {
    if (_networkListenerBootstrapped && !_networkWasUnavailable) {
      return true;
    }
    if (await _hasUsableNetwork()) return true;
    if (showToast) {
      ToastUtil.showToast(state.networkUnavailableToast);
    }
    return false;
  }

  Future<bool> _hasUsableNetwork() async {
    try {
      final Connectivity client =
          _networkListenerBootstrapped ? _connectivity : Connectivity();
      final List<ConnectivityResult> results = await client.checkConnectivity();
      return _connectivityResultsHaveNetwork(results);
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'checkConnectivity 异常: $e');
      return true;
    }
  }

  bool _isNetworkRelatedError(Object e) {
    if (e is SocketException || e is HandshakeException) return true;
    if (e is HttpException) return true;
    if (e is TimeoutException) return false;
    if (e is DioException) {
      switch (e.type) {
        case DioExceptionType.connectionError:
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return true;
        case DioExceptionType.unknown:
          final Object? inner = e.error;
          return inner is SocketException || inner is HandshakeException;
        default:
          return false;
      }
    }
    return false;
  }

  void _applyAiStreamError(ChatMessage aiMsg, Object e) {
    if (_isNetworkRelatedError(e)) {
      aiMsg.content.value = state.aiNetworkErrorBubble;
      return;
    }
    if (e is TimeoutException) {
      if (aiMsg.content.value.trim().isEmpty) {
        aiMsg.content.value = '服务器繁忙，请稍后再试';
      } else {
        aiMsg.content.value += '服务器繁忙，请稍后再试';
      }
      return;
    }
    if (aiMsg.content.value.trim().isEmpty) {
      aiMsg.content.value = '服务器繁忙，请稍后再试';
    }
  }

  bool _isGeneralStreamingAssistant(ChatMessage msg) {
    return msg.role == 'assistant' &&
        msg.isStreaming.value &&
        msg.agentState == null;
  }

  /// 新消息发出前：取消在途 SSE、收尾/移除旧的「正在思考」占位。
  Future<void> _abortInFlightGeneralReply() async {
    _cancelGeneralStreamFlushTimer();
    _generalStreamAwaitingEndMsg = null;
    _generalStreamBufferMsg = null;
    _generalStreamPending = '';
    _generalStreamDisplayedCount = 0;

    if (currentStreamSub != null) {
      try {
        await currentStreamSub!.cancel();
      } catch (_) {}
      currentStreamSub = null;
    }

    final List<ChatMessage> toRemove = <ChatMessage>[];
    for (final ChatMessage msg in state.chatMessages) {
      if (!_isGeneralStreamingAssistant(msg)) continue;
      final CancelToken? token = msg.cancelToken;
      if (token != null && !token.isCancelled) {
        token.cancel('Superseded by new message');
      }
      // 被新消息取代的旧流不再触发 done 帧丢失兜底。
      _doneFramePendingMsgs.remove(msg);
      if (msg.content.value.trim().isEmpty) {
        toRemove.add(msg);
        _streamPendingTokenByMsg.remove(msg);
      } else {
        _finalizeStreamEnd(msg);
      }
    }
    if (toRemove.isNotEmpty) {
      _removeChatMessagesEverywhere(toRemove.contains);
    }
    update();
  }

  void _clearAttachmentPreview() {
    if (state.fileUrl.isEmpty) return;
    state.fileUrl.clear();
    state.fileUrl.refresh();
  }

  void _restoreAttachmentPreview(List<UploadFileEntity> files) {
    if (files.isEmpty || state.fileUrl.isNotEmpty) return;
    state.fileUrl.addAll(files);
    state.fileUrl.refresh();
  }

  void _restoreInputText(String text) {
    if (text.isEmpty || state.questionController.text.isNotEmpty) return;
    state.questionController.text = text;
    state.questionController.selection =
        TextSelection.collapsed(offset: text.length);
  }

  /// 发送前尚未写入会话时还原底栏（预览 + 输入）；不额外 Toast。
  void _restoreComposerAfterSendFailure({
    required String inputSnapshot,
    required List<UploadFileEntity> filesSnapshot,
  }) {
    _restoreAttachmentPreview(filesSnapshot);
    _restoreInputText(inputSnapshot);
    update();
  }

  /// 执行发送消息并处理流式返回；返回 `true` 表示已进入发送流程。
  ///
  /// 一点发送即乐观清空预览区与输入框，再做 abort/网络检测；若在写入会话前失败则还原底栏。
  Future<bool> sendMessage(String question) async {
    final String safeQuestion = _clampChatInputText(question);
    final List<UploadFileEntity> filesSnapshot =
        state.fileUrl.toList(growable: false);
    if (filesSnapshot.isEmpty && safeQuestion.isEmpty) {
      ToastUtil.showToast('请输入问题');
      return false;
    }

    // 乐观清空：先快照再同步清底栏，勿等 abort / 网络检测 / 写气泡之后。
    final String inputSnapshot = state.questionController.text;
    _clearAttachmentPreview();
    if (state.questionController.text.isNotEmpty) {
      state.questionController.clear();
    }
    update();

    final bool hadInFlight = isSending;
    isSending = true;
    _generalSendGeneration++;
    final int sendGen = _generalSendGeneration;

    if (hadInFlight) {
      await _abortInFlightGeneralReply();
    }

    ChatMessage? aiMsg;
    try {
      if (!await ensureAiReadyForRequest()) {
        if (sendGen == _generalSendGeneration) {
          _restoreComposerAfterSendFailure(
            inputSnapshot: inputSnapshot,
            filesSnapshot: filesSnapshot,
          );
          isSending = false;
        }
        return false;
      }
      if (!await _ensureNetworkBeforeAiRequest()) {
        if (sendGen == _generalSendGeneration) {
          _restoreComposerAfterSendFailure(
            inputSnapshot: inputSnapshot,
            filesSnapshot: filesSnapshot,
          );
          isSending = false;
        }
        return false;
      }
      if (sendGen != _generalSendGeneration) {
        return false;
      }

      _chatFollowBottom = true;
      if (state.chatMessages.isEmpty) {
        final DateTime now = DateTime.now();
        addMessageToList(ChatMessage(
            role: 'time',
            content: _formatChatTimeDivider(now),
            isStreaming: true));
      }
      _appendUserFileMessages(filesSnapshot);
      addMessageToList(
          ChatMessage(role: 'user', content: safeQuestion, isStreaming: false));
      aiMsg = ChatMessage(
        role: 'assistant',
        content: '',
        continueQuestions: [],
        isStreaming: true,
        cancelToken: CancelToken(),
      );
      addMessageToList(aiMsg);

      if (sendGen != _generalSendGeneration) {
        return false;
      }

      unawaited(
        _runGeneralSendStream(sendGen, safeQuestion, aiMsg, filesSnapshot),
      );
      return true;
    } catch (e) {
      if (sendGen == _generalSendGeneration) {
        _restoreComposerAfterSendFailure(
          inputSnapshot: inputSnapshot,
          filesSnapshot: filesSnapshot,
        );
        isSending = false;
        ToastUtil.showToast('发送消息前处理失败');
      }
      LogUtil().logE(tag: TAG, msg: '发送消息前处理失败，原因：$e');
      return false;
    }
  }

  Future<void> _runGeneralSendStream(
    int sendGen,
    String safeQuestion,
    ChatMessage aiMsg,
    List<UploadFileEntity> filesSnapshot,
  ) async {
    try {
      if (currentStreamSub != null) {
        await currentStreamSub!.cancel();
        currentStreamSub = null;
      }
      if (sendGen != _generalSendGeneration) {
        return;
      }

      // 新一轮通用对话开始时把当前消息加入 pending Set，收到 done 帧后再移除。
      _doneFramePendingMsgs.add(aiMsg);

      currentStreamSub = sendQuestion(safeQuestion, aiMsg, filesSnapshot)
          .timeout(streamTimeout,
              onTimeout: (EventSink<Map<String, String>> sink) {
        throw TimeoutException('服务器繁忙');
      }).listen(
        (Map<String, String> chunk) {
          if (sendGen != _generalSendGeneration) return;
          chunk.forEach((String key, String value) {
            if (key == 'status') {
              aiMsg.message.value = value;
            } else if (key == 'text') {
              _enqueueGeneralStreamingText(aiMsg, value);
            } else if (key == 'done') {
              // 收到 sendQuestion 内部透传的 done 信号，将该消息移出 pending Set。
              _doneFramePendingMsgs.remove(aiMsg);
            }
          });
          scrollToBottom();
        },
        onDone: () {
          if (sendGen != _generalSendGeneration) return;
          handleStreamEnd(aiMsg);
        },
        onError: (Object e, StackTrace stack) {
          if (sendGen != _generalSendGeneration) return;
          LogUtil().logE(tag: TAG, msg: '流接收错误: $e\n$stack');
          _applyAiStreamError(aiMsg, e);
          handleStreamEnd(aiMsg);
        },
        cancelOnError: true,
      );
      await currentStreamSub!.asFuture();
    } on TimeoutException catch (e) {
      if (sendGen != _generalSendGeneration) return;
      LogUtil().logE(tag: TAG, msg: '流接收超时，超过${streamTimeout.inSeconds}秒未响应');
      _applyAiStreamError(aiMsg, e);
    } catch (e) {
      if (sendGen != _generalSendGeneration) return;
      if (_isNetworkRelatedError(e)) {
        LogUtil().logE(tag: TAG, msg: '发送消息网络异常: $e');
      } else {
        LogUtil().logE(tag: TAG, msg: '发送消息异常，原因：$e');
      }
      _applyAiStreamError(aiMsg, e);
    } finally {
      if (sendGen == _generalSendGeneration) {
        handleStreamEnd(aiMsg);
        isSending = false;
        currentStreamSub = null;
        chatType = _defaultChat;
        _endEntryChat();
      }
    }
  }

  Stream<Map<String, String>> sendQuestion(
    String question,
    ChatMessage aiMsg,
    List<UploadFileEntity> filesSnapshot,
  ) async* {
    try {
      final List<Map<String, String>> files = filesSnapshot
          .map((UploadFileEntity upLoadFile) => <String, String>{
                'url': upLoadFile.url ?? '',
                'name': upLoadFile.name ?? '',
              })
          .toList(growable: false);
      Map<String, dynamic> params = {
        'sessionId': state.sessionId.value,
        'chatType': chatType,
        'question': question,
        'files': files
      };
      fromPage = '';
      final Stream<AiChatStreamChunk> dataStream =
          HttpRequestManager().sendMessage(false, params, aiMsg.cancelToken);
      await for (final AiChatStreamChunk chunk in dataStream) {
        if (chunk.error != null) {
          final String f = _friendlyAiStreamError(chunk.error);
          if (f.isNotEmpty) {
            yield <String, String>{'text': f};
          }
          continue;
        }
        final String type = chunk.type;
        final String answer = chunk.answer;

        // 正文只通过 text 分片流式渲染，不使用 full_answer。
        if (type == 'status' && answer.isNotEmpty) {
          yield <String, String>{'status': answer};
        }

        if (chunk.done) {
          _applyDoneFrameDisplayFields(aiMsg, chunk);
          // 向 listener 透传 done 帧到达信号，用于区分「正常无视频」与「done 帧丢失」。
          yield <String, String>{'done': 'true'};
          if (type == 'text' && answer.isNotEmpty) {
            final String? ferr = _friendlyTextIfModelErrorPayload(answer);
            if (ferr != null) {
              yield <String, String>{'text': ferr};
            } else if (aiMsg.content.value.trim().isEmpty) {
              yield <String, String>{'text': _sanitizeStreamText(answer)};
            }
          }
          continue;
        }

        _applyDeviceVideosFromChunk(aiMsg, chunk);

        if (type == 'text' && answer.isNotEmpty) {
          final String? ferr = _friendlyTextIfModelErrorPayload(answer);
          if (ferr != null) {
            yield <String, String>{'text': ferr};
          } else {
            yield <String, String>{'text': _sanitizeStreamText(answer)};
          }
        }
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '执行发送消息失败，原因：$e');
      // 将异常透传至listen的onError统一处理
      rethrow;
    }
  }

  // 流结束（正常/错误/超时/取消）统一处理方法
  void handleStreamEnd(ChatMessage? aiMsg) {
    if (aiMsg == null) return;
    if (!aiMsg.isStreaming.value) {
      _removeTemporaryThanksMessages();
      update();
      return;
    }

    // 仅当「本条消息」仍有通用打字队列积压时才延迟收尾；勿因其它消息的 Timer 挡住 SOP 流。
    if (_generalStreamHasPendingFor(aiMsg)) {
      _generalStreamAwaitingEndMsg = aiMsg;
      _scheduleGeneralTypingDrain();
      return;
    }
    if (_generalStreamAwaitingEndMsg == aiMsg) {
      return;
    }
    _finalizeStreamEnd(aiMsg);
  }

  void _removeTemporaryThanksMessages() {
    final int before = state.chatMessages.length;
    _removeChatMessagesEverywhere(
      (ChatMessage m) => m.isTemporaryThanksMessage,
    );
    if (state.chatMessages.length != before) {
      state.chatMessages.refresh();
      LogUtil().logD(tag: TAG, msg: '下一条 SSE 结束，已隐藏临时 thanksMessage');
    }
  }

  void _finalizeStreamEnd(ChatMessage aiMsg) {
    _generalStreamAwaitingEndMsg = null;
    _generalStreamBufferMsg = null;
    _generalStreamPending = '';
    _generalStreamDisplayedCount = 0;
    _cancelGeneralStreamFlushTimer();

    final String? pending = _streamPendingTokenByMsg.remove(aiMsg);
    if (pending != null && pending.isNotEmpty) {
      aiMsg.content.value += pending;
    }
    aiMsg.isStreaming.value = false;
    _removeTemporaryThanksMessages();

    // done 帧丢失兜底：若该消息仍在 pending Set 中，说明流结束但未收到 done 帧，
    // 异步拉历史尝试补齐 deviceVideos / suggestedQuestions。
    if (_doneFramePendingMsgs.remove(aiMsg)) {
      unawaited(_maybeRefreshDoneFrameDataFromHistory(aiMsg));
    }

    state.chatMessages.refresh();
    update();
    scrollToBottom();
  }

  /// done 帧丢失兜底：当通用对话 SSE 已结束但未收到 done 帧，且当前助手消息正文已输出、
  /// 视频/推荐问题仍为空时，拉取最近历史记录尝试补齐。
  /// 正常流程中 done 帧会先于流结束到达并从 [_doneFramePendingMsgs] 移除，不会触发本请求。
  Future<void> _maybeRefreshDoneFrameDataFromHistory(ChatMessage aiMsg) async {
    if (aiMsg.content.value.trim().isEmpty) return;
    if (aiMsg.continueQuestions.isNotEmpty || aiMsg.deviceVideos.isNotEmpty) {
      return;
    }
    if (state.sessionId.value.isEmpty) return;

    LogUtil().logD(
      tag: TAG,
      msg: 'done 帧疑似丢失，尝试拉历史补齐 deviceVideos/suggestedQuestions',
    );

    try {
      final Map<String, String> params = <String, String>{
        'sessionId': state.sessionId.value,
        'pageSize': _doneFrameHistoryPageSize.toString(),
      };
      final AiHistoryDialoguePageEntity? page =
          await HttpRequestManager().getHistoryDialoguePage(params);
      final List<AiHistoryDialogueEntity>? items = page?.items;
      if (items == null || items.isEmpty) return;

      // SSE 临时消息无后端 id，按位置匹配：取最近一条 assistant 记录作为当前消息的兜底来源。
      AiHistoryDialogueEntity? latestAssistant;
      for (int i = items.length - 1; i >= 0; i--) {
        if ((items[i].role ?? '') == 'assistant') {
          latestAssistant = items[i];
          break;
        }
      }
      if (latestAssistant == null) return;

      bool refreshed = false;
      if (aiMsg.deviceVideos.isEmpty &&
          latestAssistant.deviceVideos.isNotEmpty) {
        aiMsg.deviceVideos.assignAll(latestAssistant.deviceVideos);
        refreshed = true;
      }

      final List<String>? suggested = latestAssistant.suggestedQuestions;
      if (aiMsg.continueQuestions.isEmpty &&
          suggested != null &&
          suggested.isNotEmpty) {
        aiMsg.continueQuestions.assignAll(
          suggested.map((String item) => _sanitizeStreamText(item)).toList(),
        );
        refreshed = true;
      }

      if (refreshed) {
        state.chatMessages.refresh();
        update();
        LogUtil().logD(
          tag: TAG,
          msg: 'done 帧丢失兜底成功：deviceVideos=${aiMsg.deviceVideos.length}, '
              'continueQuestions=${aiMsg.continueQuestions.length}',
        );
      }
    } catch (e) {
      LogUtil().logE(
        tag: TAG,
        msg: 'done 帧丢失兜底刷新失败：$e',
      );
    }
  }

  /// 历史记录加载后滚动到底部（多帧补滚在 [scrollToBottom] / [_applyScrollToBottom] 内完成）。
  void _scrollToBottomAfterHistoryLoaded({
    required bool receiveNotification,
    bool keepCurrentPosition = false,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!keepCurrentPosition) {
        scrollToBottom(force: true);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!keepCurrentPosition) {
          scrollToBottom(force: true);
        }
        if (receiveNotification) {
          _handleNotificationAfterHistoryScroll(
            keepCurrentPosition: keepCurrentPosition,
          );
        }
      });
    });
  }

  String _optionLabelForQuestion(QuestionEntity q, String value) {
    for (final OptionsEntity o in getDisplayOptionsForQuestion(q)) {
      if ((o.value ?? '') == value) {
        return o.label ?? value;
      }
    }
    for (final OptionsEntity o in q.options ?? <OptionsEntity>[]) {
      if ((o.value ?? '') == value) {
        return o.label ?? value;
      }
    }
    for (final List<OptionsEntity> list
        in q.dose_options_map?.values ?? <List<OptionsEntity>>[]) {
      for (final OptionsEntity o in list) {
        if ((o.value ?? '') == value) {
          return o.label ?? value;
        }
      }
    }
    return value;
  }

  String _buildAnswerTextForQuestion(
    QuestionEntity q,
    Map<String, Map<String, dynamic>> answersById,
  ) {
    final Map<String, dynamic>? a = answersById[q.id ?? ''];
    if (a == null) return '';

    final String type = q.type ?? '';
    if (type == 'single_choice' || type == 'drug_dose_select') {
      final String v = a['value']?.toString() ?? '';
      if (v.isEmpty) return '';
      return _optionLabelForQuestion(q, v);
    }

    if (type == 'multi_choice' || type == 'multi_choice_with_upload') {
      final dynamic vs = a['values'];
      if (vs is List) {
        final List<String> labels = vs
            .map((e) => _optionLabelForQuestion(q, e?.toString() ?? ''))
            .where((s) => s.isNotEmpty)
            .toList();
        if (labels.isEmpty) return '';
        return labels.join('、');
      }
      return '';
    }

    if (type == 'multi_number_input') {
      final dynamic mv = a['values'];
      if (mv is Map) {
        final List<String> parts = <String>[];
        final List<MultiInputsEntity> inputs =
            q.multi_inputs ?? <MultiInputsEntity>[];
        for (final MultiInputsEntity input in inputs) {
          final String k = input.key ?? '';
          final String unit = input.unit ?? '';
          if (k.isEmpty) continue;
          final String val = mv[k]?.toString() ?? '';
          if (val.isEmpty) continue;
          parts.add('$val$unit');
        }
        if (parts.isEmpty) return '';
        return parts.join('，');
      }
      return '';
    }

    if (type == 'photo_upload') {
      return '';
    }

    return '';
  }

  void _handleNotificationAfterHistoryScroll(
      {bool keepCurrentPosition = false}) {
    fromPage = 'notification';
    if (state.chatMessages.isEmpty) {
      return;
    }
    // 从末尾向前找「未完成且由告警触发」的消息；仅看 last 会在末尾为时间/user 等时漏掉告警卡片。
    ChatMessage? msg;
    for (int i = state.chatMessages.length - 1; i >= 0; i--) {
      final ChatMessage m = state.chatMessages[i];
      final AgentStateEntity? a = m.agentState;
      if (_isIncompleteQuestionnaireAssistant(a)) {
        msg = m;
        break;
      }
    }
    if (msg == null) {
      return;
    }
    final AgentStateEntity agentState = msg.agentState!;

    // 找到未完成告警消息时，补齐展示告警分析内容。
    if (msg.role == 'assistant') {
      // 告警卡片顶部应展示 content；正文展示 agentState.analysis。
      // 历史数据若 content 为空，仅做轻量兜底，避免用 analysis 覆盖 content 导致上下重复。
      final String existing = msg.content.value.trim();
      if (existing.isEmpty) {
        final String fallback =
            (agentState.detailMessage?.trim().isNotEmpty ?? false)
                ? agentState.detailMessage!.trim()
                : '';
        msg.content.value = fallback.isNotEmpty ? fallback : msg.content.value;
      }
    } else {
      addMessageToList(
        ChatMessage(
          role: 'assistant',
          // 保持与卡片一致：content 用于顶部标题；analysis 留给卡片正文。
          content: (agentState.detailMessage?.trim().isNotEmpty ?? false)
              ? agentState.detailMessage!.trim()
              : '',
          isStreaming: false,
          continueQuestions: [],
          agentState: agentState,
        ),
      );
    }
    syncAlertQuestionnaireState();
    update();
    if (!keepCurrentPosition) {
      scrollToBottom(force: true);
    }
  }

  /// 滚动到底部。`force` 用于发消息、键盘弹起等；流式输出仅在 [_chatFollowBottom] 时自动贴底。
  void scrollToBottom({bool force = false}) {
    if (!force && !_chatFollowBottom) return;
    if (!force && _hasStreamingMessage()) {
      final int now = DateTime.now().millisecondsSinceEpoch;
      if (_lastStreamAutoScrollMs != null &&
          now - _lastStreamAutoScrollMs! <
              _streamAutoScrollInterval.inMilliseconds) {
        return;
      }
      _lastStreamAutoScrollMs = now;
    }
    if (!state.chatScrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        scrollToBottom(force: force);
      });
      return;
    }
    if (force) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _applyScrollToBottom(force: true);
      });
      return;
    }
    if (_scrollToBottomScheduled) return;
    _scrollToBottomScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottomScheduled = false;
      _applyScrollToBottom(force: false);
    });
  }

  void _applyScrollToBottom({required bool force}) {
    if (!state.chatScrollController.hasClients) return;
    if (!force && !_chatFollowBottom) return;
    final ScrollController c = state.chatScrollController;
    if (force) {
      final int token = _scrollBottomToken;
      c.jumpTo(c.position.maxScrollExtent);
      // Markdown / 图片等会在后续帧变高，maxScrollExtent 变大但 offset 不会自动跟上，表现为「到底后又往上跳」。
      _scheduleJumpToBottomResidualPasses(5, token);
      return;
    }
    // 流式输出：仅 jumpTo，避免 animateTo 与用户拖拽抢滚动。
    if (_hasStreamingMessage()) {
      c.jumpTo(c.position.maxScrollExtent);
      return;
    }
    final double max = c.position.maxScrollExtent;
    c
        .animateTo(
      max,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
    )
        .then((_) {
      if (!c.hasClients) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!c.hasClients) return;
        c.jumpTo(c.position.maxScrollExtent);
        _scheduleJumpToBottomResidualPasses(2, _scrollBottomToken);
      });
    });
  }

  /// 在后续若干帧重复贴底，直到排版稳定（仅 [jumpTo]，开销很小）。
  void _scheduleJumpToBottomResidualPasses(int passes, int token) {
    if (passes <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (token != _scrollBottomToken) return;
      if (!state.chatScrollController.hasClients) return;
      final ScrollController c = state.chatScrollController;
      c.jumpTo(c.position.maxScrollExtent);
      _scheduleJumpToBottomResidualPasses(passes - 1, token);
    });
  }

  // 添加消息到会话区域
  void addMessageToList(ChatMessage msg) {
    if (msg.role != 'time') {
      state.rawChatMessages
        ..removeWhere((ChatMessage item) =>
            _historyMessageDedupeKey(item) == _historyMessageDedupeKey(msg))
        ..add(msg);
      _refreshHistoryCursorFromRawMessages();
    }
    state.chatMessages.add(msg);
    update();
    scrollToBottom();
  }

  // 拍照
  Future<void> doCamera() async {
    if (!await _ensureNetworkBeforeAiRequest()) return;
    try {
      if (Platform.isAndroid) {
        final PermissionRequestResult cameraResult =
            await PermissionUtils.requestPermissionsWithTip([Permission.camera]);
        if (cameraResult != PermissionRequestResult.granted) {
          if (cameraResult == PermissionRequestResult.denied) {
            showTipDialog('camera');
          }
          return;
        }
      } else if (Platform.isIOS) {
        // 打包需注释
        try {
          final PermissionRequestResult cameraResult =
              await PermissionUtils.requestPermissionsWithTip(
                  [Permission.camera]);
          LogUtil().logE(tag: TAG, msg: 'ios获取相机权限：$cameraResult');
          if (cameraResult != PermissionRequestResult.granted) {
            if (cameraResult == PermissionRequestResult.denied) {
              showTipDialog('camera');
            }
            return;
          }
        } catch (e) {
          LogUtil().logE(tag: TAG, msg: 'ios获取相机权限失败，原因：$e');
        }
        try {
          final PermissionRequestResult imageResult =
              await PermissionUtils.requestPermissionsWithTip(
                  [Permission.photosAddOnly]);
          LogUtil().logE(tag: TAG, msg: 'ios拍照时获取相册权限：$imageResult');
        } catch (e) {
          LogUtil().logE(tag: TAG, msg: 'ios拍照时获取相册权限失败，原因：$e');
        }
      }
      // 调用相机
      final XFile? photo = await imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      handleSelectedImage(photo);
    } catch (e) {
      showTipDialog('camera');
      LogUtil().logE(tag: TAG, msg: '去拍照失败，原因：$e');
    }
  }

  // 从相册选择图片
  Future<void> doChoosePhoto() async {
    if (!await _ensureNetworkBeforeAiRequest()) return;
    try {
      Permission permission;
      if (Platform.isAndroid) {
        final androidInfo = await DeviceInfoPlugin().androidInfo;
        final sdkInt = androidInfo.version.sdkInt;
        // Android 12（API 32）及以下用Permission.storage，Android 13+（API 33+）用Permission.photos
        permission = sdkInt <= 32 ? Permission.storage : Permission.photos;
        final PermissionRequestResult photoResult =
            await PermissionUtils.requestPermissionsWithTip([permission]);
        if (photoResult == PermissionRequestResult.granted) {
          doPickImage();
        } else if (photoResult == PermissionRequestResult.denied) {
          showTipDialog('photo');
        }
      } else if (Platform.isIOS) {
        try {
          permission = Permission.photos;
          final PermissionRequestResult photoResult =
              await PermissionUtils.requestPermissionsWithTip([permission]);
          LogUtil().logE(tag: TAG, msg: 'ios获取相册权限：$photoResult');
          if (photoResult == PermissionRequestResult.cancelled) {
            return;
          }
          if (photoResult == PermissionRequestResult.denied) {
            showTipDialog('photo');
            return;
          }
        } catch (e) {
          LogUtil().logE(tag: TAG, msg: 'ios获取相册权限失败，原因：$e');
        }
        doPickImage();
      }
    } catch (e) {
      ToastUtil.showToast('从相册选择图片失败');
      LogUtil().logE(tag: TAG, msg: '从相册选择图片失败，原因：$e');
    }
  }

  // 执行选择图片
  Future<void> doPickImage() async {
    try {
      final XFile? photo = await imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      handleSelectedImage(photo);
    } catch (e) {
      ToastUtil.showToast('执行选择图片失败');
      LogUtil().logE(tag: TAG, msg: '执行选择图片失败，原因：$e');
    }
  }

  // 处理选择的图片
  Future<void> handleSelectedImage(XFile? photo) async {
    try {
      if (photo == null) {
        return;
      }
      final File photoFile = File(photo.path);
      doUpload(photoFile.path, 'image', path.basename(photoFile.path));
    } catch (e) {
      ToastUtil.showToast('上传图片失败');
      LogUtil().logE(tag: TAG, msg: '上传图片失败失败，原因：$e');
    }
  }

  static bool _isPdfFile(XFile file) {
    final String ext = path.extension(file.path).toLowerCase();
    final String nameExt = path.extension(file.name).toLowerCase();
    return ext == '.pdf' || nameExt == '.pdf';
  }

  // 执行选择文件（仅 PDF）
  Future<void> doChooseFile() async {
    try {
      // Android：`openFile` 走系统文档选择器（SAF），用户选定文件即授权读取，不需要
      // READ_EXTERNAL_STORAGE / MANAGE_EXTERNAL_STORAGE；申请 Permission.storage 在部分机型
      // 上会误提示且设置里无对应开关。
      final XFile? file = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'PDF',
            extensions: ['pdf'],
            uniformTypeIdentifiers: ['com.adobe.pdf'],
            mimeTypes: ['application/pdf'],
          ),
        ],
      );
      if (file != null) {
        processFile(file);
      }
    } catch (e) {
      ToastUtil.showToast('文件选择失败');
      LogUtil().logE(tag: TAG, msg: '文件选择失败，原因：$e');
    }
  }

  // 处理文件
  Future<void> processFile(XFile file) async {
    if (!_isPdfFile(file)) {
      ToastUtil.showToast('仅支持上传 PDF 文件');
      return;
    }
    try {
      doUpload(file.path, 'pdf', path.basename(file.path));
    } catch (e) {
      ToastUtil.showToast('处理文件失败');
      LogUtil().logE(tag: TAG, msg: '处理文件失败，原因：$e');
    }
  }

  /// 上传前校验体积：图片 / PDF 均不超过 [AiAssistantState.maxUploadFileSizeMb]。
  Future<bool> _isUploadSizeAllowed(String filePath, String type) async {
    try {
      final File file = File(filePath);
      if (!await file.exists()) {
        return true;
      }
      final int maxBytes = AiAssistantState.maxUploadFileSizeMb * 1024 * 1024;
      if (await file.length() > maxBytes) {
        ToastUtil.showToast(
          type == 'image'
              ? AiAssistantState.maxImageSizeTip
              : AiAssistantState.maxFileSizeTip,
        );
        return false;
      }
      return true;
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '校验上传文件大小失败: $e');
      return true;
    }
  }

  /// 自定义相册（[photo_manager]）返回的路径在 iOS 上常无法被 Dio Multipart 直接读取，先复制到临时目录再上传。
  Future<void> doUploadGalleryPickedFile(
      String filePath, String type, String name, {bool keepOriginal = false}) async {
    if (!await _ensureNetworkBeforeAiRequest()) return;
    try {
      String uploadPath = filePath;
      String uploadName = name;
      if (Platform.isIOS && type == 'image') {
        final File src = File(filePath);
        if (!await src.exists()) {
          LogUtil().logE(
              tag: TAG, msg: 'doUploadGalleryPickedFile 文件不存在: $filePath');
          ToastUtil.showToast('读取图片失败');
          return;
        }
        final List<int> bytes = await src.readAsBytes();
        if (bytes.isEmpty) {
          ToastUtil.showToast('读取图片失败');
          return;
        }
        final Directory tmp = await getTemporaryDirectory();
        final String ext = path.extension(filePath);
        final String suffix = ext.isNotEmpty ? ext : '.jpg';
        final File out = File(
          '${tmp.path}/ai_gallery_${DateTime.now().millisecondsSinceEpoch}$suffix',
        );
        await out.writeAsBytes(bytes, flush: true);
        uploadPath = out.path;
        uploadName = path.basename(uploadPath);
      }
      doUpload(uploadPath, type, uploadName, keepOriginal: keepOriginal);
    } catch (e) {
      ToastUtil.showToast('上传图片失败');
      LogUtil().logE(tag: TAG, msg: 'doUploadGalleryPickedFile 异常: $e');
    }
  }

  void tipMaxImage() {
    ToastUtil.showToast(AiAssistantState.maxImageTip);
  }

  /// 打开相机页（拍照 / 相册 / 文档）
  Future<void> openCamera() async {
    if (!state.canAddImage) {
      tipMaxImage();
      _onCameraCancel();
      return;
    }
    final PermissionRequestResult cameraResult =
        await PermissionUtils.requestPermissionsWithTip([Permission.camera]);
    if (cameraResult != PermissionRequestResult.granted) {
      if (cameraResult == PermissionRequestResult.denied) {
        showTipDialog('camera');
      }
      _onCameraCancel();
      return;
    }
    final result = await Get.to(
      () => CustomCamera(maxSelectionCount: state.imageLeft),
    );
    if (!_hasPickedFiles(result)) {
      _onCameraCancel();
      return;
    }
    await onPickResult(result as Map, fromAlbum: false);
  }

  /// 打开相册多选
  Future<void> openAlbum() async {
    if (!state.canAddImage) {
      tipMaxImage();
      return;
    }
    final result = await Get.to(
      () => CustomImagePicker(maxSelectionCount: state.imageLeft),
    );
    if (result is Map) {
      await onPickResult(result, fromAlbum: true);
    }
  }

  /// 处理相机 / 相册返回
  Future<void> onPickResult(
    Map result, {
    required bool fromAlbum,
  }) async {
    final String type = result['type']?.toString() ?? 'image';
    final List<Map<String, dynamic>> files = List<Map<String, dynamic>>.from(
      result['files'] ?? [],
    );
    if (type == 'pdf') {
      for (final file in files) {
        final String filePath = file['path']?.toString() ?? '';
        if (filePath.isEmpty) continue;
        final String rawName = file['name']?.toString() ?? '';
        final String fileName =
            rawName.isNotEmpty ? rawName : path.basename(filePath);
        doUpload(filePath, 'pdf', fileName);
      }
      return;
    }
    await uploadPickedFiles(type, files, fromAlbum: fromAlbum);
  }

  /// 上传本次选中的图片（不超过 [AiAssistantState.maxImageCount]）
  Future<void> uploadPickedFiles(
    String type,
    List<Map<String, dynamic>> files, {
    required bool fromAlbum,
  }) async {
    if (!await ensureAiReadyForRequest()) return;
    if (!await _ensureNetworkBeforeAiRequest()) return;
    if (files.isEmpty || type != 'image') return;
    if (!state.canAddImage) {
      tipMaxImage();
      return;
    }
    final batch = files.take(state.imageLeft).toList();
    if (files.length > batch.length) {
      tipMaxImage();
    }
    for (final file in batch) {
      if (!state.canAddImage) break;
      final String filePath = file['path']?.toString() ?? '';
      if (filePath.isEmpty) continue;
      final String rawName = file['name']?.toString() ?? '';
      final String fileName =
          rawName.isNotEmpty ? rawName : path.basename(filePath);
      final bool keepOriginal = file['isOriginal'] == true;
      if (fromAlbum) {
        await doUploadGalleryPickedFile(
          filePath,
          type,
          fileName,
          keepOriginal: keepOriginal,
        );
      } else {
        doUpload(filePath, type, fileName, keepOriginal: keepOriginal);
      }
    }
  }

  // 执行上传
  void doUpload(String filePath, String type, String name, {bool keepOriginal = false}) async {
    if (!await ensureAiReadyForRequest()) return;
    if (!await _ensureNetworkBeforeAiRequest()) return;
    // 2M 带宽下必须先在手机侧压缩图片，否则原图先打到服务器会极慢。
    // Multipart 文件名由上传路径 basename 决定；界面展示名仍用入参 name。
    String uploadPath = filePath;
    if (type == 'image') {
      uploadPath = await ImageUploadCompress.prepareForUpload(
        filePath,
        keepOriginal: keepOriginal,
      );
    }
    if (!await _isUploadSizeAllowed(uploadPath, type)) return;
    if (type == 'image' && !state.canAddImage) {
      tipMaxImage();
      return;
    }
    CancelToken cancelToken = CancelToken();
    UploadResult result = await HttpRequestManager().aiUploadFilesPreferDirect(
      filePath: uploadPath,
      type: type,
      cancelToken: cancelToken,
      onTaskId: (taskId) {
        LogUtil().logD(tag: TAG, msg: 'start upload file: $taskId');
        if (!state.fileUrl
            .any((uploadEntity) => uploadEntity.taskId == taskId)) {
          UploadFileEntity entity = UploadFileEntity();
          // 预览优先保留用户原始本地路径；实际上传文件可能是压缩后的临时文件。
          entity.filePath = filePath;
          entity.url = '';
          entity.type = type;
          entity.name = name;
          entity.taskId = taskId;
          entity.status = 1;
          entity.cancelToken = cancelToken;
          state.fileUrl.add(entity);
          state.fileUrl.refresh();
          update();
        }
      },
      onProgress: (String taskId, int count, int total) {
        //TODO 上传进度
      },
      onCancel: (taskId) {
        LogUtil().logD(tag: TAG, msg: 'cancel upload task: $taskId');
        final index = state.fileUrl
            .indexWhere((uploadEntity) => uploadEntity.taskId == taskId);
        if (index != -1) {
          state.fileUrl.removeAt(index);
          state.fileUrl.refresh();
          update();
        }
        _onUploadCancel();
      },
      onError: (taskId, error) {
        LogUtil().logD(tag: TAG, msg: 'upload file failed: $error');
        final index = state.fileUrl
            .indexWhere((uploadEntity) => uploadEntity.taskId == taskId);
        if (index != -1) {
          state.fileUrl[index].status = 3;
          state.fileUrl.refresh();
          update();
        }
      },
    );
    if (result.isSuccess) {
      final index = state.fileUrl.indexWhere(
          (uploadEntity) => uploadEntity.taskId == result.status?.taskId);
      if (index != -1) {
        state.fileUrl[index].status = 2;
        state.fileUrl[index].url = result.uploadUrl?.first;
        state.fileUrl[index].name = name;
        state.fileUrl.refresh();
        update();
      }
    } else if (result.isCancelled) {
      final index = state.fileUrl.indexWhere(
          (uploadEntity) => uploadEntity.taskId == result.status?.taskId);
      if (index != -1) {
        state.fileUrl.removeAt(index);
        state.fileUrl.refresh();
        update();
      }
      _onUploadCancel();
    } else if (result.isError) {
      final index = state.fileUrl.indexWhere(
          (uploadEntity) => uploadEntity.taskId == result.status?.taskId);
      if (index != -1) {
        state.fileUrl[index].status = 3;
        state.fileUrl.refresh();
        update();
      }
    }
  }

  void removeUploadFile(UploadFileEntity uploadFile) {
    if (uploadFile.status == 1) {
      uploadFile.cancelToken?.cancel('User removed upload file');
      final String taskId = uploadFile.taskId ?? '';
      if (taskId.isNotEmpty) {
        unawaited(HttpRequestManager().aiCancelUpload(taskId));
      }
    }
    state.fileUrl.remove(uploadFile);
    state.fileUrl.refresh();
    update();
    _onUploadCancel();
  }

  Future<void> cancelUploadFile(String taskId) async {
    LogUtil().logD(tag: TAG, msg: 'cancelUploadFile: $taskId');
    if (taskId.isNotEmpty) {
      HttpRequestManager().aiCancelUpload(taskId);
    }
  }

  // 切换文字 ↔ 语音
  void toggleVoiceMode() {
    final bool switchingToText = state.isVoiceMode.value;
    state.isVoiceMode.value = !state.isVoiceMode.value;
    state.isRecording.value = false;
    state.isCancelRecord.value = false;
    state.slideOffsetY.value = 0;
    // 清空之前的识别结果
    state.asrResult.value = '';
    if (switchingToText) {
      state.questionFocusNode.requestFocus();
    } else {
      // 切到语音：清空已输入文字，输入栏右侧回到拍照按钮
      state.questionFocusNode.unfocus();
      if (state.questionController.text.isNotEmpty) {
        state.questionController.clear();
      }
    }
    update();
    if (state.isVoiceMode.value) {
      // 合规：切语音模式不弹麦克风权限；长按开录时再申请。
      checkMicPermissionForASR(requestIfDenied: false);
    }
    // 缓存选择的是文字输入/语音输入
    LocalStorage.save(LocalStorageKey.IS_VOICEMODE,
        state.isVoiceMode.value ? 'true' : 'false');
  }

  /// 语音模式下预热火山 ASR WebSocket（不需麦克风权限）。
  Future<void> warmUpAsrWebSocketIfNeeded() async {
    if (!state.isVoiceMode.value) return;
    if (!await _hasUsableNetwork()) return;
    try {
      await asrManager.warmUpWebSocketPipeline();
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '预热ASR WebSocket异常，原因：$e');
    }
  }

  /// [requestIfDenied] 为 true 时弹系统授权（长按开录等）；切语音模式为 false，只预热。
  Future<void> checkMicPermissionForASR({bool requestIfDenied = false}) async {
    try {
      if (requestIfDenied) {
        final bool ok = await asrManager.ensureReadyForSession();
        if (!ok) {
          state.isVoiceMode.value = false;
          update();
          showTipDialog('microphone');
          return;
        }
      } else {
        unawaited(asrManager.prepareMicSession());
      }
      unawaited(warmUpAsrWebSocketIfNeeded());
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '检查麦克风权限异常，原因：$e');
    }
  }

  // 初始化ASR管理器（开录前若未授权会由 ensureReadyForSession 处理）
  Future<void> initASRManager() async {
    try {
      bool initSuccess = await asrManager.initASR();
      if (!initSuccess) {
        ToastUtil.showToast('初始化麦克风失败');
        LogUtil().logE(tag: TAG, msg: '初始化麦克风失败');
      }
    } catch (e) {
      ToastUtil.showToast('麦克风初始化异常');
      LogUtil().logE(tag: TAG, msg: '麦克风初始化异常，原因：$e');
    }
  }

  /// 外层长按手势是否仍按住（异步鉴权/初始化期间松开则不再进入录音 UI）。
  bool _voicePressActive = false;
  bool _startingRecord = false;
  bool _asrStopInFlight = false;

  void setVoicePressActive(bool active) {
    _voicePressActive = active;
  }

  Future<void> _handleAsrComplete() async {
    try {
      if (state.asrResult.value.isEmpty || state.isCancelRecord.value) {
        return;
      }

      final String rawAsr = _clampChatInputText(state.asrResult.value);
      if (rawAsr.isEmpty) {
        return;
      }

      print('VolcASR 语音识别后文字: $rawAsr');

      final String finalText = await TextErrorCorrect.correctText(rawAsr);
      if (state.isCancelRecord.value) {
        return;
      }

      state.asrResult.value = finalText;

      if (finalText.isEmpty) {
        return;
      }

      if (isAlertQuestionnairePending) {
        state.questionController.text = finalText;
        submitSopAnswerFromInputBar();
      } else {
        sendMessage(finalText);
      }
    } finally {
      state.isCancelRecord.value = false;
    }
  }

  Future<void> _finishAsrStopInBackground({required bool force}) async {
    if (_asrStopInFlight) return;
    _asrStopInFlight = true;
    try {
      await asrManager.stopASR(force: force);
      unawaited(warmUpAsrWebSocketIfNeeded());
    } finally {
      _asrStopInFlight = false;
    }
  }

  Future<void> _vibrateVoiceFeedback() async {
    await HapticFeedback.selectionClick();
  }

  // 开始录音
  Future<void> startRecord() async {
    if (state.isRecording.value || _startingRecord) return;
    _startingRecord = true;

    var recordingUiShown = false;
    void showRecordingUiSync() {
      if (recordingUiShown || !_voicePressActive) return;
      recordingUiShown = true;
      state.isRecording.value = true;
      update();
      unawaited(_vibrateVoiceFeedback());
    }

    try {
      state.questionFocusNode.unfocus();
      final networkFuture = _ensureNetworkBeforeAiRequest();
      final permissionFuture = asrManager.isInited
          ? Future<bool>.value(true)
          : asrManager.ensureReadyForSession();
      final bool hasNetwork = await networkFuture;
      final bool ready = await permissionFuture;

      if (!_voicePressActive) {
        LogUtil().logD(
            tag: TAG, msg: 'startRecord aborted: finger released before ready');
        return;
      }
      if (!hasNetwork) {
        return;
      }
      if (!ready) {
        _voicePressActive = false;
        showTipDialog('microphone');
        return;
      }

      state.slideOffsetY.value = 0.0;
      state.isCancelRecord.value = false;
      state.pulses.clear();
      state.asrResult.value = '';

      final bool started = await asrManager.startASR(
        onMicCapturing: showRecordingUiSync,
        onResult: (String result) {
          state.asrResult.value = result;
        },
        onError: (String error) {
          ToastUtil.showToast('语音识别失败：$error');
          LogUtil().logE(tag: TAG, msg: '语音识别错误：$error');
          state.isCancelRecord.value = false;
          if (state.isRecording.value) {
            stopRecord(force: true);
          } else {
            unawaited(_finishAsrStopInBackground(force: true));
          }
        },
        onComplete: () {
          unawaited(_handleAsrComplete());
        },
        onVolumeUpdate: (volume) {
          if (!state.isRecording.value && !asrManager.isMicStreamActive) {
            return;
          }
          state.volume.value = volume;
          updatePulses(state.volume.value);
        },
      );

      if (!started) {
        LogUtil().logD(
          tag: TAG,
          msg: 'startRecord aborted: startASR failed',
        );
        await asrManager.stopASR(force: true);
        return;
      }

      // 已开麦：即使手指已松开也交给 stopRecord/onComplete 收尾，不在此 force 掐断。
      if (!recordingUiShown && _voicePressActive) {
        showRecordingUiSync();
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'startRecord error: $e');
      _voicePressActive = false;
      await asrManager.stopASR(force: true);
      ToastUtil.showToast('麦克风初始化异常');
    } finally {
      _startingRecord = false;
    }
  }

  void updatePulses(double volume) {
    if (volume <= 0.01) return;
    // 两边对称扩散
    state.pulses.add(RipplePulse(age: 0.0, direction: 1, amplitude: volume));
    state.pulses.add(RipplePulse(age: 0.0, direction: -1, amplitude: volume));
    if (state.volume.value < 0.2) {
      // 中心回落波
      state.pulses
          .add(RipplePulse(age: 0.0, direction: 0, amplitude: volume * 0.75));
    }
  }

  // 停止录音
  Future<void> stopRecord({bool force = false}) async {
    _voicePressActive = false;

    final bool hadRecordingUi = state.isRecording.value;
    final bool micActive = asrManager.isMicStreamActive;

    if (!hadRecordingUi && !micActive) {
      if (_startingRecord || asrManager.isCaptureInFlight) {
        unawaited(_finishAsrStopInBackground(force: true));
      }
      return;
    }

    if (state.isCancelRecord.value) {
      state.asrResult.value = '';
    }

    if (hadRecordingUi) {
      state.isRecording.value = false;
      state.slideOffsetY.value = 0.0;
      state.pulses.clear();
      update();
      unawaited(_vibrateVoiceFeedback());
    }

    unawaited(_finishAsrStopInBackground(force: force));
  }

  // 处理快捷入口点击
  void handleQuickEntryClick(String type) {
    unawaited(_handleQuickEntryClick(type));
  }

  Future<void> _handleQuickEntryClick(String type) async {
    if (!await _guardQuickTap()) return;
    _dismissSopViaQuickEntry();
    chatType = type;
    if (chatType == 'Glucose_Analysis') {
      unawaited(
          _sendQuickEntryChat(_quickEntryDefaultQuestion('Glucose_Analysis')));
    } else if (chatType == 'Report_Analysis') {
      _entryChatType = type;
      addMessageToList(
          ChatMessage(role: 'user', content: '报告解读', isStreaming: false));
      addMessageToList(ChatMessage(
          role: 'role', content: 'showUploadTemplate', isStreaming: true));
    } else if (chatType == 'Dietary_Assessment') {
      _entryChatType = type;
      unawaited(openCamera());
    }
  }

  /// 快捷入口：防抖；AI 鉴权推迟到发送/上传。
  Future<bool> _guardQuickTap() async {
    final DateTime now = DateTime.now();
    if (_lastQuickTapAt != null &&
        now.difference(_lastQuickTapAt!) < _quickTapGuard) {
      return false;
    }
    _lastQuickTapAt = now;
    return true;
  }

  bool _hasPickedFiles(dynamic result) {
    if (result is! Map) return false;
    final List<dynamic> files =
        List<dynamic>.from(result['files'] ?? const <dynamic>[]);
    return files.isNotEmpty;
  }

  /// 取消拍照：无附件时恢复默认 chatType。
  void _onCameraCancel() {
    if (_entryChatType == null || state.fileUrl.isNotEmpty) return;
    _restoreDefaultChat(dropBubbles: true);
  }

  /// 取消上传：附件栏清空时恢复默认 chatType。
  void _onUploadCancel() {
    if (_entryChatType == null || state.fileUrl.isNotEmpty) return;
    _restoreDefaultChat(dropBubbles: true);
  }

  void _endEntryChat() {
    _entryChatType = null;
  }

  void _restoreDefaultChat({bool dropBubbles = false}) {
    if (_entryChatType == null) return;
    _entryChatType = null;
    chatType = _defaultChat;
    update();
  }

  void showTipDialog(String type) {
    final kind = switch (type) {
      'camera' => PermissionSettingsKind.camera,
      'photo' => PermissionSettingsKind.photos,
      'document' => PermissionSettingsKind.document,
      _ => PermissionSettingsKind.microphone,
    };
    unawaited(PermissionUtils.promptGoToSettingsFor(kind));
  }

  /// 从 LocalStorage 同步 AI token 到 [state.aiToken]（幂等，可并发 await）。
  Future<void> hydrateAiTokenFromStorage() async {
    if (_aiTokenHydrated) return;
    _hydrateAiTokenFuture ??= _loadAiTokenFromStorage();
    await _hydrateAiTokenFuture;
  }

  Future<void> _loadAiTokenFromStorage() async {
    try {
      state.aiToken =
          await LocalStorage.get(LocalStorageKey.AI_TOKEN_KEY) ?? '';
    } finally {
      _aiTokenHydrated = true;
    }
  }

  /// 冷启动点通知等场景：等待 token 灌入完成；有 token 返回 true。
  Future<bool> waitForAiTokenHydrated({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final DateTime deadline = DateTime.now().add(timeout);
    while (!_aiTokenHydrated && DateTime.now().isBefore(deadline)) {
      await hydrateAiTokenFromStorage();
      if (_aiTokenHydrated) break;
      await Future.delayed(const Duration(milliseconds: 50));
    }
    return state.aiToken.isNotEmpty;
  }

  /// 本地已有 AI token 时返回 true；否则在已主登录前提下尝试 AI 登录。
  Future<bool> ensureAiLogin({bool promptOnFailure = false}) async {
    if (state.aiToken.isNotEmpty) return true;
    await hydrateAiTokenFromStorage();
    if (state.aiToken.isNotEmpty) return true;

    if (!await LoginUtils.isLogin()) {
      if (promptOnFailure) {
        LoginPromptUtils.showAiLoginRequired();
      }
      return false;
    }

    final bool ok = await AiLoginCoordinator.instance.ensureAiLoggedIn();
    if (ok) {
      state.aiToken =
          await LocalStorage.get(LocalStorageKey.AI_TOKEN_KEY) ?? '';
      _aiTokenHydrated = true;
      return state.aiToken.isNotEmpty;
    }

    return false;
  }

  /// 主账号是否已登录（未登录时 AI 页展示欢迎引导，不展示输入栏）。
  final RxBool mainLoggedIn = false.obs;

  bool get shouldShowGuestLoginGate => !mainLoggedIn.value;

  Future<void> refreshMainLoginState() async {
    mainLoggedIn.value = await LoginUtils.isLogin();
    update();
  }

  void onGuestLoginTap() {
    LoginPromptUtils.navigateToLoginFromAi();
  }

  Future<void> _onMainLoginInfoChanged(dynamic arg) async {
    await refreshMainLoginState();
  }

  /// 发送消息 / 上传 / 调 AI 接口前：确保 AI 可用。
  ///
  /// 主账号未登录：引导登录（与页内「请您登录」一致）。
  /// 已登录但无 AI token：Toast 后后台补登，避免用户长时间无反馈。
  Future<bool> ensureAiReadyForRequest() async {
    if (state.aiToken.isNotEmpty) return true;
    await hydrateAiTokenFromStorage();
    if (state.aiToken.isNotEmpty) return true;

    if (!await LoginUtils.isLogin()) {
      LoginPromptUtils.navigateToLoginFromAi();
      return false;
    }

    ToastUtil.showToast(AiAssistantState.aiServiceUnavailableToast);
    unawaited(_ensureAiLoginInBackground());
    return false;
  }

  /// 后台补登 AI：供下次发送/上传使用，不阻塞当前 UI。
  Future<void> _ensureAiLoginInBackground() async {
    try {
      final bool ok = await ensureAiLogin(promptOnFailure: false);
      LogUtil().logD(
        tag: TAG,
        msg: 'background AI login ${ok ? 'ok' : 'failed'}',
      );
    } catch (e, st) {
      LogUtil().logE(
        tag: TAG,
        msg: 'background AI login error: $e\n$st',
      );
    }
  }

  /// 同步判断本地是否已有 AI token（不发起网络请求）。
  bool aiLogin({bool promptLoginIfNeeded = false}) {
    if (state.aiToken.isNotEmpty) return true;
    if (!_aiTokenHydrated) return false;
    if (promptLoginIfNeeded) {
      LoginPromptUtils.showAiLoginRequiredForAction();
    }
    return false;
  }

  /// 无会话消息且概览请求已结束（或未在请求中）时显示「猜你想问」。
  bool get shouldShowGuessAskEmptyState {
    if (state.aiToken.isEmpty || state.isPageIniting.value) {
      return false;
    }
    if (state.glucoseOverviewLoading.value) {
      return false;
    }
    return state.chatMessages.isEmpty;
  }

  /// 无会话消息且概览 GET 进行中：仅展示 loading，不展示猜你想问。
  bool get shouldShowOverviewEmptyLoading {
    if (state.aiToken.isEmpty || state.isPageIniting.value) {
      return false;
    }
    if (state.chatMessages.isNotEmpty) {
      return false;
    }
    return state.glucoseOverviewLoading.value;
  }

  void _ensureGuessQuestionWhenDialogueEmpty() {
    if (!shouldShowGuessAskEmptyState || state.guessQuestion.isNotEmpty) {
      return;
    }
    unawaited(getGuessQuestion());
  }

  void closeBottomExpandPanels() {
    final bool changed = state.attachmentPanelExpanded.value ||
        state.moreMenuPanelExpanded.value;
    state.attachmentPanelExpanded.value = false;
    state.moreMenuPanelExpanded.value = false;
    if (changed) {
      update();
    }
  }

  /// 左侧更多与「+」共用同一展开面板。
  void toggleBottomExpandPanel() {
    FocusManager.instance.primaryFocus?.unfocus();
    state.questionFocusNode.unfocus();
    final bool expanding = !state.bottomInputPanelExpanded;
    state.attachmentPanelExpanded.value = expanding;
    state.moreMenuPanelExpanded.value = false;
    update();
  }

  void toggleAttachmentPanel() {
    toggleBottomExpandPanel();
  }

  void closeAttachmentPanel() {
    closeBottomExpandPanels();
  }

  void showMoreMenu() {
    toggleBottomExpandPanel();
  }

  void closeMoreMenuPanel() {
    closeBottomExpandPanels();
  }
}

enum _TypingProfile { general, sop }
