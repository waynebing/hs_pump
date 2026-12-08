import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/patient_entity.dart';

PatientEntity $PatientEntityFromJson(Map<String, dynamic> json) {
  final PatientEntity patientEntity = PatientEntity();
  final String? patientName = jsonConvert.convert<String>(json['patientName']);
  if (patientName != null) {
    patientEntity.patientName = patientName;
  }
  final String? mobile = jsonConvert.convert<String>(json['mobile']);
  if (mobile != null) {
    patientEntity.mobile = mobile;
  }
  final String? sex = jsonConvert.convert<String>(json['sex']);
  if (sex != null) {
    patientEntity.sex = sex;
  }
  final String? birth = jsonConvert.convert<String>(json['birth']);
  if (birth != null) {
    patientEntity.birth = birth;
  }
  final int? diabetesType = jsonConvert.convert<int>(json['diabetesType']);
  if (diabetesType != null) {
    patientEntity.diabetesType = diabetesType;
  }
  final String? ecareAvatar = jsonConvert.convert<String>(json['ecareAvatar']);
  if (ecareAvatar != null) {
    patientEntity.ecareAvatar = ecareAvatar;
  }
  final PatientPumpStudyInfo? pumpStudyInfo = jsonConvert.convert<
      PatientPumpStudyInfo>(json['pumpStudyInfo']);
  if (pumpStudyInfo != null) {
    patientEntity.pumpStudyInfo = pumpStudyInfo;
  }
  final AnalyzerStudyInfo? analyzerStudyInfo = jsonConvert.convert<
      AnalyzerStudyInfo>(json['analyzerStudyInfo']);
  if (analyzerStudyInfo != null) {
    patientEntity.analyzerStudyInfo = analyzerStudyInfo;
  }
  final CgmStudyInfo? cgmStudyInfo = jsonConvert.convert<CgmStudyInfo>(
      json['cgmStudyInfo']);
  if (cgmStudyInfo != null) {
    patientEntity.cgmStudyInfo = cgmStudyInfo;
  }
  final InnerHospitalInfo? innerHospitalInfo = jsonConvert.convert<
      InnerHospitalInfo>(json['innerHospitalInfo']);
  if (innerHospitalInfo != null) {
    patientEntity.innerHospitalInfo = innerHospitalInfo;
  }
  return patientEntity;
}

Map<String, dynamic> $PatientEntityToJson(PatientEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['patientName'] = entity.patientName;
  data['mobile'] = entity.mobile;
  data['sex'] = entity.sex;
  data['birth'] = entity.birth;
  data['diabetesType'] = entity.diabetesType;
  data['ecareAvatar'] = entity.ecareAvatar;
  data['pumpStudyInfo'] = entity.pumpStudyInfo?.toJson();
  data['analyzerStudyInfo'] = entity.analyzerStudyInfo?.toJson();
  data['cgmStudyInfo'] = entity.cgmStudyInfo?.toJson();
  data['innerHospitalInfo'] = entity.innerHospitalInfo?.toJson();
  return data;
}

extension PatientEntityExtension on PatientEntity {
  PatientEntity copyWith({
    String? patientName,
    String? mobile,
    String? sex,
    String? birth,
    int? diabetesType,
    String? ecareAvatar,
    PatientPumpStudyInfo? pumpStudyInfo,
    AnalyzerStudyInfo? analyzerStudyInfo,
    CgmStudyInfo? cgmStudyInfo,
    InnerHospitalInfo? innerHospitalInfo,
  }) {
    return PatientEntity()
      ..patientName = patientName ?? this.patientName
      ..mobile = mobile ?? this.mobile
      ..sex = sex ?? this.sex
      ..birth = birth ?? this.birth
      ..diabetesType = diabetesType ?? this.diabetesType
      ..ecareAvatar = ecareAvatar ?? this.ecareAvatar
      ..pumpStudyInfo = pumpStudyInfo ?? this.pumpStudyInfo
      ..analyzerStudyInfo = analyzerStudyInfo ?? this.analyzerStudyInfo
      ..cgmStudyInfo = cgmStudyInfo ?? this.cgmStudyInfo
      ..innerHospitalInfo = innerHospitalInfo ?? this.innerHospitalInfo;
  }
}

