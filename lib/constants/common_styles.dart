import 'dart:io';

import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:flutter/material.dart';

//数据界面
class DataStyles {
  static final DataStyles _instance = DataStyles._internal();
  factory DataStyles() => _instance;
  DataStyles._internal();

  //tab选择样式
  TextStyle getDataTabStyle(bool isSelected) {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_18,
      color: isSelected ? COLOR_PRIMARY : COLOR_666666,
    );
  }
}

//CGM血糖界面
class CommonStyles {
  static final CommonStyles _instance = CommonStyles._internal();
  factory CommonStyles() => _instance;
  CommonStyles._internal();

  //设备类型 / 佩戴天数
  TextStyle getModeStyle() {
    return TextStyle(
        fontSize: CommonTextStyles.TEXT_SIZE_14,
        color: COLOR_666666,
    );
  }
  //统计标签、更多数据
  TextStyle getCaptionStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_666666,
      height: _platformIOS() ? 1.6 : 1.8
    );
  }
  //当前血糖数值
  TextStyle getGlucoseValueStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_50,
      color: Colors.black,
      height:  1.0
    );
  }
  //主显示区血糖单位 mmol/L
  TextStyle getGlucoseUnitStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_999999,
    );
  }
  //测量时间
  TextStyle getMeasureTimeStyle(Color color) {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: color,
      height: 1.8
    );
  }
  //NFC读数按钮文字
  TextStyle getNfcButtonStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_666666,
    );
  }
  //统计数值：TIR、平均血糖
  TextStyle getStatValueStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_30,
      color: Colors.black,
      height: 1.0
    );
  }
  //统计区血糖单位 mmol/L %
  TextStyle getStatUnitStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_999999,
    );
  }
  //图表Y轴单位
  TextStyle getChartAxisStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_10,
      color: COLOR_999999,
    );
  }
  //权限弹窗标题
  TextStyle getDialogTitleStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      fontWeight: FontWeight.bold,
      color: COLOR_333333,
    );
  }
  //权限弹窗内容
  TextStyle getDialogContentStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_333333,
    );
  }
  //权限弹窗取消按钮
  TextStyle getDialogCancelStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_999999,
      fontWeight: FontWeight.w600,
    );
  }
  //权限弹窗确认按钮
  TextStyle getDialogConfirmStyle() {
    return TextStyle(
      color: COLOR_PRIMARY,
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      fontWeight: FontWeight.w600,
    );
  }

  //CGM趋势图时间范围按钮
  TextStyle getChartHourStyle(bool isSelected) {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: isSelected ? Colors.white : COLOR_PRIMARY,
    );
  }

  bool _platformIOS() {
    if (Platform.isIOS) {
      return true;
    } else {
      return false;
    }
  }
}

//个人中心
class MineStyles {
  static final MineStyles _instance = MineStyles._internal();
  factory MineStyles() => _instance;
  MineStyles._internal();

  //用户名、菜单项、绑定设备
  TextStyle getBodyStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: Colors.black,
    );
  }

  //设备SN、设备类型 (14 #5E5E5E)
  TextStyle getCaptionStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_666666,
    );
  }
}

//AI助手
class AiAssistantStyles {
  static final AiAssistantStyles _instance = AiAssistantStyles._internal();
  factory AiAssistantStyles() => _instance;
  AiAssistantStyles._internal();

  //正文 (16 #000)
  TextStyle getBodyStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_000000,
    );
  }

  //正文带行高 (16 #000)
  TextStyle getBodyLineStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_000000,
      height: 1.5,
    );
  }

  //副正文 (14 #000)
  TextStyle getSubBodyStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_000000,
    );
  }

  //小字正文 (12 #000)
  TextStyle getSmallBodyStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_12,
      color: COLOR_000000,
    );
  }

  //次要说明 (13 #6B7280)
  TextStyle getSecondaryStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_6B7280,
    );
  }

  //次要小字 (12 #6B7280)
  TextStyle getSecondarySmallStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_12,
      color: COLOR_6B7280,
    );
  }

  //表单标签 (12 #6B7280 中等粗)
  TextStyle getLabelStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_12,
      color: COLOR_6B7280,
      fontWeight: FontWeight.w500,
    );
  }

  //辅助提示 (13 #9CA3AF)
  TextStyle getTipStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_13,
      color: COLOR_9CA3AF,
      height: 1.4,
    );
  }

  //置灰/思考中 (16 #999)
  TextStyle getMutedStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_999999,
    );
  }

  //元信息/时间戳 (10 #6B7280)
  TextStyle getMetaStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_10,
      color: COLOR_6B7280,
    );
  }

  //功能标签 (11 #131B2E 粗体)
  TextStyle getTagStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_11,
      color: COLOR_131B2E,
      fontWeight: FontWeight.bold,
    );
  }

  //区块标题 (16 #000 粗体)
  TextStyle getSectionTitleStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_000000,
      fontWeight: FontWeight.bold,
    );
  }

  //TextSpan 加粗
  TextStyle getBoldStyle() {
    return const TextStyle(fontWeight: FontWeight.bold);
  }

  //流式/彩色标签基础字号
  TextStyle getStreamBaseStyle() {
    return TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_16);
  }

  //用户气泡 Markdown
  TextStyle getUserBubbleStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: Colors.white,
      height: 1.8,
    );
  }

  //Markdown 正文
  TextStyle getMarkdownBodyStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_000000,
      height: 1.8,
    );
  }

  TextStyle getMarkdownStrongStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_000000,
      fontWeight: FontWeight.w600,
      height: 1.8,
    );
  }

  TextStyle getMarkdownEmStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_666666,
      fontStyle: FontStyle.italic,
      height: 1.8,
    );
  }

  TextStyle getMarkdownH1Style() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_18,
      color: COLOR_000000,
      fontWeight: FontWeight.bold,
      height: 1.4,
    );
  }

  TextStyle getMarkdownH2Style() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_17,
      color: COLOR_000000,
      fontWeight: FontWeight.bold,
      height: 1.4,
    );
  }

  TextStyle getMarkdownListStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_000000,
      height: 1.6,
    );
  }

  //输入框占位
  TextStyle getInputHintStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_13,
      color: COLOR_9CA3AF,
    );
  }

  //选择器文字
  TextStyle getPickerValueStyle(bool isEmpty) {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_13,
      color: isEmpty ? COLOR_9CA3AF : COLOR_000000,
    );
  }

  //选项芯片文字
  TextStyle getChipTextStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_000000,
    );
  }

  //搜索/编辑标题
  TextStyle getSearchTitleStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_000000,
      fontWeight: FontWeight.w500,
    );
  }

  //搜索框占位
  TextStyle getSearchHintStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_999999,
    );
  }

  //搜索框输入
  TextStyle getSearchInputStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_16,
      color: COLOR_000000,
    );
  }

  //品牌名
  TextStyle getBrandStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_14,
      color: COLOR_030303,
      fontWeight: FontWeight.w600
    );
  }

  //禁用小字 (12 #999)
  TextStyle getDisabledSmallStyle() {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_12,
      color: COLOR_999999,
    );
  }

  //录音操作按钮
  TextStyle getRecordActionStyle(bool isCancel) {
    return TextStyle(
      fontSize: CommonTextStyles.TEXT_SIZE_12,
      color: isCancel ? Colors.red : COLOR_000000,
    );
  }
}
