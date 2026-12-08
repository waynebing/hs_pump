import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/ai_report_details_entity.dart';

AiReportDetailsEntity $AiReportDetailsEntityFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsEntity aiReportDetailsEntity = AiReportDetailsEntity();
  final String? id = jsonConvert.convert<String>(json['id']);
  if (id != null) {
    aiReportDetailsEntity.id = id;
  }
  final String? periodType = jsonConvert.convert<String>(json['periodType']);
  if (periodType != null) {
    aiReportDetailsEntity.periodType = periodType;
  }
  final String? periodStart = jsonConvert.convert<String>(json['periodStart']);
  if (periodStart != null) {
    aiReportDetailsEntity.periodStart = periodStart;
  }
  final String? periodEnd = jsonConvert.convert<String>(json['periodEnd']);
  if (periodEnd != null) {
    aiReportDetailsEntity.periodEnd = periodEnd;
  }
  final String? title = jsonConvert.convert<String>(json['title']);
  if (title != null) {
    aiReportDetailsEntity.title = title;
  }
  final String? summary = jsonConvert.convert<String>(json['summary']);
  if (summary != null) {
    aiReportDetailsEntity.summary = summary;
  }
  final AiReportDetailsContent? content = jsonConvert.convert<
      AiReportDetailsContent>(json['content']);
  if (content != null) {
    aiReportDetailsEntity.content = content;
  }
  final int? score = jsonConvert.convert<int>(json['score']);
  if (score != null) {
    aiReportDetailsEntity.score = score;
  }
  final String? createTime = jsonConvert.convert<String>(json['createTime']);
  if (createTime != null) {
    aiReportDetailsEntity.createTime = createTime;
  }
  return aiReportDetailsEntity;
}

Map<String, dynamic> $AiReportDetailsEntityToJson(
    AiReportDetailsEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['id'] = entity.id;
  data['periodType'] = entity.periodType;
  data['periodStart'] = entity.periodStart;
  data['periodEnd'] = entity.periodEnd;
  data['title'] = entity.title;
  data['summary'] = entity.summary;
  data['content'] = entity.content?.toJson();
  data['score'] = entity.score;
  data['createTime'] = entity.createTime;
  return data;
}

extension AiReportDetailsEntityExtension on AiReportDetailsEntity {
  AiReportDetailsEntity copyWith({
    String? id,
    String? periodType,
    String? periodStart,
    String? periodEnd,
    String? title,
    String? summary,
    AiReportDetailsContent? content,
    int? score,
    String? createTime,
  }) {
    return AiReportDetailsEntity()
      ..id = id ?? this.id
      ..periodType = periodType ?? this.periodType
      ..periodStart = periodStart ?? this.periodStart
      ..periodEnd = periodEnd ?? this.periodEnd
      ..title = title ?? this.title
      ..summary = summary ?? this.summary
      ..content = content ?? this.content
      ..score = score ?? this.score
      ..createTime = createTime ?? this.createTime;
  }
}

AiReportDetailsContent $AiReportDetailsContentFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContent aiReportDetailsContent = AiReportDetailsContent();
  final String? userId = jsonConvert.convert<String>(json['user_id']);
  if (userId != null) {
    aiReportDetailsContent.userId = userId;
  }
  final String? reportDate = jsonConvert.convert<String>(json['report_date']);
  if (reportDate != null) {
    aiReportDetailsContent.reportDate = reportDate;
  }
  final AiReportDetailsContentMetrics? metrics = jsonConvert.convert<
      AiReportDetailsContentMetrics>(json['metrics']);
  if (metrics != null) {
    aiReportDetailsContent.metrics = metrics;
  }
  final List<
      AiReportDetailsContentDailyStats>? dailyStats = (json['daily_stats'] as List<
      dynamic>?)?.map(
          (e) =>
      jsonConvert.convert<AiReportDetailsContentDailyStats>(
          e) as AiReportDetailsContentDailyStats).toList();
  if (dailyStats != null) {
    aiReportDetailsContent.dailyStats = dailyStats;
  }
  final AiReportDetailsContentSegmentStats? segmentStats = jsonConvert.convert<
      AiReportDetailsContentSegmentStats>(json['segment_stats']);
  if (segmentStats != null) {
    aiReportDetailsContent.segmentStats = segmentStats;
  }
  final List<AiReportDetailsContentRisks>? risks = (json['risks'] as List<
      dynamic>?)?.map(
          (e) =>
      jsonConvert.convert<AiReportDetailsContentRisks>(
          e) as AiReportDetailsContentRisks).toList();
  if (risks != null) {
    aiReportDetailsContent.risks = risks;
  }
  final AiReportDetailsContentDateRange? dateRange = jsonConvert.convert<
      AiReportDetailsContentDateRange>(json['date_range']);
  if (dateRange != null) {
    aiReportDetailsContent.dateRange = dateRange;
  }
  final String? summary = jsonConvert.convert<String>(json['summary']);
  if (summary != null) {
    aiReportDetailsContent.summary = summary;
  }
  final String? dietAdvice = jsonConvert.convert<String>(json['diet_advice']);
  if (dietAdvice != null) {
    aiReportDetailsContent.dietAdvice = dietAdvice;
  }
  final String? exercisePlan = jsonConvert.convert<String>(
      json['exercise_plan']);
  if (exercisePlan != null) {
    aiReportDetailsContent.exercisePlan = exercisePlan;
  }
  final String? followupReminder = jsonConvert.convert<String>(
      json['followup_reminder']);
  if (followupReminder != null) {
    aiReportDetailsContent.followupReminder = followupReminder;
  }
  final List<
      AiReportDetailsContentRecognition>? patternRecognition = (json['pattern_recognition'] as List<
      dynamic>?)?.map(
          (e) =>
      jsonConvert.convert<AiReportDetailsContentRecognition>(
          e) as AiReportDetailsContentRecognition).toList();
  if (patternRecognition != null) {
    aiReportDetailsContent.patternRecognition = patternRecognition;
  }
  return aiReportDetailsContent;
}

