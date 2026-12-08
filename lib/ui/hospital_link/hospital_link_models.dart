class HospitalLinkHospital {
  const HospitalLinkHospital({
    required this.id,
    required this.name,
    required this.node,
  });

  final String id;
  final String name;
  final InHospitalDeptNode node;
}

class HospitalLinkDepartment {
  const HospitalLinkDepartment({
    required this.id,
    required this.hospitalId,
    required this.name,
    required this.node,
  });

  final String id;
  final String hospitalId;
  final String name;
  final InHospitalDeptNode node;
}

class HospitalLinkFormData {
  const HospitalLinkFormData({
    required this.hospital,
    required this.department,
    required this.mobile,
    this.name = '',
    this.gender = '',
    this.age = '',
    this.bedNo = '',
    this.inpatientNo = '',
  });

  final HospitalLinkHospital hospital;
  final HospitalLinkDepartment department;
  final String mobile;
  final String name;
  final String gender;
  final String age;
  final String bedNo;
  final String inpatientNo;
}

class InHospitalDeptNode {
  const InHospitalDeptNode({
    required this.id,
    required this.parentId,
    required this.name,
    required this.level,
    this.title = '',
    this.outComCode = '',
    this.departmentType,
  });

  final String id;
  final String parentId;
  final String name;
  final int level;
  final String title;
  final String outComCode;
  final int? departmentType;

  factory InHospitalDeptNode.fromJson(Map<String, dynamic> json) {
    return InHospitalDeptNode(
      id: '${json['id'] ?? ''}',
      parentId: '${json['pId'] ?? ''}',
      name: '${json['name'] ?? ''}'.trim(),
      title: '${json['title'] ?? ''}'.trim(),
      level: _parseInt(json['level']),
      outComCode: '${json['outComCode'] ?? ''}'.trim(),
      departmentType: _parseNullableInt(json['departmentType']),
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    return int.tryParse('$value') ?? 0;
  }

  static int? _parseNullableInt(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is int) {
      return value;
    }
    return int.tryParse('$value');
  }
}
