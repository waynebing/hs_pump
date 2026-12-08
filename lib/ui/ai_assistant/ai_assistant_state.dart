import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/common_widget/volume_wave_painter.dart';
import 'package:ecare_health_flutter/entity/ai_history_dialogue_entity.dart';
import 'package:ecare_health_flutter/entity/device_video_entity.dart';
import 'package:ecare_health_flutter/entity/glucose_overview_entity.dart';
import 'package:ecare_health_flutter/entity/upload_file_entity.dart';
import 'package:flutter/material.dart';
import 'package:get/get_rx/src/rx_types/rx_types.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:markdown/src/charcode.dart';

class ChatMessage {
  /// 后端 chat id；本地流式临时消息为空，仅用于历史分页去重与稳定合并。
  final String? id;

  /// 后端 createTime 解析后的本地时间；展示时间条与历史分页 cursor 使用。
  final DateTime? createTime;
  String? sessionId;
  // user：用户，assistant：助手
  final String role;
  // 消息内容
  final RxString content;
  // 思考内容
  RxString message = ''.obs;
  // 当前消息的继续问数据
  RxList<String> continueQuestions;

  /// 胰岛素泵等设备教学视频（与 content 同级，来自 `/v1/chat` / `/v1/chats`）。
  RxList<DeviceVideoEntity> deviceVideos;
  // 是否是流式加载中，仅针对助手回复的消息
  RxBool isStreaming;
  // 文件名字
  Rx<String?>? documentName;
  CancelToken? cancelToken;
  AgentStateEntity? agentState;

  /// 历史会话中带有的 12 小时血糖概览（按历史顺序插在消息流中）。
  final GlucoseOverviewCardData? glucoseOverviewSnapshot;

  /// 为 true 时表示本条来自另行 GET `/v1/glucose/overview` 的补充概览；与历史 `agentState` 嵌入式区分。
  /// 每次满足重新拉取条件时会在列表末尾追加新行，不覆盖、不删除已有同类行。
  final bool isSupplementaryGlucoseOverviewMessage;

  /// SOP 完成后的 thanksMessage：仅临时展示，下一条 SSE 流结束后移除。
  final bool isTemporaryThanksMessage;

  ChatMessage({
    this.id,
    this.createTime,
    required this.role,
    required String content,
    List<String> continueQuestions = const [],
    List<DeviceVideoEntity> deviceVideos = const [],
    String? docName,
    required bool isStreaming,
    this.cancelToken,
    this.agentState,
    this.glucoseOverviewSnapshot,
    this.isSupplementaryGlucoseOverviewMessage = false,
    this.isTemporaryThanksMessage = false,
  })  : content = content.obs,
        continueQuestions = continueQuestions.obs,
        deviceVideos = deviceVideos.obs,
        isStreaming = isStreaming.obs,
        documentName =
            docName != null && docName.isNotEmpty ? Rx<String?>(docName) : null;
}

/// 自定义删除线语法
class CustomStrikethroughSyntax extends md.DelimiterSyntax {
  CustomStrikethroughSyntax()
      : super(
          '~~+',
          requiresDelimiterRun: true,
          allowIntraWord: true,
          startCharacter: $tilde,
          tags: [md.DelimiterTag('del', 1), md.DelimiterTag('del', 2)],
        );
}

/// 支持 `<span style="color:#RRGGBB">文本</span>` 的内联颜色语法。
class CustomColorSpanSyntax extends md.InlineSyntax {
  CustomColorSpanSyntax()
      : super(
          r'''<span\s+style=['"]\s*color\s*:\s*(#[0-9A-Fa-f]{6}(?:[0-9A-Fa-f]{2})?)\s*;?\s*['"]\s*>([^<]*)<\/span>''',
        );

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final String color = match.group(1) ?? '';
    final String text = match.group(2) ?? '';
    final md.Element el = md.Element.text('color', text);
    el.attributes['value'] = color;
    parser.addNode(el);
    return true;
  }
}

class AiAssistantState {
  /// 聊天输入栏最大字数。
  static const int maxChatInputLength = 8000;

  /// 底栏「健康」Tab 是否选中；用于仅在健康页请求 SOP `/session/init`。
  bool healthTabSelected = true;

  // 对话类型集合
  final Map<String, Map<String, String>> chatTypeMap = {
    'Glucose_Analysis': {
      'name': '血糖分析',
      'iconUrl': 'images/ai_blood_analysis.png'
    },
    'Report_Analysis': {
      'name': '报告解读',
      'iconUrl': 'images/ai_report_Interpretation.png'
    },
    'Dietary_Assessment': {
      'name': '饮食分析',
      'iconUrl': 'images/ai_diet_evaluation.png'
    }
  };

