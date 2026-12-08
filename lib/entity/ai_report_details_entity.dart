import 'package:ecare_health_flutter/generated/json/base/json_field.dart';
import 'package:ecare_health_flutter/generated/json/ai_report_details_entity.g.dart';
import 'dart:convert';
export 'package:ecare_health_flutter/generated/json/ai_report_details_entity.g.dart';

@JsonSerializable()
class AiReportDetailsEntity {
	String? id;
	String? periodType;
	String? periodStart;
	String? periodEnd;
	String? title;
	String? summary;
	AiReportDetailsContent? content;
	int? score;
	String? createTime;

	AiReportDetailsEntity();

	factory AiReportDetailsEntity.fromJson(Map<String, dynamic> json) => $AiReportDetailsEntityFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsEntityToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContent {
	@JSONField(name: "user_id")
	String? userId;
	@JSONField(name: "report_date")
	String? reportDate;
	AiReportDetailsContentMetrics? metrics;
	@JSONField(name: "daily_stats")
	List<AiReportDetailsContentDailyStats>? dailyStats;
	@JSONField(name: "segment_stats")
	AiReportDetailsContentSegmentStats? segmentStats;
	List<AiReportDetailsContentRisks>? risks;
	@JSONField(name: "date_range")
	AiReportDetailsContentDateRange? dateRange;
	String? summary;
	@JSONField(name: "diet_advice")
	String? dietAdvice;
	@JSONField(name: "exercise_plan")
	String? exercisePlan;
	@JSONField(name: "followup_reminder")
	String? followupReminder;
	@JSONField(name: "pattern_recognition")
	List<AiReportDetailsContentRecognition>? patternRecognition;

	AiReportDetailsContent();

	factory AiReportDetailsContent.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentMetrics {
	int? count;
	double? mean;
	@JSONField(name: "mean_status")
	String? meanStatus;
	double? stdev;
	double? cv;
	@JSONField(name: "cv_status")
	String? cvStatus;
	double? gmi;
	@JSONField(name: "gmi_status")
	String? gmiStatus;
	double? max;
	double? min;
	double? tir;
	@JSONField(name: "tir_status")
	String? tirStatus;
	double? tar;
	@JSONField(name: "tar_status")
	String? tarStatus;
	@JSONField(name: "tar_l2")
	double? tarL2;
	double? tbr;
	@JSONField(name: "tbr_status")
	String? tbrStatus;
	@JSONField(name: "tbr_l2")
	double? tbrL2;
	@JSONField(name: "is_abnormal")
	bool? isAbnormal;

	AiReportDetailsContentMetrics();

	factory AiReportDetailsContentMetrics.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentMetricsFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentMetricsToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentDailyStats {
	String? date; //日期 YYYY-MM-DD
	double? mean; //当日平均血糖
	double? max; //当日最高值
	double? min; //当日最低值
	double? tir; //当日tir
	double? q1; //下四分位数
	double? median; //中分位数
	double? q3; //上四分位数

	AiReportDetailsContentDailyStats();

	factory AiReportDetailsContentDailyStats.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentDailyStatsFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentDailyStatsToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentSegmentStats {
	AiReportDetailsContentSegmentStatsDinner? dinner;
	AiReportDetailsContentSegmentStatsAfternoon? afternoon;
	AiReportDetailsContentSegmentStatsLunch? lunch;
	AiReportDetailsContentSegmentStatsEvening? evening;
	AiReportDetailsContentSegmentStatsBreakfast? breakfast;

	AiReportDetailsContentSegmentStats();

	factory AiReportDetailsContentSegmentStats.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentSegmentStatsFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentSegmentStatsToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentSegmentStatsDinner {
	int? count;
	double? mean;
	double? stdev;
	double? cv;
	double? gmi;
	double? max;
	int? min;
	double? tir;
	double? tar;
	@JSONField(name: "tar_l2")
	double? tarL2;
	double? tbr;
	@JSONField(name: "tbr_l2")
	int? tbrL2;
	String? label;

	AiReportDetailsContentSegmentStatsDinner();

	factory AiReportDetailsContentSegmentStatsDinner.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentSegmentStatsDinnerFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentSegmentStatsDinnerToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentSegmentStatsAfternoon {
	int? count;
	double? mean;
	double? stdev;
	double? cv;
	double? gmi;
	int? max;
	double? min;
	double? tir;
	double? tar;
	@JSONField(name: "tar_l2")
	double? tarL2;
	double? tbr;
	@JSONField(name: "tbr_l2")
	int? tbrL2;
	String? label;

	AiReportDetailsContentSegmentStatsAfternoon();

	factory AiReportDetailsContentSegmentStatsAfternoon.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentSegmentStatsAfternoonFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentSegmentStatsAfternoonToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentSegmentStatsLunch {
	int? count;
	double? mean;
	double? stdev;
	double? cv;
	double? gmi;
	double? max;
	int? min;
	double? tir;
	double? tar;
	@JSONField(name: "tar_l2")
	double? tarL2;
	double? tbr;
	@JSONField(name: "tbr_l2")
	int? tbrL2;
	String? label;

	AiReportDetailsContentSegmentStatsLunch();

	factory AiReportDetailsContentSegmentStatsLunch.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentSegmentStatsLunchFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentSegmentStatsLunchToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentSegmentStatsEvening {
	int? count;
	double? mean;
	double? stdev;
	double? cv;
	double? gmi;
	double? max;
	double? min;
	double? tir;
	double? tar;
	@JSONField(name: "tar_l2")
	double? tarL2;
	double? tbr;
	@JSONField(name: "tbr_l2")
	int? tbrL2;
	String? label;

	AiReportDetailsContentSegmentStatsEvening();

	factory AiReportDetailsContentSegmentStatsEvening.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentSegmentStatsEveningFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentSegmentStatsEveningToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentSegmentStatsBreakfast {
	int? count;
	double? mean;
	double? stdev;
	double? cv;
	double? gmi;
	int? max;
	int? min;
	double? tir;
	double? tar;
	@JSONField(name: "tar_l2")
	double? tarL2;
	double? tbr;
	@JSONField(name: "tbr_l2")
	int? tbrL2;
	String? label;

	AiReportDetailsContentSegmentStatsBreakfast();

	factory AiReportDetailsContentSegmentStatsBreakfast.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentSegmentStatsBreakfastFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentSegmentStatsBreakfastToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentRisks {
	String? code;
	String? level;
	String? name;
	String? basis;
	@JSONField(name: "medical_explanation")
	String? medicalExplanation;
	String? advice;

	AiReportDetailsContentRisks();

	factory AiReportDetailsContentRisks.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentRisksFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentRisksToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentDateRange {
	String? start;
	String? end;

	AiReportDetailsContentDateRange();

	factory AiReportDetailsContentDateRange.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentDateRangeFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentDateRangeToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}

@JsonSerializable()
class AiReportDetailsContentRecognition {
	String? type;
	@JSONField(name: "frequency_days")
	int? frequencyDays;
	@JSONField(name: "total_days")
	int? totalDays;
	String? metric;

	AiReportDetailsContentRecognition();

	factory AiReportDetailsContentRecognition.fromJson(Map<String, dynamic> json) => $AiReportDetailsContentRecognitionFromJson(json);

	Map<String, dynamic> toJson() => $AiReportDetailsContentRecognitionToJson(this);

	@override
	String toString() {
		return jsonEncode(this);
	}
}