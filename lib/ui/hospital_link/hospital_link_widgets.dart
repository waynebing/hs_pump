import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';

class HospitalLinkSearchBox extends StatelessWidget {
  const HospitalLinkSearchBox({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44.w,
      decoration: BoxDecoration(
        color: COLOR_F0F0F0,
        borderRadius: BorderRadius.circular(12.w),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_16,
          color: COLOR_242424,
        ),
        decoration: InputDecoration(
          border: InputBorder.none,
          prefixIcon: Icon(
            Icons.search,
            color: COLOR_999999,
            size: 20.w,
          ),
          hintText: hintText,
          hintStyle: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: COLOR_999999,
          ),
          contentPadding: EdgeInsets.only(top: 12.w),
        ),
      ),
    );
  }
}

class HospitalLinkStepText extends StatelessWidget {
  const HospitalLinkStepText({
    super.key,
    required this.departmentSelected,
  });

  final bool departmentSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '医院',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: COLOR_PRIMARY,
            fontWeight: FontWeight.w500,
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.w),
          child: Text(
            '>',
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: COLOR_B3B3B3,
            ),
          ),
        ),
        Text(
          '科室',
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: departmentSelected ? COLOR_PRIMARY : COLOR_999999,
            fontWeight:
                departmentSelected ? FontWeight.w500 : FontWeight.normal,
          ),
        ),
      ],
    );
  }
}

class HospitalLinkListHeader extends StatelessWidget {
  const HospitalLinkListHeader({
    super.key,
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: CommonTextStyles.TEXT_SIZE_16,
        color: COLOR_242424,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

class HospitalLinkCardArrow extends StatelessWidget {
  const HospitalLinkCardArrow({super.key});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      ImageConfig.imgRightArrow,
      width: 8.w,
      height: 14.w,
    );
  }
}

class HospitalLinkEmpty extends StatelessWidget {
  const HospitalLinkEmpty({
    super.key,
    required this.text,
  });

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        text,
        style: TextStyle(
          fontSize: CommonTextStyles.TEXT_SIZE_14,
          color: COLOR_999999,
        ),
      ),
    );
  }
}

class HospitalLinkPrimaryButton extends StatelessWidget {
  const HospitalLinkPrimaryButton({
    super.key,
    required this.text,
    required this.onTap,
  });

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8.w),
      onTap: onTap,
      child: Container(
        height: 45.w,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8.w),
          gradient: CommonButtonStyles.primaryButtonGradient,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class HospitalLinkOutlineButton extends StatelessWidget {
  const HospitalLinkOutlineButton({
    super.key,
    required this.text,
    required this.onTap,
  });

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8.w),
      onTap: onTap,
      child: Container(
        height: 45.w,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8.w),
          border: Border.all(color: COLOR_PRIMARY),
          color: Colors.white,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: CommonTextStyles.TEXT_SIZE_16,
            color: COLOR_PRIMARY,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class HospitalLinkTextField extends StatelessWidget {
  const HospitalLinkTextField({
    super.key,
    required this.label,
    required this.controller,
    required this.hintText,
    this.isRequired = false,
    this.keyboardType,
    this.inputFormatters,
    this.maxLength,
    this.maxLines = 1,
    this.readOnly = false,
    this.onTap,
  });

  final String label;
  final TextEditingController controller;
  final String hintText;
  final bool isRequired;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final int maxLines;
  final bool readOnly;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_242424,
              ),
            ),
            if (isRequired) ...[
              SizedBox(width: 5.w),
              Image.asset(
                ImageConfig.imgStar,
                width: 8.w,
                height: 8.w,
              ),
            ],
          ],
        ),
        SizedBox(height: 10.w),
        Container(
          width: 320.w,
          height: 50.w,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: COLOR_F0F0F0,
            borderRadius: BorderRadius.circular(8.w),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            maxLength: maxLength,
            maxLines: maxLines,
            readOnly: readOnly,
            enableInteractiveSelection: !readOnly,
            onTap: onTap,
            textAlignVertical: TextAlignVertical.center,
            style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16,
              color: readOnly && onTap == null ? COLOR_A9A9A9 : COLOR_242424,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              isDense: true,
              counterText: '',
              hintText: hintText,
              suffixIcon: onTap == null
                  ? null
                  : Icon(
                      Icons.keyboard_arrow_down,
                      color: COLOR_A9A9A9,
                      size: 20.w,
                    ),
              hintStyle: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_16,
                color: COLOR_A9A9A9,
              ),
              contentPadding: EdgeInsets.symmetric(horizontal: 10.w),
            ),
          ),
        ),
      ],
    );
  }
}