Map<String, dynamic> $AiReportDetailsContentToJson(
    AiReportDetailsContent entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['user_id'] = entity.userId;
  data['report_date'] = entity.reportDate;
  data['metrics'] = entity.metrics?.toJson();
  data['daily_stats'] = entity.dailyStats?.map((v) => v.toJson()).toList();
  data['segment_stats'] = entity.segmentStats?.toJson();
  data['risks'] = entity.risks?.map((v) => v.toJson()).toList();
  data['date_range'] = entity.dateRange?.toJson();
  data['summary'] = entity.summary;
  data['diet_advice'] = entity.dietAdvice;
  data['exercise_plan'] = entity.exercisePlan;
  data['followup_reminder'] = entity.followupReminder;
  data['pattern_recognition'] =
      entity.patternRecognition?.map((v) => v.toJson()).toList();
  return data;
}

extension AiReportDetailsContentExtension on AiReportDetailsContent {
  AiReportDetailsContent copyWith({
    String? userId,
    String? reportDate,
    AiReportDetailsContentMetrics? metrics,
    List<AiReportDetailsContentDailyStats>? dailyStats,
    AiReportDetailsContentSegmentStats? segmentStats,
    List<AiReportDetailsContentRisks>? risks,
    AiReportDetailsContentDateRange? dateRange,
    String? summary,
    String? dietAdvice,
    String? exercisePlan,
    String? followupReminder,
    List<AiReportDetailsContentRecognition>? patternRecognition,
  }) {
    return AiReportDetailsContent()
      ..userId = userId ?? this.userId
      ..reportDate = reportDate ?? this.reportDate
      ..metrics = metrics ?? this.metrics
      ..dailyStats = dailyStats ?? this.dailyStats
      ..segmentStats = segmentStats ?? this.segmentStats
      ..risks = risks ?? this.risks
      ..dateRange = dateRange ?? this.dateRange
      ..summary = summary ?? this.summary
      ..dietAdvice = dietAdvice ?? this.dietAdvice
      ..exercisePlan = exercisePlan ?? this.exercisePlan
      ..followupReminder = followupReminder ?? this.followupReminder
      ..patternRecognition = patternRecognition ?? this.patternRecognition;
  }
}

AiReportDetailsContentMetrics $AiReportDetailsContentMetricsFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentMetrics aiReportDetailsContentMetrics = AiReportDetailsContentMetrics();
  final int? count = jsonConvert.convert<int>(json['count']);
  if (count != null) {
    aiReportDetailsContentMetrics.count = count;
  }
  final double? mean = jsonConvert.convert<double>(json['mean']);
  if (mean != null) {
    aiReportDetailsContentMetrics.mean = mean;
  }
  final String? meanStatus = jsonConvert.convert<String>(json['mean_status']);
  if (meanStatus != null) {
    aiReportDetailsContentMetrics.meanStatus = meanStatus;
  }
  final double? stdev = jsonConvert.convert<double>(json['stdev']);
  if (stdev != null) {
    aiReportDetailsContentMetrics.stdev = stdev;
  }
  final double? cv = jsonConvert.convert<double>(json['cv']);
  if (cv != null) {
    aiReportDetailsContentMetrics.cv = cv;
  }
  final String? cvStatus = jsonConvert.convert<String>(json['cv_status']);
  if (cvStatus != null) {
    aiReportDetailsContentMetrics.cvStatus = cvStatus;
  }
  final double? gmi = jsonConvert.convert<double>(json['gmi']);
  if (gmi != null) {
    aiReportDetailsContentMetrics.gmi = gmi;
  }
  final String? gmiStatus = jsonConvert.convert<String>(json['gmi_status']);
  if (gmiStatus != null) {
    aiReportDetailsContentMetrics.gmiStatus = gmiStatus;
  }
  final double? max = jsonConvert.convert<double>(json['max']);
  if (max != null) {
    aiReportDetailsContentMetrics.max = max;
  }
  final double? min = jsonConvert.convert<double>(json['min']);
  if (min != null) {
    aiReportDetailsContentMetrics.min = min;
  }
  final double? tir = jsonConvert.convert<double>(json['tir']);
  if (tir != null) {
    aiReportDetailsContentMetrics.tir = tir;
  }
  final String? tirStatus = jsonConvert.convert<String>(json['tir_status']);
  if (tirStatus != null) {
    aiReportDetailsContentMetrics.tirStatus = tirStatus;
  }
  final double? tar = jsonConvert.convert<double>(json['tar']);
  if (tar != null) {
    aiReportDetailsContentMetrics.tar = tar;
  }
  final String? tarStatus = jsonConvert.convert<String>(json['tar_status']);
  if (tarStatus != null) {
    aiReportDetailsContentMetrics.tarStatus = tarStatus;
  }
  final double? tarL2 = jsonConvert.convert<double>(json['tar_l2']);
  if (tarL2 != null) {
    aiReportDetailsContentMetrics.tarL2 = tarL2;
  }
  final double? tbr = jsonConvert.convert<double>(json['tbr']);
  if (tbr != null) {
    aiReportDetailsContentMetrics.tbr = tbr;
  }
  final String? tbrStatus = jsonConvert.convert<String>(json['tbr_status']);
  if (tbrStatus != null) {
    aiReportDetailsContentMetrics.tbrStatus = tbrStatus;
  }
  final double? tbrL2 = jsonConvert.convert<double>(json['tbr_l2']);
  if (tbrL2 != null) {
    aiReportDetailsContentMetrics.tbrL2 = tbrL2;
  }
  final bool? isAbnormal = jsonConvert.convert<bool>(json['is_abnormal']);
  if (isAbnormal != null) {
    aiReportDetailsContentMetrics.isAbnormal = isAbnormal;
  }
  return aiReportDetailsContentMetrics;
}