  /// 无 SOP：GET `/v1/glucose/overview` 请求中（仅用于无会话时的加载指示，概览内容只来自接口写入的 [chatMessages]）。
  RxBool glucoseOverviewLoading = false.obs;

  /// 本轮概览补问 ID（GET overview 写入；answer / advice 带回；流程结束或 SOP 打断时清空）。
  String? overviewRoundId;

  /// 本版本是否在界面展示「猜你想问」（拉取/换一批等逻辑仍保留）。
  static const bool showGuessAskUi = false;

  /// 对话趋势图断线间隔（分钟），由当前 CGM 类型决定。
  int chartGapMin = 15;

  // 是否正在初始化中
  RxBool isPageIniting = true.obs;
  RxBool hasDialogue = false.obs;
  RxBool guessAskRotating = false.obs;
  // 会话唯一标识
  RxString sessionId = ''.obs;
  // 对话列表滚动控制器
  final ScrollController chatScrollController =
      ScrollController(keepScrollOffset: true);

  /// 附件预览区横向滚动（滑到最右侧「+」）
  final ScrollController previewScroll = ScrollController();
  // 输入框控制器
  late TextEditingController questionController;
  late FocusNode questionFocusNode;
  // 猜你想问数据
  RxList<String> guessQuestion = <String>[].obs;
  // 对话列表
  RxList<ChatMessage> chatMessages = <ChatMessage>[].obs;

  /// 原始聊天消息列表，不包含 role=time；分页加载后统一由它重建 [chatMessages]。
  final List<ChatMessage> rawChatMessages = <ChatMessage>[];

  /// 向上翻页加载更早历史记录中
  RxBool historyLoadingOlder = false.obs;
  bool historyHasMoreBefore = true;
  String? historyBeforeCreateTime;
  String? historyBeforeId;

  // 上传图片、文件得到的url地址集合
  RxList<UploadFileEntity> fileUrl = <UploadFileEntity>[].obs;

  /// 附件区图片上限（累计）
  static const int maxImageCount = 10;
  static const String maxImageTip = '最多只支持上传10张';

  /// 单张图片 / 单个文件上传体积上限（MB）
  static const int maxUploadFileSizeMb = 20;
  static const String maxImageSizeTip = '只能上传20M以内的图片';
  static const String maxFileSizeTip = '只能上传20M以内的文件';
  String networkUnavailableToast = '当前网络不可用，请检查网络设置';
  String aiNetworkErrorBubble = '抱歉，似乎网络有问题，我暂无法回答你的问题';
  /// AI 登录失败或服务不可用时，发送/请求接口统一提示。
  static const String aiServiceUnavailableToast = '服务器异常, 请稍后再试';

  int get imageCount => fileUrl.where((f) => f.type == 'image').length;

  int get imageLeft => maxImageCount - imageCount;

  bool get canAddImage => imageLeft > 0;

  // 是否切换到语音模式
  RxBool isVoiceMode = false.obs;
  // 是否正在录音（复用该状态表示ASR是否正在识别）
  RxBool isRecording = false.obs;
  // 滑动偏移量（判断上滑取消）
  RxDouble slideOffsetY = 0.0.obs;
  // 是否取消录音（上滑触发）
  RxBool isCancelRecord = false.obs;

  /// 底部「+」展开：相机 / 相册 / 文件
  RxBool attachmentPanelExpanded = false.obs;

  /// 底部「更多」展开：血糖分析 / 饮食分析
  RxBool moreMenuPanelExpanded = false.obs;

  bool get bottomInputPanelExpanded =>
      attachmentPanelExpanded.value || moreMenuPanelExpanded.value;

  /// 输入条与 [IndexPage] 底栏展开面板共用，避免在展开区滑动时触发外部点击收起。
  static final Object bottomChromeTapRegionGroup = Object();

  // 识别结果
  RxString asrResult = ''.obs;
  //录音音量大小
  RxDouble volume = 0.0.obs;
  List<RipplePulse> pulses = [];
  String aiToken = '';

  AiAssistantState() {
    ///Initialize variables
    questionController = TextEditingController();
    questionFocusNode = FocusNode();
  }

  void dispose() {
    chatScrollController.dispose();
    previewScroll.dispose();
    questionController.dispose();
    questionFocusNode.dispose();
  }

  final customExtensionSet = md.ExtensionSet(
    md.ExtensionSet.gitHubWeb.blockSyntaxes,
    <md.InlineSyntax>[
      CustomColorSpanSyntax(),
      ...md.ExtensionSet.gitHubWeb.inlineSyntaxes.map((syntax) {
        // 如果是默认的删除线语法，则替换为自定义版本
        if (syntax is md.StrikethroughSyntax) {
          return CustomStrikethroughSyntax();
        }
        return syntax;
      }),
    ],
  );
}
