import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:ecare_health_flutter/common_plugin/common_utils/pdf_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_widget/evenly_distributed_wrapped_options.dart';
import 'package:ecare_health_flutter/common_widget/pdf_preview_page.dart';
import 'package:ecare_health_flutter/common_widget/volume_wave_painter.dart';

import 'package:ecare_health_flutter/ui/ai_assistant/ai_assistant_state.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/chat_image_diagnostics.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/chat_image_provider.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/doctor_service/list/doctor_service_page.dart';
import 'package:ecare_health_flutter/entity/ai_history_dialogue_entity.dart';
import 'package:ecare_health_flutter/entity/device_video_entity.dart';
import 'package:ecare_health_flutter/entity/glucose_overview_entity.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/widgets/chat_video_player_dialog.dart';
import 'package:ecare_health_flutter/utils/mark_down_utils.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:get/get.dart';
import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/common_styles.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/utils/linechart_utils.dart';
import 'package:ecare_health_flutter/utils/quartile_map_utils.dart';
import 'package:ecare_health_flutter/jpush/jpush_manager.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import '../../common_widget/rotating_image.dart';
import 'ai_assistant_logic.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/widgets/sop_ruler_picker.dart';
import 'package:ecare_health_flutter/ui/ai_assistant/widgets/ai_bottom_expand_panel.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';

// AI智能助手
class AiAssistantPage extends StatefulWidget {
  const AiAssistantPage({super.key});

  @override
  PageState createState() => PageState();
}