Map<String, dynamic> $AiReportDetailsContentMetricsToJson(
    AiReportDetailsContentMetrics entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['count'] = entity.count;
  data['mean'] = entity.mean;
  data['mean_status'] = entity.meanStatus;
  data['stdev'] = entity.stdev;
  data['cv'] = entity.cv;
  data['cv_status'] = entity.cvStatus;
  data['gmi'] = entity.gmi;
  data['gmi_status'] = entity.gmiStatus;
  data['max'] = entity.max;
  data['min'] = entity.min;
  data['tir'] = entity.tir;
  data['tir_status'] = entity.tirStatus;
  data['tar'] = entity.tar;
  data['tar_status'] = entity.tarStatus;
  data['tar_l2'] = entity.tarL2;
  data['tbr'] = entity.tbr;
  data['tbr_status'] = entity.tbrStatus;
  data['tbr_l2'] = entity.tbrL2;
  data['is_abnormal'] = entity.isAbnormal;
  return data;
}

extension AiReportDetailsContentMetricsExtension on AiReportDetailsContentMetrics {
  AiReportDetailsContentMetrics copyWith({
    int? count,
    double? mean,
    String? meanStatus,
    double? stdev,
    double? cv,
    String? cvStatus,
    double? gmi,
    String? gmiStatus,
    double? max,
    double? min,
    double? tir,
    String? tirStatus,
    double? tar,
    String? tarStatus,
    double? tarL2,
    double? tbr,
    String? tbrStatus,
    double? tbrL2,
    bool? isAbnormal,
  }) {
    return AiReportDetailsContentMetrics()
      ..count = count ?? this.count
      ..mean = mean ?? this.mean
      ..meanStatus = meanStatus ?? this.meanStatus
      ..stdev = stdev ?? this.stdev
      ..cv = cv ?? this.cv
      ..cvStatus = cvStatus ?? this.cvStatus
      ..gmi = gmi ?? this.gmi
      ..gmiStatus = gmiStatus ?? this.gmiStatus
      ..max = max ?? this.max
      ..min = min ?? this.min
      ..tir = tir ?? this.tir
      ..tirStatus = tirStatus ?? this.tirStatus
      ..tar = tar ?? this.tar
      ..tarStatus = tarStatus ?? this.tarStatus
      ..tarL2 = tarL2 ?? this.tarL2
      ..tbr = tbr ?? this.tbr
      ..tbrStatus = tbrStatus ?? this.tbrStatus
      ..tbrL2 = tbrL2 ?? this.tbrL2
      ..isAbnormal = isAbnormal ?? this.isAbnormal;
  }
}

AiReportDetailsContentDailyStats $AiReportDetailsContentDailyStatsFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentDailyStats aiReportDetailsContentDailyStats = AiReportDetailsContentDailyStats();
  final String? date = jsonConvert.convert<String>(json['date']);
  if (date != null) {
    aiReportDetailsContentDailyStats.date = date;
  }
  final double? mean = jsonConvert.convert<double>(json['mean']);
  if (mean != null) {
    aiReportDetailsContentDailyStats.mean = mean;
  }
  final double? max = jsonConvert.convert<double>(json['max']);
  if (max != null) {
    aiReportDetailsContentDailyStats.max = max;
  }
  final double? min = jsonConvert.convert<double>(json['min']);
  if (min != null) {
    aiReportDetailsContentDailyStats.min = min;
  }
  final double? tir = jsonConvert.convert<double>(json['tir']);
  if (tir != null) {
    aiReportDetailsContentDailyStats.tir = tir;
  }
  final double? q1 = jsonConvert.convert<double>(json['q1']);
  if (q1 != null) {
    aiReportDetailsContentDailyStats.q1 = q1;
  }
  final double? median = jsonConvert.convert<double>(json['median']);
  if (median != null) {
    aiReportDetailsContentDailyStats.median = median;
  }
  final double? q3 = jsonConvert.convert<double>(json['q3']);
  if (q3 != null) {
    aiReportDetailsContentDailyStats.q3 = q3;
  }
  return aiReportDetailsContentDailyStats;
}

Map<String, dynamic> $AiReportDetailsContentDailyStatsToJson(
    AiReportDetailsContentDailyStats entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['date'] = entity.date;
  data['mean'] = entity.mean;
  data['max'] = entity.max;
  data['min'] = entity.min;
  data['tir'] = entity.tir;
  data['q1'] = entity.q1;
  data['median'] = entity.median;
  data['q3'] = entity.q3;
  return data;
}

extension AiReportDetailsContentDailyStatsExtension on AiReportDetailsContentDailyStats {
  AiReportDetailsContentDailyStats copyWith({
    String? date,
    double? mean,
    double? max,
    double? min,
    double? tir,
    double? q1,
    double? median,
    double? q3,
  }) {
    return AiReportDetailsContentDailyStats()
      ..date = date ?? this.date
      ..mean = mean ?? this.mean
      ..max = max ?? this.max
      ..min = min ?? this.min
      ..tir = tir ?? this.tir
      ..q1 = q1 ?? this.q1
      ..median = median ?? this.median
      ..q3 = q3 ?? this.q3;
  }
}

