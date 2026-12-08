/// 已绑定医院信息展示数据。
/// 展示医院/科室，医生有值才显示第三行。
class HospitalLinkBoundInfo {
  const HospitalLinkBoundInfo({
    this.hospitalName = '',
    this.departmentName = '',
    this.doctorName = '',
  });

  final String hospitalName;
  final String departmentName;
  final String doctorName;

  bool get isBound =>
      hospitalName.trim().isNotEmpty || departmentName.trim().isNotEmpty;

  List<HospitalLinkBoundItem> get visibleItems {
    final items = <HospitalLinkBoundItem>[
      HospitalLinkBoundItem(label: '医院', value: hospitalName),
      HospitalLinkBoundItem(label: '科室', value: departmentName),
      HospitalLinkBoundItem(label: '医生', value: doctorName),
    ];
    return items.where((item) => item.value.trim().isNotEmpty).toList();
  }
}

class HospitalLinkBoundItem {
  const HospitalLinkBoundItem({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;
}

class HospitalLinkBoundState {
  HospitalLinkBoundInfo? info;

  List<HospitalLinkBoundItem> get visibleItems =>
      info?.visibleItems ?? const <HospitalLinkBoundItem>[];
}
