import 'package:ecare_health_flutter/generated/json/base/json_convert_content.dart';
import 'package:ecare_health_flutter/entity/cgm_data_entity.dart';
import 'package:ecare_health_flutter/entity/cgm_entity.dart';


CgmDataEntity $CgmDataEntityFromJson(Map<String, dynamic> json) {
  final CgmDataEntity cgmDataEntity = CgmDataEntity();
  final String? pageSize = jsonConvert.convert<String>(json['pageSize']);
  if (pageSize != null) {
    cgmDataEntity.pageSize = pageSize;
  }
  final String? pageNum = jsonConvert.convert<String>(json['pageNum']);
  if (pageNum != null) {
    cgmDataEntity.pageNum = pageNum;
  }
  final int? total = jsonConvert.convert<int>(json['total']);
  if (total != null) {
    cgmDataEntity.total = total;
  }
  final bool? hasNextPage = jsonConvert.convert<bool>(json['hasNextPage']);
  if (hasNextPage != null) {
    cgmDataEntity.hasNextPage = hasNextPage;
  }
  final List<CgmEntity>? rows = (json['rows'] as List<dynamic>?)?.map(
          (e) => jsonConvert.convert<CgmEntity>(e) as CgmEntity).toList();
  if (rows != null) {
    cgmDataEntity.rows = rows;
  }
  return cgmDataEntity;
}

Map<String, dynamic> $CgmDataEntityToJson(CgmDataEntity entity) {
  final Map<String, dynamic> data = <String, dynamic>{};
  data['pageSize'] = entity.pageSize;
  data['pageNum'] = entity.pageNum;
  data['total'] = entity.total;
  data['hasNextPage'] = entity.hasNextPage;
  data['rows'] = entity.rows?.map((v) => v.toJson()).toList();
  return data;
}

extension CgmDataEntityExtension on CgmDataEntity {
  CgmDataEntity copyWith({
    String? pageSize,
    String? pageNum,
    int? total,
    bool? hasNextPage,
    List<CgmEntity>? rows,
  }) {
    return CgmDataEntity()
      ..pageSize = pageSize ?? this.pageSize
      ..pageNum = pageNum ?? this.pageNum
      ..total = total ?? this.total
      ..hasNextPage = hasNextPage ?? this.hasNextPage
      ..rows = rows ?? this.rows;
  }
}