AiReportDetailsContentSegmentStats $AiReportDetailsContentSegmentStatsFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentSegmentStats aiReportDetailsContentSegmentStats = AiReportDetailsContentSegmentStats();
  final AiReportDetailsContentSegmentStatsDinner? dinner = jsonConvert.convert<
      AiReportDetailsContentSegmentStatsDinner>(json['dinner']);
  if (dinner != null) {
    aiReportDetailsContentSegmentStats.dinner = dinner;
  }
  final AiReportDetailsContentSegmentStatsAfternoon? afternoon = jsonConvert
      .convert<AiReportDetailsContentSegmentStatsAfternoon>(json['afternoon']);
  if (afternoon != null) {
    aiReportDetailsContentSegmentStats.afternoon = afternoon;
  }
  final AiReportDetailsContentSegmentStatsLunch? lunch = jsonConvert.convert<
      AiReportDetailsContentSegmentStatsLunch>(json['lunch']);
  if (lunch != null) {
    aiReportDetailsContentSegmentStats.lunch = lunch;
  }
  final AiReportDetailsContentSegmentStatsEvening? evening = jsonConvert
      .convert<AiReportDetailsContentSegmentStatsEvening>(json['evening']);
  if (evening != null) {
    aiReportDetailsContentSegmentStats.evening = evening;
  }
  final AiReportDetailsContentSegmentStatsBreakfast? breakfast = jsonConvert
      .convert<AiReportDetailsContentSegmentStatsBreakfast>(json['breakfast']);
  if (breakfast != null) {
    aiReportDetailsContentSegmentStats.breakfast = breakfast;
  }
  return aiReportDetailsContentSegmentStats;
}

Map<String, dynamic> $AiReportDetailsContentSegmentStatsToJson(
    AiReportDetailsContentSegmentStats entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['dinner'] = entity.dinner?.toJson();
  data['afternoon'] = entity.afternoon?.toJson();
  data['lunch'] = entity.lunch?.toJson();
  data['evening'] = entity.evening?.toJson();
  data['breakfast'] = entity.breakfast?.toJson();
  return data;
}

extension AiReportDetailsContentSegmentStatsExtension on AiReportDetailsContentSegmentStats {
  AiReportDetailsContentSegmentStats copyWith({
    AiReportDetailsContentSegmentStatsDinner? dinner,
    AiReportDetailsContentSegmentStatsAfternoon? afternoon,
    AiReportDetailsContentSegmentStatsLunch? lunch,
    AiReportDetailsContentSegmentStatsEvening? evening,
    AiReportDetailsContentSegmentStatsBreakfast? breakfast,
  }) {
    return AiReportDetailsContentSegmentStats()
      ..dinner = dinner ?? this.dinner
      ..afternoon = afternoon ?? this.afternoon
      ..lunch = lunch ?? this.lunch
      ..evening = evening ?? this.evening
      ..breakfast = breakfast ?? this.breakfast;
  }
}

AiReportDetailsContentSegmentStatsDinner $AiReportDetailsContentSegmentStatsDinnerFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentSegmentStatsDinner aiReportDetailsContentSegmentStatsDinner = AiReportDetailsContentSegmentStatsDinner();
  final int? count = jsonConvert.convert<int>(json['count']);
  if (count != null) {
    aiReportDetailsContentSegmentStatsDinner.count = count;
  }
  final double? mean = jsonConvert.convert<double>(json['mean']);
  if (mean != null) {
    aiReportDetailsContentSegmentStatsDinner.mean = mean;
  }
  final double? stdev = jsonConvert.convert<double>(json['stdev']);
  if (stdev != null) {
    aiReportDetailsContentSegmentStatsDinner.stdev = stdev;
  }
  final double? cv = jsonConvert.convert<double>(json['cv']);
  if (cv != null) {
    aiReportDetailsContentSegmentStatsDinner.cv = cv;
  }
  final double? gmi = jsonConvert.convert<double>(json['gmi']);
  if (gmi != null) {
    aiReportDetailsContentSegmentStatsDinner.gmi = gmi;
  }
  final double? max = jsonConvert.convert<double>(json['max']);
  if (max != null) {
    aiReportDetailsContentSegmentStatsDinner.max = max;
  }
  final int? min = jsonConvert.convert<int>(json['min']);
  if (min != null) {
    aiReportDetailsContentSegmentStatsDinner.min = min;
  }
  final double? tir = jsonConvert.convert<double>(json['tir']);
  if (tir != null) {
    aiReportDetailsContentSegmentStatsDinner.tir = tir;
  }
  final double? tar = jsonConvert.convert<double>(json['tar']);
  if (tar != null) {
    aiReportDetailsContentSegmentStatsDinner.tar = tar;
  }
  final double? tarL2 = jsonConvert.convert<double>(json['tar_l2']);
  if (tarL2 != null) {
    aiReportDetailsContentSegmentStatsDinner.tarL2 = tarL2;
  }
  final double? tbr = jsonConvert.convert<double>(json['tbr']);
  if (tbr != null) {
    aiReportDetailsContentSegmentStatsDinner.tbr = tbr;
  }
  final int? tbrL2 = jsonConvert.convert<int>(json['tbr_l2']);
  if (tbrL2 != null) {
    aiReportDetailsContentSegmentStatsDinner.tbrL2 = tbrL2;
  }
  final String? label = jsonConvert.convert<String>(json['label']);
  if (label != null) {
    aiReportDetailsContentSegmentStatsDinner.label = label;
  }
  return aiReportDetailsContentSegmentStatsDinner;
}

Map<String, dynamic> $AiReportDetailsContentSegmentStatsDinnerToJson(
    AiReportDetailsContentSegmentStatsDinner entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['count'] = entity.count;
  data['mean'] = entity.mean;
  data['stdev'] = entity.stdev;
  data['cv'] = entity.cv;
  data['gmi'] = entity.gmi;
  data['max'] = entity.max;
  data['min'] = entity.min;
  data['tir'] = entity.tir;
  data['tar'] = entity.tar;
  data['tar_l2'] = entity.tarL2;
  data['tbr'] = entity.tbr;
  data['tbr_l2'] = entity.tbrL2;
  data['label'] = entity.label;
  return data;
}

