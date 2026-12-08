import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/algorithm_results_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/algorithm_results_entity.g.dart';

@JsonSerializable()
class AlgorithmResultsEntity {
	String? status;
	String? message;
	AlgorithmResultsData? data;

	AlgorithmResultsEntity();

	factory AlgorithmResultsEntity.fromJson(Map<String, dynamic> json) => $AlgorithmResultsEntityFromJson(json);

	Map<String, dynamic> toJson() => $AlgorithmResultsEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AlgorithmResultsData {
	List<AlgorithmResultsDataHistoricGlucose>? historicGlucose;
	AlgorithmResultsDataRealTimeGlucose? realTimeGlucose;
	AlgorithmResultsDataCalibration? calibration;
	int? sensorTime;
	String? serialNumber;
	int? startTime;
	int? status;
	int? sensorType;

	AlgorithmResultsData();

	factory AlgorithmResultsData.fromJson(Map<String, dynamic> json) => $AlgorithmResultsDataFromJson(json);

	Map<String, dynamic> toJson() => $AlgorithmResultsDataToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AlgorithmResultsDataHistoricGlucose {
	int? id;
	double? value;
	int? originalValue;
	String? measureTime;

	AlgorithmResultsDataHistoricGlucose();

	factory AlgorithmResultsDataHistoricGlucose.fromJson(Map<String, dynamic> json) => $AlgorithmResultsDataHistoricGlucoseFromJson(json);

	Map<String, dynamic> toJson() => $AlgorithmResultsDataHistoricGlucoseToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AlgorithmResultsDataRealTimeGlucose {
	int? id;
	double? value;

	AlgorithmResultsDataRealTimeGlucose();

	factory AlgorithmResultsDataRealTimeGlucose.fromJson(Map<String, dynamic> json) => $AlgorithmResultsDataRealTimeGlucoseFromJson(json);

	Map<String, dynamic> toJson() => $AlgorithmResultsDataRealTimeGlucoseToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AlgorithmResultsDataCalibration {
	int? i1;
	int? i2;
	int? i3;
	int? i4;
	int? i5;
	int? i6;

	AlgorithmResultsDataCalibration();

	factory AlgorithmResultsDataCalibration.fromJson(Map<String, dynamic> json) => $AlgorithmResultsDataCalibrationFromJson(json);

	Map<String, dynamic> toJson() => $AlgorithmResultsDataCalibrationToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}