import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/algorithm_results_entity.dart';

AlgorithmResultsEntity $AlgorithmResultsEntityFromJson(
    Map<String, dynamic> json) {
  final AlgorithmResultsEntity algorithmResultsEntity = AlgorithmResultsEntity();
  final String? status = jsonConvert.convert<String>(json['status']);
  if (status != null) {
    algorithmResultsEntity.status = status;
  }
  final String? message = jsonConvert.convert<String>(json['message']);
  if (message != null) {
    algorithmResultsEntity.message = message;
  }
  final AlgorithmResultsData? data = jsonConvert.convert<AlgorithmResultsData>(
      json['data']);
  if (data != null) {
    algorithmResultsEntity.data = data;
  }
  return algorithmResultsEntity;
}

Map<String, dynamic> $AlgorithmResultsEntityToJson(
    AlgorithmResultsEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['status'] = entity.status;
  data['message'] = entity.message;
  data['data'] = entity.data?.toJson();
  return data;
}

extension AlgorithmResultsEntityExtension on AlgorithmResultsEntity {
  AlgorithmResultsEntity copyWith({
    String? status,
    String? message,
    AlgorithmResultsData? data,
  }) {
    return AlgorithmResultsEntity()
      ..status = status ?? this.status
      ..message = message ?? this.message
      ..data = data ?? this.data;
  }
}

AlgorithmResultsData $AlgorithmResultsDataFromJson(Map<String, dynamic> json) {
  final AlgorithmResultsData algorithmResultsData = AlgorithmResultsData();
  final List<
      AlgorithmResultsDataHistoricGlucose>? historicGlucose = (json['historicGlucose'] as List<
      dynamic>?)?.map(
          (e) =>
      jsonConvert.convert<AlgorithmResultsDataHistoricGlucose>(
          e) as AlgorithmResultsDataHistoricGlucose).toList();
  if (historicGlucose != null) {
    algorithmResultsData.historicGlucose = historicGlucose;
  }
  final AlgorithmResultsDataRealTimeGlucose? realTimeGlucose = jsonConvert
      .convert<AlgorithmResultsDataRealTimeGlucose>(json['realTimeGlucose']);
  if (realTimeGlucose != null) {
    algorithmResultsData.realTimeGlucose = realTimeGlucose;
  }
  final AlgorithmResultsDataCalibration? calibration = jsonConvert.convert<
      AlgorithmResultsDataCalibration>(json['calibration']);
  if (calibration != null) {
    algorithmResultsData.calibration = calibration;
  }
  final int? sensorTime = jsonConvert.convert<int>(json['sensorTime']);
  if (sensorTime != null) {
    algorithmResultsData.sensorTime = sensorTime;
  }
  final String? serialNumber = jsonConvert.convert<String>(
      json['serialNumber']);
  if (serialNumber != null) {
    algorithmResultsData.serialNumber = serialNumber;
  }
  final int? startTime = jsonConvert.convert<int>(json['startTime']);
  if (startTime != null) {
    algorithmResultsData.startTime = startTime;
  }
  final int? status = jsonConvert.convert<int>(json['status']);
  if (status != null) {
    algorithmResultsData.status = status;
  }
  final int? sensorType = jsonConvert.convert<int>(json['sensorType']);
  if (sensorType != null) {
    algorithmResultsData.sensorType = sensorType;
  }
  return algorithmResultsData;
}

Map<String, dynamic> $AlgorithmResultsDataToJson(AlgorithmResultsData entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['historicGlucose'] =
      entity.historicGlucose?.map((v) => v.toJson()).toList();
  data['realTimeGlucose'] = entity.realTimeGlucose?.toJson();
  data['calibration'] = entity.calibration?.toJson();
  data['sensorTime'] = entity.sensorTime;
  data['serialNumber'] = entity.serialNumber;
  data['startTime'] = entity.startTime;
  data['status'] = entity.status;
  data['sensorType'] = entity.sensorType;
  return data;
}

extension AlgorithmResultsDataExtension on AlgorithmResultsData {
  AlgorithmResultsData copyWith({
    List<AlgorithmResultsDataHistoricGlucose>? historicGlucose,
    AlgorithmResultsDataRealTimeGlucose? realTimeGlucose,
    AlgorithmResultsDataCalibration? calibration,
    int? sensorTime,
    String? serialNumber,
    int? startTime,
    int? status,
    int? sensorType,
  }) {
    return AlgorithmResultsData()
      ..historicGlucose = historicGlucose ?? this.historicGlucose
      ..realTimeGlucose = realTimeGlucose ?? this.realTimeGlucose
      ..calibration = calibration ?? this.calibration
      ..sensorTime = sensorTime ?? this.sensorTime
      ..serialNumber = serialNumber ?? this.serialNumber
      ..startTime = startTime ?? this.startTime
      ..status = status ?? this.status
      ..sensorType = sensorType ?? this.sensorType;
  }
}