extension AiReportDetailsContentSegmentStatsDinnerExtension on AiReportDetailsContentSegmentStatsDinner {
  AiReportDetailsContentSegmentStatsDinner copyWith({
    int? count,
    double? mean,
    double? stdev,
    double? cv,
    double? gmi,
    double? max,
    int? min,
    double? tir,
    double? tar,
    double? tarL2,
    double? tbr,
    int? tbrL2,
    String? label,
  }) {
    return AiReportDetailsContentSegmentStatsDinner()
      ..count = count ?? this.count
      ..mean = mean ?? this.mean
      ..stdev = stdev ?? this.stdev
      ..cv = cv ?? this.cv
      ..gmi = gmi ?? this.gmi
      ..max = max ?? this.max
      ..min = min ?? this.min
      ..tir = tir ?? this.tir
      ..tar = tar ?? this.tar
      ..tarL2 = tarL2 ?? this.tarL2
      ..tbr = tbr ?? this.tbr
      ..tbrL2 = tbrL2 ?? this.tbrL2
      ..label = label ?? this.label;
  }
}

AiReportDetailsContentSegmentStatsAfternoon $AiReportDetailsContentSegmentStatsAfternoonFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentSegmentStatsAfternoon aiReportDetailsContentSegmentStatsAfternoon = AiReportDetailsContentSegmentStatsAfternoon();
  final int? count = jsonConvert.convert<int>(json['count']);
  if (count != null) {
    aiReportDetailsContentSegmentStatsAfternoon.count = count;
  }
  final double? mean = jsonConvert.convert<double>(json['mean']);
  if (mean != null) {
    aiReportDetailsContentSegmentStatsAfternoon.mean = mean;
  }
  final double? stdev = jsonConvert.convert<double>(json['stdev']);
  if (stdev != null) {
    aiReportDetailsContentSegmentStatsAfternoon.stdev = stdev;
  }
  final double? cv = jsonConvert.convert<double>(json['cv']);
  if (cv != null) {
    aiReportDetailsContentSegmentStatsAfternoon.cv = cv;
  }
  final double? gmi = jsonConvert.convert<double>(json['gmi']);
  if (gmi != null) {
    aiReportDetailsContentSegmentStatsAfternoon.gmi = gmi;
  }
  final int? max = jsonConvert.convert<int>(json['max']);
  if (max != null) {
    aiReportDetailsContentSegmentStatsAfternoon.max = max;
  }
  final double? min = jsonConvert.convert<double>(json['min']);
  if (min != null) {
    aiReportDetailsContentSegmentStatsAfternoon.min = min;
  }
  final double? tir = jsonConvert.convert<double>(json['tir']);
  if (tir != null) {
    aiReportDetailsContentSegmentStatsAfternoon.tir = tir;
  }
  final double? tar = jsonConvert.convert<double>(json['tar']);
  if (tar != null) {
    aiReportDetailsContentSegmentStatsAfternoon.tar = tar;
  }
  final double? tarL2 = jsonConvert.convert<double>(json['tar_l2']);
  if (tarL2 != null) {
    aiReportDetailsContentSegmentStatsAfternoon.tarL2 = tarL2;
  }
  final double? tbr = jsonConvert.convert<double>(json['tbr']);
  if (tbr != null) {
    aiReportDetailsContentSegmentStatsAfternoon.tbr = tbr;
  }
  final int? tbrL2 = jsonConvert.convert<int>(json['tbr_l2']);
  if (tbrL2 != null) {
    aiReportDetailsContentSegmentStatsAfternoon.tbrL2 = tbrL2;
  }
  final String? label = jsonConvert.convert<String>(json['label']);
  if (label != null) {
    aiReportDetailsContentSegmentStatsAfternoon.label = label;
  }
  return aiReportDetailsContentSegmentStatsAfternoon;
}

Map<String, dynamic> $AiReportDetailsContentSegmentStatsAfternoonToJson(
    AiReportDetailsContentSegmentStatsAfternoon entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['count'] = entity.count;
  data['mean'] = entity.mean;
  data['stdev'] = entity.stdev;
  data['cv'] = entity.cv;
  data['gmi'] = entity.gmi;
  data['max'] = entity.max;
  data['min'] = entity.min;
  data['tir'] = entity.tir;
  data['tar'] = entity.tar;
  data['tar_l2'] = entity.tarL2;
  data['tbr'] = entity.tbr;
  data['tbr_l2'] = entity.tbrL2;
  data['label'] = entity.label;
  return data;
}

extension AiReportDetailsContentSegmentStatsAfternoonExtension on AiReportDetailsContentSegmentStatsAfternoon {
  AiReportDetailsContentSegmentStatsAfternoon copyWith({
    int? count,
    double? mean,
    double? stdev,
    double? cv,
    double? gmi,
    int? max,
    double? min,
    double? tir,
    double? tar,
    double? tarL2,
    double? tbr,
    int? tbrL2,
    String? label,
  }) {
    return AiReportDetailsContentSegmentStatsAfternoon()
      ..count = count ?? this.count
      ..mean = mean ?? this.mean
      ..stdev = stdev ?? this.stdev
      ..cv = cv ?? this.cv
      ..gmi = gmi ?? this.gmi
      ..max = max ?? this.max
      ..min = min ?? this.min
      ..tir = tir ?? this.tir
      ..tar = tar ?? this.tar
      ..tarL2 = tarL2 ?? this.tarL2
      ..tbr = tbr ?? this.tbr
      ..tbrL2 = tbrL2 ?? this.tbrL2
      ..label = label ?? this.label;
  }
}

