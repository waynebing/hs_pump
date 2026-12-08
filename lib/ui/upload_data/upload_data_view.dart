import 'dart:math';

import 'package:bluetooth_low_energy/bluetooth_low_energy.dart';
import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'upload_data_logic.dart';
import 'upload_data_state.dart';

//上传院内页面
class UploadDataPage extends StatefulWidget {
  const UploadDataPage({super.key});

  @override
  UploadDataPageState createState() => UploadDataPageState();
}

class UploadDataPageState extends State<UploadDataPage> with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  final UploadDataLogic logic = Get.put(UploadDataLogic());
  final UploadDataState state = Get.find<UploadDataLogic>().state;

  late AnimationController animationController;
  late Animation<double> rotationAnimation;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // 初始化动画控制器
    animationController = AnimationController(
      duration: const Duration(seconds: 100),
      vsync: this,
    );

    rotationAnimation = Tween<double>(
      begin: 0,
      end: 20 * pi,
    ).animate(animationController);

  }

  @override
  void dispose() {
    animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    logic.setContext(context);
    return WillPopScope(
      onWillPop: () {
        //检查上传状态
        if(state.uploadState == 1) {
          logic.showConfirmBackDialog(context);
          return Future<bool>.value(false);
        }
        return Future<bool>.value(true);
      },
      child: CommonCustomScaffold(
        context: context,
        title: '数据上传院内',
        titleColor: COLOR_242424,
        needSafeArea: true,
        navBackgroundColor: Colors.white,
        onLeftPressed: () {
          //检查上传状态
          logic.checkUpload(context);
        },
        leftImage: Image.asset(
          ImageConfig.pageBack,
          height: 18.w,
          width: 18.w,
        ),
        leftImageColor: COLOR_242424,
        pageBackgroundColor: Colors.white,
        body: GetBuilder<UploadDataLogic>(
          builder: (logic) {
            return _buildBody();
          },
        ),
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
          Container(
            margin: EdgeInsets.only(top: 58.w),
            child: Text(
              '用户ID：${state.patient?.mobile ?? ''}',
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_333333,
              ),
            ),
          ),
          Visibility(
            visible: state.uploadState == 0,
            child: _buildQRCodeView(),
          ),
          Visibility(
            visible: state.uploadState == 1,
            child: _buildUploadingView(),
          ),
          Visibility(
            visible: state.uploadState == 2 || state.uploadState == 3,
            child: _buildResultView(),
          ),
          Spacer(),
          Visibility(
            visible: state.uploadState == 1 || state.uploadState == 2 || state.uploadState == 3,
            child: Container(
              width: double.infinity,
              alignment: Alignment.topRight,
              margin: EdgeInsets.only(bottom: 30.w, right: 30.w),
              child: Image.asset(
                state.uploadState == 1 ? ImageConfig.bluetoothConnected : ImageConfig.bluetoothDisconnected,
                width: 30.w,
                height: 30.w,
              ),
            ),
          ),
        ],
      ),
    );
  }

  //显示二维码
  Widget _buildQRCodeView() {
    if(logic.bluetoothState == BluetoothLowEnergyState.unsupported ||
        logic.bluetoothState == BluetoothLowEnergyState.poweredOff) {
      return SizedBox(
        height: 200.w,
        child: Center(
          child: Text(
            '蓝牙功能已关闭, 请打开蓝牙',
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_18, color: COLOR_797BAE),
          ),
        ),
      );
    }
    // else if(logic.bluetoothState == BluetoothLowEnergyState.unauthorized) {
    //   return SizedBox(
    //     height: 160.w,
    //     child: Center(
    //       child: ElevatedButton(
    //         style: ButtonStyle(
    //             fixedSize: WidgetStateProperty.all(Size(220.w, 40.w)),
    //             backgroundColor: WidgetStateProperty.all(COLOR_DFE2EE),
    //             shape: WidgetStateProperty.all(RoundedRectangleBorder(
    //                 borderRadius: BorderRadius.circular(20.w)))),
    //         onPressed: () {
    //           logic.showAppSettings();
    //         },
    //         child: Text(
    //           Platform.isAndroid ? '请打开蓝牙与位置权限' : '请打开蓝牙权限',
    //           style: TextStyle(
    //               fontSize: CommonTextStyles.TEXT_SIZE_16, color: COLOR_797BAE),
    //         ),
    //       ),
    //     ),
    //   );
    // }
    //二维码界面
    return Column(
      children: [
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
          '扫描启动数据上传',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_18,
            color: COLOR_8B8B8B,
          ),
        ),
      ],
    );
  }

  //数据上传中
  Widget _buildUploadingView() {
    if(state.uploadState == 1) {
      animationController.repeat();
    } else {
      animationController.stop();
    }
    return Column(
      children: [
        SizedBox(height: 50.w),
        RotationTransition(
          turns: rotationAnimation,
          child: Image.asset(
            ImageConfig.uploading,
            width: 150.w,
            height: 150.w,
          ),
        ),
        SizedBox(height: 50.w),
        Text(
          '数据正在上传...',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_18,
            color: COLOR_242424,
          ),
        ),
      ],
    );
  }

  //上传结果
  Widget _buildResultView() {
    return Column(
      children: [
        SizedBox(height: 50.w),
        Image.asset(
          state.uploadState == 2
              ? ImageConfig.uploadSuccess
              : ImageConfig.uploadFailed,
          width: 150.w,
          height: 150.w,
        ),
        SizedBox(height: 50.w),
        Text(
          state.uploadState == 2 ? '数据上传完成' : '数据上传失败',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_18,
            color: COLOR_242424,
          ),
        ),
        SizedBox(height: 16.w),
        InkWell(
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: () {
            if(state.uploadState == 2) { //上传成功,点击关闭页面
              Get.back();
            } else if(state.uploadState == 3) { //重置二维码显示状态
              logic.resetQRView();
            }
          },
          child: Container(
            width: 100.w,
            height: 40.w,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(8.w)),
                color: COLOR_F6F7FB),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 20.w),
                Text(
                  '关闭',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      color: COLOR_666666),
                ),
                Visibility(
                  visible: state.uploadState == 2,
                  child: Expanded(
                    child: Text(
                      '${state.uploadResultTime}s',
                      style: TextStyle(
                          fontSize: CommonTextStyles.TEXT_SIZE_16,
                          color: COLOR_666666),
                    ),
                  ),
                ),
                SizedBox(width: 20.w),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
