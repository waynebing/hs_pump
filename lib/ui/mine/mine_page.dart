import 'dart:io';

import 'package:ecare_health_flutter/base/getx_pages.dart';
import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/common_widget/loading_dialog.dart';
import 'package:ecare_health_flutter/common_widget/page_top_right_gradient.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/common_styles.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'package:ecare_health_flutter/utils/utouch_pump_helper.dart';

import 'mine_logic.dart';
import 'mine_state.dart';

//我的页面
class MinePage extends StatefulWidget {
  const MinePage({super.key});

  @override
  MinePageState createState() => MinePageState();
}

class MinePageState extends State<MinePage>
    with AutomaticKeepAliveClientMixin, RouteAware {
  final MineLogic logic = Get.put(MineLogic());
  final MineState state = Get.find<MineLogic>().state;

  final RouteObserver<PageRoute> routeObserver = RouteObserver<PageRoute>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context) as PageRoute);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() {}

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CommonNoAppBarScaffold(
      context: context,
      backgroundColor: COLOR_PAGE_BACKGROUND,
      needSafeArea: false,
      body: Stack(
        clipBehavior: Clip.none,
        children: [
          const PageTopRightGradient(),
          SafeArea(
            child: GetBuilder<MineLogic>(
              builder: (logic) {
                return buildView(context);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget buildView(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            alignment: Alignment.topCenter,
            padding: EdgeInsets.only(top: 18.w, left: 18.w, bottom: 18.w),
            child: InkWell(
              highlightColor: Colors.transparent,
              splashColor: Colors.transparent,
              onTap: () async {
                bool isLogin = await LoginUtils.isLogin();
                if (isLogin) {
                  Get.toNamed(Routes.PATIENT_EDIT_PAGE, arguments: 0);
                } else {
                  logic.getLoginToken();
                }
              },
              child: Row(
                children: [
                  InkWell(
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    onTap: () async {
                      bool isLogin = await LoginUtils.isLogin();
                      if (isLogin) {
                        logic.chooseAvatar();
                      } else {
                        logic.getLoginToken();
                      }
                    },
                    child: SizedBox(
                      width: 38.w,
                      height: 38.w,
                      child: state.avatarPath.isNotEmpty
                          ? ClipOval(
                              child: Image.file(
                                File(state.avatarPath),
                                fit: BoxFit.cover,
                                width: 38.w,
                                height: 38.w,
                              ),
                            )
                          : ClipOval(
                              child: Image.asset(
                                ImageConfig.imgAvatar,
                                fit: BoxFit.cover,
                                width: 38.w,
                                height: 38.w,
                              ),
                            ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        state.username,
                        style: MineStyles().getBodyStyle(),
                      ),
                      Visibility(
                        visible: state.mobile.isNotEmpty,
                        child: Text(
                          state.mobile,
                          style: MineStyles().getCaptionStyle(),
                        ),
                      ),
                    ],
                  ),
                  Spacer(),
                  Visibility(
                    visible: state.mobile.isNotEmpty,
                    child: InkWell(
                      onTap: () async {
                        bool isLogin = await LoginUtils.isLogin();
                        if (isLogin) {
                          Get.toNamed(Routes.MY_QR_CODE_PAGE);
                        } else {
                          logic.getLoginToken();
                        }
                      },
                      child: Padding(
                        padding: EdgeInsets.only(
                            left: 23.w, right: 23.w, top: 5.w, bottom: 5.w),
                        child: Image.asset(
                          ImageConfig.iconQRCode,
                          width: 25.w,
                          height: 25.w,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          InkWell(
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            onTap: () {
              logic.navigateToMyDevicePage();
            },
            child: Container(
              width: double.infinity,
              height: state.mDeviceList.length == 3 ? 346.w : 244.w,
              margin: EdgeInsets.only(left: 18.w, right: 18.w),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 40.w,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '我的设备',
                          style: MineStyles().getBodyStyle(),
                        ),
                        InkWell(
                          highlightColor: Colors.transparent,
                          splashColor: Colors.transparent,
                          onTap: () {
                            logic.navigateToMyDevicePage();
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                ImageConfig.imgAdd,
                                width: 20.w,
                                height: 20.w,
                              ),
                              SizedBox(width: 6.w),
                              Text(
                                '绑定设备',
                                style: MineStyles().getBodyStyle(),
                              ),
                            ],
                          ),
                        )
                      ],
                    ),
                  ),
                  _buildDeviceListWidget(),
                ],
              ),
            ),
          ),
          //关联医院 上传院内 隐私协议 服务协议
          Container(
            width: double.infinity,
            height: 275.w,
            margin: EdgeInsets.only(left: 18.w, right: 18.w),
            child: Column(
              children: [
                InkWell(
                  highlightColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () async {
                    bool isLogin = await LoginUtils.isLogin();
                    if (isLogin) {
                      //登录后直接进入扫码页
                      logic.openHospitalLinkEntry();
                    } else {
                      logic.getLoginToken();
                    }
                  },
                  child: SizedBox(
                    width: double.infinity,
                    height: 54.w,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Image.asset(
                              ImageConfig.iconMineScan,
                              width: 21.w,
                              height: 21.w,
                            ),
                            SizedBox(width: 10.w),
                            Text(
                              '扫码加入',
                              style: MineStyles().getBodyStyle(),
                            ),
                          ],
                        ),
                        Image.asset(ImageConfig.imgRightArrow,
                            width: 8.w, height: 14.w)
                      ],
                    ),
                  ),
                ),
                Container(height: 1, color: COLOR_DDDDDD),
                InkWell(
                  highlightColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () {
                    //检查是否登录及是否绑定设备
                    logic.checkLoginAndDevice();
                  },
                  child: SizedBox(
                    width: double.infinity,
                    height: 54.w,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Image.asset(
                              ImageConfig.iconMineUpload,
                              width: 21.w,
                              height: 21.w,
                            ),
                            SizedBox(width: 10.w),
                            Text(
                              '上传院内',
                              style: MineStyles().getBodyStyle(),
                            ),
                          ],
                        ),
                        Image.asset(ImageConfig.imgRightArrow,
                            width: 8.w, height: 14.w)
                      ],
                    ),
                  ),
                ),
                Container(height: 1, color: COLOR_DDDDDD),
                InkWell(
                  highlightColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () {
                    //跳转服务协议页面
                    Get.toNamed(Routes.SERVICE_AGREEMENT_PAGE);
                  },
                  child: SizedBox(
                    width: double.infinity,
                    height: 54.w,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Image.asset(
                              ImageConfig.iconMineServices,
                              width: 21.w,
                              height: 21.w,
                            ),
                            SizedBox(width: 10.w),
                            Text(
                              '服务协议',
                              style: MineStyles().getBodyStyle(),
                            ),
                          ],
                        ),
                        Image.asset(ImageConfig.imgRightArrow,
                            width: 8.w, height: 14.w)
                      ],
                    ),
                  ),
                ),
                Container(height: 1, color: COLOR_DDDDDD),
                InkWell(
                  highlightColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () {
                    //跳转隐私政策页面
                    Get.toNamed(Routes.PRIVACY_POLICY_PAGE);
                  },
                  child: SizedBox(
                    width: double.infinity,
                    height: 54.w,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Image.asset(
                              ImageConfig.iconMinePolicy,
                              width: 21.w,
                              height: 21.w,
                            ),
                            SizedBox(width: 10.w),
                            Text(
                              '隐私政策',
                              style: MineStyles().getBodyStyle(),
                            ),
                          ],
                        ),
                        Image.asset(ImageConfig.imgRightArrow,
                            width: 8.w, height: 14.w)
                      ],
                    ),
                  ),
                ),
                Container(height: 1, color: COLOR_DDDDDD),
                InkWell(
                  highlightColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () {
                    //跳转意见反馈页面
                    Get.toNamed(Routes.FEED_BACK_PAGE);
                  },
                  child: SizedBox(
                    width: double.infinity,
                    height: 54.w,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Image.asset(
                              ImageConfig.iconMineFeedBack,
                              width: 21.w,
                              height: 21.w,
                            ),
                            SizedBox(width: 10.w),
                            Text(
                              '意见与反馈',
                              style: MineStyles().getBodyStyle(),
                            ),
                          ],
                        ),
                        Image.asset(ImageConfig.imgRightArrow,
                            width: 8.w, height: 14.w)
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceListWidget() {
    if (state.mDeviceList.isEmpty) {
      return _emptyWidget();
    }
    return Expanded(
      child: SmartRefresher(
        controller: logic.refreshController,
        enablePullUp: false,
        enablePullDown: false,
        child: _buildList(),
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      itemBuilder: (context, index) {
        return InkWell(
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: () {
            logic.navigateToMyDevicePage();
          },
          child: Container(
            width: double.infinity,
            height: 90.w,
            margin: EdgeInsets.only(bottom: 12.w),
            padding: EdgeInsets.only(left: 15.w),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(14.w)),
                color: COLOR_F7F7F7),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      UtouchPumpHelper.deviceListPrimaryLabel(
                        state.mDeviceList[index],
                      ),
                      style: MineStyles().getCaptionStyle(),
                    ),
                    SizedBox(width: 12.w),
                    Text(
                      state.mDeviceList[index].categoryName,
                      style: MineStyles().getCaptionStyle(),
                    ),
                  ],
                ),
                SizedBox(height: 8.w),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      UtouchPumpHelper.resolveEquipmentName(
                        state.mDeviceList[index],
                      ),
                      style: MineStyles().getBodyStyle(),
                    ),
                    InkWell(
                      highlightColor: Colors.white,
                      splashColor: Colors.white,
                      onTap: () {
                        _showWarnDialog(index);
                      },
                      child: Padding(
                        padding: EdgeInsets.only(left: 14.w, right: 14.w),
                        child: Image.asset(ImageConfig.imgDeleteDevice,
                            width: 20.w, height: 22.w),
                      ),
                    )
                  ],
                ),
              ],
            ),
          ),
        );
      },
      itemCount: state.mDeviceList.length,
    );
  }

  //设备列表为空时
  Widget _emptyWidget() {
    return Container(
      margin: EdgeInsets.only(top: 29.w),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            ImageConfig.imgNoDevice,
            width: 62.w,
            height: 58.w,
          ),
          SizedBox(height: 9.w),
          Text(
            '暂无设备',
            style: MineStyles().getBodyStyle(),
          ),
        ],
      ),
    );
  }

  void _showWarnDialog(int index) {
    String title = '';
    if (state.mDeviceList[index].categoryType ==
        DeviceCategoryType.DEVICE_PUMP) {
      title = '删除已绑定的胰岛素泵，是否继续操作？';
    } else if (state.mDeviceList[index].categoryType ==
        DeviceCategoryType.DEVICE_CGM) {
      title = '删除已绑定的CGM，是否继续操作？';
    } else if (state.mDeviceList[index].categoryType ==
        DeviceCategoryType.DEVICE_ANALYZER) {
      title = '删除已绑定的生化分析仪，是否继续操作？';
    }
    LoadingDialogUtil.instance.showLoading(
      title,
      false,
      showCancel: true,
      onOkTap: () {
        LoadingDialogUtil.instance.hideLoading();
        logic.unBindDevice(index);
      },
      onCancelTap: () {
        LoadingDialogUtil.instance.hideLoading();
      },
    );
  }
}