AiReportDetailsContentSegmentStatsLunch $AiReportDetailsContentSegmentStatsLunchFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentSegmentStatsLunch aiReportDetailsContentSegmentStatsLunch = AiReportDetailsContentSegmentStatsLunch();
  final int? count = jsonConvert.convert<int>(json['count']);
  if (count != null) {
    aiReportDetailsContentSegmentStatsLunch.count = count;
  }
  final double? mean = jsonConvert.convert<double>(json['mean']);
  if (mean != null) {
    aiReportDetailsContentSegmentStatsLunch.mean = mean;
  }
  final double? stdev = jsonConvert.convert<double>(json['stdev']);
  if (stdev != null) {
    aiReportDetailsContentSegmentStatsLunch.stdev = stdev;
  }
  final double? cv = jsonConvert.convert<double>(json['cv']);
  if (cv != null) {
    aiReportDetailsContentSegmentStatsLunch.cv = cv;
  }
  final double? gmi = jsonConvert.convert<double>(json['gmi']);
  if (gmi != null) {
    aiReportDetailsContentSegmentStatsLunch.gmi = gmi;
  }
  final double? max = jsonConvert.convert<double>(json['max']);
  if (max != null) {
    aiReportDetailsContentSegmentStatsLunch.max = max;
  }
  final int? min = jsonConvert.convert<int>(json['min']);
  if (min != null) {
    aiReportDetailsContentSegmentStatsLunch.min = min;
  }
  final double? tir = jsonConvert.convert<double>(json['tir']);
  if (tir != null) {
    aiReportDetailsContentSegmentStatsLunch.tir = tir;
  }
  final double? tar = jsonConvert.convert<double>(json['tar']);
  if (tar != null) {
    aiReportDetailsContentSegmentStatsLunch.tar = tar;
  }
  final double? tarL2 = jsonConvert.convert<double>(json['tar_l2']);
  if (tarL2 != null) {
    aiReportDetailsContentSegmentStatsLunch.tarL2 = tarL2;
  }
  final double? tbr = jsonConvert.convert<double>(json['tbr']);
  if (tbr != null) {
    aiReportDetailsContentSegmentStatsLunch.tbr = tbr;
  }
  final int? tbrL2 = jsonConvert.convert<int>(json['tbr_l2']);
  if (tbrL2 != null) {
    aiReportDetailsContentSegmentStatsLunch.tbrL2 = tbrL2;
  }
  final String? label = jsonConvert.convert<String>(json['label']);
  if (label != null) {
    aiReportDetailsContentSegmentStatsLunch.label = label;
  }
  return aiReportDetailsContentSegmentStatsLunch;
}

Map<String, dynamic> $AiReportDetailsContentSegmentStatsLunchToJson(
    AiReportDetailsContentSegmentStatsLunch entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['count'] = entity.count;
  data['mean'] = entity.mean;
  data['stdev'] = entity.stdev;
  data['cv'] = entity.cv;
  data['gmi'] = entity.gmi;
  data['max'] = entity.max;
  data['min'] = entity.min;
  data['tir'] = entity.tir;
  data['tar'] = entity.tar;
  data['tar_l2'] = entity.tarL2;
  data['tbr'] = entity.tbr;
  data['tbr_l2'] = entity.tbrL2;
  data['label'] = entity.label;
  return data;
}

extension AiReportDetailsContentSegmentStatsLunchExtension on AiReportDetailsContentSegmentStatsLunch {
  AiReportDetailsContentSegmentStatsLunch copyWith({
    int? count,
    double? mean,
    double? stdev,
    double? cv,
    double? gmi,
    double? max,
    int? min,
    double? tir,
    double? tar,
    double? tarL2,
    double? tbr,
    int? tbrL2,
    String? label,
  }) {
    return AiReportDetailsContentSegmentStatsLunch()
      ..count = count ?? this.count
      ..mean = mean ?? this.mean
      ..stdev = stdev ?? this.stdev
      ..cv = cv ?? this.cv
      ..gmi = gmi ?? this.gmi
      ..max = max ?? this.max
      ..min = min ?? this.min
      ..tir = tir ?? this.tir
      ..tar = tar ?? this.tar
      ..tarL2 = tarL2 ?? this.tarL2
      ..tbr = tbr ?? this.tbr
      ..tbrL2 = tbrL2 ?? this.tbrL2
      ..label = label ?? this.label;
  }
}

AiReportDetailsContentSegmentStatsEvening $AiReportDetailsContentSegmentStatsEveningFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentSegmentStatsEvening aiReportDetailsContentSegmentStatsEvening = AiReportDetailsContentSegmentStatsEvening();
  final int? count = jsonConvert.convert<int>(json['count']);
  if (count != null) {
    aiReportDetailsContentSegmentStatsEvening.count = count;
  }
  final double? mean = jsonConvert.convert<double>(json['mean']);
  if (mean != null) {
    aiReportDetailsContentSegmentStatsEvening.mean = mean;
  }
  final double? stdev = jsonConvert.convert<double>(json['stdev']);
  if (stdev != null) {
    aiReportDetailsContentSegmentStatsEvening.stdev = stdev;
  }
  final double? cv = jsonConvert.convert<double>(json['cv']);
  if (cv != null) {
    aiReportDetailsContentSegmentStatsEvening.cv = cv;
  }
  final double? gmi = jsonConvert.convert<double>(json['gmi']);
  if (gmi != null) {
    aiReportDetailsContentSegmentStatsEvening.gmi = gmi;
  }
  final double? max = jsonConvert.convert<double>(json['max']);
  if (max != null) {
    aiReportDetailsContentSegmentStatsEvening.max = max;
  }
  final double? min = jsonConvert.convert<double>(json['min']);
  if (min != null) {
    aiReportDetailsContentSegmentStatsEvening.min = min;
  }
  final double? tir = jsonConvert.convert<double>(json['tir']);
  if (tir != null) {
    aiReportDetailsContentSegmentStatsEvening.tir = tir;
  }
  final double? tar = jsonConvert.convert<double>(json['tar']);
  if (tar != null) {
    aiReportDetailsContentSegmentStatsEvening.tar = tar;
  }
  final double? tarL2 = jsonConvert.convert<double>(json['tar_l2']);
  if (tarL2 != null) {
    aiReportDetailsContentSegmentStatsEvening.tarL2 = tarL2;
  }
  final double? tbr = jsonConvert.convert<double>(json['tbr']);
  if (tbr != null) {
    aiReportDetailsContentSegmentStatsEvening.tbr = tbr;
  }
  final int? tbrL2 = jsonConvert.convert<int>(json['tbr_l2']);
  if (tbrL2 != null) {
    aiReportDetailsContentSegmentStatsEvening.tbrL2 = tbrL2;
  }
  final String? label = jsonConvert.convert<String>(json['label']);
  if (label != null) {
    aiReportDetailsContentSegmentStatsEvening.label = label;
  }
  return aiReportDetailsContentSegmentStatsEvening;
}