PatientPumpStudyInfo $PatientPumpStudyInfoFromJson(Map<String, dynamic> json) {
  final PatientPumpStudyInfo patientPumpStudyInfo = PatientPumpStudyInfo();
  final String? pumpSn = jsonConvert.convert<String>(json['pumpSn']);
  if (pumpSn != null) {
    patientPumpStudyInfo.pumpSn = pumpSn;
  }
  final String? studyStartTime = jsonConvert.convert<String>(
      json['studyStartTime']);
  if (studyStartTime != null) {
    patientPumpStudyInfo.studyStartTime = studyStartTime;
  }
  final String? pumpMac = jsonConvert.convert<String>(json['pumpMac']);
  if (pumpMac != null) {
    patientPumpStudyInfo.pumpMac = pumpMac;
  }
  final String? btUniqueCode = jsonConvert.convert<String>(
      json['btUniqueCode']);
  if (btUniqueCode != null) {
    patientPumpStudyInfo.btUniqueCode = btUniqueCode;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    patientPumpStudyInfo.equipmentType = equipmentType;
  }
  final String? extralInfo = jsonConvert.convert<String>(json['extralInfo']);
  if (extralInfo != null) {
    patientPumpStudyInfo.extralInfo = extralInfo;
  }
  return patientPumpStudyInfo;
}

Map<String, dynamic> $PatientPumpStudyInfoToJson(PatientPumpStudyInfo entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['pumpSn'] = entity.pumpSn;
  data['studyStartTime'] = entity.studyStartTime;
  data['pumpMac'] = entity.pumpMac;
  data['btUniqueCode'] = entity.btUniqueCode;
  data['equipmentType'] = entity.equipmentType;
  data['extralInfo'] = entity.extralInfo;
  return data;
}

extension PatientPumpStudyInfoExtension on PatientPumpStudyInfo {
  PatientPumpStudyInfo copyWith({
    String? pumpSn,
    String? studyStartTime,
    String? pumpMac,
    String? btUniqueCode,
    String? equipmentType,
    String? extralInfo,
  }) {
    return PatientPumpStudyInfo()
      ..pumpSn = pumpSn ?? this.pumpSn
      ..studyStartTime = studyStartTime ?? this.studyStartTime
      ..pumpMac = pumpMac ?? this.pumpMac
      ..btUniqueCode = btUniqueCode ?? this.btUniqueCode
      ..equipmentType = equipmentType ?? this.equipmentType
      ..extralInfo = extralInfo ?? this.extralInfo;
  }
}

AnalyzerStudyInfo $AnalyzerStudyInfoFromJson(Map<String, dynamic> json) {
  final AnalyzerStudyInfo analyzerStudyInfo = AnalyzerStudyInfo();
  final String? analyzerSn = jsonConvert.convert<String>(json['analyzerSn']);
  if (analyzerSn != null) {
    analyzerStudyInfo.analyzerSn = analyzerSn;
  }
  final String? studyStartTime = jsonConvert.convert<String>(
      json['studyStartTime']);
  if (studyStartTime != null) {
    analyzerStudyInfo.studyStartTime = studyStartTime;
  }
  final String? analyzerMac = jsonConvert.convert<String>(json['analyzerMac']);
  if (analyzerMac != null) {
    analyzerStudyInfo.analyzerMac = analyzerMac;
  }
  final String? btUniqueCode = jsonConvert.convert<String>(
      json['btUniqueCode']);
  if (btUniqueCode != null) {
    analyzerStudyInfo.btUniqueCode = btUniqueCode;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    analyzerStudyInfo.equipmentType = equipmentType;
  }
  return analyzerStudyInfo;
}

Map<String, dynamic> $AnalyzerStudyInfoToJson(AnalyzerStudyInfo entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['analyzerSn'] = entity.analyzerSn;
  data['studyStartTime'] = entity.studyStartTime;
  data['analyzerMac'] = entity.analyzerMac;
  data['btUniqueCode'] = entity.btUniqueCode;
  data['equipmentType'] = entity.equipmentType;
  return data;
}