class PageState extends State<AiAssistantPage>
    with
        AutomaticKeepAliveClientMixin,
        RouteAware,
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver {
  /// agentState.analysis 是否展示在 SOP 卡片下方（默认不展示）。
  static bool showAgentStateAnalysisBelowCard = false;

  final AiAssistantLogic logic = Get.put(AiAssistantLogic());
  late AnimationController _controller;
  Worker? _fileUrlWorker;
  Worker? _attachmentPanelWorker;
  Worker? _moreMenuPanelWorker;
  Worker? _recordingWorker;
  Timer? _previewScrollDebounce;
  final double maxAge = 1.45;
  DateTime? _lastTickAt;

  /// 保持输入条子树稳定，避免包裹层切换时 TextField 失焦。
  final GlobalKey _inputBarContentKey = GlobalKey(debugLabel: 'aiInputBar');

  double _lastKeyboardInsetBottom = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 监听输入框焦点变化
    logic.state.questionFocusNode.addListener(onFocusChange);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(days: 999),
    )..addListener(_tick);

    // 上传预览区显示/变化后：会话列表滚到底部；预览区滑到最右侧「+」。
    _fileUrlWorker = ever(logic.state.fileUrl, (_) {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        logic.scrollToBottom(force: true);
        _scrollPreviewToEnd();
      });
    });
    _attachmentPanelWorker = ever(logic.state.attachmentPanelExpanded, (_) {
      _onBottomPanelExpandedChanged();
    });
    _moreMenuPanelWorker = ever(logic.state.moreMenuPanelExpanded, (_) {
      _onBottomPanelExpandedChanged();
    });

    // 只在录音时启动动画回调，避免常驻每帧重绘导致耗电。
    _recordingWorker = ever(logic.state.isRecording, (bool isRecording) {
      if (!mounted) return;
      if (isRecording) {
        _lastTickAt = null;
        // 每次开始录音都重启 ticker：避免「仍 isAnimating 时跳过 forward」与残留状态；
        // 与 logic 中清空 pulses 配合，保证 age 持续累加、旧波能衰减。
        _controller.stop();
        _controller.forward(from: 0);
      } else {
        _lastTickAt = null;
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fileUrlWorker?.dispose();
    _attachmentPanelWorker?.dispose();
    _moreMenuPanelWorker?.dispose();
    _recordingWorker?.dispose();
    _previewScrollDebounce?.cancel();
    _controller.dispose();
    // 移除焦点监听，避免内存泄漏
    logic.state.questionFocusNode.removeListener(onFocusChange);
    super.dispose();
  }

  /// 附件预览区滚到最右侧「+」：防抖合并多次更新，短距轻滑、长距柔和动画。
  void _scrollPreviewToEnd() {
    _previewScrollDebounce?.cancel();
    _previewScrollDebounce = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _applyPreviewScroll(retryIfNoClients: true);
      });
    });
  }

  void _applyPreviewScroll({bool retryIfNoClients = false}) {
    final ScrollController c = logic.state.previewScroll;
    if (!c.hasClients) {
      if (retryIfNoClients) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _applyPreviewScroll();
        });
      }
      return;
    }
    final double max = c.position.maxScrollExtent;
    if (max <= 0) return;

    final double delta = max - c.offset;
    // 已在最右或「+」已在可视区内，不滚
    if (delta <= 4.w) return;

    // 约一张缩略图宽度内：无动画贴齐，避免明显「滑一下」
    final double softJumpThreshold = 86.w;
    if (delta <= softJumpThreshold) {
      c.jumpTo(max);
      return;
    }

    // 距离较远：短时长 + 缓出曲线，减弱生硬感
    final int ms = (80 + delta * 0.15).round().clamp(100, 180);
    c.animateTo(
      max,
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
    );
  }

  void _onBottomPanelExpandedChanged() {
    if (!mounted) return;
    // 仅在面板展开（视口变矮）时贴底；收起时视口变高，列表会自行夹紧到底。
    // 快捷入口（如血糖分析）在收起面板的同一帧追加新消息，此时内容已撑高但
    // 尚未滚到底，若跑 shouldPinOnKeyboardRise 会误判「用户在看历史」并关掉
    // _chatFollowBottom，导致整条流式回答都不再自动贴底。
    if (!logic.state.bottomInputPanelExpanded) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 与软键盘一致：不在底部时不强制滚到底。
      logic.pinChatToBottomForViewportShrink();
    });
  }

  void onFocusChange() {
    if (logic.state.questionFocusNode.hasFocus) {
      if (logic.state.bottomInputPanelExpanded) {
        logic.closeBottomExpandPanels();
      }
      // 输入条 UI 由 FocusNode 的 ListenableBuilder 刷新，避免整页 update 拖慢首次弹键盘。
      // 软键盘贴底补滚只在 didChangeMetrics（键盘真正弹起）且当前在底部时处理，
      // 不在底部时获焦也不滚动，避免打断浏览历史。
    } else {
      logic.onInputDismissed();
      logic.update();
    }
  }

  /// 无焦点时单击输入区：仅获取焦点，不录音。
  void _onTextInputTap() {
    if (logic.state.isVoiceMode.value) {
      return;
    }
    if (!logic.state.questionFocusNode.hasFocus) {
      logic.state.questionFocusNode.requestFocus();
    }
  }

  void _onVoiceLongPressStart(LongPressStartDetails details) {
    unawaited(_onVoiceLongPressStartAsync());
  }

  Future<void> _onVoiceLongPressStartAsync() async {
    // AI 登录失败时仍展示录音；真正发送/请求时再校验并 Toast。
    logic.setVoicePressActive(true);
    logic.startRecord();
  }

  void _onVoiceLongPressEnd(LongPressEndDetails details) {
    logic.stopRecord();
    logic.setVoicePressActive(false);
  }

  void _onVoiceLongPressCancel() {
    logic.stopRecord(force: true);
    logic.setVoicePressActive(false);
  }

  void _onVoiceLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (logic.state.isRecording.value) {
      final double totalOffsetY = details.localOffsetFromOrigin.dy;
      logic.state.slideOffsetY.value = totalOffsetY;
      logic.state.isCancelRecord.value = totalOffsetY < -30.w;
    }
  }

  /// 仅输入区需要「按住说话」；文字已聚焦时不包长按，避免 iOS 无法粘贴。
  Widget _wrapInputBarLongPress({
    required bool enable,
    required Widget child,
  }) {
    if (!enable) {
      return child;
    }
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(
            duration: AiAssistantLogic.voiceLongPressDuration,
          ),
          (LongPressGestureRecognizer instance) {
            instance
              ..onLongPressStart = (LongPressStartDetails details) {
                if (!_shouldHandleBarLongPress()) {
                  return;
                }
                if (Platform.isIOS) {
                  HapticFeedback.selectionClick();
                }
                _onVoiceLongPressStart(details);
              }
              ..onLongPressEnd = _onVoiceLongPressEnd
              ..onLongPressCancel = _onVoiceLongPressCancel
              ..onLongPressMoveUpdate = _onVoiceLongPressMoveUpdate;
          },
        ),
      },
      child: child,
    );
  }

  /// 文字模式且输入框已有焦点时，输入条不再响应「按住说话」。
  bool _shouldHandleBarLongPress() {
    return logic.state.isVoiceMode.value ||
        !logic.state.questionFocusNode.hasFocus;
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!mounted) return;
    final double insetBottom = MediaQuery.viewInsetsOf(context).bottom;
    if (insetBottom <= 1) {
      logic.onInputDismissed();
    }
    if ((_lastKeyboardInsetBottom - insetBottom).abs() < 0.5) {
      return;
    }
    final bool keyboardRising =
        insetBottom > _lastKeyboardInsetBottom && insetBottom > 1;
    // 在 setState 导致列表视口变矮之前判断：不在底部则不补滚。
    final bool shouldPin =
        keyboardRising && logic.shouldPinOnKeyboardRise();
    _lastKeyboardInsetBottom = insetBottom;
    setState(() {});
    if (shouldPin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        logic.pinChatToBottomForViewportShrink();
      });
    }
  }

  // Markdown样式配置
  /// 行内/块级代码与正文统一，避免误解析 Markdown 时出现小字号黑字。
  TextStyle _markdownCodeStyleFrom(TextStyle body) {
    return body.copyWith(
      backgroundColor: Colors.transparent,
      fontFamily: null,
      fontFamilyFallback: null,
    );
  }

  MarkdownStyleSheet _applyMarkdownCodeStyles(
    MarkdownStyleSheet sheet,
    TextStyle body,
  ) {
    final TextStyle code = _markdownCodeStyleFrom(body);
    return sheet.copyWith(
      code: code,
      codeblockDecoration: const BoxDecoration(),
      codeblockPadding: EdgeInsets.zero,
    );
  }

  MarkdownStyleSheet getMarkdownStyle() {
    final styles = AiAssistantStyles();
    final TextStyle body = styles.getMarkdownBodyStyle();
    return _applyMarkdownCodeStyles(
      MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: body,
        strong: styles.getMarkdownStrongStyle(),
        em: styles.getMarkdownEmStyle(),
        h1: styles.getMarkdownH1Style(),
        h2: styles.getMarkdownH2Style(),
        listBullet: styles.getMarkdownListStyle(),
        blockSpacing: 8.w,
        listIndent: 16.w,
      ),
      body,
    );
  }

  /// 用户气泡：正文与自动识别的链接均为白字。
  MarkdownStyleSheet getUserBubbleMarkdownStyle() {
    final TextStyle userStyle = AiAssistantStyles().getUserBubbleStyle();
    return _applyMarkdownCodeStyles(
      MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: userStyle,
        a: userStyle,
        strong: userStyle.copyWith(fontWeight: FontWeight.w600),
        em: userStyle.copyWith(fontStyle: FontStyle.italic),
        listBullet: userStyle,
      ),
      userStyle,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // 注册 viewInsets 依赖，键盘高度变化时整页重建（不仅依赖 logic.update）。
    MediaQuery.viewInsetsOf(context);
    return CommonNoAppBarScaffold(
        context: context,
        backgroundColor: Colors.white,
        needSafeArea: false,
        body: SafeArea(
          top: true,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.only(bottom: 32.w),
            child: GetBuilder<AiAssistantLogic>(
              builder: (logic) => buildPage(context),
            ),
          ),
        ));
  }

  // 构建猜你想问区域
  Widget buildGuessAsk() {
    return ListView.builder(
      controller: logic.state.chatScrollController,
      padding: EdgeInsets.zero,
      itemCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        // 猜你想问
        if (index == 0) {
          return Container(
              padding: EdgeInsets.fromLTRB(20.w, 8.w, 8.w, 20.w),
              constraints: BoxConstraints(minHeight: 265.w),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [COLOR_E8F4FC, COLOR_F5FAFD],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28.w),
              ),
              child: Stack(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        '猜你想问',
                        style: AiAssistantStyles().getBodyStyle(),
                      ),
                      Image.asset(
                        'images/ai_question.png',
                        width: 56.w,
                        height: 56.w,
                      ),
                    ],
                  ),
                  Positioned(
                    top: 52.w,
                    left: 0.w,
                    right: 0.w,
                    child: Obx(() {
                      final guessList = logic.state.guessQuestion;
                      return Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: guessList.asMap().entries.map((entry) {
                            int index = entry.key;
                            String question = entry.value;
                            return Container(
                                width: double.infinity,
                                constraints: BoxConstraints(minHeight: 48.w),
                                margin:
                                    EdgeInsets.only(top: index > 0 ? 8.w : 0.w),
                                padding: EdgeInsets.symmetric(
                                    horizontal: 12.w, vertical: 8.w),
                                decoration: BoxDecoration(
                                  color: COLOR_FFFFFF,
                                  borderRadius: BorderRadius.circular(31.w),
                                ),
                                child: InkWell(
                                  onTap: () {
                                    logic.handleSelectQuestion(question);
                                  },
                                  child: Row(
                                    children: [
                                      Image.asset(
                                        'images/ai_pound_sign.png',
                                        width: 16.w,
                                        height: 16.w,
                                      ),
                                      SizedBox(width: 10.w),
                                      Expanded(
                                        child: Text(
                                          question,
                                          style: AiAssistantStyles()
                                              .getSubBodyStyle(),
                                        ),
                                      ),
                                      SizedBox(width: 10.w),
                                      Image.asset(
                                        'images/ai_right-arrow.png',
                                        width: 16.w,
                                        height: 16.w,
                                      ),
                                    ],
                                  ),
                                ));
                          }).toList());
                    }),
                  ),
                ],
              ));
        } else {
          // 换一批
          return GestureDetector(
            onTap: () {
              if (logic.state.guessAskRotating.value) {
                return;
              }
              logic.state.guessAskRotating.value = true;
              logic.getGuessQuestion();
            },
            child: Container(
              margin: EdgeInsets.only(top: 20.w),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: Container(
                      width: 96.w,
                      height: 32.w,
                      decoration: BoxDecoration(
                        color: COLOR_F4F7FC,
                        borderRadius: BorderRadius.circular(22.w),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 16.w,
                            height: 16.w,
                            child: RotatingImage(
                              isRotating: logic.state.guessAskRotating.value,
                              assetPath: 'images/ai_refresh.png',
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Text(
                            '换一批',
                            style: AiAssistantStyles().getSecondaryStyle(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      },
    );
  }

  // 构建上传模版展示区域
  Widget buildUploadTemplate() {
    return Expanded(
        child: Column(
      children: [
        // 第一个框
        Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: COLOR_F8F9FB,
              borderRadius: BorderRadius.circular(12.w),
            ),
            child: Column(
              children: [
                RichText(
                  textAlign: TextAlign.left,
                  text: TextSpan(
                    style: AiAssistantStyles().getBodyLineStyle(),
                    children: [
                      TextSpan(text: '请发送'),
                      TextSpan(
                        text: '边框完整、图文清晰',
                        style: AiAssistantStyles().getBoldStyle(),
                      ),
                      TextSpan(text: '的'),
                      TextSpan(
                        text: '检查报告图片',
                        style: AiAssistantStyles().getBoldStyle(),
                      ),
                      TextSpan(text: '，或20M以内的'),
                      TextSpan(
                        text: '体检报告文件',
                        style: AiAssistantStyles().getBoldStyle(),
                      ),
                      const TextSpan(
                        text: '。我将为你提供专业医学解读与针对性健康建议。',
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 12.w),
                Container(
                  height: 118.w,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.w),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // 图文清晰
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            'images/ai_upload_report.png',
                            width: 123.w,
                            height: 78.w,
                          ),
                          SizedBox(height: 6.w),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Image.asset(
                                'images/ai_upload_select.png',
                                width: 16.w,
                                height: 16.w,
                              ),
                              SizedBox(width: 4.w),
                              Text(
                                '图文清晰',
                                style: AiAssistantStyles().getTagStyle(),
                              )
                            ],
                          )
                        ],
                      ),
                      // 分割线
                      Container(
                        width: 1.w,
                        height: 118.w,
                        color: COLOR_F4F7FC,
                      ),
                      // 边框完整
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            'images/ai_upload_phone.png',
                            width: 123.w,
                            height: 78.w,
                          ),
                          SizedBox(height: 6.w),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Image.asset(
                                'images/ai_upload_select.png',
                                width: 16.w,
                                height: 16.w,
                              ),
                              SizedBox(width: 4.w),
                              Text(
                                '边框完整',
                                style: AiAssistantStyles().getTagStyle(),
                              )
                            ],
                          )
                        ],
                      ),
                    ],
                  ),
                )
              ],
            )),
        SizedBox(height: 20.w),
        // 第二个框
        Container(
          height: 180.w,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [COLOR_E8F4FC, COLOR_F5FAFD],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20.w),
            boxShadow: [
              BoxShadow(
                color: Color.fromRGBO(235, 240, 245, 0.5),
                blurRadius: 3.w,
                spreadRadius: 0,
                offset: Offset(0, 5.w),
              )
            ],
          ),
          child: Stack(
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(12.w, 12.w, 12.w, 20.w),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI智能解读报告',
                      style: AiAssistantStyles().getSectionTitleStyle(),
                    ),
                    Image.asset(
                      ImageConfig.iconAIUploadDocument,
                      width: 56.w,
                      height: 56.w,
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0.w,
                right: 0.w,
                bottom: 0.w,
                child: Container(
                    width: double.infinity,
                    height: 140.w,
                    decoration: BoxDecoration(
                      color: COLOR_FFFFFF,
                      borderRadius: BorderRadius.circular(20.w),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // 拍照
                        InkWell(
                          onTap: () {
                            logic.openCamera();
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Image.asset(
                                'images/ai_upload_camera.png',
                                width: 65.w,
                                height: 65.w,
                              ),
                              SizedBox(height: 6.w),
                              Text(
                                '拍照',
                                style: AiAssistantStyles().getSmallBodyStyle(),
                              ),
                            ],
                          ),
                        ),
                        // 上传照片
                        InkWell(
                          onTap: () {
                            logic.openAlbum();
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Image.asset(
                                'images/ai_upload_photo.png',
                                width: 65.w,
                                height: 65.w,
                              ),
                              SizedBox(height: 6.w),
                              Text(
                                '上传图片',
                                style: AiAssistantStyles().getSmallBodyStyle(),
                              ),
                            ],
                          ),
                        ),
                        // 上传文档
                        InkWell(
                          onTap: () {
                            logic.doChooseFile();
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Image.asset(
                                'images/ai_upload-template_document.png',
                                width: 65.w,
                                height: 65.w,
                              ),
                              SizedBox(height: 6.w),
                              Text(
                                '上传文档',
                                style: AiAssistantStyles().getSmallBodyStyle(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )),
              ),
            ],
          ),
        ),
      ],
    ));
  }

  // 构建用户普通消息
  Widget buildUserCommonMsg(ChatMessage msg) {
    return Flexible(
      child: Container(
          padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 10.w),
          decoration: BoxDecoration(
            color: COLOR_PRIMARY,
            borderRadius: BorderRadius.circular(14.w),
          ),
          child: SelectableMarkdownBody(
            data: prepareUserMarkdownData(msg.content.value),
            styleSheet: getUserBubbleMarkdownStyle(),
            builders: {'color': ColorSpanBuilder()},
            extensionSet: logic.state.customExtensionSet,
            shrinkWrap: true,
            softLineBreak: true,
          )),
    );
  }

  // 构建用户图片消息
  Widget buildUserImageMsg(ChatMessage msg) {
    final List<String> urls = logic
        .extractUrlListFromContentString(msg.content.value)
        .where((url) => url.startsWith('http'))
        .toList();
    final List<String> imageUrls =
        urls.isNotEmpty ? urls : <String>[msg.content.value];
    if (imageUrls.length > 1) {
      return Flexible(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          child: Row(
            children: imageUrls.asMap().entries.map((entry) {
              final int index = entry.key;
              final String url = entry.value;
              return Container(
                margin: EdgeInsets.only(right: 10.w),
                width: 96.w,
                height: 96.w,
                decoration: BoxDecoration(
                  border: Border.all(color: COLOR_D5D8DE, width: 1.w),
                  borderRadius: BorderRadius.circular(12.w),
                ),
                child: GestureDetector(
                  onTap: () {
                    previewImage(url, urls: imageUrls, initialIndex: index);
                  },
                  child: ChatImageThumbnail(
                    key: ValueKey<String>('history-image-$url'),
                    url: url,
                    width: 96.w,
                    height: 96.w,
                    borderRadius: BorderRadius.circular(12.w),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      );
    }
    final String imageUrl = imageUrls.first;
    return Flexible(
      child: Container(
          padding: EdgeInsets.symmetric(horizontal: 0.w, vertical: 0.w),
          decoration: BoxDecoration(
            border: Border.all(color: COLOR_D5D8DE, width: 1.w),
            borderRadius: BorderRadius.circular(12.w),
          ),
          child: GestureDetector(
              onTap: () async {
                // 图片气泡
                previewImage(imageUrl);
              },
              child: ChatImageThumbnail(
                key: ValueKey<String>('history-image-$imageUrl'),
                url: imageUrl,
                width: 76.w,
                height: 76.w,
                borderRadius: BorderRadius.circular(12.w),
              ))),
    );
  }

  // 构建用户pdf消息
  Widget buildUserPdfMsg(ChatMessage msg) {
    final String pdfName = (msg.documentName?.value?.trim().isNotEmpty ?? false)
        ? msg.documentName!.value!.trim()
        : logic.fileNameFromUrl(msg.content.value);
    return Flexible(
        child: Container(
            padding: EdgeInsets.symmetric(horizontal: 0.w, vertical: 0.w),
            decoration: BoxDecoration(
              border: Border.all(color: COLOR_D5D8DE, width: 1.w),
              borderRadius: BorderRadius.circular(12.w),
            ),
            child: GestureDetector(
                onTap: () async {
                  ToastUtil.showToast('正在加载PDF...');
                  String? localPdfPath =
                      await PdfUtils.downloadNetworkPdf(msg.content.value);
                  if (localPdfPath != null) {
                    Get.to(() => PdfPreviewPage(
                          pdfPath: localPdfPath,
                          pdfName: pdfName,
                        ));
                  }
                },
                child: Container(
                    width: 76.w,
                    height: 76.w,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12.w),
                    ),
                    child: Stack(
                      children: [
                        SizedBox(
                          width: 76.w,
                          height: 76.w,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Image.asset('images/ai_pdf.png',
                                  width: 32.w, height: 32.w),
                              SizedBox(height: 6.w),
                              Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 4.w, vertical: 0.w),
                                child: Text(
                                  pdfName.length > 8
                                      ? '${pdfName.substring(0, 8)}...'
                                      : pdfName,
                                  style: AiAssistantStyles().getMetaStyle(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              // 文件名超长省略
                            ],
                          ),
                        )
                      ],
                    )))));
  }

  // 构建助手消息
  Widget buildAssistantMag(ChatMessage msg) {
    // 告警 SOP 必须走 _buildAgentStateCard：analysis / 曲线 / 问卷都在此拼装；若落到下方 Markdown 且 content 为空 → 空气泡。
    // 答完一题后 active 会切到新占位，旧题气泡不再 active，但仍须渲染题卡（只读由 _buildAlertQuestionStep 内 readOnly 控制）。
    // 流式占位用 _buildAgentStateCard 内的简化行（「加载题目中…」），避免重复题干闪动。
    final AgentStateEntity? agentSt = msg.agentState;
    if (logic.isSopQuestionnaireCardMessage(agentSt)) {
      return _buildAgentStateCard(msg);
    }
    return Flexible(
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 10.w),
        decoration: BoxDecoration(
          color: COLOR_F7F7F7,
          borderRadius: BorderRadius.circular(14.w),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            msg.isStreaming.value && msg.content.isEmpty
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 18.w,
                            height: 18.w,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.5.w,
                              color: COLOR_PRIMARY,
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Text('正在思考',
                              style: AiAssistantStyles().getMutedStyle())
                        ],
                      ),
                      SizedBox(height: 8.w),
                      SelectableMarkdownBody(
                        data: msg.message.value.replaceAll('<br>', '  \n'),
                        styleSheet: _applyMarkdownCodeStyles(
                          MarkdownStyleSheet.fromTheme(Theme.of(context))
                              .copyWith(
                            p: AiAssistantStyles().getMutedStyle(),
                            blockSpacing: 8.w,
                            listIndent: 16.w,
                          ),
                          AiAssistantStyles().getMutedStyle(),
                        ),
                        builders: {'color': ColorSpanBuilder()},
                        extensionSet: logic.state.customExtensionSet,
                        shrinkWrap: true,
                        softLineBreak: true,
                      ),
                    ],
                  )
                : SelectableMarkdownBody(
                    data: msg.content.value.replaceAll('<br>', '  \n'),
                    styleSheet: getMarkdownStyle(),
                    shrinkWrap: true,
                    builders: {'color': ColorSpanBuilder()},
                    extensionSet: logic.state.customExtensionSet,
                    softLineBreak: true,
                  ),
            _buildDeviceVideoSection(msg),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceVideoSection(ChatMessage msg) {
    return Obx(() {
      // 流式输出期间不展示视频，避免正文增长时视频区反复插入导致界面抖动。
      if (msg.isStreaming.value || msg.deviceVideos.isEmpty) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: msg.deviceVideos
            .map((DeviceVideoEntity video) => _buildDeviceVideoCard(video))
            .toList(),
      );
    });
  }

  Widget _buildDeviceVideoCard(DeviceVideoEntity video) {
    final String title = video.title?.trim() ?? '';
    final String duration = video.formattedDuration;
    return Padding(
      padding: EdgeInsets.only(top: 10.w),
      child: GestureDetector(
        onTap: () => _previewDeviceVideo(video),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10.w),
          child: ColoredBox(
            color: COLOR_E5E5E5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (video.hasCover)
                        CachedNetworkImage(
                          imageUrl: video.coverUrl!,
                          fit: BoxFit.cover,
                          placeholder: (_, __) =>
                              _buildDeviceVideoPlaceholder(),
                          errorWidget: (_, __, ___) =>
                              _buildDeviceVideoPlaceholder(),
                        )
                      else
                        _buildDeviceVideoPlaceholder(),
                      Center(
                        child: Container(
                          width: 44.w,
                          height: 44.w,
                          decoration: const BoxDecoration(
                            color: Color.fromRGBO(0, 0, 0, 0.45),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 28.w,
                          ),
                        ),
                      ),
                      if (duration.isNotEmpty)
                        Positioned(
                          right: 8.w,
                          bottom: 8.w,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 6.w,
                              vertical: 2.w,
                            ),
                            decoration: BoxDecoration(
                              color: const Color.fromRGBO(0, 0, 0, 0.55),
                              borderRadius: BorderRadius.circular(4.w),
                            ),
                            child: Text(
                              duration,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11.sp,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (title.isNotEmpty)
                  Container(
                    width: double.infinity,
                    color: Colors.white,
                    padding: EdgeInsets.fromLTRB(10.w, 8.w, 10.w, 10.w),
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AiAssistantStyles().getSubBodyStyle(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceVideoPlaceholder() {
    return ColoredBox(
      color: COLOR_D5D8DE,
      child: Center(
        child: Icon(
          Icons.videocam_outlined,
          color: Colors.white,
          size: 36.w,
        ),
      ),
    );
  }

  void _previewDeviceVideo(DeviceVideoEntity video) {
    final String url = video.url?.trim() ?? '';
    if (url.isEmpty) {
      ToastUtil.showToast('视频地址无效');
      return;
    }
    Get.dialog(
      ChatVideoPlayerDialog(video: video),
      barrierDismissible: true,
      useSafeArea: false,
    );
  }

  DateTime? _tryParseMeasureTime(String? raw) {
    final String s = (raw ?? '').trim();
    if (s.isEmpty) return null;
    DateTime? dt = DateTime.tryParse(s);
    if (dt != null) return dt;
    // 兜底：把 `YYYY-MM-DD HH:mm:ss` 的空格替换为 `T`
    if (s.contains(' ') && s.length >= 16) {
      dt = DateTime.tryParse(s.replaceFirst(' ', 'T'));
      if (dt != null) return dt;
    }
    return null;
  }

  bool _isGlucoseSpanMoreThan24Hours(List<GlucosePointsEntity> points) {
    DateTime? minT;
    DateTime? maxT;
    for (final p in points) {
      final DateTime? t = _tryParseMeasureTime(p.time);
      if (t == null) continue;
      minT = (minT == null || t.isBefore(minT)) ? t : minT;
      maxT = (maxT == null || t.isAfter(maxT)) ? t : maxT;
    }
    if (minT == null || maxT == null) return false;
    return maxT.difference(minT) > const Duration(hours: 24);
  }

  /// 对话告警卡片：展示四分位 AGP 图（与「血糖快速波动」及新增多日 TIR 类 SOP 一致）。
  bool _usesDialogueQuartileAgpChart(String sopType) {
    switch (sopType) {
      case TriggeredSOP.GLUCOSE_FLUCTUATION:
      case TriggeredSOP.PREDIABETES_RISK:
      case TriggeredSOP.GLUCOSE_NORMAL:
      case TriggeredSOP.GLUCOSE_ON_TARGET_YOUNG:
      case TriggeredSOP.GLUCOSE_ON_TARGET_ELDERLY:
        return true;
      default:
        return false;
    }
  }

  /// AGP 辅助线标识区间（mmol/L），按 SOP 类型与产品定义对齐。
  ({double low, double high}) _agpHighlightBandForSop(String sopType) {
    switch (sopType) {
      case TriggeredSOP.PREDIABETES_RISK:
      case TriggeredSOP.GLUCOSE_NORMAL:
        return (low: 3.9, high: 7.8);
      case TriggeredSOP.GLUCOSE_ON_TARGET_YOUNG:
      case TriggeredSOP.GLUCOSE_ON_TARGET_ELDERLY:
      case TriggeredSOP.GLUCOSE_FLUCTUATION:
      default:
        return (low: 3.9, high: 10.0);
    }
  }

  bool _shouldShowDialogueQuartileChart(
    AgentStateEntity agentState,
    List<GlucosePointsEntity> displayPoints,
  ) {
    // 历史/会话内 12 小时概览（非告警 SOP）固定折线图，不走多日 AGP 四分位。
    if (agentState.triggeredByGlucoseOverview == true &&
        agentState.triggeredByAlert != true) {
      return false;
    }
    final String sopType = agentState.sopType ?? '';
    if (!_usesDialogueQuartileAgpChart(sopType)) return false;
    return _isGlucoseSpanMoreThan24Hours(displayPoints);
  }

  List<QuartileMapVO> _convertDisplayPointsToQuartiles(
    List<GlucosePointsEntity> displayPoints,
  ) {
    final List<CgmBloodGlucosePoint> points = <CgmBloodGlucosePoint>[];
    for (final p in displayPoints) {
      final double value = (p.value ?? 0).toDouble();
      if (value <= 0) continue;
      final String? time = p.time;
      final int hour = extractHourFromMeasureTime(time ?? '');
      points.add(
        CgmBloodGlucosePoint(
          hour: hour,
          measureValue: value,
          measureTime: time,
        ),
      );
    }
    return selectQuartileMap(bloodGlucoseVOList: points);
  }

  //构建推送消息模板
  Widget _buildAgentStateCard(ChatMessage msg) {
    final AgentStateEntity? agentStateNullable = msg.agentState;
    if (agentStateNullable == null) {
      return Flexible(child: SizedBox.shrink());
    }
    // 提交答案后占位气泡仍带上一题的 agentState（供逻辑层定位 active），若按完整卡片渲染会重复出现刚答过的题干，下一题到达前再切换，产生「闪一下」。
    if (msg.isStreaming.value) {
      return Flexible(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 10.w),
          decoration: BoxDecoration(
            color: COLOR_F8F9FB,
            borderRadius: BorderRadius.circular(14.w),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 18.w,
                height: 18.w,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5.w,
                  color: COLOR_PRIMARY,
                  strokeCap: StrokeCap.round,
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                '加载题目中…',
                style: AiAssistantStyles().getMutedStyle(),
              ),
            ],
          ),
        ),
      );
    }
    final AgentStateEntity agentState = agentStateNullable;
    final stats = agentState.stats;
    final points = agentState.glucosePoints ?? <GlucosePointsEntity>[];
    final bool isGlucoseOverviewHistory =
        agentState.triggeredByGlucoseOverview == true &&
            agentState.triggeredByAlert != true;
    // 告警 SOP / 历史 12 小时概览：时间 alertAt、描述 content（辅以 analysis）、曲线 glucosePoints。
    final String trimmedContent = msg.content.value.trim();
    final String analysisText = (agentState.analysis ?? '').trim();

    // 趋势图：直接使用后端返回的 glucosePoints
    final List<GlucosePointsEntity> displayPoints = points;

    final String detailTitle = trimmedContent;

    final String alertTimeText = (agentState.alertAt?.isNotEmpty ?? false)
        ? MyDateUtil.formatMonthDayHm(agentState.alertAt!)
        : '';
    // 仅首题展示告警概览：曲线图气泡 + 下方分析气泡。
    // 后续题即使有其它残留字段，也不展示这两块。

    final String sopType = agentState.sopType ?? '';
    final ({double low, double high}) agpBand = isGlucoseOverviewHistory
        ? (low: 3.9, high: 10.0)
        : _agpHighlightBandForSop(sopType);

    final bool useQuartileChart =
        _shouldShowDialogueQuartileChart(agentState, displayPoints);
    final List<QuartileMapVO> quartileData = useQuartileChart
        ? _convertDisplayPointsToQuartiles(displayPoints)
        : <QuartileMapVO>[];

    final bool hasChartData =
        useQuartileChart ? quartileData.isNotEmpty : displayPoints.isNotEmpty;

    final bool showGlucoseOverviewAnalysisPanel =
        isGlucoseOverviewHistory && hasChartData;

    final bool showAlertOverviewPanel =
        agentState.triggeredByAlert == true && hasChartData;

    final bool showOverviewPanel =
        showAlertOverviewPanel || showGlucoseOverviewAnalysisPanel;

    final List<String> chartBottomLabels = useQuartileChart
        ? DialogueQuartileCgmChart.resolveEvenBottomLabels(quartileData)
        : GlucoseAlertLineChart.resolveEvenBottomLabels(
            displayPoints: displayPoints,
            maxGapMin: logic.state.chartGapMin,
            axisRangeStartTime: agentState.timeRange?.startTime,
            axisRangeEndTime: agentState.timeRange?.endTime,
          );

    final LineChartData lineChartData = useQuartileChart
        ? DialogueQuartileCgmChart.buildQuartileChartData(
            quartiles: quartileData,
            lowThreshold: agpBand.low,
            highThreshold: agpBand.high,
            showBottomAxisTitles: false,
          )
        : GlucoseAlertLineChart.buildLineChartData(
            displayPoints: displayPoints,
            lowThreshold: agpBand.low,
            highThreshold: agpBand.high,
            showBottomAxisTitles: false,
            maxGapMin: logic.state.chartGapMin,
            axisRangeStartTime: agentState.timeRange?.startTime,
            axisRangeEndTime: agentState.timeRange?.endTime,
          );

    return Flexible(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showOverviewPanel)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 10.w),
              decoration: BoxDecoration(
                color: COLOR_F7F7F7,
                borderRadius: BorderRadius.circular(14.w),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (alertTimeText.isNotEmpty)
                    SelectableMarkdownBody(
                      data: alertTimeText.replaceAll('<br>', '  \n'),
                      styleSheet: getMarkdownStyle(),
                      builders: {'color': ColorSpanBuilder()},
                      extensionSet: logic.state.customExtensionSet,
                      softLineBreak: true,
                    ),
                  SizedBox(height: 8.w),
                  if (detailTitle.isNotEmpty)
                    SelectableMarkdownBody(
                      data: detailTitle.replaceAll('<br>', '  \n'),
                      styleSheet: getMarkdownStyle(),
                      builders: {'color': ColorSpanBuilder()},
                      extensionSet: logic.state.customExtensionSet,
                      softLineBreak: true,
                    ),
                  if (stats?.extraInfo?.isNotEmpty ?? false) ...[
                    SizedBox(height: 6.w),
                    SelectableMarkdownBody(
                      data: stats!.extraInfo?.replaceAll('<br>', '  \n') ?? '',
                      styleSheet: getMarkdownStyle(),
                      builders: {'color': ColorSpanBuilder()},
                      extensionSet: logic.state.customExtensionSet,
                      softLineBreak: true,
                    ),
                  ],
                  SizedBox(height: 12.w),
                  Container(
                    height: 210.w,
                    width: double.infinity,
                    padding: EdgeInsets.only(right: 5.w, top: 18.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14.w),
                    ),
                    child: !hasChartData && !isGlucoseOverviewHistory
                        ? Center(
                            child: Text(
                              '暂无血糖数据',
                              style: AiAssistantStyles().getBodyStyle(),
                            ),
                          )
                        : DialogueCgmTrendChart(
                            chartData: lineChartData,
                            bottomLabels: chartBottomLabels,
                          ),
                  ),
                ],
              ),
            ),
          if (showOverviewPanel) SizedBox(height: 12.w),
          if (showAgentStateAnalysisBelowCard &&
              showOverviewPanel &&
              analysisText.isNotEmpty &&
              analysisText != detailTitle)
            Container(
              padding: EdgeInsets.all(14.w),
              decoration: BoxDecoration(
                color: COLOR_F7F7F7,
                borderRadius: BorderRadius.circular(14.w),
              ),
              child: SelectableMarkdownBody(
                data: analysisText.replaceAll('<br>', '  \n'),
                styleSheet: getMarkdownStyle(),
                builders: {'color': ColorSpanBuilder()},
                extensionSet: logic.state.customExtensionSet,
                softLineBreak: true,
              ),
            ),
          // SOP 完成后仍展示题干与已填内容（只读），勿因 sopCompleted 隐藏整块问卷。
          // 仅当前可点的概览过期时不展示题目；历史只读概览题仍展示。
          if (!(logic.isActiveAlertMessage(msg) &&
                  logic.isOverviewQuestionnaireExpired(agentState)) &&
              ((agentState.questions?.isNotEmpty ?? false) ||
                  agentState.firstQuestion != null ||
                  agentState.question != null)) ...[
            SizedBox(height: 12.w),
            _buildAlertQuestionStep(msg, agentState),
          ],
        ],
      ),
    );
  }

  Widget _buildAlertQuestionStep(ChatMessage msg, AgentStateEntity agentState) {
    final List<QuestionEntity> questions = <QuestionEntity>[
      ...(agentState.questions ?? <QuestionEntity>[]),
    ];
    if (questions.isEmpty && agentState.firstQuestion != null) {
      questions.add(agentState.firstQuestion!);
    }
    if (questions.isEmpty && agentState.question != null) {
      questions.add(agentState.question!);
    }
    if (questions.isEmpty) {
      return const SizedBox.shrink();
    }
    return GetBuilder<AiAssistantLogic>(builder: (_) {
      final bool isActiveMessage = logic.isActiveAlertMessage(msg);
      final int currentIndex =
          isActiveMessage ? logic.alertQuestionIndex : questions.length;
      // 需求：SOP 结束前，已回答题可修改；结束后统一只读（含本消息 sopCompleted，避免与其它待办 SOP 状态串扰）。
      final bool readOnly = agentState.sopCompleted == true ||
          !isActiveMessage ||
          !logic.isAlertQuestionnairePending;
      final int totalQuestions = questions.length;
      final int visibleCount = totalQuestions;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < visibleCount; i++) ...[
            if (i > 0) SizedBox(height: 12.w),
            _buildQuestionBlock(
              q: questions[i],
              index: i,
              currentIndex: currentIndex,
              totalQuestions: totalQuestions,
              readOnly: readOnly,
            ),
          ]
        ],
      );
    });
  }

  Widget _buildQuestionBlock({
    required QuestionEntity q,
    required int index,
    required int currentIndex,
    required int totalQuestions,
    bool readOnly = false,
  }) {
    final bool isAnswered = index < currentIndex;
    final bool isCurrent = index == currentIndex;
    final String qType = q.type ?? '';
    final String displayQuestion = _cleanQuestionTypeLabel(q.question ?? '');
    final String titleText =
        displayQuestion.trim().isNotEmpty ? displayQuestion.trim() : '请继续作答';
    final List<OptionsEntity> displayOptions =
        logic.getDisplayOptionsForQuestion(q);
    final bool choiceLike = qType == 'single_choice' ||
        qType == 'multi_choice' ||
        qType == 'multi_choice_with_upload' ||
        qType == 'drug_dose_select';
    final bool hideAnsweredHeightWeightControls =
        isAnswered && _isHeightWeightOnlyQuestion(q);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 10.w),
      decoration: BoxDecoration(
        color: COLOR_F7F7F7,
        borderRadius: BorderRadius.circular(14.w),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titleText,
            style: AiAssistantStyles().getBodyLineStyle(),
          ),
          if (!hideAnsweredHeightWeightControls) ...[
            SizedBox(height: 15.w),
            _buildQuestionBody(
              q,
              questionIndex: index,
              isCurrent: isCurrent,
              isAnswered: isAnswered,
              readOnly: readOnly,
            ),
          ],
          if (isCurrent &&
              !readOnly &&
              choiceLike &&
              displayOptions.isEmpty) ...[
            SizedBox(height: 8.w),
            Text(
              '未获取到选项，请稍后再试或下拉刷新会话',
              style: AiAssistantStyles().getTipStyle(),
            ),
          ],
          if (!readOnly && isCurrent && qType == 'multi_number_input') ...[
            SizedBox(height: 12.w),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  logic.onAlertQuestionNextOrSubmit();
                },
                child: Container(
                  width: 36.w,
                  height: 36.w,
                  alignment: Alignment.center,
                  child: Image.asset(
                    'images/ai_send.png',
                    width: 18.w,
                    height: 18.w,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _cleanQuestionTypeLabel(String raw) {
    String s = raw.trim();
    // 去掉题目文本里可能附带的题型标注（如：单选/多选）。
    s = s
        .replaceAll(RegExp(r'[\(\（\[\【]\s*(单选|多选)\s*[\)\）\]\】]'), '')
        .replaceAll(RegExp(r'\s*(单选|多选)\s*$'), '')
        .trim();
    return s;
  }

  /// 仅含身高/体重标尺的 multi_number_input 题（如 height_weight）。
  bool _isHeightWeightOnlyQuestion(QuestionEntity q) {
    if ((q.type ?? '') != 'multi_number_input') return false;
    final List<MultiInputsEntity> inputs =
        q.multi_inputs ?? <MultiInputsEntity>[];
    if (inputs.isEmpty) return false;
    return inputs.every(
      (MultiInputsEntity input) =>
          logic.isHeightNumberInput(input) || logic.isWeightNumberInput(input),
    );
  }

  Widget _buildQuestionBody(
    QuestionEntity q, {
    required int questionIndex,
    required bool isCurrent,
    required bool isAnswered,
    bool readOnly = false,
  }) {
    final String qType = q.type ?? '';
    final bool choiceLikeType = qType == 'single_choice' ||
        qType == 'multi_choice' ||
        qType == 'multi_choice_with_upload' ||
        qType == 'drug_dose_select';
    final List<OptionsEntity> displayOptions =
        logic.getDisplayOptionsForQuestion(q);
    if (choiceLikeType) {
      return EvenlyDistributedWrappedOptions<OptionsEntity>(
        items: displayOptions,
        columnsPerRow: EvenlyDistributedWrappedOptions.columnsForChoiceCount(
          displayOptions.length,
          isDoseSelect: logic.usesDoseOptionGridLayout(q, displayOptions),
        ),
        horizontalSpacing: 14.w,
        verticalSpacing: 14.w,
        estimatedItemWidth: (OptionsEntity option) =>
            _estimatedOptionChipWidth(context, option.label ?? ''),
        itemBuilder: (option) {
          final String value = option.value ?? '';
          bool selected = false;
          if (qType == 'single_choice' || qType == 'drug_dose_select') {
            selected = (isAnswered || readOnly)
                ? logic.getAlertSingleAnswerValue(q) == value
                : logic.alertSingleChoice == value;
          } else {
            selected = (isAnswered || readOnly)
                ? logic.getAlertMultiAnswerValues(q).contains(value)
                : logic.alertMultiChoices.contains(value);
          }
          return GestureDetector(
            onTap: () {
              if (readOnly) return;
              if (!isCurrent && !isAnswered) return;
              if (qType == 'single_choice' || qType == 'drug_dose_select') {
                if (isCurrent) {
                  logic.onAlertSingleChoiceSelected(q, value);
                } else {
                  logic.onAlertSingleChoiceSelectedForAnswered(
                      q, value, questionIndex);
                }
              } else {
                if (isCurrent) {
                  logic.onAlertMultiChoiceToggle(q, value);
                } else {
                  logic.onAlertMultiChoiceToggleForAnswered(
                      q, value, questionIndex);
                }
              }
            },
            child: _buildOptionChip(option.label ?? '', selected),
          );
        },
      );
    }
    if (qType == 'multi_number_input') {
      final List<MultiInputsEntity> inputs =
          q.multi_inputs ?? <MultiInputsEntity>[];
      final List<Widget> children = <Widget>[];
      for (int i = 0; i < inputs.length; i++) {
        if (i > 0) {
          children.add(SizedBox(height: 10.w));
        }
        final MultiInputsEntity input = inputs[i];
        final String k = input.key ?? '';
        if (k.isEmpty) continue;
        final String raw = (isAnswered || readOnly)
            ? logic.getAlertNumberAnswerValue(q, k)
            : (logic.alertNumberInputs[k] ?? '');
        if (logic.isHeightNumberInput(input) ||
            logic.isWeightNumberInput(input)) {
          final int fallback = logic.isHeightNumberInput(input) ? 172 : 65;
          final int min = logic.minNumForInput(input);
          final int max = logic.maxNumForInput(input);
          final int iv = logic.intFromAlertNumberString(raw, input, fallback);
          children.add(
            SopNumberRulerRow(
              key: ValueKey<String>(
                  'ruler_${questionIndex}_${q.id}_${q.type}_${q.question}_${k}'),
              label: input.label ?? '',
              unit: input.unit ?? '',
              min: min,
              max: max,
              initialValue: iv,
              enabled: !readOnly && (isCurrent || isAnswered),
              showScaleText: true,
              onChanging: (int v) {
                if (readOnly) return;
                if (isCurrent) {
                  logic.cacheAlertNumberInput(k, v.toString());
                }
              },
              onChanged: (int v) {
                if (readOnly) return;
                if (isCurrent) {
                  logic.onAlertNumberInputChanged(k, v.toString());
                } else {
                  logic.onAlertNumberInputChangedForAnswered(
                      q, k, v.toString());
                }
              },
            ),
          );
          continue;
        }
        final String unit = input.unit ?? '';
        children.add(
          Container(
            margin: EdgeInsets.zero,
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.w),
            decoration: BoxDecoration(
              color: COLOR_F8F9FB,
              borderRadius: BorderRadius.circular(14.w),
              border: Border.all(color: COLOR_D5D8DE, width: 1.w),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 72.w,
                  child: Text(
                    input.label ?? '',
                    style: AiAssistantStyles().getLabelStyle(),
                  ),
                ),
                Expanded(
                  child: TextFormField(
                    key: ValueKey<String>(
                        'q_${questionIndex}_${q.id}_${k}_${isAnswered ? 'a' : 'c'}_${raw}'),
                    initialValue: raw,
                    keyboardType:
                        TextInputType.numberWithOptions(decimal: k == 'weight'),
                    enabled: !readOnly,
                    onChanged: (String v) {
                      if (readOnly) return;
                      if (isCurrent) {
                        logic.onAlertNumberInputChanged(k, v);
                      } else {
                        logic.onAlertNumberInputChangedForAnswered(q, k, v);
                      }
                    },
                    inputFormatters: _numberInputFormatters(inputKey: k),
                    decoration: InputDecoration(
                      hintText: input.placeholder ?? '',
                      hintStyle: AiAssistantStyles().getInputHintStyle(),
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 12.w, vertical: 10.w),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.w),
                        borderSide: BorderSide(color: COLOR_D5D8DE, width: 1.w),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.w),
                        borderSide: BorderSide(color: COLOR_D5D8DE, width: 1.w),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.w),
                        borderSide:
                            BorderSide(color: COLOR_PRIMARY, width: 1.w),
                      ),
                    ),
                    style: AiAssistantStyles().getPickerValueStyle(raw.isEmpty),
                  ),
                ),
                if (unit.isNotEmpty) ...[
                  SizedBox(width: 8.w),
                  Text(
                    unit,
                    style: AiAssistantStyles().getSecondarySmallStyle(),
                  ),
                ],
              ],
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }
    if (qType == 'photo_upload' || qType == 'voice_input') {
      final String hint = q.placeholder ?? q.upload_hint ?? '';
      if (hint.isNotEmpty && isCurrent && !readOnly) {
        return Padding(
          padding: EdgeInsets.only(top: 4.w),
          child: Text(
            hint,
            style: AiAssistantStyles().getTipStyle(),
          ),
        );
      }
      return const SizedBox.shrink();
    }
    // 兜底：只要有 options，就按单选交互展示，不显示“暂不支持的题型”。
    if (displayOptions.isNotEmpty) {
      return EvenlyDistributedWrappedOptions<OptionsEntity>(
        items: displayOptions,
        columnsPerRow: EvenlyDistributedWrappedOptions.columnsForChoiceCount(
          displayOptions.length,
          isDoseSelect: logic.usesDoseOptionGridLayout(q, displayOptions),
        ),
        horizontalSpacing: 14.w,
        verticalSpacing: 14.w,
        estimatedItemWidth: (OptionsEntity option) =>
            _estimatedOptionChipWidth(context, option.label ?? ''),
        itemBuilder: (option) {
          final String value = option.value ?? '';
          final bool selected = (isAnswered || readOnly)
              ? logic.getAlertMultiAnswerValues(q).contains(value) ||
                  logic.getAlertSingleAnswerValue(q) == value
              : logic.alertMultiChoices.contains(value) ||
                  logic.alertSingleChoice == value;
          return GestureDetector(
            onTap: () {
              if (readOnly) return;
              if (!isCurrent && !isAnswered) return;
              if (isCurrent) {
                logic.onAlertMultiChoiceToggle(q, value);
              } else {
                logic.onAlertMultiChoiceToggleForAnswered(
                    q, value, questionIndex);
              }
            },
            child: _buildOptionChip(option.label ?? '', selected),
          );
        },
      );
    }
    return const SizedBox.shrink();
  }

  double _estimatedOptionChipWidth(BuildContext context, String text) {
    final double horizontalPad = 14.w;
    final double minContentW = CommonTextStyles.TEXT_SIZE_18 * 3;
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: AiAssistantStyles().getChipTextStyle(),
      ),
      maxLines: 1,
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
    )..layout();
    final double contentW = max(minContentW, painter.width);
    return contentW + horizontalPad * 2;
  }

  /// 选项在固定列网格中等宽铺满；长文案最多两行省略。
  Widget _buildOptionChip(String text, bool selected) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 8.w),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10.w),
        border: Border.all(
          color: COLOR_979797,
          width: 1,
        ),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AiAssistantStyles().getChipTextStyle(),
      ),
    );
  }

  void _closeAttachmentPanel() {
    logic.closeAttachmentPanel();
  }

  void _closeMoreMenuPanel() {
    logic.closeMoreMenuPanel();
  }

  Widget _buildMoreMenuPanel(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 15.w, bottom: Platform.isIOS ? 0 : 5.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 2.w),
          Expanded(
            child: _buildAttachmentEntry(
              label: '血糖分析',
              icon: 'images/ai_blood_analysis.png',
              onTap: () {
                _closeMoreMenuPanel();
                logic.handleQuickEntryClick('Glucose_Analysis');
              },
            ),
          ),
          SizedBox(width: 26.w),
          Expanded(
            child: _buildAttachmentEntry(
              label: '饮食分析',
              icon: 'images/ai_diet_evaluation.png',
              onTap: () {
                _closeMoreMenuPanel();
                logic.handleQuickEntryClick('Dietary_Assessment');
              },
            ),
          ),
          SizedBox(width: 26.w),
          const Expanded(child: SizedBox.shrink()),
          SizedBox(width: 2.w),
        ],
      ),
    );
  }

  Widget _buildAttachmentPanel(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 15.w, bottom: Platform.isIOS ? 0 : 5.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 2.w),
          Expanded(
            child: _buildAttachmentEntry(
              label: '相机',
              icon: ImageConfig.iconAICamera,
              onTap: () {
                _closeAttachmentPanel();
                unawaited(logic.openCamera());
              },
            ),
          ),
          SizedBox(width: 26.w),
          Expanded(
            child: _buildAttachmentEntry(
              label: '相册',
              icon: ImageConfig.iconAIUploadImage,
              onTap: () {
                _closeAttachmentPanel();
                unawaited(logic.openAlbum());
              },
            ),
          ),
          SizedBox(width: 26.w),
          Expanded(
            child: _buildAttachmentEntry(
              label: '文件',
              icon: ImageConfig.iconAIUploadDocument,
              onTap: () {
                _closeAttachmentPanel();
                unawaited(logic.doChooseFile());
              },
            ),
          ),
          SizedBox(width: 2.w),
        ],
      ),
    );
  }

  Widget _buildAttachmentEntry({
    required String label,
    required String icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14.w),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 16.w),
        decoration: BoxDecoration(
          color: COLOR_F7F7F7,
          borderRadius: BorderRadius.circular(14.w),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(icon, width: 28.w, height: 28.w),
            SizedBox(height: 10.w),
            Text(
              label,
              style: AiAssistantStyles().getSmallBodyStyle(),
            ),
          ],
        ),
      ),
    );
  }

  List<TextInputFormatter> _numberInputFormatters({required String inputKey}) {
    final bool allowDecimal = inputKey == 'weight';
    final num maxValue = allowDecimal ? 300 : 250;
    final RegExp reg =
        allowDecimal ? RegExp(r'^\d{0,3}(\.\d{0,1})?$') : RegExp(r'^\d{0,3}$');
    return <TextInputFormatter>[
      TextInputFormatter.withFunction((oldValue, newValue) {
        final String text = newValue.text;
        if (text.isEmpty) return newValue;
        if (!reg.hasMatch(text)) return oldValue;
        final num? value = num.tryParse(text);
        if (value == null) return oldValue;
        if (value > maxValue) return oldValue;
        return newValue;
      }),
    ];
  }

  // 构建气泡消息
  Widget buildBubbleMsg(bool isUser, ChatMessage msg) {
    if (msg.content.value.isEmpty && isUser) {
      return Container();
    }
    // 助手空内容且无可渲染题卡/视频时不占位，避免过期补问留下空白气泡。
    if (!isUser &&
        msg.content.value.trim().isEmpty &&
        !msg.isStreaming.value &&
        msg.deviceVideos.isEmpty &&
        !logic.isSopQuestionnaireCardMessage(msg.agentState) &&
        (msg.agentState?.hidden == true ||
            msg.agentState?.doneReason == 'expired' ||
            msg.agentState?.basicInfoQuestion == true ||
            msg.agentState == null)) {
      return const SizedBox.shrink();
    }
    if (isUser) {
      if (logic.isUserPdfAttachmentMessage(msg)) {
        return buildUserPdfMsg(msg);
      }
      if (logic.isUserImageAttachmentMessage(msg)) {
        return buildUserImageMsg(msg);
      }
      return buildUserCommonMsg(msg);
    } else {
      return buildAssistantMag(msg);
    }
  }

  /// 单条会话消息（与 [buildContinueList] 共用）。
  Widget _buildChatMessageItem(BuildContext context, int index) {
    final ChatMessage msg = logic.state.chatMessages[index];
    if (msg.agentState?.hidden == true) {
      return const SizedBox.shrink();
    }
    // 仅 GET `/v1/glucose/overview` 补充概览（非历史 agentState 形态）。
    if (msg.glucoseOverviewSnapshot != null) {
      if (msg.glucoseOverviewSnapshot!.dataInsufficient ||
          msg.glucoseOverviewSnapshot!.points.isEmpty) {
        return const SizedBox.shrink();
      }
      return Container(
        width: double.infinity,
        margin: EdgeInsets.symmetric(vertical: 8.w),
        child: _buildGlucoseOverviewCardBody(msg.glucoseOverviewSnapshot!),
      );
    }
    if (msg.role == 'time') {
      if (!logic.hasVisibleChatMessageAfter(index)) {
        return const SizedBox.shrink();
      }
      return Container(
        // 时间条位于两组消息之间时，应视觉归属于下面这一组。
        padding: EdgeInsets.only(top: index == 0 ? 0 : 16.w, bottom: 4.w),
        child: Text(
          msg.content.value,
          textAlign: TextAlign.center,
          style: AiAssistantStyles().getDisabledSmallStyle(),
        ),
      );
    }
    final bool isUser = msg.role == 'user';
    return Container(
      margin: EdgeInsets.symmetric(vertical: 8.w),
      child: Column(
        children: [
          Row(
            mainAxisAlignment:
                isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              msg.content.value == 'showUploadTemplate'
                  ? buildUploadTemplate()
                  : buildBubbleMsg(isUser, msg),
            ],
          ),
        ],
      ),
    );
  }

  /// 已有对话：历史 12 小时概览走 `agentState.triggeredByGlucoseOverview` 助手气泡；GET 补充概览见 [ChatMessage.isSupplementaryGlucoseOverviewMessage]。
  Widget buildContinueList() {
    return Obx(() {
      final int n = logic.state.chatMessages.length;
      final bool loadingOlder = logic.state.historyLoadingOlder.value;
      return Column(
        children: [
          if (loadingOlder)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8.w),
              child: SizedBox(
                width: 22.w,
                height: 22.w,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: COLOR_PRIMARY,
                ),
              ),
            ),
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: logic.onChatListUserScroll,
              child: ListView.builder(
                controller: logic.state.chatScrollController,
                padding: EdgeInsets.only(bottom: 8.w),
                itemCount: n,
                physics: const ClampingScrollPhysics(),
                itemBuilder: (context, index) {
                  final ChatMessage msg = logic.state.chatMessages[index];
                  if (msg.role == 'assistant') {
                    return Obx(() => _buildChatMessageItem(context, index));
                  }
                  return _buildChatMessageItem(context, index);
                },
              ),
            ),
          ),
        ],
      );
    });
  }

  // 构建继续问区域
  Widget buildContinueAsk(RxList<String> continueQuestions) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: 16.w),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.only(left: 20.w),
            child: Text(
              '继续问',
              textAlign: TextAlign.left,
              style: AiAssistantStyles().getSecondarySmallStyle(),
            ),
          ),
          Obx(() => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: continueQuestions.map((question) {
                return InkWell(
                  highlightColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () {
                    logic.handleSelectQuestion(question);
                  },
                  borderRadius: BorderRadius.circular(16.w),
                  child: Container(
                      margin: EdgeInsets.only(top: 8.w),
                      padding: EdgeInsets.symmetric(
                          horizontal: 17.w, vertical: 11.w),
                      decoration: BoxDecoration(
                        color: COLOR_FFFFFF,
                        border: Border.all(
                          color: COLOR_E5E5E5,
                          width: 1.w,
                        ),
                        borderRadius: BorderRadius.circular(16.w),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Image.asset(
                            'images/ai_pound_sign.png',
                            width: 16.w,
                            height: 16.w,
                          ),
                          SizedBox(width: 10.w),
                          Flexible(
                            child: Text(
                              question,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AiAssistantStyles().getSubBodyStyle(),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Image.asset(
                            'images/ai_right-arrow.png',
                            width: 16.w,
                            height: 16.w,
                          ),
                        ],
                      )),
                );
              }).toList()))
        ],
      ),
    );
  }

  /// 无会话时 GET `/v1/glucose/overview` 的加载指示；成功后的概览只出现在 [buildContinueList] 的消息行中。
  Widget _buildGlucoseOverviewBanner() {
    return Obx(() {
      if (!logic.state.glucoseOverviewLoading.value) {
        return const SizedBox.shrink();
      }
      return Container(
        width: double.infinity,
        margin: EdgeInsets.only(bottom: 8.w),
        padding: EdgeInsets.symmetric(vertical: 16.w),
        child: Center(
          child: SizedBox(
            width: 22.w,
            height: 22.w,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: COLOR_PRIMARY,
            ),
          ),
        ),
      );
    });
  }

  // 构建会对话区域

  Widget _buildGlucoseOverviewCardBody(GlucoseOverviewCardData card) {
    final List<String> chartBottomLabels =
        GlucoseAlertLineChart.resolveEvenBottomLabels(
      displayPoints: card.points,
      maxGapMin: logic.state.chartGapMin,
      axisRangeStartTime: card.timeRange?.startTime,
      axisRangeEndTime: card.timeRange?.endTime,
    );
    final LineChartData lineData = GlucoseAlertLineChart.buildLineChartData(
      displayPoints: card.points,
      lowThreshold: card.lowThreshold,
      highThreshold: card.highThreshold,
      showBottomAxisTitles: false,
      maxGapMin: logic.state.chartGapMin,
      axisRangeStartTime: card.timeRange?.startTime,
      axisRangeEndTime: card.timeRange?.endTime,
    );
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.w),
      decoration: BoxDecoration(
        color: COLOR_F7F7F7,
        borderRadius: BorderRadius.circular(12.w),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (card.headerTimeText.isNotEmpty)
            Text(
              card.headerTimeText,
              style: AiAssistantStyles().getBodyLineStyle(),
            ),
          if (card.headerTimeText.isNotEmpty) SizedBox(height: 8.w),
          if (card.summary.isNotEmpty)
            SelectableMarkdownBody(
              data: card.summary.replaceAll('<br>', '  \n'),
              styleSheet: getMarkdownStyle(),
              builders: {'color': ColorSpanBuilder()},
              extensionSet: logic.state.customExtensionSet,
              softLineBreak: true,
            ),
          SizedBox(height: 12.w),
          Container(
            height: 180.w,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.w),
            ),
            child: DialogueCgmTrendChart(
              chartData: lineData,
              bottomLabels: chartBottomLabels,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildDialogue() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      // 使用Obx接受流式内容
      child: Obx(() {
        logic.mainLoggedIn.value;
        logic.state.chatMessages.length;
        logic.state.glucoseOverviewLoading.value;
        if (logic.shouldShowGuestLoginGate) {
          return _buildGuestLoginGate();
        }
        if (!logic.state.isPageIniting.value) {
          if (logic.shouldShowOverviewEmptyLoading) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildGlucoseOverviewBanner(),
                const Spacer(),
              ],
            );
          }
          if (logic.shouldShowGuessAskEmptyState &&
              AiAssistantState.showGuessAskUi) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                buildGuessAsk(),
                const Spacer(),
              ],
            );
          }
          return buildContinueList();
        } else {
          // 加载中
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                strokeWidth: 2,
                color: COLOR_PRIMARY,
              ),
              SizedBox(height: 16.w),
              Text(
                '数据加载中...',
                style: AiAssistantStyles().getSecondaryStyle(),
              ),
            ],
          );
        }
      }),
    );
  }

  /// 未登录空白对话区：沿用「猜你想问」卡片气质（浅蓝渐变 + 圆角），层级清晰的欢迎文案与登录入口。
  Widget _buildGuestLoginGate() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: EdgeInsets.only(top: 4.w),
          padding: EdgeInsets.fromLTRB(20.w, 16.w, 16.w, 20.w),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [COLOR_E8F4FC, COLOR_F5FAFD],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28.w),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '您好！',
                          style: AiAssistantStyles().getSectionTitleStyle().copyWith(
                                fontSize: CommonTextStyles.TEXT_SIZE_20,
                              ),
                        ),
                        SizedBox(height: 4.w),
                        Text(
                          '欢迎使用 AI 健康行',
                          style: AiAssistantStyles().getSecondaryStyle(),
                        ),
                      ],
                    ),
                  ),
                  // Image.asset(
                  //   'images/ai_question.png',
                  //   width: 56.w,
                  //   height: 56.w,
                  // ),
                ],
              ),
              SizedBox(height: 14.w),
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(14.w, 14.w, 14.w, 14.w),
                decoration: BoxDecoration(
                  color: COLOR_FFFFFF,
                  borderRadius: BorderRadius.circular(16.w),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI健康行 APP 为糖尿病用户提供健康管理服务。'
                      '您有任何关于糖尿病的问题，都可以在这里提出，我们将尽力提供您需要的信息。',
                      style: AiAssistantStyles().getBodyLineStyle().copyWith(
                            fontSize: CommonTextStyles.TEXT_SIZE_14,
                            height: 1.6,
                            color: COLOR_333333,
                          ),
                    ),
                    SizedBox(height: 12.w),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 10.w,
                      ),
                      decoration: BoxDecoration(
                        color: COLOR_E8F4FC.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(12.w),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(top: 2.w),
                            child: Image.asset(
                              ImageConfig.iconAi,
                              width: 16.w,
                              height: 12.w,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              '如果您佩戴了动态血糖探头，系统会自动持续对您的血糖情况进行分析和评估。',
                              style: AiAssistantStyles().getTipStyle().copyWith(
                                    color: COLOR_666666,
                                    height: 1.5,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 18.w),
              SizedBox(
                width: double.infinity,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24.w),
                    gradient: CommonButtonStyles.primaryButtonGradient,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24.w),
                      onTap: logic.onGuestLoginTap,
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 12.w),
                        child: Text(
                          '请您登录',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: CommonTextStyles.TEXT_SIZE_16,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
      ],
    );
  }

  // 快捷操作按钮
  Widget buildQuickEntry(String chatType) {
    Map<String, String>? typeConfig = logic.state.chatTypeMap[chatType];
    String name = typeConfig?['name'] ?? '';
    String iconUrl = typeConfig?['iconUrl'] ?? '';
    return GestureDetector(
        onTap: () {
          logic.handleQuickEntryClick(chatType);
        },
        child: Container(
          width: 91.w,
          height: 36.w,
          decoration: BoxDecoration(
            border: Border.all(
              color: COLOR_E3E3E3,
              width: 1,
              style: BorderStyle.solid,
            ),
            borderRadius: BorderRadius.circular(8.w),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (iconUrl.isNotEmpty)
                Image.asset(
                  iconUrl,
                  height: 16.w,
                  width: 14.w,
                ),
              SizedBox(width: 4.w),
              Text(
                name,
                style: TextStyle(
                    fontSize: 12.w,
                    color: Colors.black,
                    fontWeight: FontWeight.w600),
              )
            ],
          ),
        ));
  }

  /// 附件栏缩略图：上传成功后优先用本地文件，避免大图远程加载慢导致空白。
  ImageProvider _attachmentPreviewImageProvider(String? localPath, String url) {
    if (url.isNotEmpty && localPath != null && localPath.isNotEmpty) {
      try {
        final File file = File(localPath);
        if (file.existsSync()) {
          return FileImage(file);
        }
      } catch (_) {}
    }
    return buildChatThumbnailImageProvider(url);
  }

  // 预览图片（支持同组多图左右滑动）
  void previewImage(
    String url, {
    List<String>? urls,
    int? initialIndex,
  }) {
    final List<String> gallery =
        (urls != null && urls.isNotEmpty) ? urls : <String>[url];
    int index = initialIndex ?? gallery.indexWhere((item) => item == url);
    if (index < 0) {
      index = 0;
    }
    Get.dialog(
      _ChatImagePreviewDialog(
        urls: gallery,
        initialIndex: index.clamp(0, gallery.length - 1),
      ),
    );
  }

  // 构建图片、文件预览区域
  Widget buildPreview() {
    return Obx(() => logic.state.fileUrl.isNotEmpty
        ? Container(
            padding: EdgeInsets.all(8.w),
            // 撑满父容器，避免自适应导致居中显示
            width: double.infinity,
            height: 92.w,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(14.w),
                  topRight: Radius.circular(14.w)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 12.w,
                  spreadRadius: 0,
                  offset: Offset(0, -3.w),
                ),
              ],
            ),
            child: SingleChildScrollView(
              controller: logic.state.previewScroll,
              scrollDirection: Axis.horizontal,
              child: Row(mainAxisAlignment: MainAxisAlignment.start, children: [
                ...(() {
                  final List<String> attachmentImageUrls = logic.state.fileUrl
                      .where((uploadFile) => uploadFile.type == 'image')
                      .map((uploadFile) => uploadFile.url ?? '')
                      .where((item) => item.isNotEmpty)
                      .toList();
                  return <Widget>[
                    // 按类型渲染（图片/PDF）
                    ...logic.state.fileUrl.map((uploadFile) {
                      // 文件地址
                      String url = uploadFile.url ?? '';
                      // 文件类型（image/pdf）
                      final String type = uploadFile.type ?? '';
                      // 文件名
                      final String name = uploadFile.name ?? '';
                      return Padding(
                        padding: EdgeInsets.only(right: 10.w),
                        child: GestureDetector(
                          onTap: () async {
                            if (type == 'image') {
                              previewImage(
                                url,
                                urls: attachmentImageUrls,
                              );
                            } else {
                              // PDF：先下载到本地，再跳转预览页面
                              ToastUtil.showToast('正在加载PDF...');
                              String? localPdfPath =
                                  await PdfUtils.downloadNetworkPdf(url);
                              if (localPdfPath != null) {
                                // 跳转到PDF预览页面，传入本地路径和文件名
                                Get.to(() => PdfPreviewPage(
                                      pdfPath: localPdfPath,
                                      pdfName: name,
                                    ));
                              }
                            }
                          },
                          child: Container(
                              width: 76.w,
                              height: 76.w,
                              // 图片显示缩略图、PDF文件显示一个空框（在stack中补齐图标和文件名）
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12.w),
                                // PDF背景色
                                color: type == 'pdf' ? COLOR_F4F7FC : null,
                                // PDF边框
                                border: type == 'pdf'
                                    ? Border.all(
                                        color: COLOR_D5D8DE, width: 1.w)
                                    : null,
                                // 图片显示缩略图，PDF不显示（成功后用本地路径渲染，避免远程大图加载慢）
                                image: type == 'image'
                                    ? DecorationImage(
                                        image: _attachmentPreviewImageProvider(
                                          uploadFile.filePath,
                                          url,
                                        ),
                                        fit: BoxFit.cover)
                                    : null,
                              ),
                              child: Stack(
                                children: [
                                  // PDF文件图标、文件名
                                  if (type == 'pdf')
                                    SizedBox(
                                      width: 76.w,
                                      height: 76.w,
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Image.asset('images/ai_pdf.png',
                                                  width: 32.w, height: 32.w),
                                              SizedBox(height: 4.w),
                                              // 文件名超长省略
                                              Text(
                                                name.length > 8
                                                    ? '${name.substring(0, 8)}...'
                                                    : name,
                                                style: AiAssistantStyles()
                                                    .getMetaStyle(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                          url.isEmpty
                                              ? CircularProgressIndicator(
                                                  strokeWidth: 1.5.w,
                                                  color: COLOR_PRIMARY,
                                                  strokeCap: StrokeCap.round,
                                                )
                                              : Container(),
                                        ],
                                      ),
                                    ),
                                  if (type == 'image' && url.isEmpty)
                                    SizedBox(
                                      width: double.infinity,
                                      height: double.infinity,
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Positioned.fill(
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(12.w),
                                              child: Image.asset(
                                                ImageConfig.uploadFileDefault,
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                          ),
                                          CircularProgressIndicator(
                                            strokeWidth: 1.5.w,
                                            color: COLOR_PRIMARY,
                                            strokeCap: StrokeCap.round,
                                          ),
                                        ],
                                      ),
                                    ),
                                  Positioned(
                                    top: 0.w,
                                    right: 0.w,
                                    child: GestureDetector(
                                      // 阻止穿透到预览事件
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        logic.removeUploadFile(uploadFile);
                                        // 阻止事件冒泡到预览
                                        return;
                                      },
                                      child: Padding(
                                        padding: EdgeInsets.all(4.w),
                                        child: Image.asset(
                                          'images/img_delete_photos.png',
                                          width: 22.w,
                                          height: 22.w,
                                        ),
                                      ),
                                    ),
                                  )
                                ],
                              )),
                        ),
                      );
                    }),
                    // 添加按钮（已满 10 张时点击提示）
                    Padding(
                      padding: EdgeInsets.only(right: 10.w),
                      child: GestureDetector(
                        onTap: logic.openCamera,
                        child: Container(
                          width: 76.w,
                          height: 76.w,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12.w),
                            border: Border.all(color: COLOR_D5D8DE, width: 1.w),
                            color: COLOR_F4F7FC,
                          ),
                          alignment: Alignment.center,
                          child: Image.asset(
                            'images/ai_add-image.png',
                            width: 16.w,
                            height: 16.w,
                            color: COLOR_D5D8DE,
                          ),
                        ),
                      ),
                    ),
                  ];
                })(),
              ]),
            ),
          )
        : SizedBox.shrink());
  }

  // 构建输入框
  Widget buildInput() {
    return ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: 50.w,
          maxHeight: 120.w,
        ),
        child: logic.state.isVoiceMode.value
            // 语音模式
            ? Container(
                width: double.infinity,
                height: 50.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14.w),
                ),
                child: Text(
                  '按住说话',
                  style: AiAssistantStyles().getSearchTitleStyle(),
                ),
              )
            // 文字模式：无焦点时透明层处理「单击聚焦 / 长按说话」
            : ListenableBuilder(
                listenable: logic.state.questionFocusNode,
                builder: (context, _) {
                  final bool hasFocus = logic.state.questionFocusNode.hasFocus;
                  return Stack(
                    children: [
                      AbsorbPointer(
                        absorbing: !hasFocus,
                        child: TextFormField(
                          focusNode: logic.state.questionFocusNode,
                          controller: logic.state.questionController,
                          enableInteractiveSelection: true,
                          keyboardType: TextInputType.multiline,
                          keyboardAppearance: Brightness.light,
                          cursorColor: COLOR_PRIMARY,
                          minLines: 1,
                          maxLines: null,
                          maxLength: AiAssistantState.maxChatInputLength,
                          buildCounter: (
                            BuildContext context, {
                            required int? currentLength,
                            required bool? isFocused,
                            required int? maxLength,
                          }) =>
                              null,
                          decoration: InputDecoration(
                            hintText: hasFocus ? '发消息...' : '发消息或按住说话...',
                            hintStyle: AiAssistantStyles().getSearchHintStyle(),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 13.w, vertical: 13.w),
                          ),
                          style: AiAssistantStyles().getSearchInputStyle(),
                          onChanged: (value) {
                            logic.update();
                          },
                          scrollPhysics: const ClampingScrollPhysics(),
                        ),
                      ),
                      if (!hasFocus)
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _onTextInputTap,
                            child: const SizedBox.expand(),
                          ),
                        ),
                    ],
                  );
                },
              ));
  }

  Widget _buildInputBarIconButton({
    required VoidCallback? onPressed,
    required Widget icon,
  }) {
    return IconButton(
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints(minWidth: 48.w, minHeight: 48.w),
      visualDensity: VisualDensity.compact,
      icon: icon,
    );
  }

  // 构建语音按钮
  Widget buildVoiceBtn() {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      child: Obx(
        () => _buildInputBarIconButton(
          onPressed: logic.toggleVoiceMode,
          icon: Image.asset(
            logic.state.isVoiceMode.value
                ? 'images/ai_keyboard.png'
                : 'images/ai_voice.png',
            width: 24.w,
            height: 24.w,
          ),
        ),
      ),
    );
  }

  // 构建相机 / 发送按钮（输入框内同一位置：有内容显示发送，否则显示拍照）
  Widget buildCameraOrSendBtn() {
    return Obx(() {
      logic.state.fileUrl.length;
      return GetBuilder<AiAssistantLogic>(
        builder: (AiAssistantLogic logic) {
          final bool hasTextOrFiles =
              logic.state.questionController.text.trim().isNotEmpty ||
                  logic.state.fileUrl.isNotEmpty;
          if (hasTextOrFiles) {
            return Focus(
              canRequestFocus: false,
              skipTraversal: true,
              child: _buildInputBarIconButton(
                onPressed: () async {
                  final bool keepInputFocus = await logic.handleSendBtnClick();
                  if (!keepInputFocus) {
                    logic.state.questionFocusNode.unfocus();
                  }
                },
                icon: Image.asset(
                  'images/ai_send.png',
                  width: 24.w,
                  height: 24.w,
                ),
              ),
            );
          }
          return buildCameraBtn();
        },
      );
    });
  }

  // 构建相机按钮
  Widget buildCameraBtn() {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      child: _buildInputBarIconButton(
        onPressed: () {
          FocusManager.instance.primaryFocus?.unfocus();
          logic.state.questionFocusNode.unfocus();
          unawaited(logic.openCamera());
        },
        icon: Image.asset(
          ImageConfig.iconAICamera,
          width: 22.w,
          height: 22.w,
        ),
      ),
    );
  }

  // 构建「+」展开按钮（独立于输入框外侧，不与发送共用）
  Widget buildExpandBtn() {
    return Obx(() {
      final bool expanded = logic.state.bottomInputPanelExpanded;
      final VoidCallback onPressed = () {
        if (expanded) {
          logic.closeBottomExpandPanels();
        } else {
          HapticFeedback.selectionClick();
          FocusManager.instance.primaryFocus?.unfocus();
          logic.state.questionFocusNode.unfocus();
          logic.toggleBottomExpandPanel();
        }
      };
      final Widget icon = expanded
          ? Transform.rotate(
              angle: 45 * pi / 180,
              child: Image.asset(
                'images/ai_upload.png',
                width: 24.w,
                height: 24.w,
              ),
            )
          : Image.asset(
              'images/ai_upload.png',
              width: 24.w,
              height: 24.w,
            );

      return SizedBox(
        width: 47.w,
        height: 47.w,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              // 内圈轻光晕
              BoxShadow(
                color: COLOR_PRIMARY.withValues(alpha: 0.22),
                blurRadius: 8.w,
                spreadRadius: 0.5.w,
              ),
              // 外圈柔光
              BoxShadow(
                color: COLOR_PRIMARY.withValues(alpha: 0.11),
                blurRadius: 14.w,
                spreadRadius: 1.w,
              ),
            ],
          ),
          child: IconButton(
            onPressed: onPressed,
            padding: EdgeInsets.zero,
            icon: icon,
          ),
        ),
      );
    });
  }

  /// 与 [IndexPage] 底栏 Tab 行占位一致。
  static double get _indexNavBarInset => 70.w;

  /// 键盘顶起量：跟系统 viewInsets 同步（勿再套 AnimatedPadding，否则会二次插值顿挫）。
  double _keyboardBottomLift({
    required double keyboardInset,
    required bool panelExpanded,
  }) {
    if (keyboardInset <= 0) return 0.0;
    final double navReserve = panelExpanded ? 0 : _indexNavBarInset;
    return (keyboardInset - navReserve).clamp(0.0, double.infinity);
  }

  /// 「+」展开相对 Tab 行多出的抬升量（由 AnimatedPadding 平滑过渡）。
  double _expandBottomLift({required bool panelExpanded}) {
    if (!panelExpanded) return 0.0;
    return max(0.0, AiBottomExpandPanel.slotHeight - _indexNavBarInset);
  }

  // 构建页面
  Widget buildPage(BuildContext context) {
    final double keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      mainAxisSize: MainAxisSize.max,
      children: [
        SizedBox(
          height: 50.w,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Image.asset(ImageConfig.iconAi, width: 21.w, height: 16.w),
                      SizedBox(
                          width: 5.w,
                      ),
                      Text('健康行', style: AiAssistantStyles().getBrandStyle()),
                    ],
                  ),
                  SizedBox(height: 2.w),
                  Text(
                    '内容由AI生成',
                    style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_10,
                      color: COLOR_999999,
                    ),
                  ),
                ],
              ),
              Positioned(
                top: 0,
                right: 0,
                bottom: 0,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    highlightColor: Colors.transparent,
                    splashColor: Colors.transparent,
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      Get.to(() => const DoctorServicePage());
                    },
                    child: SizedBox(
                      width: 96.w,
                      height: 50.w,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.medical_services_outlined,
                            size: 18.w,
                            color: COLOR_PRIMARY,
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            '医生服务',
                            style: TextStyle(
                              fontSize: CommonTextStyles.TEXT_SIZE_13,
                              color: COLOR_PRIMARY,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              buildDialogue(),
              Positioned(
                left: 0,
                right: 0,
                bottom: 10.w,
                child: Center(
                  child: _buildJumpToLatestButton(),
                ),
              ),
            ],
          ),
        ),
        Obx(() {
          logic.state.attachmentPanelExpanded.value;
          logic.state.moreMenuPanelExpanded.value;
          final bool panelExpanded = logic.state.bottomInputPanelExpanded;
          final double keyboardLift = _keyboardBottomLift(
            keyboardInset: keyboardInset,
            panelExpanded: panelExpanded,
          );
          final double expandLift = _expandBottomLift(
            panelExpanded: panelExpanded,
          );
          final Widget section = _buildBottomInputSection();
          return TapRegion(
            groupId: AiAssistantState.bottomChromeTapRegionGroup,
            onTapOutside: (_) {
              if (logic.state.bottomInputPanelExpanded) {
                logic.closeBottomExpandPanels();
              }
            },
            // 键盘：瞬时跟随系统动画；展开面板：单独 280ms 动画，避免与键盘二次插值。
            child: Padding(
              padding: EdgeInsets.only(bottom: keyboardLift),
              child: AnimatedPadding(
                duration: AiAssistantLogic.attachAnimDuration,
                curve: AiAssistantLogic.attachAnimCurve,
                padding: EdgeInsets.only(bottom: expandLift),
                child: section,
              ),
            ),
          );
        }),
      ],
    );
  }

  /// 上滑查看历史时，在输入栏上方显示圆形向下箭头，点击回到最新消息。
  Widget _buildJumpToLatestButton() {
    return GetBuilder<AiAssistantLogic>(
      builder: (AiAssistantLogic logic) {
        if (!logic.shouldShowJumpToLatestButton) {
          return const SizedBox.shrink();
        }
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: COLOR_FFFFFF,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 10.w,
                spreadRadius: 0.5.w,
                offset: Offset(0, 3.w),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 4.w,
                offset: Offset(0, 1.w),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: logic.jumpToLatestMessages,
              child: SizedBox(
                width: 40.w,
                height: 40.w,
                child: Icon(
                  Icons.arrow_downward,
                  size: 26.w,
                  color: Colors.black,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 底部输入区（预览、语音/文字）；展开面板在 [IndexPage] 底栏槽位切换。
  Widget _buildBottomInputSection() {
    return Obx(() {
      logic.state.attachmentPanelExpanded.value;
      logic.state.moreMenuPanelExpanded.value;
      return Padding(
        padding: EdgeInsets.fromLTRB(12.w, 12.w, 12.w, 15.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildPreview(),
            ListenableBuilder(
              listenable: logic.state.questionFocusNode,
              builder: (context, _) {
                return Obx(() {
                  final bool enableBarLongPress =
                      logic.state.isRecording.value ||
                          logic.state.isVoiceMode.value ||
                          !logic.state.questionFocusNode.hasFocus;

                  final Widget inputBar = Container(
                        decoration: BoxDecoration(
                          color: logic.state.isRecording.value
                              ? (logic.state.isCancelRecord.value
                                  ? Colors.red
                                  : COLOR_PRIMARY)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(14.w),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.07),
                              blurRadius: 14.w,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: logic.state.isRecording.value
                            ? SizedBox(
                              height: 50.w,
                              width: double.infinity,
                              child: CustomPaint(
                                painter: VolumeWavePainter(
                                    pulses: logic.state.pulses,
                                    volume: logic.state.volume.value,
                                    speed: 300,
                                    decayTime: 1,
                                    sigma: 40,
                                    stripeCount: 34,
                                    color: Colors.white,
                                    defaultHeight: 0.2,
                                    maxAge: maxAge),
                                size: const Size(
                                    double.infinity, double.infinity),
                              ),
                            )
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  SizedBox(width: 35.w),
                                  Expanded(child: buildInput()),
                                  // 与左侧语音钮同理：占位，真实按钮叠在长按层外。
                                  SizedBox(width: 24.w + 4.w),
                                ],
                              ),
                      );

                  final Widget inputColumn = Column(
                    key: _inputBarContentKey,
                    children: [
                      Visibility(
                        visible: logic.state.isRecording.value,
                        child: Container(
                          margin: EdgeInsets.only(bottom: 5.w),
                          child: Text(
                            logic.state.isCancelRecord.value
                                ? '松开取消录音'
                                : '松开发送，上滑取消',
                            style: AiAssistantStyles().getRecordActionStyle(
                                logic.state.isCancelRecord.value),
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: inputBar),
                          // 「+」真实按钮叠在长按层外，此处仅占位。
                          if (!logic.state.isRecording.value) ...[
                            SizedBox(width: 8.w),
                            SizedBox(width: 47.w, height: 47.w),
                          ],
                        ],
                      ),
                    ],
                  );

                  final Widget layeredInputColumn = Stack(
                    children: [
                      if (enableBarLongPress)
                        _wrapInputBarLongPress(
                          enable: true,
                          child: inputColumn,
                        )
                      else
                        inputColumn,
                      if (!logic.state.isRecording.value) ...[
                        Positioned(
                          left: 4.w,
                          top: 0,
                          bottom: 0,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: buildVoiceBtn(),
                          ),
                        ),
                        // 与左侧语音钮一致：叠在长按层外，避免 iOS 抢走发送/拍照点击。
                        Positioned(
                          right: 8.w + 47.w + 4.w,
                          top: 0,
                          bottom: 0,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: buildCameraOrSendBtn(),
                          ),
                        ),
                        // 「+」叠在长按层外，避免长按误触发录音。
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: buildExpandBtn(),
                          ),
                        ),
                      ],
                    ],
                  );

                  return layeredInputColumn;
                });
              },
            ),
          ],
        ),
      );
    });
  }

  void _tick() {
    // 录音过程中可能出现「瞬时无脉冲」（音量低于阈值或一波刚衰减完）：
    // 此时绝不能停掉 AnimationController，否则 onVolumeUpdate 仍会持续 add 脉冲
    // 而 age 不再增加，中心高斯不断叠加，竖条会「只长不缩」直到松手。
    if (logic.state.pulses.isEmpty) {
      if (!logic.state.isRecording.value) {
        if (_controller.isAnimating) _controller.stop();
      } else {
        // 保持 _lastTickAt，避免下一波脉冲到来时 dt 过大把整波瞬间衰减掉。
        _lastTickAt = DateTime.now();
      }
      return;
    }
    final DateTime now = DateTime.now();
    final double dt = _lastTickAt == null
        ? (1 / 60.0)
        : ((now.difference(_lastTickAt!).inMilliseconds / 1000.0)
            .clamp(1 / 120.0, 1 / 20.0));
    _lastTickAt = now;
    for (final p in logic.state.pulses) {
      p.age += dt;
    }
    logic.state.pulses.removeWhere((e) => e.age > maxAge);
    if (logic.state.pulses.isEmpty) {
      if (!logic.state.isRecording.value) {
        if (_controller.isAnimating) _controller.stop();
      } else {
        _lastTickAt = DateTime.now();
      }
      logic.update();
      return;
    }
    logic.update();
  }

  @override
  bool get wantKeepAlive => true;
}

class _ChatImagePreviewDialog extends StatefulWidget {
  const _ChatImagePreviewDialog({
    required this.urls,
    required this.initialIndex,
  });

  final List<String> urls;
  final int initialIndex;

  @override
  State<_ChatImagePreviewDialog> createState() =>
      _ChatImagePreviewDialogState();
}

class _ChatImagePreviewDialogState extends State<_ChatImagePreviewDialog> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        children: [
          PhotoViewGallery.builder(
            scrollPhysics: const BouncingScrollPhysics(),
            pageController: _pageController,
            itemCount: widget.urls.length,
            builder: (BuildContext context, int index) {
              return PhotoViewGalleryPageOptions(
                imageProvider: buildChatImageProvider(widget.urls[index]),
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.covered * 2,
              );
            },
          ),
          Positioned(
            top: 10.w,
            right: 10.w,
            child: GestureDetector(
              onTap: () => Get.back(),
              child: Image.asset(
                'images/img_delete_photos.png',
                width: 22.w,
                height: 22.w,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