Map<String, dynamic> $AiReportDetailsContentSegmentStatsEveningToJson(
    AiReportDetailsContentSegmentStatsEvening entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['count'] = entity.count;
  data['mean'] = entity.mean;
  data['stdev'] = entity.stdev;
  data['cv'] = entity.cv;
  data['gmi'] = entity.gmi;
  data['max'] = entity.max;
  data['min'] = entity.min;
  data['tir'] = entity.tir;
  data['tar'] = entity.tar;
  data['tar_l2'] = entity.tarL2;
  data['tbr'] = entity.tbr;
  data['tbr_l2'] = entity.tbrL2;
  data['label'] = entity.label;
  return data;
}

extension AiReportDetailsContentSegmentStatsEveningExtension on AiReportDetailsContentSegmentStatsEvening {
  AiReportDetailsContentSegmentStatsEvening copyWith({
    int? count,
    double? mean,
    double? stdev,
    double? cv,
    double? gmi,
    double? max,
    double? min,
    double? tir,
    double? tar,
    double? tarL2,
    double? tbr,
    int? tbrL2,
    String? label,
  }) {
    return AiReportDetailsContentSegmentStatsEvening()
      ..count = count ?? this.count
      ..mean = mean ?? this.mean
      ..stdev = stdev ?? this.stdev
      ..cv = cv ?? this.cv
      ..gmi = gmi ?? this.gmi
      ..max = max ?? this.max
      ..min = min ?? this.min
      ..tir = tir ?? this.tir
      ..tar = tar ?? this.tar
      ..tarL2 = tarL2 ?? this.tarL2
      ..tbr = tbr ?? this.tbr
      ..tbrL2 = tbrL2 ?? this.tbrL2
      ..label = label ?? this.label;
  }
}

AiReportDetailsContentSegmentStatsBreakfast $AiReportDetailsContentSegmentStatsBreakfastFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentSegmentStatsBreakfast aiReportDetailsContentSegmentStatsBreakfast = AiReportDetailsContentSegmentStatsBreakfast();
  final int? count = jsonConvert.convert<int>(json['count']);
  if (count != null) {
    aiReportDetailsContentSegmentStatsBreakfast.count = count;
  }
  final double? mean = jsonConvert.convert<double>(json['mean']);
  if (mean != null) {
    aiReportDetailsContentSegmentStatsBreakfast.mean = mean;
  }
  final double? stdev = jsonConvert.convert<double>(json['stdev']);
  if (stdev != null) {
    aiReportDetailsContentSegmentStatsBreakfast.stdev = stdev;
  }
  final double? cv = jsonConvert.convert<double>(json['cv']);
  if (cv != null) {
    aiReportDetailsContentSegmentStatsBreakfast.cv = cv;
  }
  final double? gmi = jsonConvert.convert<double>(json['gmi']);
  if (gmi != null) {
    aiReportDetailsContentSegmentStatsBreakfast.gmi = gmi;
  }
  final int? max = jsonConvert.convert<int>(json['max']);
  if (max != null) {
    aiReportDetailsContentSegmentStatsBreakfast.max = max;
  }
  final int? min = jsonConvert.convert<int>(json['min']);
  if (min != null) {
    aiReportDetailsContentSegmentStatsBreakfast.min = min;
  }
  final double? tir = jsonConvert.convert<double>(json['tir']);
  if (tir != null) {
    aiReportDetailsContentSegmentStatsBreakfast.tir = tir;
  }
  final double? tar = jsonConvert.convert<double>(json['tar']);
  if (tar != null) {
    aiReportDetailsContentSegmentStatsBreakfast.tar = tar;
  }
  final double? tarL2 = jsonConvert.convert<double>(json['tar_l2']);
  if (tarL2 != null) {
    aiReportDetailsContentSegmentStatsBreakfast.tarL2 = tarL2;
  }
  final double? tbr = jsonConvert.convert<double>(json['tbr']);
  if (tbr != null) {
    aiReportDetailsContentSegmentStatsBreakfast.tbr = tbr;
  }
  final int? tbrL2 = jsonConvert.convert<int>(json['tbr_l2']);
  if (tbrL2 != null) {
    aiReportDetailsContentSegmentStatsBreakfast.tbrL2 = tbrL2;
  }
  final String? label = jsonConvert.convert<String>(json['label']);
  if (label != null) {
    aiReportDetailsContentSegmentStatsBreakfast.label = label;
  }
  return aiReportDetailsContentSegmentStatsBreakfast;
}

Map<String, dynamic> $AiReportDetailsContentSegmentStatsBreakfastToJson(
    AiReportDetailsContentSegmentStatsBreakfast entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['count'] = entity.count;
  data['mean'] = entity.mean;
  data['stdev'] = entity.stdev;
  data['cv'] = entity.cv;
  data['gmi'] = entity.gmi;
  data['max'] = entity.max;
  data['min'] = entity.min;
  data['tir'] = entity.tir;
  data['tar'] = entity.tar;
  data['tar_l2'] = entity.tarL2;
  data['tbr'] = entity.tbr;
  data['tbr_l2'] = entity.tbrL2;
  data['label'] = entity.label;
  return data;
}

