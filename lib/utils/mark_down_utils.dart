// Markdown 中 <color value> 标签的自定义渲染
import 'package:ecare_health_flutter/constants/common_styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

String _markdownLineBreaks(String raw) => raw.replaceAll('<br>', '  \n');

/// 转义 `<`、`>`，避免被 Markdown 当成未知 HTML 标签吞掉。
String escapeAngleBracketsForMarkdown(String text) {
  return text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
}

/// 用户气泡（role=user）：尖括号原样显示
String prepareUserMarkdownData(String raw) {
  return escapeAngleBracketsForMarkdown(_markdownLineBreaks(raw));
}

/// 气泡内 Markdown：用 [SelectionArea] 统一选区，避免 `selectable: true` 时
/// 每个段落独立成块、只能复制一段的问题。
class SelectableMarkdownBody extends StatelessWidget {
  const SelectableMarkdownBody({
    super.key,
    required this.data,
    required this.styleSheet,
    this.builders,
    this.extensionSet,
    this.shrinkWrap = true,
    this.softLineBreak = true,
  });

  final String data;
  final MarkdownStyleSheet styleSheet;
  final Map<String, MarkdownElementBuilder>? builders;
  final md.ExtensionSet? extensionSet;
  final bool shrinkWrap;
  final bool softLineBreak;

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: MarkdownBody(
        data: data,
        styleSheet: styleSheet,
        builders: builders ?? {'color': ColorSpanBuilder()},
        extensionSet: extensionSet,
        shrinkWrap: shrinkWrap,
        selectable: false,
        softLineBreak: softLineBreak,
      ),
    );
  }
}

class ColorSpanBuilder extends MarkdownElementBuilder {
  ColorSpanBuilder();

  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    final Color? color = _parseColor(element.attributes['value']);
    final TextStyle style = (preferredStyle ??
        AiAssistantStyles().getStreamBaseStyle())
        .copyWith(color: color ?? preferredStyle?.color);
    return RichText(
      text: TextSpan(
        text: element.textContent,
        style: style,
      ),
      textScaler: MediaQueryData.fromView(
        WidgetsBinding.instance.platformDispatcher.views.first,
      ).textScaler,
      textAlign: TextAlign.start,
      softWrap: true,
      overflow: TextOverflow.visible,
    );
  }

  Color? _parseColor(String? raw) {
    if (raw == null) return null;
    final String hex = raw.trim().replaceFirst('#', '');
    if (hex.length == 6) {
      return Color(int.parse('FF$hex', radix: 16));
    }
    if (hex.length == 8) {
      return Color(int.parse(hex, radix: 16));
    }
    return null;
  }
}