extension AnalyzerStudyInfoExtension on AnalyzerStudyInfo {
  AnalyzerStudyInfo copyWith({
    String? analyzerSn,
    String? studyStartTime,
    String? analyzerMac,
    String? btUniqueCode,
    String? equipmentType,
  }) {
    return AnalyzerStudyInfo()
      ..analyzerSn = analyzerSn ?? this.analyzerSn
      ..studyStartTime = studyStartTime ?? this.studyStartTime
      ..analyzerMac = analyzerMac ?? this.analyzerMac
      ..btUniqueCode = btUniqueCode ?? this.btUniqueCode
      ..equipmentType = equipmentType ?? this.equipmentType;
  }
}

CgmStudyInfo $CgmStudyInfoFromJson(Map<String, dynamic> json) {
  final CgmStudyInfo cgmStudyInfo = CgmStudyInfo();
  final String? cgmSn = jsonConvert.convert<String>(json['cgmSn']);
  if (cgmSn != null) {
    cgmStudyInfo.cgmSn = cgmSn;
  }
  final String? cgmMac = jsonConvert.convert<String>(json['cgmMac']);
  if (cgmMac != null) {
    cgmStudyInfo.cgmMac = cgmMac;
  }
  final String? nfcLongKey = jsonConvert.convert<String>(json['nfcLongKey']);
  if (nfcLongKey != null) {
    cgmStudyInfo.nfcLongKey = nfcLongKey;
  }
  final String? nfcTagId = jsonConvert.convert<String>(json['nfcTagId']);
  if (nfcTagId != null) {
    cgmStudyInfo.nfcTagId = nfcTagId;
  }
  final String? calibration = jsonConvert.convert<String>(json['calibration']);
  if (calibration != null) {
    cgmStudyInfo.calibration = calibration;
  }
  final String? btUniqueCode = jsonConvert.convert<String>(
      json['btUniqueCode']);
  if (btUniqueCode != null) {
    cgmStudyInfo.btUniqueCode = btUniqueCode;
  }
  final String? studyStartTime = jsonConvert.convert<String>(
      json['studyStartTime']);
  if (studyStartTime != null) {
    cgmStudyInfo.studyStartTime = studyStartTime;
  }
  final String? studyEndTime = jsonConvert.convert<String>(
      json['studyEndTime']);
  if (studyEndTime != null) {
    cgmStudyInfo.studyEndTime = studyEndTime;
  }
  final String? equipmentType = jsonConvert.convert<String>(
      json['equipmentType']);
  if (equipmentType != null) {
    cgmStudyInfo.equipmentType = equipmentType;
  }
  return cgmStudyInfo;
}

Map<String, dynamic> $CgmStudyInfoToJson(CgmStudyInfo entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['cgmSn'] = entity.cgmSn;
  data['cgmMac'] = entity.cgmMac;
  data['nfcLongKey'] = entity.nfcLongKey;
  data['nfcTagId'] = entity.nfcTagId;
  data['calibration'] = entity.calibration;
  data['btUniqueCode'] = entity.btUniqueCode;
  data['studyStartTime'] = entity.studyStartTime;
  data['studyEndTime'] = entity.studyEndTime;
  data['equipmentType'] = entity.equipmentType;
  return data;
}

extension CgmStudyInfoExtension on CgmStudyInfo {
  CgmStudyInfo copyWith({
    String? cgmSn,
    String? cgmMac,
    String? nfcLongKey,
    String? nfcTagId,
    String? calibration,
    String? btUniqueCode,
    String? studyStartTime,
    String? studyEndTime,
    String? equipmentType,
  }) {
    return CgmStudyInfo()
      ..cgmSn = cgmSn ?? this.cgmSn
      ..cgmMac = cgmMac ?? this.cgmMac
      ..nfcLongKey = nfcLongKey ?? this.nfcLongKey
      ..nfcTagId = nfcTagId ?? this.nfcTagId
      ..calibration = calibration ?? this.calibration
      ..btUniqueCode = btUniqueCode ?? this.btUniqueCode
      ..studyStartTime = studyStartTime ?? this.studyStartTime
      ..studyEndTime = studyEndTime ?? this.studyEndTime
      ..equipmentType = equipmentType ?? this.equipmentType;
  }
}

