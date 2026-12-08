import 'package:ecare_health_flutter/channels/utouch_pump_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/utils/ble_scan_coordinator.dart';
import 'package:ecare_health_flutter/utils/utouch_pump_connection_coordinator.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/common_widget/bind_4g_bloodlipid.dart';
import 'package:ecare_health_flutter/common_widget/bind_ble_bloodlipid.dart';
import 'package:ecare_health_flutter/common_widget/bind_utouch_pump_dialog.dart';
import 'package:ecare_health_flutter/common_widget/bind_eaglenos_cgm_dialog.dart';
import 'package:ecare_health_flutter/common_widget/loading_dialog.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/entity/device_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';
import 'package:wheel_picker/wheel_picker.dart';

import 'my_device_logic.dart';
import 'my_device_state.dart';

class MyDevicePage extends StatefulWidget {
  const MyDevicePage({super.key});

  @override
  MyDevicePageState createState() {
    return MyDevicePageState();
  }
}

class MyDevicePageState extends State<MyDevicePage>
    with AutomaticKeepAliveClientMixin {
  final MyDeviceLogic logic = Get.put(MyDeviceLogic());
  final MyDeviceState state = Get.find<MyDeviceLogic>().state;

  /// 弹窗打开前的预扫描缓冲区（按 MAC 去重）
  final List<Map<String, dynamic>> _pumpPreScanBuffer = [];

  void _onPumpPreScanEvent(Map<String, dynamic> event) {
    if (event['type'] != 'scanResult') return;
    final mac = '${event['mac'] ?? ''}';
    if (mac.isEmpty) return;
    final idx = _pumpPreScanBuffer.indexWhere((e) => e['mac'] == mac);
    if (idx >= 0) {
      _pumpPreScanBuffer[idx] = event;
    } else {
      _pumpPreScanBuffer.add(event);
    }
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    logic.setContext(context);
    return CommonCustomScaffold(
      context: context,
      title: '我的设备',
      navBackgroundColor: Colors.white,
      titleColor: COLOR_242424,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: Colors.white,
      body: GetBuilder<MyDeviceLogic>(builder: (logic) {
        return _buildDeviceListWidget();
      }),
    );
  }

  Widget _buildDeviceListWidget() {
    if (state.mDeviceList.isEmpty) {
      return _emptyWidget();
    }
    return SmartRefresher(
      controller: logic.refreshController,
      enablePullUp: false,
      enablePullDown: false,
      child: _buildList(),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      itemBuilder: (context, index) {
        return InkWell(
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: () async {
            if (state.mDeviceList[index].categoryType == DeviceCategoryType.DEVICE_CGM) {
              if (state.mBindCgmList.isNotEmpty && state.cgmSelect) {
                if (state.mBindCgmList[0].status == '1') { //已绑定CGM,解绑弹窗提示
                  _showCGMWarnDialog();
                } else {
                  logic.deleteCGMDevice();
                }
              } else {
                state.cgmSelect = !state.cgmSelect;
                logic.update();
                if(state.cgmSelect) {
                  if(await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
                    state.cgmSelect = false;
                    logic.update();
                    ToastUtil.showToast('请打开蓝牙');
                    return;
                  } else {
                    logic.initEaglenosEventBus();
                    logic.startScanEaglenosCGM();
                  }
                } else {
                  logic.unInitEaglenosEventBus();
                }
              }
            } else if (state.mDeviceList[index].categoryType == DeviceCategoryType.DEVICE_PUMP) {
              if (state.mBindUtouchPumpDeviceList.isNotEmpty && state.pumpSelect) {
                if (state.mBindUtouchPumpDeviceList[0].status == '1') {
                  _showUtouchPumpWarnDialog();
                } else {
                  logic.deleteUtouchPumpDevice();
                }
              } else {
                if (await FlutterBluePlus.adapterState.first !=
                    BluetoothAdapterState.on) {
                  ToastUtil.showToast('请打开蓝牙');
                  return;
                }
                state.pumpSelect = true;
                logic.update();
                _showUtouchPumpBindDialog();
              }
            } else if (state.mDeviceList[index].categoryType == DeviceCategoryType.DEVICE_ANALYZER) {
              if (state.mBindBloodLipidList.isNotEmpty &&
                  state.bloodLipidSelect) {
                if (state.mBindBloodLipidList[0].status == '1') { //已绑定血脂设备,解绑弹窗提示
                  _showBloodLipidWarnDialog();
                } else {
                  logic.deleteBloodLipidDevice();
                }
              } else {
                state.bloodLipidSelect = true;
                logic.update();
                //弹窗选择血脂设备
                _showBloodLipidCategoryDialog(index);
              }
            } else {
              ToastUtil.showToast('暂未开放');
            }
          },
          child: Container(
            width: double.infinity,
            height: 80.w,
            margin: EdgeInsets.only(top: 10.w, left: 16.w, right: 16.w),
            decoration: _buildDecoration(index),
            child: Row(
              children: [
                SizedBox(width: 17.w),
                _buildSelectImg(index),
                SizedBox(width: 13.w),
                _buildTextView(index),
              ],
            ),
          ),
        );
      },
      itemCount: state.mDeviceList.length,
    );
  }

  Widget _emptyWidget() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            ImageConfig.imgNoDevice,
            width: 62.w,
            height: 58.w,
          ),
          SizedBox(height: 9.w),
          Text(
            '暂无设备',
            style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_14, color: COLOR_242424),
          ),
        ],
      ),
    );
  }

  //生化分析仪设备类型选择弹窗
  void _showBloodLipidCategoryDialog(int position) {
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(8.w),
        ),
      ),
      builder: (context) {
        return SizedBox(
          height: 374.w,
          child: Column(
            children: [
              //弹窗标题
              _categoryTitle(position),
              //滚轮选择widget
              _categoryWheel(position),
              //下一步
              GetBuilder<MyDeviceLogic>(builder: (logic) {
                return _nextButton(position);
              },id: 'nextButton',),
            ],
          ),
        );
      },
    ).whenComplete(() {
      if (!state.clickBloodLipidNextButton) {
        if (state.mDeviceList[position].categoryType ==
            DeviceCategoryType.DEVICE_ANALYZER) {
          state.bloodLipidSelect = false;
          logic.update();
        }
      }
    });
  }

  //设备类型选择标题
  Widget _categoryTitle(int position) {
    return SizedBox(
      width: double.infinity,
      height: 56.w,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Positioned(
            child: Center(
              child: Text(
                '${state.mDeviceList[position].categoryName ?? ''}绑定',
                style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_18,
                    color: COLOR_242424),
              ),
            ),
          ),
          Positioned(
            top: 0.w,
            bottom: 0.w,
            right: 0.w,
            child: InkWell(
              highlightColor: Colors.transparent,
              splashColor: Colors.transparent,
              onTap: () {
                Navigator.pop(context);
                if (state.mDeviceList[position].categoryType ==
                    DeviceCategoryType.DEVICE_ANALYZER) {
                  state.bloodLipidSelect = false;
                  logic.update();
                }
              },
              child: Container(
                alignment: Alignment.center,
                padding: EdgeInsets.only(left: 25.w, right: 16.w),
                child: Text(
                  '取消',
                  style: TextStyle(
                      fontSize: CommonTextStyles.TEXT_SIZE_16,
                      color: COLOR_5E5E5E),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  //设备类型滚轮 widget
  Widget _categoryWheel(int position) {
    return SizedBox(
      width: double.infinity,
      height: 228.w,
      child: Stack(
        fit: StackFit.expand,
        children: [
          WheelPicker(
            builder: (context, index) {
              DeviceCategoryDeviceList? category = state.mDeviceList[position]
                  .categoryDeviceList?[index];
              return Text(_parseEquipmentName(category),
                style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_16),);
            },
            selectedIndexColor: COLOR_242424,
            controller: state.mWheelControllerList[position],
            looping: false,
            style: state.wheelStyle,
            onIndexChanged: (index, interactionType) {
              DeviceEntity device = state.mDeviceList[position];
              if (device.categoryType == DeviceCategoryType.DEVICE_ANALYZER) {
                DeviceCategoryDeviceList? category = device
                    .categoryDeviceList?[index];
                if (category != null && category.communicationMethod == 1) {
                  state.bloodLipidMethod = 1;
                  state.nextBloodLipidButtonEnable = true;
                } else {
                  state.bloodLipidMethod = 2;
                  state.nextBloodLipidButtonEnable = true;
                }
              }
            },
          ),
        ],
      ),
    );
  }

  //下一步按钮
  Widget _nextButton(int position) {
    String? categoryType = state.mDeviceList[position].categoryType;
    bool buttonEnable = false;
    if (categoryType == DeviceCategoryType.DEVICE_ANALYZER) {
      buttonEnable = state.nextBloodLipidButtonEnable;
    }
    return CommonStyleButton(
      style: buttonEnable ? CommonButtonStyles.mainButtonStyle : CommonButtonStyles.mainButtonUnableStyle,
      onPressed: () {
        if (!buttonEnable) {
          return;
        }
        Navigator.pop(context);
        int selectPosition = state.mWheelControllerList[position].selected;
        if (categoryType == DeviceCategoryType.DEVICE_ANALYZER) { //生化分析仪 点击下一步
          state.clickBloodLipidNextButton = true;
          state.selectDeviceIndex = position;
          state.selectBloodLipidIndex = selectPosition;
          state.analyzerEquipmentType = state.mDeviceList[state.selectDeviceIndex]
                  .categoryDeviceList?[state.selectBloodLipidIndex].equipmentType ?? '';
          //选中的是蓝牙设备
          if (state.bloodLipidMethod == 2) {
            _checkBluetoothState(); //检查蓝牙开关
          } else { //选中的是4G设备
            _show4GAnalyzerBindDialog();
          }
        }
      },
      child: Text(
        '下一步',
        style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: Colors.white),
      ),
    );
  }

  //显示生化分析仪连接中弹窗
  void _showBleConnectDialog() {
    state.showBleConnectDialog = true;
    String title = state.mDeviceList[state.selectDeviceIndex].categoryName ??
        '';
    String typeTitle = state.mDeviceList[state.selectDeviceIndex]
        .categoryDeviceList?[state.selectBloodLipidIndex].equipmentName ?? '';
    showDialog(
      barrierDismissible: false,
      context: context,
      builder: (context2) {
        return PopScope(
          canPop: true,
          child: GetBuilder<MyDeviceLogic>(builder: (logic) {
            return BindBleBloodLipidDialog(
              title: '$title绑定',
              typeText: typeTitle,
              snText: state.mDeviceSn,
              showCompleteBtn: state.isConnected,
              completeText: state.bindBloodLipidCompleteText,
              onOkTap: () {
                state.showBleConnectDialog = false;
                Navigator.of(context).pop();
                Get.back();
              },
            );
          }),
        );
      },
    ).whenComplete(() {
      state.showBleConnectDialog = false;
      logic.unInitEventBus();
      logic.stopTimer();
      logic.stopDialogTimer();
      if (!state.isBindBloodLipid) {
        logic.processBluetoothScan();
        state.bloodLipidSelect = false;
        logic.update();
      } else {
        Get.back();
      }
    });
  }

  //显示4G生化分析仪输入框
  void _show4GAnalyzerBindDialog() {
    String title = state.mDeviceList[state.selectDeviceIndex].categoryName ??
        '';
    String typeTitle = state.mDeviceList[state.selectDeviceIndex]
        .categoryDeviceList?[state.selectBloodLipidIndex].equipmentName ?? '';
    showDialog(
      barrierDismissible: false,
      context: context,
      builder: (context2) {
        return PopScope(
          canPop: true,
          child: Bind4GBloodLipidDialog(
            title: '$title绑定',
            typeText: typeTitle,
            onOkTap: (String deviceSn) {
              state.clickBind4GButton = true;
              logic.bindAnalyzer('', deviceSn, '');
            },
          ),
        );
      },
    ).whenComplete(() {
      if (!state.clickBind4GButton) {
        state.bloodLipidSelect = false;
        logic.update();
      }
    });
  }

  //CGM默认选中
  BoxDecoration _buildDecoration(int index) {
    if (state.mDeviceList[index].categoryType ==
        DeviceCategoryType.DEVICE_CGM) {
      return BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(8.w)),
        color: Colors.white,
        border: Border.all(
            color: state.cgmSelect ? COLOR_PRIMARY : COLOR_DDDDDD,
            width: 1),
      );
    } else if (state.mDeviceList[index].categoryType ==
        DeviceCategoryType.DEVICE_PUMP) {
      return BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(8.w)),
        color: Colors.white,
        border: Border.all(
            color: state.pumpSelect ? COLOR_PRIMARY : COLOR_DDDDDD,
            width: 1),
      );
    } else if (state.mDeviceList[index].categoryType ==
        DeviceCategoryType.DEVICE_ANALYZER) {
      return BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(8.w)),
        color: Colors.white,
        border: Border.all(
            color: state.bloodLipidSelect ? COLOR_PRIMARY : COLOR_DDDDDD,
            width: 1),
      );
    } else {
      return BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(8.w)),
        color: Colors.white,
        border: Border.all(color: COLOR_DDDDDD, width: 1),
      );
    }
  }

  //CGM默认选中，BGM暂不可选
  Widget _buildSelectImg(int index) {
    final category = state.mDeviceList[index].categoryType;
    if (category == DeviceCategoryType.DEVICE_CGM) {
      return _buildCheckboxImage(state.cgmSelect);
    }
    if (category == DeviceCategoryType.DEVICE_PUMP) {
      return _buildCheckboxImage(state.pumpSelect);
    }
    if (category == DeviceCategoryType.DEVICE_ANALYZER) {
      return _buildCheckboxImage(state.bloodLipidSelect);
    }
    return Image.asset(ImageConfig.iconUnCheck, width: 22.w, height: 22.w);
  }

  Widget _buildCheckboxImage(bool selected) {
    if (!selected) {
      return Image.asset(
        ImageConfig.iconUnCheck,
        width: 22.w,
        height: 22.w,
      );
    }
    return Image.asset(
      ImageConfig.iconCheck,
      width: 22.w,
      height: 22.w,
      color: COLOR_PRIMARY,
      colorBlendMode: BlendMode.srcIn,
    );
  }

  //CGM默认选中，BGM字体为灰色
  Widget _buildTextView(int index) {
    if (state.mDeviceList[index].categoryType == DeviceCategoryType.DEVICE_CGM) {
      return Text(
        state.mDeviceList[index].categoryName ?? '',
        style: state.cgmSelect
            ? CommonTextStyles.styleMainTextSelectBold
            : CommonTextStyles.styleMainTextBold,
      );
    } else if (state.mDeviceList[index].categoryType == DeviceCategoryType.DEVICE_PUMP) {
      return Text(
        state.mDeviceList[index].categoryName ?? '',
        style: state.pumpSelect
            ? CommonTextStyles.styleMainTextSelectBold
            : CommonTextStyles.styleMainTextBold,
      );
    } else if (state.mDeviceList[index].categoryType == DeviceCategoryType.DEVICE_ANALYZER) {
      return Text(
        state.mDeviceList[index].categoryName ?? '',
        style: state.bloodLipidSelect
            ? CommonTextStyles.styleMainTextSelectBold
            : CommonTextStyles.styleMainTextBold,
      );
    } else {
      return Text(
        state.mDeviceList[index].categoryName ?? '',
        style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: COLOR_999999,
            fontWeight: FontWeight.w500),
      );
    }
  }

  //联影蓝牙胰岛素泵绑定
  Future<void> _showUtouchPumpBindDialog() async {
    final ready = await logic.prepareUtouchPumpBind();
    if (!mounted) return;
    if (!ready) {
      if (state.mBindUtouchPumpDeviceList.isEmpty) {
        state.pumpSelect = false;
        logic.update();
      }
      return;
    }
    if (!mounted) return;

    // 权限已就绪，立即开始扫描（弹窗打开前），让下拉列表首次展开时已有结果
    _pumpPreScanBuffer.clear();
    UtouchPumpChannel.instance.setEventHandler(_onPumpPreScanEvent);
    await BleScanCoordinator.instance.beginPumpBindScan();

    if (!mounted) {
      UtouchPumpChannel.instance.setEventHandler(null);
      await BleScanCoordinator.instance.endPumpBindScan();
      return;
    }

    final bool? bound = await showDialog<bool>(
      barrierDismissible: false,
      context: context,
      builder: (context2) {
        return BindUtouchPumpDialog(
          // 将弹窗打开前已扫到的设备传入对话框
          initialScanResults: List<Map<String, dynamic>>.from(_pumpPreScanBuffer),
          onBindSuccess: (sn, mac, pairingCode) async {
            return logic.bindUtouchPumpDevice(sn, mac, pairingCode);
          },
          onLocalSnBind: (sn) => logic.bindUtouchPumpBySnLocally(sn),
        );
      },
    );
    if (UtouchPumpChannel.instance.isNativeSupported) {
      // 勿 setEventHandler(null)：会取消 EventChannel，导致 hostCommandFinished/plainFrame 丢失、同步卡死。
      UtouchPumpConnectionCoordinator.instance.installEventHandler();
      UtouchPumpConnectionCoordinator.instance.resumeAutoReconnect();
      await UtouchPumpConnectionCoordinator.instance.ensureConnectedIfBound();
    }
    if (!mounted) return;
    // 绑定成功（选设备 / 仅 SN 本地占位）：退出「我的设备」，回到「我的」。
    if (bound == true) {
      Get.back();
      return;
    }
    if (state.mBindUtouchPumpDeviceList.isEmpty) {
      state.pumpSelect = false;
      logic.update();
    }
  }

  void _showUtouchPumpWarnDialog() {
    LoadingDialogUtil.instance.showLoading(
      '去勾选会删除已绑定的 胰岛素泵，是否继续操作？',
      false,
      showCancel: true,
      onOkTap: () {
        LoadingDialogUtil.instance.hideLoading();
        logic.unbindUtouchPumpDevice();
      },
      onCancelTap: () {
        LoadingDialogUtil.instance.hideLoading();
      },
    );
  }

  //解析设备类型: 蓝牙,4G
  String _parseEquipmentName(DeviceCategoryDeviceList? category) {
    String equipmentName = '';
    if (category != null) {
      String type = '';
      if (category.communicationMethod == 1) {
        type = '4G';
      } else if (category.communicationMethod == 2) {
        type = '蓝牙';
      } else if (category.communicationMethod == 3) {
        type = 'NFC';
      }
      if(type.isNotEmpty) {
        equipmentName = '${category.equipmentName ?? ''}（$type）';
      }
    }
    return equipmentName;
  }

  //去勾选血脂设备提醒弹窗
  void _showBloodLipidWarnDialog() {
    LoadingDialogUtil.instance.showLoading(
      '去勾选会删除已绑定的生化分析仪设备，是否继续操作？',
      false,
      showCancel: true,
      onOkTap: () {
        LoadingDialogUtil.instance.hideLoading();
        logic.unBindBloodLipidDevice();
      },
      onCancelTap: () {
        LoadingDialogUtil.instance.hideLoading();
      },
    );
  }

  //去勾选CGM设备提醒弹窗
  void _showCGMWarnDialog() {
    LoadingDialogUtil.instance.showLoading(
      '去勾选会删除已绑定的CGM血糖设备，是否继续操作？',
      false,
      showCancel: true,
      onOkTap: () {
        LoadingDialogUtil.instance.hideLoading();
        logic.unbindCGM();
      },
      onCancelTap: () {
        LoadingDialogUtil.instance.hideLoading();
      },
    );
  }

  Future<void> _checkBluetoothState() async {
    if(await FlutterBluePlus.adapterState.first == BluetoothAdapterState.on) {
      //显示连接动画弹窗
      _showBleConnectDialog();
      logic.startScanBle();
      logic.startTimeOutTimer();
    } else {
      ToastUtil.showToast('请打开蓝牙');
      state.bloodLipidSelect = false;
      state.clickBloodLipidNextButton = false;
      logic.update();
    }
  }
}