extension AiReportDetailsContentSegmentStatsBreakfastExtension on AiReportDetailsContentSegmentStatsBreakfast {
  AiReportDetailsContentSegmentStatsBreakfast copyWith({
    int? count,
    double? mean,
    double? stdev,
    double? cv,
    double? gmi,
    int? max,
    int? min,
    double? tir,
    double? tar,
    double? tarL2,
    double? tbr,
    int? tbrL2,
    String? label,
  }) {
    return AiReportDetailsContentSegmentStatsBreakfast()
      ..count = count ?? this.count
      ..mean = mean ?? this.mean
      ..stdev = stdev ?? this.stdev
      ..cv = cv ?? this.cv
      ..gmi = gmi ?? this.gmi
      ..max = max ?? this.max
      ..min = min ?? this.min
      ..tir = tir ?? this.tir
      ..tar = tar ?? this.tar
      ..tarL2 = tarL2 ?? this.tarL2
      ..tbr = tbr ?? this.tbr
      ..tbrL2 = tbrL2 ?? this.tbrL2
      ..label = label ?? this.label;
  }
}

AiReportDetailsContentRisks $AiReportDetailsContentRisksFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentRisks aiReportDetailsContentRisks = AiReportDetailsContentRisks();
  final String? code = jsonConvert.convert<String>(json['code']);
  if (code != null) {
    aiReportDetailsContentRisks.code = code;
  }
  final String? level = jsonConvert.convert<String>(json['level']);
  if (level != null) {
    aiReportDetailsContentRisks.level = level;
  }
  final String? name = jsonConvert.convert<String>(json['name']);
  if (name != null) {
    aiReportDetailsContentRisks.name = name;
  }
  final String? basis = jsonConvert.convert<String>(json['basis']);
  if (basis != null) {
    aiReportDetailsContentRisks.basis = basis;
  }
  final String? medicalExplanation = jsonConvert.convert<String>(
      json['medical_explanation']);
  if (medicalExplanation != null) {
    aiReportDetailsContentRisks.medicalExplanation = medicalExplanation;
  }
  final String? advice = jsonConvert.convert<String>(json['advice']);
  if (advice != null) {
    aiReportDetailsContentRisks.advice = advice;
  }
  return aiReportDetailsContentRisks;
}

Map<String, dynamic> $AiReportDetailsContentRisksToJson(
    AiReportDetailsContentRisks entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['code'] = entity.code;
  data['level'] = entity.level;
  data['name'] = entity.name;
  data['basis'] = entity.basis;
  data['medical_explanation'] = entity.medicalExplanation;
  data['advice'] = entity.advice;
  return data;
}

extension AiReportDetailsContentRisksExtension on AiReportDetailsContentRisks {
  AiReportDetailsContentRisks copyWith({
    String? code,
    String? level,
    String? name,
    String? basis,
    String? medicalExplanation,
    String? advice,
  }) {
    return AiReportDetailsContentRisks()
      ..code = code ?? this.code
      ..level = level ?? this.level
      ..name = name ?? this.name
      ..basis = basis ?? this.basis
      ..medicalExplanation = medicalExplanation ?? this.medicalExplanation
      ..advice = advice ?? this.advice;
  }
}

AiReportDetailsContentDateRange $AiReportDetailsContentDateRangeFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentDateRange aiReportDetailsContentDateRange = AiReportDetailsContentDateRange();
  final String? start = jsonConvert.convert<String>(json['start']);
  if (start != null) {
    aiReportDetailsContentDateRange.start = start;
  }
  final String? end = jsonConvert.convert<String>(json['end']);
  if (end != null) {
    aiReportDetailsContentDateRange.end = end;
  }
  return aiReportDetailsContentDateRange;
}

Map<String, dynamic> $AiReportDetailsContentDateRangeToJson(
    AiReportDetailsContentDateRange entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['start'] = entity.start;
  data['end'] = entity.end;
  return data;
}

extension AiReportDetailsContentDateRangeExtension on AiReportDetailsContentDateRange {
  AiReportDetailsContentDateRange copyWith({
    String? start,
    String? end,
  }) {
    return AiReportDetailsContentDateRange()
      ..start = start ?? this.start
      ..end = end ?? this.end;
  }
}

AiReportDetailsContentRecognition $AiReportDetailsContentRecognitionFromJson(
    Map<String, dynamic> json) {
  final AiReportDetailsContentRecognition aiReportDetailsContentRecognition = AiReportDetailsContentRecognition();
  final String? type = jsonConvert.convert<String>(json['type']);
  if (type != null) {
    aiReportDetailsContentRecognition.type = type;
  }
  final int? frequencyDays = jsonConvert.convert<int>(json['frequency_days']);
  if (frequencyDays != null) {
    aiReportDetailsContentRecognition.frequencyDays = frequencyDays;
  }
  final int? totalDays = jsonConvert.convert<int>(json['total_days']);
  if (totalDays != null) {
    aiReportDetailsContentRecognition.totalDays = totalDays;
  }
  final String? metric = jsonConvert.convert<String>(json['metric']);
  if (metric != null) {
    aiReportDetailsContentRecognition.metric = metric;
  }
  return aiReportDetailsContentRecognition;
}

Map<String, dynamic> $AiReportDetailsContentRecognitionToJson(
    AiReportDetailsContentRecognition entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['type'] = entity.type;
  data['frequency_days'] = entity.frequencyDays;
  data['total_days'] = entity.totalDays;
  data['metric'] = entity.metric;
  return data;
}

extension AiReportDetailsContentRecognitionExtension on AiReportDetailsContentRecognition {
  AiReportDetailsContentRecognition copyWith({
    String? type,
    int? frequencyDays,
    int? totalDays,
    String? metric,
  }) {
    return AiReportDetailsContentRecognition()
      ..type = type ?? this.type
      ..frequencyDays = frequencyDays ?? this.frequencyDays
      ..totalDays = totalDays ?? this.totalDays
      ..metric = metric ?? this.metric;
  }
}