InnerHospitalInfo $InnerHospitalInfoFromJson(Map<String, dynamic> json) {
  final InnerHospitalInfo innerHospitalInfo = InnerHospitalInfo();
  final String? innerBedNum = jsonConvert.convert<String>(json['innerBedNum']);
  if (innerBedNum != null) {
    innerHospitalInfo.innerBedNum = innerBedNum;
  }
  final String? innerIdentificationCode = jsonConvert.convert<String>(
      json['innerIdentificationCode']);
  if (innerIdentificationCode != null) {
    innerHospitalInfo.innerIdentificationCode = innerIdentificationCode;
  }
  final int? innerDeptId = jsonConvert.convert<int>(json['innerDeptId']);
  if (innerDeptId != null) {
    innerHospitalInfo.innerDeptId = innerDeptId;
  }
  final String? innerDeptName = jsonConvert.convert<String>(
      json['innerDeptName']);
  if (innerDeptName != null) {
    innerHospitalInfo.innerDeptName = innerDeptName;
  }
  final int? innerHospitalId = jsonConvert.convert<int>(
      json['innerHospitalId']);
  if (innerHospitalId != null) {
    innerHospitalInfo.innerHospitalId = innerHospitalId;
  }
  final String? innerHospitalName = jsonConvert.convert<String>(
      json['innerHospitalName']);
  if (innerHospitalName != null) {
    innerHospitalInfo.innerHospitalName = innerHospitalName;
  }
  final int? innerDoctorId = jsonConvert.convert<int>(json['innerDoctorId']);
  if (innerDoctorId != null) {
    innerHospitalInfo.innerDoctorId = innerDoctorId;
  }
  final String? innerDoctorName = jsonConvert.convert<String>(
      json['innerDoctorName']);
  if (innerDoctorName != null) {
    innerHospitalInfo.innerDoctorName = innerDoctorName;
  }
  final int? innerDeptType = jsonConvert.convert<int>(json['innerDeptType']);
  if (innerDeptType != null) {
    innerHospitalInfo.innerDeptType = innerDeptType;
  }
  return innerHospitalInfo;
}

Map<String, dynamic> $InnerHospitalInfoToJson(InnerHospitalInfo entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['innerBedNum'] = entity.innerBedNum;
  data['innerIdentificationCode'] = entity.innerIdentificationCode;
  data['innerDeptId'] = entity.innerDeptId;
  data['innerDeptName'] = entity.innerDeptName;
  data['innerHospitalId'] = entity.innerHospitalId;
  data['innerHospitalName'] = entity.innerHospitalName;
  data['innerDoctorId'] = entity.innerDoctorId;
  data['innerDoctorName'] = entity.innerDoctorName;
  data['innerDeptType'] = entity.innerDeptType;
  return data;
}

extension InnerHospitalInfoExtension on InnerHospitalInfo {
  InnerHospitalInfo copyWith({
    String? innerBedNum,
    String? innerIdentificationCode,
    int? innerDeptId,
    String? innerDeptName,
    int? innerHospitalId,
    String? innerHospitalName,
    int? innerDoctorId,
    String? innerDoctorName,
    int? innerDeptType,
  }) {
    return InnerHospitalInfo()
      ..innerBedNum = innerBedNum ?? this.innerBedNum
      ..innerIdentificationCode = innerIdentificationCode ??
          this.innerIdentificationCode
      ..innerDeptId = innerDeptId ?? this.innerDeptId
      ..innerDeptName = innerDeptName ?? this.innerDeptName
      ..innerHospitalId = innerHospitalId ?? this.innerHospitalId
      ..innerHospitalName = innerHospitalName ?? this.innerHospitalName
      ..innerDoctorId = innerDoctorId ?? this.innerDoctorId
      ..innerDoctorName = innerDoctorName ?? this.innerDoctorName
      ..innerDeptType = innerDeptType ?? this.innerDeptType;
  }
}