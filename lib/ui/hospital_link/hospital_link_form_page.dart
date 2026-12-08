import 'package:ecare_health_flutter/common_plugin/common/widget/common_scaffold.dart';
import 'package:ecare_health_flutter/common_widget/bottom_sheet_picker.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'hospital_link_logic.dart';
import 'hospital_link_state.dart';
import 'hospital_link_widgets.dart';

class HospitalLinkFormPage extends StatefulWidget {
  const HospitalLinkFormPage({super.key});

  @override
  State<HospitalLinkFormPage> createState() => _HospitalLinkFormPageState();
}

class _HospitalLinkFormPageState extends State<HospitalLinkFormPage> {
  final HospitalLinkLogic logic = Get.find<HospitalLinkLogic>();
  final HospitalLinkState state = Get.find<HospitalLinkLogic>().state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      logic.fillPatientInfoIfNeeded();
    });
  }

  @override
  Widget build(BuildContext context) {
    return CommonCustomScaffold(
      context: context,
      title: '关联信息',
      titleColor: COLOR_242424,
      navBackgroundColor: Colors.white,
      leftImage: Image.asset(
        ImageConfig.pageBack,
        height: 18.w,
        width: 18.w,
      ),
      leftImageColor: COLOR_242424,
      pageBackgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: GetBuilder<HospitalLinkLogic>(
        builder: (_) {
          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(24.w, 20.w, 24.w, 20.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SelectedSummaryFields(
                        hospitalName: state.selectedHospital?.name ?? '',
                        departmentName: state.selectedDepartment?.name ?? '',
                      ),
                      SizedBox(height: 20.w),
                      HospitalLinkTextField(
                        label: '科室类型',
                        controller: state.departmentTypeController,
                        hintText: '',
                        readOnly: true,
                      ),
                      SizedBox(height: 20.w),
                      HospitalLinkTextField(
                        label: '患者手机号',
                        controller: state.mobileController,
                        hintText: '',
                        isRequired: true,
                        keyboardType: TextInputType.phone,
                        readOnly: true,
                      ),
                      SizedBox(height: 20.w),
                      HospitalLinkTextField(
                        label: '患者姓名',
                        controller: state.nameController,
                        hintText: '',
                        isRequired: true,
                        maxLength: HospitalLinkLogic.maxPatientNameLength,
                      ),
                      SizedBox(height: 20.w),
                      HospitalLinkTextField(
                        label: '性别',
                        controller: state.genderController,
                        hintText: '',
                        readOnly: true,
                        onTap: _showGenderPicker,
                      ),
                      SizedBox(height: 20.w),
                      HospitalLinkTextField(
                        label: '年龄',
                        controller: state.ageController,
                        hintText: '',
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        maxLength: 3,
                      ),
                      SizedBox(height: 20.w),
                      HospitalLinkTextField(
                        label: '床号',
                        controller: state.bedNoController,
                        hintText: '',
                        maxLength: HospitalLinkLogic.maxBedNoLength,
                      ),
                      SizedBox(height: 20.w),
                      HospitalLinkTextField(
                        label: '住院号',
                        controller: state.inpatientNoController,
                        hintText: '',
                        maxLength: HospitalLinkLogic.maxInpatientNoLength,
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                color: Colors.white,
                padding: EdgeInsets.fromLTRB(24.w, 10.w, 31.w, 36.w),
                child: HospitalLinkPrimaryButton(
                  text: '确认关联',
                  onTap: logic.submitLinkForm,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showGenderPicker() {
    final currentIndex =
        state.genderList.indexOf(state.genderController.text.trim());
    showBottomSheetPicker(
      context: context,
      items: state.genderList,
      initialIndex: currentIndex >= 0 ? currentIndex : 0,
      onItemSelected: (int index) {
        state.genderController.text = state.genderList[index];
        logic.update();
      },
    );
  }
}

class _SelectedSummaryFields extends StatelessWidget {
  const _SelectedSummaryFields({
    required this.hospitalName,
    required this.departmentName,
  });

  final String hospitalName;
  final String departmentName;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SummaryField(label: '医院', value: hospitalName),
        SizedBox(height: 20.w),
        _SummaryField(label: '科室', value: departmentName),
      ],
    );
  }
}

class _SummaryField extends StatelessWidget {
  const _SummaryField({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: COLOR_242424,
          ),
        ),
        SizedBox(height: 10.w),
        Container(
          width: 320.w,
          height: 50.w,
          alignment: Alignment.centerLeft,
          padding: EdgeInsets.symmetric(horizontal: 10.w),
          decoration: BoxDecoration(
            color: COLOR_F0F0F0,
            borderRadius: BorderRadius.circular(8.w),
          ),
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_A9A9A9,
            ),
          ),
        ),
      ],
    );
  }
}
