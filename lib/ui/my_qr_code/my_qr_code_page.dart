import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'my_qr_code_logic.dart';
import 'my_qr_code_state.dart';

//我的二维码界面
class MyQrCodePage extends StatefulWidget {
  const MyQrCodePage({super.key});

  @override
  State<StatefulWidget> createState() {
    return MyQrCodePageState();
  }
}

class MyQrCodePageState extends State<MyQrCodePage> {
  final MyQrCodeLogic logic = Get.put(MyQrCodeLogic());
  final MyQrCodeState state = Get.find<MyQrCodeLogic>().state;

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '我的二维码',
      titleColor: COLOR_242424,
      needSafeArea: true,
      navBackgroundColor: Colors.white,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: Colors.white,
      body: GetBuilder<MyQrCodeLogic>(
        builder: (logic) {
          return _buildBody();
        },
      ),
    );
  }

  Widget _buildBody() {
    return SizedBox(
      width: double.infinity,
      height: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _buildQRCodeView()
        ],
      ),
    );
  }

  //显示二维码
  Widget _buildQRCodeView() {
    //二维码界面
    return Column(
      children: [
        SizedBox(height: 58.w),
        Text(
          '用户ID：${state.patient?.mobile ?? ''}',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: COLOR_333333,
          ),
        ),
        SizedBox(height: 24.w),
        QrImageView(
          data: logic.generateQRData(),
          version: QrVersions.auto,
          size: 200.w,
          gapless: false,
          errorStateBuilder: (cxt, err) {
            return Center(
              child: Text(
                '',
                textAlign: TextAlign.center,
              ),
            );
          },
        ),
        SizedBox(height: 24.w),
        Text(
          '医生/家属扫码绑定用户',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_18,
            color: COLOR_8B8B8B,
          ),
        ),
      ],
    );
  }
}