AlgorithmResultsDataHistoricGlucose $AlgorithmResultsDataHistoricGlucoseFromJson(
    Map<String, dynamic> json) {
  final AlgorithmResultsDataHistoricGlucose algorithmResultsDataHistoricGlucose = AlgorithmResultsDataHistoricGlucose();
  final int? id = jsonConvert.convert<int>(json['id']);
  if (id != null) {
    algorithmResultsDataHistoricGlucose.id = id;
  }
  final double? value = jsonConvert.convert<double>(json['value']);
  if (value != null) {
    algorithmResultsDataHistoricGlucose.value = value;
  }
  final int? originalValue = jsonConvert.convert<int>(json['originalValue']);
  if (originalValue != null) {
    algorithmResultsDataHistoricGlucose.originalValue = originalValue;
  }
  final String? measureTime = jsonConvert.convert<String>(json['measureTime']);
  if (measureTime != null) {
    algorithmResultsDataHistoricGlucose.measureTime = measureTime;
  }
  return algorithmResultsDataHistoricGlucose;
}

Map<String, dynamic> $AlgorithmResultsDataHistoricGlucoseToJson(
    AlgorithmResultsDataHistoricGlucose entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['value'] = entity.value;
  data['originalValue'] = entity.originalValue;
  data['measureTime'] = entity.measureTime;
  return data;
}

extension AlgorithmResultsDataHistoricGlucoseExtension on AlgorithmResultsDataHistoricGlucose {
  AlgorithmResultsDataHistoricGlucose copyWith({
    int? id,
    double? value,
    int? originalValue,
    String? measureTime,
  }) {
    return AlgorithmResultsDataHistoricGlucose()
      ..id = id ?? this.id
      ..value = value ?? this.value
      ..originalValue = originalValue ?? this.originalValue
      ..measureTime = measureTime ?? this.measureTime;
  }
}

AlgorithmResultsDataRealTimeGlucose $AlgorithmResultsDataRealTimeGlucoseFromJson(
    Map<String, dynamic> json) {
  final AlgorithmResultsDataRealTimeGlucose algorithmResultsDataRealTimeGlucose = AlgorithmResultsDataRealTimeGlucose();
  final int? id = jsonConvert.convert<int>(json['id']);
  if (id != null) {
    algorithmResultsDataRealTimeGlucose.id = id;
  }
  final double? value = jsonConvert.convert<double>(json['value']);
  if (value != null) {
    algorithmResultsDataRealTimeGlucose.value = value;
  }
  return algorithmResultsDataRealTimeGlucose;
}

Map<String, dynamic> $AlgorithmResultsDataRealTimeGlucoseToJson(
    AlgorithmResultsDataRealTimeGlucose entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['value'] = entity.value;
  return data;
}

extension AlgorithmResultsDataRealTimeGlucoseExtension on AlgorithmResultsDataRealTimeGlucose {
  AlgorithmResultsDataRealTimeGlucose copyWith({
    int? id,
    double? value,
  }) {
    return AlgorithmResultsDataRealTimeGlucose()
      ..id = id ?? this.id
      ..value = value ?? this.value;
  }
}

AlgorithmResultsDataCalibration $AlgorithmResultsDataCalibrationFromJson(
    Map<String, dynamic> json) {
  final AlgorithmResultsDataCalibration algorithmResultsDataCalibration = AlgorithmResultsDataCalibration();
  final int? i1 = jsonConvert.convert<int>(json['i1']);
  if (i1 != null) {
    algorithmResultsDataCalibration.i1 = i1;
  }
  final int? i2 = jsonConvert.convert<int>(json['i2']);
  if (i2 != null) {
    algorithmResultsDataCalibration.i2 = i2;
  }
  final int? i3 = jsonConvert.convert<int>(json['i3']);
  if (i3 != null) {
    algorithmResultsDataCalibration.i3 = i3;
  }
  final int? i4 = jsonConvert.convert<int>(json['i4']);
  if (i4 != null) {
    algorithmResultsDataCalibration.i4 = i4;
  }
  final int? i5 = jsonConvert.convert<int>(json['i5']);
  if (i5 != null) {
    algorithmResultsDataCalibration.i5 = i5;
  }
  final int? i6 = jsonConvert.convert<int>(json['i6']);
  if (i6 != null) {
    algorithmResultsDataCalibration.i6 = i6;
  }
  return algorithmResultsDataCalibration;
}

Map<String, dynamic> $AlgorithmResultsDataCalibrationToJson(
    AlgorithmResultsDataCalibration entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['i1'] = entity.i1;
  data['i2'] = entity.i2;
  data['i3'] = entity.i3;
  data['i4'] = entity.i4;
  data['i5'] = entity.i5;
  data['i6'] = entity.i6;
  return data;
}

extension AlgorithmResultsDataCalibrationExtension on AlgorithmResultsDataCalibration {
  AlgorithmResultsDataCalibration copyWith({
    int? i1,
    int? i2,
    int? i3,
    int? i4,
    int? i5,
    int? i6,
  }) {
    return AlgorithmResultsDataCalibration()
      ..i1 = i1 ?? this.i1
      ..i2 = i2 ?? this.i2
      ..i3 = i3 ?? this.i3
      ..i4 = i4 ?? this.i4
      ..i5 = i5 ?? this.i5
      ..i6 = i6 ?? this.i6;
  }
}