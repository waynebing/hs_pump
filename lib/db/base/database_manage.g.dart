// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database_manage.dart';

// ignore_for_file: type=lint
class $CgmDataTable extends CgmData with TableInfo<$CgmDataTable, CgmDataData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CgmDataTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _appIdMeta = const VerificationMeta('appId');
  @override
  late final GeneratedColumn<int> appId = GeneratedColumn<int>(
      'app_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _patientIdMeta =
      const VerificationMeta('patientId');
  @override
  late final GeneratedColumn<int> patientId = GeneratedColumn<int>(
      'patient_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _deptIdMeta = const VerificationMeta('deptId');
  @override
  late final GeneratedColumn<int> deptId = GeneratedColumn<int>(
      'dept_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _indexMeta = const VerificationMeta('index');
  @override
  late final GeneratedColumn<int> index = GeneratedColumn<int>(
      'index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<double> value = GeneratedColumn<double>(
      'value', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _measureTimeMeta =
      const VerificationMeta('measureTime');
  @override
  late final GeneratedColumn<String> measureTime = GeneratedColumn<String>(
      'measure_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _startTimeMeta =
      const VerificationMeta('startTime');
  @override
  late final GeneratedColumn<String> startTime = GeneratedColumn<String>(
      'start_time', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _dataTypeMeta =
      const VerificationMeta('dataType');
  @override
  late final GeneratedColumn<int> dataType = GeneratedColumn<int>(
      'data_type', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _cgmSNMeta = const VerificationMeta('cgmSN');
  @override
  late final GeneratedColumn<String> cgmSN = GeneratedColumn<String>(
      'cgm_s_n', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _readerSNMeta =
      const VerificationMeta('readerSN');
  @override
  late final GeneratedColumn<String> readerSN = GeneratedColumn<String>(
      'reader_s_n', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _manufactorMeta =
      const VerificationMeta('manufactor');
  @override
  late final GeneratedColumn<String> manufactor = GeneratedColumn<String>(
      'manufactor', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _needUploadMeta =
      const VerificationMeta('needUpload');
  @override
  late final GeneratedColumn<bool> needUpload = GeneratedColumn<bool>(
      'need_upload', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("need_upload" IN (0, 1))'),
      defaultValue: Constant(false));
  static const VerificationMeta _originalValueMeta =
      const VerificationMeta('originalValue');
  @override
  late final GeneratedColumn<double> originalValue = GeneratedColumn<double>(
      'original_value', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        appId,
        patientId,
        deptId,
        index,
        value,
        measureTime,
        startTime,
        dataType,
        cgmSN,
        readerSN,
        manufactor,
        needUpload,
        originalValue
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cgm_data';
  @override
  VerificationContext validateIntegrity(Insertable<CgmDataData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('app_id')) {
      context.handle(
          _appIdMeta, appId.isAcceptableOrUnknown(data['app_id']!, _appIdMeta));
    }
    if (data.containsKey('patient_id')) {
      context.handle(_patientIdMeta,
          patientId.isAcceptableOrUnknown(data['patient_id']!, _patientIdMeta));
    } else if (isInserting) {
      context.missing(_patientIdMeta);
    }
    if (data.containsKey('dept_id')) {
      context.handle(_deptIdMeta,
          deptId.isAcceptableOrUnknown(data['dept_id']!, _deptIdMeta));
    }
    if (data.containsKey('index')) {
      context.handle(
          _indexMeta, index.isAcceptableOrUnknown(data['index']!, _indexMeta));
    } else if (isInserting) {
      context.missing(_indexMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('measure_time')) {
      context.handle(
          _measureTimeMeta,
          measureTime.isAcceptableOrUnknown(
              data['measure_time']!, _measureTimeMeta));
    } else if (isInserting) {
      context.missing(_measureTimeMeta);
    }
    if (data.containsKey('start_time')) {
      context.handle(_startTimeMeta,
          startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta));
    }
    if (data.containsKey('data_type')) {
      context.handle(_dataTypeMeta,
          dataType.isAcceptableOrUnknown(data['data_type']!, _dataTypeMeta));
    } else if (isInserting) {
      context.missing(_dataTypeMeta);
    }
    if (data.containsKey('cgm_s_n')) {
      context.handle(_cgmSNMeta,
          cgmSN.isAcceptableOrUnknown(data['cgm_s_n']!, _cgmSNMeta));
    } else if (isInserting) {
      context.missing(_cgmSNMeta);
    }
    if (data.containsKey('reader_s_n')) {
      context.handle(_readerSNMeta,
          readerSN.isAcceptableOrUnknown(data['reader_s_n']!, _readerSNMeta));
    }
    if (data.containsKey('manufactor')) {
      context.handle(
          _manufactorMeta,
          manufactor.isAcceptableOrUnknown(
              data['manufactor']!, _manufactorMeta));
    } else if (isInserting) {
      context.missing(_manufactorMeta);
    }
    if (data.containsKey('need_upload')) {
      context.handle(
          _needUploadMeta,
          needUpload.isAcceptableOrUnknown(
              data['need_upload']!, _needUploadMeta));
    }
    if (data.containsKey('original_value')) {
      context.handle(
          _originalValueMeta,
          originalValue.isAcceptableOrUnknown(
              data['original_value']!, _originalValueMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CgmDataData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CgmDataData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      appId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}app_id']),
      patientId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}patient_id'])!,
      deptId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}dept_id']),
      index: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}index'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}value'])!,
      measureTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measure_time'])!,
      startTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}start_time']),
      dataType: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}data_type'])!,
      cgmSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cgm_s_n'])!,
      readerSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reader_s_n']),
      manufactor: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}manufactor'])!,
      needUpload: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}need_upload'])!,
      originalValue: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}original_value']),
    );
  }

  @override
  $CgmDataTable createAlias(String alias) {
    return $CgmDataTable(attachedDatabase, alias);
  }
}

class CgmDataData extends DataClass implements Insertable<CgmDataData> {
  final int? id;
  final int? appId;
  final int patientId;
  final int? deptId;
  final int index;
  final double value;
  final String measureTime;
  final String? startTime;
  final int dataType;
  final String cgmSN;
  final String? readerSN;
  final String manufactor;
  final bool needUpload;
  final double? originalValue;
  const CgmDataData(
      {this.id,
      this.appId,
      required this.patientId,
      this.deptId,
      required this.index,
      required this.value,
      required this.measureTime,
      this.startTime,
      required this.dataType,
      required this.cgmSN,
      this.readerSN,
      required this.manufactor,
      required this.needUpload,
      this.originalValue});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    if (!nullToAbsent || appId != null) {
      map['app_id'] = Variable<int>(appId);
    }
    map['patient_id'] = Variable<int>(patientId);
    if (!nullToAbsent || deptId != null) {
      map['dept_id'] = Variable<int>(deptId);
    }
    map['index'] = Variable<int>(index);
    map['value'] = Variable<double>(value);
    map['measure_time'] = Variable<String>(measureTime);
    if (!nullToAbsent || startTime != null) {
      map['start_time'] = Variable<String>(startTime);
    }
    map['data_type'] = Variable<int>(dataType);
    map['cgm_s_n'] = Variable<String>(cgmSN);
    if (!nullToAbsent || readerSN != null) {
      map['reader_s_n'] = Variable<String>(readerSN);
    }
    map['manufactor'] = Variable<String>(manufactor);
    map['need_upload'] = Variable<bool>(needUpload);
    if (!nullToAbsent || originalValue != null) {
      map['original_value'] = Variable<double>(originalValue);
    }
    return map;
  }

  CgmDataCompanion toCompanion(bool nullToAbsent) {
    return CgmDataCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      appId:
          appId == null && nullToAbsent ? const Value.absent() : Value(appId),
      patientId: Value(patientId),
      deptId:
          deptId == null && nullToAbsent ? const Value.absent() : Value(deptId),
      index: Value(index),
      value: Value(value),
      measureTime: Value(measureTime),
      startTime: startTime == null && nullToAbsent
          ? const Value.absent()
          : Value(startTime),
      dataType: Value(dataType),
      cgmSN: Value(cgmSN),
      readerSN: readerSN == null && nullToAbsent
          ? const Value.absent()
          : Value(readerSN),
      manufactor: Value(manufactor),
      needUpload: Value(needUpload),
      originalValue: originalValue == null && nullToAbsent
          ? const Value.absent()
          : Value(originalValue),
    );
  }

  factory CgmDataData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CgmDataData(
      id: serializer.fromJson<int?>(json['id']),
      appId: serializer.fromJson<int?>(json['appId']),
      patientId: serializer.fromJson<int>(json['patientId']),
      deptId: serializer.fromJson<int?>(json['deptId']),
      index: serializer.fromJson<int>(json['index']),
      value: serializer.fromJson<double>(json['value']),
      measureTime: serializer.fromJson<String>(json['measureTime']),
      startTime: serializer.fromJson<String?>(json['startTime']),
      dataType: serializer.fromJson<int>(json['dataType']),
      cgmSN: serializer.fromJson<String>(json['cgmSN']),
      readerSN: serializer.fromJson<String?>(json['readerSN']),
      manufactor: serializer.fromJson<String>(json['manufactor']),
      needUpload: serializer.fromJson<bool>(json['needUpload']),
      originalValue: serializer.fromJson<double?>(json['originalValue']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'appId': serializer.toJson<int?>(appId),
      'patientId': serializer.toJson<int>(patientId),
      'deptId': serializer.toJson<int?>(deptId),
      'index': serializer.toJson<int>(index),
      'value': serializer.toJson<double>(value),
      'measureTime': serializer.toJson<String>(measureTime),
      'startTime': serializer.toJson<String?>(startTime),
      'dataType': serializer.toJson<int>(dataType),
      'cgmSN': serializer.toJson<String>(cgmSN),
      'readerSN': serializer.toJson<String?>(readerSN),
      'manufactor': serializer.toJson<String>(manufactor),
      'needUpload': serializer.toJson<bool>(needUpload),
      'originalValue': serializer.toJson<double?>(originalValue),
    };
  }

  CgmDataData copyWith(
          {Value<int?> id = const Value.absent(),
          Value<int?> appId = const Value.absent(),
          int? patientId,
          Value<int?> deptId = const Value.absent(),
          int? index,
          double? value,
          String? measureTime,
          Value<String?> startTime = const Value.absent(),
          int? dataType,
          String? cgmSN,
          Value<String?> readerSN = const Value.absent(),
          String? manufactor,
          bool? needUpload,
          Value<double?> originalValue = const Value.absent()}) =>
      CgmDataData(
        id: id.present ? id.value : this.id,
        appId: appId.present ? appId.value : this.appId,
        patientId: patientId ?? this.patientId,
        deptId: deptId.present ? deptId.value : this.deptId,
        index: index ?? this.index,
        value: value ?? this.value,
        measureTime: measureTime ?? this.measureTime,
        startTime: startTime.present ? startTime.value : this.startTime,
        dataType: dataType ?? this.dataType,
        cgmSN: cgmSN ?? this.cgmSN,
        readerSN: readerSN.present ? readerSN.value : this.readerSN,
        manufactor: manufactor ?? this.manufactor,
        needUpload: needUpload ?? this.needUpload,
        originalValue:
            originalValue.present ? originalValue.value : this.originalValue,
      );
  CgmDataData copyWithCompanion(CgmDataCompanion data) {
    return CgmDataData(
      id: data.id.present ? data.id.value : this.id,
      appId: data.appId.present ? data.appId.value : this.appId,
      patientId: data.patientId.present ? data.patientId.value : this.patientId,
      deptId: data.deptId.present ? data.deptId.value : this.deptId,
      index: data.index.present ? data.index.value : this.index,
      value: data.value.present ? data.value.value : this.value,
      measureTime:
          data.measureTime.present ? data.measureTime.value : this.measureTime,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      dataType: data.dataType.present ? data.dataType.value : this.dataType,
      cgmSN: data.cgmSN.present ? data.cgmSN.value : this.cgmSN,
      readerSN: data.readerSN.present ? data.readerSN.value : this.readerSN,
      manufactor:
          data.manufactor.present ? data.manufactor.value : this.manufactor,
      needUpload:
          data.needUpload.present ? data.needUpload.value : this.needUpload,
      originalValue: data.originalValue.present
          ? data.originalValue.value
          : this.originalValue,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CgmDataData(')
          ..write('id: $id, ')
          ..write('appId: $appId, ')
          ..write('patientId: $patientId, ')
          ..write('deptId: $deptId, ')
          ..write('index: $index, ')
          ..write('value: $value, ')
          ..write('measureTime: $measureTime, ')
          ..write('startTime: $startTime, ')
          ..write('dataType: $dataType, ')
          ..write('cgmSN: $cgmSN, ')
          ..write('readerSN: $readerSN, ')
          ..write('manufactor: $manufactor, ')
          ..write('needUpload: $needUpload, ')
          ..write('originalValue: $originalValue')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      appId,
      patientId,
      deptId,
      index,
      value,
      measureTime,
      startTime,
      dataType,
      cgmSN,
      readerSN,
      manufactor,
      needUpload,
      originalValue);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CgmDataData &&
          other.id == this.id &&
          other.appId == this.appId &&
          other.patientId == this.patientId &&
          other.deptId == this.deptId &&
          other.index == this.index &&
          other.value == this.value &&
          other.measureTime == this.measureTime &&
          other.startTime == this.startTime &&
          other.dataType == this.dataType &&
          other.cgmSN == this.cgmSN &&
          other.readerSN == this.readerSN &&
          other.manufactor == this.manufactor &&
          other.needUpload == this.needUpload &&
          other.originalValue == this.originalValue);
}

class CgmDataCompanion extends UpdateCompanion<CgmDataData> {
  final Value<int?> id;
  final Value<int?> appId;
  final Value<int> patientId;
  final Value<int?> deptId;
  final Value<int> index;
  final Value<double> value;
  final Value<String> measureTime;
  final Value<String?> startTime;
  final Value<int> dataType;
  final Value<String> cgmSN;
  final Value<String?> readerSN;
  final Value<String> manufactor;
  final Value<bool> needUpload;
  final Value<double?> originalValue;
  const CgmDataCompanion({
    this.id = const Value.absent(),
    this.appId = const Value.absent(),
    this.patientId = const Value.absent(),
    this.deptId = const Value.absent(),
    this.index = const Value.absent(),
    this.value = const Value.absent(),
    this.measureTime = const Value.absent(),
    this.startTime = const Value.absent(),
    this.dataType = const Value.absent(),
    this.cgmSN = const Value.absent(),
    this.readerSN = const Value.absent(),
    this.manufactor = const Value.absent(),
    this.needUpload = const Value.absent(),
    this.originalValue = const Value.absent(),
  });
  CgmDataCompanion.insert({
    this.id = const Value.absent(),
    this.appId = const Value.absent(),
    required int patientId,
    this.deptId = const Value.absent(),
    required int index,
    required double value,
    required String measureTime,
    this.startTime = const Value.absent(),
    required int dataType,
    required String cgmSN,
    this.readerSN = const Value.absent(),
    required String manufactor,
    this.needUpload = const Value.absent(),
    this.originalValue = const Value.absent(),
  })  : patientId = Value(patientId),
        index = Value(index),
        value = Value(value),
        measureTime = Value(measureTime),
        dataType = Value(dataType),
        cgmSN = Value(cgmSN),
        manufactor = Value(manufactor);
  static Insertable<CgmDataData> custom({
    Expression<int>? id,
    Expression<int>? appId,
    Expression<int>? patientId,
    Expression<int>? deptId,
    Expression<int>? index,
    Expression<double>? value,
    Expression<String>? measureTime,
    Expression<String>? startTime,
    Expression<int>? dataType,
    Expression<String>? cgmSN,
    Expression<String>? readerSN,
    Expression<String>? manufactor,
    Expression<bool>? needUpload,
    Expression<double>? originalValue,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (appId != null) 'app_id': appId,
      if (patientId != null) 'patient_id': patientId,
      if (deptId != null) 'dept_id': deptId,
      if (index != null) 'index': index,
      if (value != null) 'value': value,
      if (measureTime != null) 'measure_time': measureTime,
      if (startTime != null) 'start_time': startTime,
      if (dataType != null) 'data_type': dataType,
      if (cgmSN != null) 'cgm_s_n': cgmSN,
      if (readerSN != null) 'reader_s_n': readerSN,
      if (manufactor != null) 'manufactor': manufactor,
      if (needUpload != null) 'need_upload': needUpload,
      if (originalValue != null) 'original_value': originalValue,
    });
  }

  CgmDataCompanion copyWith(
      {Value<int?>? id,
      Value<int?>? appId,
      Value<int>? patientId,
      Value<int?>? deptId,
      Value<int>? index,
      Value<double>? value,
      Value<String>? measureTime,
      Value<String?>? startTime,
      Value<int>? dataType,
      Value<String>? cgmSN,
      Value<String?>? readerSN,
      Value<String>? manufactor,
      Value<bool>? needUpload,
      Value<double?>? originalValue}) {
    return CgmDataCompanion(
      id: id ?? this.id,
      appId: appId ?? this.appId,
      patientId: patientId ?? this.patientId,
      deptId: deptId ?? this.deptId,
      index: index ?? this.index,
      value: value ?? this.value,
      measureTime: measureTime ?? this.measureTime,
      startTime: startTime ?? this.startTime,
      dataType: dataType ?? this.dataType,
      cgmSN: cgmSN ?? this.cgmSN,
      readerSN: readerSN ?? this.readerSN,
      manufactor: manufactor ?? this.manufactor,
      needUpload: needUpload ?? this.needUpload,
      originalValue: originalValue ?? this.originalValue,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (appId.present) {
      map['app_id'] = Variable<int>(appId.value);
    }
    if (patientId.present) {
      map['patient_id'] = Variable<int>(patientId.value);
    }
    if (deptId.present) {
      map['dept_id'] = Variable<int>(deptId.value);
    }
    if (index.present) {
      map['index'] = Variable<int>(index.value);
    }
    if (value.present) {
      map['value'] = Variable<double>(value.value);
    }
    if (measureTime.present) {
      map['measure_time'] = Variable<String>(measureTime.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<String>(startTime.value);
    }
    if (dataType.present) {
      map['data_type'] = Variable<int>(dataType.value);
    }
    if (cgmSN.present) {
      map['cgm_s_n'] = Variable<String>(cgmSN.value);
    }
    if (readerSN.present) {
      map['reader_s_n'] = Variable<String>(readerSN.value);
    }
    if (manufactor.present) {
      map['manufactor'] = Variable<String>(manufactor.value);
    }
    if (needUpload.present) {
      map['need_upload'] = Variable<bool>(needUpload.value);
    }
    if (originalValue.present) {
      map['original_value'] = Variable<double>(originalValue.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CgmDataCompanion(')
          ..write('id: $id, ')
          ..write('appId: $appId, ')
          ..write('patientId: $patientId, ')
          ..write('deptId: $deptId, ')
          ..write('index: $index, ')
          ..write('value: $value, ')
          ..write('measureTime: $measureTime, ')
          ..write('startTime: $startTime, ')
          ..write('dataType: $dataType, ')
          ..write('cgmSN: $cgmSN, ')
          ..write('readerSN: $readerSN, ')
          ..write('manufactor: $manufactor, ')
          ..write('needUpload: $needUpload, ')
          ..write('originalValue: $originalValue')
          ..write(')'))
        .toString();
  }
}

class $HSPatientModelTable extends HSPatientModel
    with TableInfo<$HSPatientModelTable, HSPatientModelData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HSPatientModelTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _patientIdMeta =
      const VerificationMeta('patientId');
  @override
  late final GeneratedColumn<int> patientId = GeneratedColumn<int>(
      'patient_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _patientNameMeta =
      const VerificationMeta('patientName');
  @override
  late final GeneratedColumn<String> patientName = GeneratedColumn<String>(
      'patient_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _mobileMeta = const VerificationMeta('mobile');
  @override
  late final GeneratedColumn<String> mobile = GeneratedColumn<String>(
      'mobile', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _bedNumMeta = const VerificationMeta('bedNum');
  @override
  late final GeneratedColumn<String> bedNum = GeneratedColumn<String>(
      'bed_num', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _doctorIdMeta =
      const VerificationMeta('doctorId');
  @override
  late final GeneratedColumn<int> doctorId = GeneratedColumn<int>(
      'doctor_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _doctorNameMeta =
      const VerificationMeta('doctorName');
  @override
  late final GeneratedColumn<String> doctorName = GeneratedColumn<String>(
      'doctor_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _meatureValueMeta =
      const VerificationMeta('meatureValue');
  @override
  late final GeneratedColumn<double> meatureValue = GeneratedColumn<double>(
      'meature_value', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _bloodGlucoseTypeMeta =
      const VerificationMeta('bloodGlucoseType');
  @override
  late final GeneratedColumn<int> bloodGlucoseType = GeneratedColumn<int>(
      'blood_glucose_type', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _measureTimeMeta =
      const VerificationMeta('measureTime');
  @override
  late final GeneratedColumn<String> measureTime = GeneratedColumn<String>(
      'measure_time', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _measurePeriodMeta =
      const VerificationMeta('measurePeriod');
  @override
  late final GeneratedColumn<String> measurePeriod = GeneratedColumn<String>(
      'measure_period', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _wristbandCodeMeta =
      const VerificationMeta('wristbandCode');
  @override
  late final GeneratedColumn<String> wristbandCode = GeneratedColumn<String>(
      'wristband_code', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _hospitalizedNumMeta =
      const VerificationMeta('hospitalizedNum');
  @override
  late final GeneratedColumn<String> hospitalizedNum = GeneratedColumn<String>(
      'hospitalized_num', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _deptNameMeta =
      const VerificationMeta('deptName');
  @override
  late final GeneratedColumn<String> deptName = GeneratedColumn<String>(
      'dept_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _parentDeptIdMeta =
      const VerificationMeta('parentDeptId');
  @override
  late final GeneratedColumn<int> parentDeptId = GeneratedColumn<int>(
      'parent_dept_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _deptIdMeta = const VerificationMeta('deptId');
  @override
  late final GeneratedColumn<String> deptId = GeneratedColumn<String>(
      'dept_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _measurePeriodNameMeta =
      const VerificationMeta('measurePeriodName');
  @override
  late final GeneratedColumn<String> measurePeriodName =
      GeneratedColumn<String>('measure_period_name', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _adviceNameMeta =
      const VerificationMeta('adviceName');
  @override
  late final GeneratedColumn<String> adviceName = GeneratedColumn<String>(
      'advice_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _taskNumberMeta =
      const VerificationMeta('taskNumber');
  @override
  late final GeneratedColumn<int> taskNumber = GeneratedColumn<int>(
      'task_number', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _birthMeta = const VerificationMeta('birth');
  @override
  late final GeneratedColumn<String> birth = GeneratedColumn<String>(
      'birth', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _ageMeta = const VerificationMeta('age');
  @override
  late final GeneratedColumn<int> age = GeneratedColumn<int>(
      'age', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _cgmSnMeta = const VerificationMeta('cgmSn');
  @override
  late final GeneratedColumn<String> cgmSn = GeneratedColumn<String>(
      'cgm_sn', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _cgmStartTimeMeta =
      const VerificationMeta('cgmStartTime');
  @override
  late final GeneratedColumn<String> cgmStartTime = GeneratedColumn<String>(
      'cgm_start_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _cgmStudyStatusMeta =
      const VerificationMeta('cgmStudyStatus');
  @override
  late final GeneratedColumn<int> cgmStudyStatus = GeneratedColumn<int>(
      'cgm_study_status', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _cgmDataOffsetMeta =
      const VerificationMeta('cgmDataOffset');
  @override
  late final GeneratedColumn<int> cgmDataOffset = GeneratedColumn<int>(
      'cgm_data_offset', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _cgmStatusMeta =
      const VerificationMeta('cgmStatus');
  @override
  late final GeneratedColumn<int> cgmStatus = GeneratedColumn<int>(
      'cgm_status', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _sexMeta = const VerificationMeta('sex');
  @override
  late final GeneratedColumn<String> sex = GeneratedColumn<String>(
      'sex', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _idCardMeta = const VerificationMeta('idCard');
  @override
  late final GeneratedColumn<String> idCard = GeneratedColumn<String>(
      'id_card', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _identificationCodeMeta =
      const VerificationMeta('identificationCode');
  @override
  late final GeneratedColumn<String> identificationCode =
      GeneratedColumn<String>('identification_code', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _diabetesTypeMeta =
      const VerificationMeta('diabetesType');
  @override
  late final GeneratedColumn<String> diabetesType = GeneratedColumn<String>(
      'diabetes_type', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _hospitalIdMeta =
      const VerificationMeta('hospitalId');
  @override
  late final GeneratedColumn<String> hospitalId = GeneratedColumn<String>(
      'hospital_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _hospitalNameMeta =
      const VerificationMeta('hospitalName');
  @override
  late final GeneratedColumn<String> hospitalName = GeneratedColumn<String>(
      'hospital_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sensorTypeMeta =
      const VerificationMeta('sensorType');
  @override
  late final GeneratedColumn<int> sensorType = GeneratedColumn<int>(
      'sensor_type', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _aiUserIdMeta =
      const VerificationMeta('aiUserId');
  @override
  late final GeneratedColumn<String> aiUserId = GeneratedColumn<String>(
      'ai_user_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        patientId,
        patientName,
        mobile,
        bedNum,
        doctorId,
        doctorName,
        meatureValue,
        bloodGlucoseType,
        measureTime,
        measurePeriod,
        wristbandCode,
        hospitalizedNum,
        deptName,
        parentDeptId,
        deptId,
        measurePeriodName,
        adviceName,
        taskNumber,
        birth,
        age,
        cgmSn,
        cgmStartTime,
        cgmStudyStatus,
        cgmDataOffset,
        cgmStatus,
        sex,
        idCard,
        identificationCode,
        diabetesType,
        hospitalId,
        hospitalName,
        sensorType,
        aiUserId
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'h_s_patient_model';
  @override
  VerificationContext validateIntegrity(Insertable<HSPatientModelData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('patient_id')) {
      context.handle(_patientIdMeta,
          patientId.isAcceptableOrUnknown(data['patient_id']!, _patientIdMeta));
    } else if (isInserting) {
      context.missing(_patientIdMeta);
    }
    if (data.containsKey('patient_name')) {
      context.handle(
          _patientNameMeta,
          patientName.isAcceptableOrUnknown(
              data['patient_name']!, _patientNameMeta));
    } else if (isInserting) {
      context.missing(_patientNameMeta);
    }
    if (data.containsKey('mobile')) {
      context.handle(_mobileMeta,
          mobile.isAcceptableOrUnknown(data['mobile']!, _mobileMeta));
    }
    if (data.containsKey('bed_num')) {
      context.handle(_bedNumMeta,
          bedNum.isAcceptableOrUnknown(data['bed_num']!, _bedNumMeta));
    }
    if (data.containsKey('doctor_id')) {
      context.handle(_doctorIdMeta,
          doctorId.isAcceptableOrUnknown(data['doctor_id']!, _doctorIdMeta));
    }
    if (data.containsKey('doctor_name')) {
      context.handle(
          _doctorNameMeta,
          doctorName.isAcceptableOrUnknown(
              data['doctor_name']!, _doctorNameMeta));
    }
    if (data.containsKey('meature_value')) {
      context.handle(
          _meatureValueMeta,
          meatureValue.isAcceptableOrUnknown(
              data['meature_value']!, _meatureValueMeta));
    }
    if (data.containsKey('blood_glucose_type')) {
      context.handle(
          _bloodGlucoseTypeMeta,
          bloodGlucoseType.isAcceptableOrUnknown(
              data['blood_glucose_type']!, _bloodGlucoseTypeMeta));
    }
    if (data.containsKey('measure_time')) {
      context.handle(
          _measureTimeMeta,
          measureTime.isAcceptableOrUnknown(
              data['measure_time']!, _measureTimeMeta));
    }
    if (data.containsKey('measure_period')) {
      context.handle(
          _measurePeriodMeta,
          measurePeriod.isAcceptableOrUnknown(
              data['measure_period']!, _measurePeriodMeta));
    }
    if (data.containsKey('wristband_code')) {
      context.handle(
          _wristbandCodeMeta,
          wristbandCode.isAcceptableOrUnknown(
              data['wristband_code']!, _wristbandCodeMeta));
    }
    if (data.containsKey('hospitalized_num')) {
      context.handle(
          _hospitalizedNumMeta,
          hospitalizedNum.isAcceptableOrUnknown(
              data['hospitalized_num']!, _hospitalizedNumMeta));
    }
    if (data.containsKey('dept_name')) {
      context.handle(_deptNameMeta,
          deptName.isAcceptableOrUnknown(data['dept_name']!, _deptNameMeta));
    }
    if (data.containsKey('parent_dept_id')) {
      context.handle(
          _parentDeptIdMeta,
          parentDeptId.isAcceptableOrUnknown(
              data['parent_dept_id']!, _parentDeptIdMeta));
    }
    if (data.containsKey('dept_id')) {
      context.handle(_deptIdMeta,
          deptId.isAcceptableOrUnknown(data['dept_id']!, _deptIdMeta));
    }
    if (data.containsKey('measure_period_name')) {
      context.handle(
          _measurePeriodNameMeta,
          measurePeriodName.isAcceptableOrUnknown(
              data['measure_period_name']!, _measurePeriodNameMeta));
    }
    if (data.containsKey('advice_name')) {
      context.handle(
          _adviceNameMeta,
          adviceName.isAcceptableOrUnknown(
              data['advice_name']!, _adviceNameMeta));
    }
    if (data.containsKey('task_number')) {
      context.handle(
          _taskNumberMeta,
          taskNumber.isAcceptableOrUnknown(
              data['task_number']!, _taskNumberMeta));
    }
    if (data.containsKey('birth')) {
      context.handle(
          _birthMeta, birth.isAcceptableOrUnknown(data['birth']!, _birthMeta));
    }
    if (data.containsKey('age')) {
      context.handle(
          _ageMeta, age.isAcceptableOrUnknown(data['age']!, _ageMeta));
    }
    if (data.containsKey('cgm_sn')) {
      context.handle(
          _cgmSnMeta, cgmSn.isAcceptableOrUnknown(data['cgm_sn']!, _cgmSnMeta));
    } else if (isInserting) {
      context.missing(_cgmSnMeta);
    }
    if (data.containsKey('cgm_start_time')) {
      context.handle(
          _cgmStartTimeMeta,
          cgmStartTime.isAcceptableOrUnknown(
              data['cgm_start_time']!, _cgmStartTimeMeta));
    } else if (isInserting) {
      context.missing(_cgmStartTimeMeta);
    }
    if (data.containsKey('cgm_study_status')) {
      context.handle(
          _cgmStudyStatusMeta,
          cgmStudyStatus.isAcceptableOrUnknown(
              data['cgm_study_status']!, _cgmStudyStatusMeta));
    } else if (isInserting) {
      context.missing(_cgmStudyStatusMeta);
    }
    if (data.containsKey('cgm_data_offset')) {
      context.handle(
          _cgmDataOffsetMeta,
          cgmDataOffset.isAcceptableOrUnknown(
              data['cgm_data_offset']!, _cgmDataOffsetMeta));
    } else if (isInserting) {
      context.missing(_cgmDataOffsetMeta);
    }
    if (data.containsKey('cgm_status')) {
      context.handle(_cgmStatusMeta,
          cgmStatus.isAcceptableOrUnknown(data['cgm_status']!, _cgmStatusMeta));
    }
    if (data.containsKey('sex')) {
      context.handle(
          _sexMeta, sex.isAcceptableOrUnknown(data['sex']!, _sexMeta));
    }
    if (data.containsKey('id_card')) {
      context.handle(_idCardMeta,
          idCard.isAcceptableOrUnknown(data['id_card']!, _idCardMeta));
    }
    if (data.containsKey('identification_code')) {
      context.handle(
          _identificationCodeMeta,
          identificationCode.isAcceptableOrUnknown(
              data['identification_code']!, _identificationCodeMeta));
    }
    if (data.containsKey('diabetes_type')) {
      context.handle(
          _diabetesTypeMeta,
          diabetesType.isAcceptableOrUnknown(
              data['diabetes_type']!, _diabetesTypeMeta));
    }
    if (data.containsKey('hospital_id')) {
      context.handle(
          _hospitalIdMeta,
          hospitalId.isAcceptableOrUnknown(
              data['hospital_id']!, _hospitalIdMeta));
    }
    if (data.containsKey('hospital_name')) {
      context.handle(
          _hospitalNameMeta,
          hospitalName.isAcceptableOrUnknown(
              data['hospital_name']!, _hospitalNameMeta));
    }
    if (data.containsKey('sensor_type')) {
      context.handle(
          _sensorTypeMeta,
          sensorType.isAcceptableOrUnknown(
              data['sensor_type']!, _sensorTypeMeta));
    }
    if (data.containsKey('ai_user_id')) {
      context.handle(_aiUserIdMeta,
          aiUserId.isAcceptableOrUnknown(data['ai_user_id']!, _aiUserIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  HSPatientModelData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HSPatientModelData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      patientId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}patient_id'])!,
      patientName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}patient_name'])!,
      mobile: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}mobile']),
      bedNum: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}bed_num']),
      doctorId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}doctor_id']),
      doctorName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}doctor_name']),
      meatureValue: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}meature_value']),
      bloodGlucoseType: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}blood_glucose_type']),
      measureTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measure_time']),
      measurePeriod: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measure_period']),
      wristbandCode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wristband_code']),
      hospitalizedNum: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}hospitalized_num']),
      deptName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}dept_name']),
      parentDeptId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}parent_dept_id']),
      deptId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}dept_id']),
      measurePeriodName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}measure_period_name']),
      adviceName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}advice_name']),
      taskNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}task_number']),
      birth: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}birth']),
      age: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}age']),
      cgmSn: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cgm_sn'])!,
      cgmStartTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cgm_start_time'])!,
      cgmStudyStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}cgm_study_status'])!,
      cgmDataOffset: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}cgm_data_offset'])!,
      cgmStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}cgm_status']),
      sex: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sex']),
      idCard: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id_card']),
      identificationCode: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}identification_code']),
      diabetesType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}diabetes_type']),
      hospitalId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hospital_id']),
      hospitalName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hospital_name']),
      sensorType: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}sensor_type']),
      aiUserId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ai_user_id']),
    );
  }

  @override
  $HSPatientModelTable createAlias(String alias) {
    return $HSPatientModelTable(attachedDatabase, alias);
  }
}

class HSPatientModelData extends DataClass
    implements Insertable<HSPatientModelData> {
  final int id;
  final int patientId;
  final String patientName;
  final String? mobile;
  final String? bedNum;
  final int? doctorId;
  final String? doctorName;
  final double? meatureValue;
  final int? bloodGlucoseType;
  final String? measureTime;
  final String? measurePeriod;
  final String? wristbandCode;
  final String? hospitalizedNum;
  final String? deptName;
  final int? parentDeptId;
  final String? deptId;
  final String? measurePeriodName;
  final String? adviceName;
  final int? taskNumber;
  final String? birth;
  final int? age;
  final String cgmSn;
  final String cgmStartTime;
  final int cgmStudyStatus;
  final int cgmDataOffset;
  final int? cgmStatus;
  final String? sex;
  final String? idCard;
  final String? identificationCode;
  final String? diabetesType;
  final String? hospitalId;
  final String? hospitalName;
  final int? sensorType;
  final String? aiUserId;
  const HSPatientModelData(
      {required this.id,
      required this.patientId,
      required this.patientName,
      this.mobile,
      this.bedNum,
      this.doctorId,
      this.doctorName,
      this.meatureValue,
      this.bloodGlucoseType,
      this.measureTime,
      this.measurePeriod,
      this.wristbandCode,
      this.hospitalizedNum,
      this.deptName,
      this.parentDeptId,
      this.deptId,
      this.measurePeriodName,
      this.adviceName,
      this.taskNumber,
      this.birth,
      this.age,
      required this.cgmSn,
      required this.cgmStartTime,
      required this.cgmStudyStatus,
      required this.cgmDataOffset,
      this.cgmStatus,
      this.sex,
      this.idCard,
      this.identificationCode,
      this.diabetesType,
      this.hospitalId,
      this.hospitalName,
      this.sensorType,
      this.aiUserId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['patient_id'] = Variable<int>(patientId);
    map['patient_name'] = Variable<String>(patientName);
    if (!nullToAbsent || mobile != null) {
      map['mobile'] = Variable<String>(mobile);
    }
    if (!nullToAbsent || bedNum != null) {
      map['bed_num'] = Variable<String>(bedNum);
    }
    if (!nullToAbsent || doctorId != null) {
      map['doctor_id'] = Variable<int>(doctorId);
    }
    if (!nullToAbsent || doctorName != null) {
      map['doctor_name'] = Variable<String>(doctorName);
    }
    if (!nullToAbsent || meatureValue != null) {
      map['meature_value'] = Variable<double>(meatureValue);
    }
    if (!nullToAbsent || bloodGlucoseType != null) {
      map['blood_glucose_type'] = Variable<int>(bloodGlucoseType);
    }
    if (!nullToAbsent || measureTime != null) {
      map['measure_time'] = Variable<String>(measureTime);
    }
    if (!nullToAbsent || measurePeriod != null) {
      map['measure_period'] = Variable<String>(measurePeriod);
    }
    if (!nullToAbsent || wristbandCode != null) {
      map['wristband_code'] = Variable<String>(wristbandCode);
    }
    if (!nullToAbsent || hospitalizedNum != null) {
      map['hospitalized_num'] = Variable<String>(hospitalizedNum);
    }
    if (!nullToAbsent || deptName != null) {
      map['dept_name'] = Variable<String>(deptName);
    }
    if (!nullToAbsent || parentDeptId != null) {
      map['parent_dept_id'] = Variable<int>(parentDeptId);
    }
    if (!nullToAbsent || deptId != null) {
      map['dept_id'] = Variable<String>(deptId);
    }
    if (!nullToAbsent || measurePeriodName != null) {
      map['measure_period_name'] = Variable<String>(measurePeriodName);
    }
    if (!nullToAbsent || adviceName != null) {
      map['advice_name'] = Variable<String>(adviceName);
    }
    if (!nullToAbsent || taskNumber != null) {
      map['task_number'] = Variable<int>(taskNumber);
    }
    if (!nullToAbsent || birth != null) {
      map['birth'] = Variable<String>(birth);
    }
    if (!nullToAbsent || age != null) {
      map['age'] = Variable<int>(age);
    }
    map['cgm_sn'] = Variable<String>(cgmSn);
    map['cgm_start_time'] = Variable<String>(cgmStartTime);
    map['cgm_study_status'] = Variable<int>(cgmStudyStatus);
    map['cgm_data_offset'] = Variable<int>(cgmDataOffset);
    if (!nullToAbsent || cgmStatus != null) {
      map['cgm_status'] = Variable<int>(cgmStatus);
    }
    if (!nullToAbsent || sex != null) {
      map['sex'] = Variable<String>(sex);
    }
    if (!nullToAbsent || idCard != null) {
      map['id_card'] = Variable<String>(idCard);
    }
    if (!nullToAbsent || identificationCode != null) {
      map['identification_code'] = Variable<String>(identificationCode);
    }
    if (!nullToAbsent || diabetesType != null) {
      map['diabetes_type'] = Variable<String>(diabetesType);
    }
    if (!nullToAbsent || hospitalId != null) {
      map['hospital_id'] = Variable<String>(hospitalId);
    }
    if (!nullToAbsent || hospitalName != null) {
      map['hospital_name'] = Variable<String>(hospitalName);
    }
    if (!nullToAbsent || sensorType != null) {
      map['sensor_type'] = Variable<int>(sensorType);
    }
    if (!nullToAbsent || aiUserId != null) {
      map['ai_user_id'] = Variable<String>(aiUserId);
    }
    return map;
  }

  HSPatientModelCompanion toCompanion(bool nullToAbsent) {
    return HSPatientModelCompanion(
      id: Value(id),
      patientId: Value(patientId),
      patientName: Value(patientName),
      mobile:
          mobile == null && nullToAbsent ? const Value.absent() : Value(mobile),
      bedNum:
          bedNum == null && nullToAbsent ? const Value.absent() : Value(bedNum),
      doctorId: doctorId == null && nullToAbsent
          ? const Value.absent()
          : Value(doctorId),
      doctorName: doctorName == null && nullToAbsent
          ? const Value.absent()
          : Value(doctorName),
      meatureValue: meatureValue == null && nullToAbsent
          ? const Value.absent()
          : Value(meatureValue),
      bloodGlucoseType: bloodGlucoseType == null && nullToAbsent
          ? const Value.absent()
          : Value(bloodGlucoseType),
      measureTime: measureTime == null && nullToAbsent
          ? const Value.absent()
          : Value(measureTime),
      measurePeriod: measurePeriod == null && nullToAbsent
          ? const Value.absent()
          : Value(measurePeriod),
      wristbandCode: wristbandCode == null && nullToAbsent
          ? const Value.absent()
          : Value(wristbandCode),
      hospitalizedNum: hospitalizedNum == null && nullToAbsent
          ? const Value.absent()
          : Value(hospitalizedNum),
      deptName: deptName == null && nullToAbsent
          ? const Value.absent()
          : Value(deptName),
      parentDeptId: parentDeptId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentDeptId),
      deptId:
          deptId == null && nullToAbsent ? const Value.absent() : Value(deptId),
      measurePeriodName: measurePeriodName == null && nullToAbsent
          ? const Value.absent()
          : Value(measurePeriodName),
      adviceName: adviceName == null && nullToAbsent
          ? const Value.absent()
          : Value(adviceName),
      taskNumber: taskNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(taskNumber),
      birth:
          birth == null && nullToAbsent ? const Value.absent() : Value(birth),
      age: age == null && nullToAbsent ? const Value.absent() : Value(age),
      cgmSn: Value(cgmSn),
      cgmStartTime: Value(cgmStartTime),
      cgmStudyStatus: Value(cgmStudyStatus),
      cgmDataOffset: Value(cgmDataOffset),
      cgmStatus: cgmStatus == null && nullToAbsent
          ? const Value.absent()
          : Value(cgmStatus),
      sex: sex == null && nullToAbsent ? const Value.absent() : Value(sex),
      idCard:
          idCard == null && nullToAbsent ? const Value.absent() : Value(idCard),
      identificationCode: identificationCode == null && nullToAbsent
          ? const Value.absent()
          : Value(identificationCode),
      diabetesType: diabetesType == null && nullToAbsent
          ? const Value.absent()
          : Value(diabetesType),
      hospitalId: hospitalId == null && nullToAbsent
          ? const Value.absent()
          : Value(hospitalId),
      hospitalName: hospitalName == null && nullToAbsent
          ? const Value.absent()
          : Value(hospitalName),
      sensorType: sensorType == null && nullToAbsent
          ? const Value.absent()
          : Value(sensorType),
      aiUserId: aiUserId == null && nullToAbsent
          ? const Value.absent()
          : Value(aiUserId),
    );
  }

  factory HSPatientModelData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HSPatientModelData(
      id: serializer.fromJson<int>(json['id']),
      patientId: serializer.fromJson<int>(json['patientId']),
      patientName: serializer.fromJson<String>(json['patientName']),
      mobile: serializer.fromJson<String?>(json['mobile']),
      bedNum: serializer.fromJson<String?>(json['bedNum']),
      doctorId: serializer.fromJson<int?>(json['doctorId']),
      doctorName: serializer.fromJson<String?>(json['doctorName']),
      meatureValue: serializer.fromJson<double?>(json['meatureValue']),
      bloodGlucoseType: serializer.fromJson<int?>(json['bloodGlucoseType']),
      measureTime: serializer.fromJson<String?>(json['measureTime']),
      measurePeriod: serializer.fromJson<String?>(json['measurePeriod']),
      wristbandCode: serializer.fromJson<String?>(json['wristbandCode']),
      hospitalizedNum: serializer.fromJson<String?>(json['hospitalizedNum']),
      deptName: serializer.fromJson<String?>(json['deptName']),
      parentDeptId: serializer.fromJson<int?>(json['parentDeptId']),
      deptId: serializer.fromJson<String?>(json['deptId']),
      measurePeriodName:
          serializer.fromJson<String?>(json['measurePeriodName']),
      adviceName: serializer.fromJson<String?>(json['adviceName']),
      taskNumber: serializer.fromJson<int?>(json['taskNumber']),
      birth: serializer.fromJson<String?>(json['birth']),
      age: serializer.fromJson<int?>(json['age']),
      cgmSn: serializer.fromJson<String>(json['cgmSn']),
      cgmStartTime: serializer.fromJson<String>(json['cgmStartTime']),
      cgmStudyStatus: serializer.fromJson<int>(json['cgmStudyStatus']),
      cgmDataOffset: serializer.fromJson<int>(json['cgmDataOffset']),
      cgmStatus: serializer.fromJson<int?>(json['cgmStatus']),
      sex: serializer.fromJson<String?>(json['sex']),
      idCard: serializer.fromJson<String?>(json['idCard']),
      identificationCode:
          serializer.fromJson<String?>(json['identificationCode']),
      diabetesType: serializer.fromJson<String?>(json['diabetesType']),
      hospitalId: serializer.fromJson<String?>(json['hospitalId']),
      hospitalName: serializer.fromJson<String?>(json['hospitalName']),
      sensorType: serializer.fromJson<int?>(json['sensorType']),
      aiUserId: serializer.fromJson<String?>(json['aiUserId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'patientId': serializer.toJson<int>(patientId),
      'patientName': serializer.toJson<String>(patientName),
      'mobile': serializer.toJson<String?>(mobile),
      'bedNum': serializer.toJson<String?>(bedNum),
      'doctorId': serializer.toJson<int?>(doctorId),
      'doctorName': serializer.toJson<String?>(doctorName),
      'meatureValue': serializer.toJson<double?>(meatureValue),
      'bloodGlucoseType': serializer.toJson<int?>(bloodGlucoseType),
      'measureTime': serializer.toJson<String?>(measureTime),
      'measurePeriod': serializer.toJson<String?>(measurePeriod),
      'wristbandCode': serializer.toJson<String?>(wristbandCode),
      'hospitalizedNum': serializer.toJson<String?>(hospitalizedNum),
      'deptName': serializer.toJson<String?>(deptName),
      'parentDeptId': serializer.toJson<int?>(parentDeptId),
      'deptId': serializer.toJson<String?>(deptId),
      'measurePeriodName': serializer.toJson<String?>(measurePeriodName),
      'adviceName': serializer.toJson<String?>(adviceName),
      'taskNumber': serializer.toJson<int?>(taskNumber),
      'birth': serializer.toJson<String?>(birth),
      'age': serializer.toJson<int?>(age),
      'cgmSn': serializer.toJson<String>(cgmSn),
      'cgmStartTime': serializer.toJson<String>(cgmStartTime),
      'cgmStudyStatus': serializer.toJson<int>(cgmStudyStatus),
      'cgmDataOffset': serializer.toJson<int>(cgmDataOffset),
      'cgmStatus': serializer.toJson<int?>(cgmStatus),
      'sex': serializer.toJson<String?>(sex),
      'idCard': serializer.toJson<String?>(idCard),
      'identificationCode': serializer.toJson<String?>(identificationCode),
      'diabetesType': serializer.toJson<String?>(diabetesType),
      'hospitalId': serializer.toJson<String?>(hospitalId),
      'hospitalName': serializer.toJson<String?>(hospitalName),
      'sensorType': serializer.toJson<int?>(sensorType),
      'aiUserId': serializer.toJson<String?>(aiUserId),
    };
  }

  HSPatientModelData copyWith(
          {int? id,
          int? patientId,
          String? patientName,
          Value<String?> mobile = const Value.absent(),
          Value<String?> bedNum = const Value.absent(),
          Value<int?> doctorId = const Value.absent(),
          Value<String?> doctorName = const Value.absent(),
          Value<double?> meatureValue = const Value.absent(),
          Value<int?> bloodGlucoseType = const Value.absent(),
          Value<String?> measureTime = const Value.absent(),
          Value<String?> measurePeriod = const Value.absent(),
          Value<String?> wristbandCode = const Value.absent(),
          Value<String?> hospitalizedNum = const Value.absent(),
          Value<String?> deptName = const Value.absent(),
          Value<int?> parentDeptId = const Value.absent(),
          Value<String?> deptId = const Value.absent(),
          Value<String?> measurePeriodName = const Value.absent(),
          Value<String?> adviceName = const Value.absent(),
          Value<int?> taskNumber = const Value.absent(),
          Value<String?> birth = const Value.absent(),
          Value<int?> age = const Value.absent(),
          String? cgmSn,
          String? cgmStartTime,
          int? cgmStudyStatus,
          int? cgmDataOffset,
          Value<int?> cgmStatus = const Value.absent(),
          Value<String?> sex = const Value.absent(),
          Value<String?> idCard = const Value.absent(),
          Value<String?> identificationCode = const Value.absent(),
          Value<String?> diabetesType = const Value.absent(),
          Value<String?> hospitalId = const Value.absent(),
          Value<String?> hospitalName = const Value.absent(),
          Value<int?> sensorType = const Value.absent(),
          Value<String?> aiUserId = const Value.absent()}) =>
      HSPatientModelData(
        id: id ?? this.id,
        patientId: patientId ?? this.patientId,
        patientName: patientName ?? this.patientName,
        mobile: mobile.present ? mobile.value : this.mobile,
        bedNum: bedNum.present ? bedNum.value : this.bedNum,
        doctorId: doctorId.present ? doctorId.value : this.doctorId,
        doctorName: doctorName.present ? doctorName.value : this.doctorName,
        meatureValue:
            meatureValue.present ? meatureValue.value : this.meatureValue,
        bloodGlucoseType: bloodGlucoseType.present
            ? bloodGlucoseType.value
            : this.bloodGlucoseType,
        measureTime: measureTime.present ? measureTime.value : this.measureTime,
        measurePeriod:
            measurePeriod.present ? measurePeriod.value : this.measurePeriod,
        wristbandCode:
            wristbandCode.present ? wristbandCode.value : this.wristbandCode,
        hospitalizedNum: hospitalizedNum.present
            ? hospitalizedNum.value
            : this.hospitalizedNum,
        deptName: deptName.present ? deptName.value : this.deptName,
        parentDeptId:
            parentDeptId.present ? parentDeptId.value : this.parentDeptId,
        deptId: deptId.present ? deptId.value : this.deptId,
        measurePeriodName: measurePeriodName.present
            ? measurePeriodName.value
            : this.measurePeriodName,
        adviceName: adviceName.present ? adviceName.value : this.adviceName,
        taskNumber: taskNumber.present ? taskNumber.value : this.taskNumber,
        birth: birth.present ? birth.value : this.birth,
        age: age.present ? age.value : this.age,
        cgmSn: cgmSn ?? this.cgmSn,
        cgmStartTime: cgmStartTime ?? this.cgmStartTime,
        cgmStudyStatus: cgmStudyStatus ?? this.cgmStudyStatus,
        cgmDataOffset: cgmDataOffset ?? this.cgmDataOffset,
        cgmStatus: cgmStatus.present ? cgmStatus.value : this.cgmStatus,
        sex: sex.present ? sex.value : this.sex,
        idCard: idCard.present ? idCard.value : this.idCard,
        identificationCode: identificationCode.present
            ? identificationCode.value
            : this.identificationCode,
        diabetesType:
            diabetesType.present ? diabetesType.value : this.diabetesType,
        hospitalId: hospitalId.present ? hospitalId.value : this.hospitalId,
        hospitalName:
            hospitalName.present ? hospitalName.value : this.hospitalName,
        sensorType: sensorType.present ? sensorType.value : this.sensorType,
        aiUserId: aiUserId.present ? aiUserId.value : this.aiUserId,
      );
  HSPatientModelData copyWithCompanion(HSPatientModelCompanion data) {
    return HSPatientModelData(
      id: data.id.present ? data.id.value : this.id,
      patientId: data.patientId.present ? data.patientId.value : this.patientId,
      patientName:
          data.patientName.present ? data.patientName.value : this.patientName,
      mobile: data.mobile.present ? data.mobile.value : this.mobile,
      bedNum: data.bedNum.present ? data.bedNum.value : this.bedNum,
      doctorId: data.doctorId.present ? data.doctorId.value : this.doctorId,
      doctorName:
          data.doctorName.present ? data.doctorName.value : this.doctorName,
      meatureValue: data.meatureValue.present
          ? data.meatureValue.value
          : this.meatureValue,
      bloodGlucoseType: data.bloodGlucoseType.present
          ? data.bloodGlucoseType.value
          : this.bloodGlucoseType,
      measureTime:
          data.measureTime.present ? data.measureTime.value : this.measureTime,
      measurePeriod: data.measurePeriod.present
          ? data.measurePeriod.value
          : this.measurePeriod,
      wristbandCode: data.wristbandCode.present
          ? data.wristbandCode.value
          : this.wristbandCode,
      hospitalizedNum: data.hospitalizedNum.present
          ? data.hospitalizedNum.value
          : this.hospitalizedNum,
      deptName: data.deptName.present ? data.deptName.value : this.deptName,
      parentDeptId: data.parentDeptId.present
          ? data.parentDeptId.value
          : this.parentDeptId,
      deptId: data.deptId.present ? data.deptId.value : this.deptId,
      measurePeriodName: data.measurePeriodName.present
          ? data.measurePeriodName.value
          : this.measurePeriodName,
      adviceName:
          data.adviceName.present ? data.adviceName.value : this.adviceName,
      taskNumber:
          data.taskNumber.present ? data.taskNumber.value : this.taskNumber,
      birth: data.birth.present ? data.birth.value : this.birth,
      age: data.age.present ? data.age.value : this.age,
      cgmSn: data.cgmSn.present ? data.cgmSn.value : this.cgmSn,
      cgmStartTime: data.cgmStartTime.present
          ? data.cgmStartTime.value
          : this.cgmStartTime,
      cgmStudyStatus: data.cgmStudyStatus.present
          ? data.cgmStudyStatus.value
          : this.cgmStudyStatus,
      cgmDataOffset: data.cgmDataOffset.present
          ? data.cgmDataOffset.value
          : this.cgmDataOffset,
      cgmStatus: data.cgmStatus.present ? data.cgmStatus.value : this.cgmStatus,
      sex: data.sex.present ? data.sex.value : this.sex,
      idCard: data.idCard.present ? data.idCard.value : this.idCard,
      identificationCode: data.identificationCode.present
          ? data.identificationCode.value
          : this.identificationCode,
      diabetesType: data.diabetesType.present
          ? data.diabetesType.value
          : this.diabetesType,
      hospitalId:
          data.hospitalId.present ? data.hospitalId.value : this.hospitalId,
      hospitalName: data.hospitalName.present
          ? data.hospitalName.value
          : this.hospitalName,
      sensorType:
          data.sensorType.present ? data.sensorType.value : this.sensorType,
      aiUserId: data.aiUserId.present ? data.aiUserId.value : this.aiUserId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HSPatientModelData(')
          ..write('id: $id, ')
          ..write('patientId: $patientId, ')
          ..write('patientName: $patientName, ')
          ..write('mobile: $mobile, ')
          ..write('bedNum: $bedNum, ')
          ..write('doctorId: $doctorId, ')
          ..write('doctorName: $doctorName, ')
          ..write('meatureValue: $meatureValue, ')
          ..write('bloodGlucoseType: $bloodGlucoseType, ')
          ..write('measureTime: $measureTime, ')
          ..write('measurePeriod: $measurePeriod, ')
          ..write('wristbandCode: $wristbandCode, ')
          ..write('hospitalizedNum: $hospitalizedNum, ')
          ..write('deptName: $deptName, ')
          ..write('parentDeptId: $parentDeptId, ')
          ..write('deptId: $deptId, ')
          ..write('measurePeriodName: $measurePeriodName, ')
          ..write('adviceName: $adviceName, ')
          ..write('taskNumber: $taskNumber, ')
          ..write('birth: $birth, ')
          ..write('age: $age, ')
          ..write('cgmSn: $cgmSn, ')
          ..write('cgmStartTime: $cgmStartTime, ')
          ..write('cgmStudyStatus: $cgmStudyStatus, ')
          ..write('cgmDataOffset: $cgmDataOffset, ')
          ..write('cgmStatus: $cgmStatus, ')
          ..write('sex: $sex, ')
          ..write('idCard: $idCard, ')
          ..write('identificationCode: $identificationCode, ')
          ..write('diabetesType: $diabetesType, ')
          ..write('hospitalId: $hospitalId, ')
          ..write('hospitalName: $hospitalName, ')
          ..write('sensorType: $sensorType, ')
          ..write('aiUserId: $aiUserId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        patientId,
        patientName,
        mobile,
        bedNum,
        doctorId,
        doctorName,
        meatureValue,
        bloodGlucoseType,
        measureTime,
        measurePeriod,
        wristbandCode,
        hospitalizedNum,
        deptName,
        parentDeptId,
        deptId,
        measurePeriodName,
        adviceName,
        taskNumber,
        birth,
        age,
        cgmSn,
        cgmStartTime,
        cgmStudyStatus,
        cgmDataOffset,
        cgmStatus,
        sex,
        idCard,
        identificationCode,
        diabetesType,
        hospitalId,
        hospitalName,
        sensorType,
        aiUserId
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HSPatientModelData &&
          other.id == this.id &&
          other.patientId == this.patientId &&
          other.patientName == this.patientName &&
          other.mobile == this.mobile &&
          other.bedNum == this.bedNum &&
          other.doctorId == this.doctorId &&
          other.doctorName == this.doctorName &&
          other.meatureValue == this.meatureValue &&
          other.bloodGlucoseType == this.bloodGlucoseType &&
          other.measureTime == this.measureTime &&
          other.measurePeriod == this.measurePeriod &&
          other.wristbandCode == this.wristbandCode &&
          other.hospitalizedNum == this.hospitalizedNum &&
          other.deptName == this.deptName &&
          other.parentDeptId == this.parentDeptId &&
          other.deptId == this.deptId &&
          other.measurePeriodName == this.measurePeriodName &&
          other.adviceName == this.adviceName &&
          other.taskNumber == this.taskNumber &&
          other.birth == this.birth &&
          other.age == this.age &&
          other.cgmSn == this.cgmSn &&
          other.cgmStartTime == this.cgmStartTime &&
          other.cgmStudyStatus == this.cgmStudyStatus &&
          other.cgmDataOffset == this.cgmDataOffset &&
          other.cgmStatus == this.cgmStatus &&
          other.sex == this.sex &&
          other.idCard == this.idCard &&
          other.identificationCode == this.identificationCode &&
          other.diabetesType == this.diabetesType &&
          other.hospitalId == this.hospitalId &&
          other.hospitalName == this.hospitalName &&
          other.sensorType == this.sensorType &&
          other.aiUserId == this.aiUserId);
}

class HSPatientModelCompanion extends UpdateCompanion<HSPatientModelData> {
  final Value<int> id;
  final Value<int> patientId;
  final Value<String> patientName;
  final Value<String?> mobile;
  final Value<String?> bedNum;
  final Value<int?> doctorId;
  final Value<String?> doctorName;
  final Value<double?> meatureValue;
  final Value<int?> bloodGlucoseType;
  final Value<String?> measureTime;
  final Value<String?> measurePeriod;
  final Value<String?> wristbandCode;
  final Value<String?> hospitalizedNum;
  final Value<String?> deptName;
  final Value<int?> parentDeptId;
  final Value<String?> deptId;
  final Value<String?> measurePeriodName;
  final Value<String?> adviceName;
  final Value<int?> taskNumber;
  final Value<String?> birth;
  final Value<int?> age;
  final Value<String> cgmSn;
  final Value<String> cgmStartTime;
  final Value<int> cgmStudyStatus;
  final Value<int> cgmDataOffset;
  final Value<int?> cgmStatus;
  final Value<String?> sex;
  final Value<String?> idCard;
  final Value<String?> identificationCode;
  final Value<String?> diabetesType;
  final Value<String?> hospitalId;
  final Value<String?> hospitalName;
  final Value<int?> sensorType;
  final Value<String?> aiUserId;
  const HSPatientModelCompanion({
    this.id = const Value.absent(),
    this.patientId = const Value.absent(),
    this.patientName = const Value.absent(),
    this.mobile = const Value.absent(),
    this.bedNum = const Value.absent(),
    this.doctorId = const Value.absent(),
    this.doctorName = const Value.absent(),
    this.meatureValue = const Value.absent(),
    this.bloodGlucoseType = const Value.absent(),
    this.measureTime = const Value.absent(),
    this.measurePeriod = const Value.absent(),
    this.wristbandCode = const Value.absent(),
    this.hospitalizedNum = const Value.absent(),
    this.deptName = const Value.absent(),
    this.parentDeptId = const Value.absent(),
    this.deptId = const Value.absent(),
    this.measurePeriodName = const Value.absent(),
    this.adviceName = const Value.absent(),
    this.taskNumber = const Value.absent(),
    this.birth = const Value.absent(),
    this.age = const Value.absent(),
    this.cgmSn = const Value.absent(),
    this.cgmStartTime = const Value.absent(),
    this.cgmStudyStatus = const Value.absent(),
    this.cgmDataOffset = const Value.absent(),
    this.cgmStatus = const Value.absent(),
    this.sex = const Value.absent(),
    this.idCard = const Value.absent(),
    this.identificationCode = const Value.absent(),
    this.diabetesType = const Value.absent(),
    this.hospitalId = const Value.absent(),
    this.hospitalName = const Value.absent(),
    this.sensorType = const Value.absent(),
    this.aiUserId = const Value.absent(),
  });
  HSPatientModelCompanion.insert({
    this.id = const Value.absent(),
    required int patientId,
    required String patientName,
    this.mobile = const Value.absent(),
    this.bedNum = const Value.absent(),
    this.doctorId = const Value.absent(),
    this.doctorName = const Value.absent(),
    this.meatureValue = const Value.absent(),
    this.bloodGlucoseType = const Value.absent(),
    this.measureTime = const Value.absent(),
    this.measurePeriod = const Value.absent(),
    this.wristbandCode = const Value.absent(),
    this.hospitalizedNum = const Value.absent(),
    this.deptName = const Value.absent(),
    this.parentDeptId = const Value.absent(),
    this.deptId = const Value.absent(),
    this.measurePeriodName = const Value.absent(),
    this.adviceName = const Value.absent(),
    this.taskNumber = const Value.absent(),
    this.birth = const Value.absent(),
    this.age = const Value.absent(),
    required String cgmSn,
    required String cgmStartTime,
    required int cgmStudyStatus,
    required int cgmDataOffset,
    this.cgmStatus = const Value.absent(),
    this.sex = const Value.absent(),
    this.idCard = const Value.absent(),
    this.identificationCode = const Value.absent(),
    this.diabetesType = const Value.absent(),
    this.hospitalId = const Value.absent(),
    this.hospitalName = const Value.absent(),
    this.sensorType = const Value.absent(),
    this.aiUserId = const Value.absent(),
  })  : patientId = Value(patientId),
        patientName = Value(patientName),
        cgmSn = Value(cgmSn),
        cgmStartTime = Value(cgmStartTime),
        cgmStudyStatus = Value(cgmStudyStatus),
        cgmDataOffset = Value(cgmDataOffset);
  static Insertable<HSPatientModelData> custom({
    Expression<int>? id,
    Expression<int>? patientId,
    Expression<String>? patientName,
    Expression<String>? mobile,
    Expression<String>? bedNum,
    Expression<int>? doctorId,
    Expression<String>? doctorName,
    Expression<double>? meatureValue,
    Expression<int>? bloodGlucoseType,
    Expression<String>? measureTime,
    Expression<String>? measurePeriod,
    Expression<String>? wristbandCode,
    Expression<String>? hospitalizedNum,
    Expression<String>? deptName,
    Expression<int>? parentDeptId,
    Expression<String>? deptId,
    Expression<String>? measurePeriodName,
    Expression<String>? adviceName,
    Expression<int>? taskNumber,
    Expression<String>? birth,
    Expression<int>? age,
    Expression<String>? cgmSn,
    Expression<String>? cgmStartTime,
    Expression<int>? cgmStudyStatus,
    Expression<int>? cgmDataOffset,
    Expression<int>? cgmStatus,
    Expression<String>? sex,
    Expression<String>? idCard,
    Expression<String>? identificationCode,
    Expression<String>? diabetesType,
    Expression<String>? hospitalId,
    Expression<String>? hospitalName,
    Expression<int>? sensorType,
    Expression<String>? aiUserId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (patientId != null) 'patient_id': patientId,
      if (patientName != null) 'patient_name': patientName,
      if (mobile != null) 'mobile': mobile,
      if (bedNum != null) 'bed_num': bedNum,
      if (doctorId != null) 'doctor_id': doctorId,
      if (doctorName != null) 'doctor_name': doctorName,
      if (meatureValue != null) 'meature_value': meatureValue,
      if (bloodGlucoseType != null) 'blood_glucose_type': bloodGlucoseType,
      if (measureTime != null) 'measure_time': measureTime,
      if (measurePeriod != null) 'measure_period': measurePeriod,
      if (wristbandCode != null) 'wristband_code': wristbandCode,
      if (hospitalizedNum != null) 'hospitalized_num': hospitalizedNum,
      if (deptName != null) 'dept_name': deptName,
      if (parentDeptId != null) 'parent_dept_id': parentDeptId,
      if (deptId != null) 'dept_id': deptId,
      if (measurePeriodName != null) 'measure_period_name': measurePeriodName,
      if (adviceName != null) 'advice_name': adviceName,
      if (taskNumber != null) 'task_number': taskNumber,
      if (birth != null) 'birth': birth,
      if (age != null) 'age': age,
      if (cgmSn != null) 'cgm_sn': cgmSn,
      if (cgmStartTime != null) 'cgm_start_time': cgmStartTime,
      if (cgmStudyStatus != null) 'cgm_study_status': cgmStudyStatus,
      if (cgmDataOffset != null) 'cgm_data_offset': cgmDataOffset,
      if (cgmStatus != null) 'cgm_status': cgmStatus,
      if (sex != null) 'sex': sex,
      if (idCard != null) 'id_card': idCard,
      if (identificationCode != null) 'identification_code': identificationCode,
      if (diabetesType != null) 'diabetes_type': diabetesType,
      if (hospitalId != null) 'hospital_id': hospitalId,
      if (hospitalName != null) 'hospital_name': hospitalName,
      if (sensorType != null) 'sensor_type': sensorType,
      if (aiUserId != null) 'ai_user_id': aiUserId,
    });
  }

  HSPatientModelCompanion copyWith(
      {Value<int>? id,
      Value<int>? patientId,
      Value<String>? patientName,
      Value<String?>? mobile,
      Value<String?>? bedNum,
      Value<int?>? doctorId,
      Value<String?>? doctorName,
      Value<double?>? meatureValue,
      Value<int?>? bloodGlucoseType,
      Value<String?>? measureTime,
      Value<String?>? measurePeriod,
      Value<String?>? wristbandCode,
      Value<String?>? hospitalizedNum,
      Value<String?>? deptName,
      Value<int?>? parentDeptId,
      Value<String?>? deptId,
      Value<String?>? measurePeriodName,
      Value<String?>? adviceName,
      Value<int?>? taskNumber,
      Value<String?>? birth,
      Value<int?>? age,
      Value<String>? cgmSn,
      Value<String>? cgmStartTime,
      Value<int>? cgmStudyStatus,
      Value<int>? cgmDataOffset,
      Value<int?>? cgmStatus,
      Value<String?>? sex,
      Value<String?>? idCard,
      Value<String?>? identificationCode,
      Value<String?>? diabetesType,
      Value<String?>? hospitalId,
      Value<String?>? hospitalName,
      Value<int?>? sensorType,
      Value<String?>? aiUserId}) {
    return HSPatientModelCompanion(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      mobile: mobile ?? this.mobile,
      bedNum: bedNum ?? this.bedNum,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      meatureValue: meatureValue ?? this.meatureValue,
      bloodGlucoseType: bloodGlucoseType ?? this.bloodGlucoseType,
      measureTime: measureTime ?? this.measureTime,
      measurePeriod: measurePeriod ?? this.measurePeriod,
      wristbandCode: wristbandCode ?? this.wristbandCode,
      hospitalizedNum: hospitalizedNum ?? this.hospitalizedNum,
      deptName: deptName ?? this.deptName,
      parentDeptId: parentDeptId ?? this.parentDeptId,
      deptId: deptId ?? this.deptId,
      measurePeriodName: measurePeriodName ?? this.measurePeriodName,
      adviceName: adviceName ?? this.adviceName,
      taskNumber: taskNumber ?? this.taskNumber,
      birth: birth ?? this.birth,
      age: age ?? this.age,
      cgmSn: cgmSn ?? this.cgmSn,
      cgmStartTime: cgmStartTime ?? this.cgmStartTime,
      cgmStudyStatus: cgmStudyStatus ?? this.cgmStudyStatus,
      cgmDataOffset: cgmDataOffset ?? this.cgmDataOffset,
      cgmStatus: cgmStatus ?? this.cgmStatus,
      sex: sex ?? this.sex,
      idCard: idCard ?? this.idCard,
      identificationCode: identificationCode ?? this.identificationCode,
      diabetesType: diabetesType ?? this.diabetesType,
      hospitalId: hospitalId ?? this.hospitalId,
      hospitalName: hospitalName ?? this.hospitalName,
      sensorType: sensorType ?? this.sensorType,
      aiUserId: aiUserId ?? this.aiUserId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (patientId.present) {
      map['patient_id'] = Variable<int>(patientId.value);
    }
    if (patientName.present) {
      map['patient_name'] = Variable<String>(patientName.value);
    }
    if (mobile.present) {
      map['mobile'] = Variable<String>(mobile.value);
    }
    if (bedNum.present) {
      map['bed_num'] = Variable<String>(bedNum.value);
    }
    if (doctorId.present) {
      map['doctor_id'] = Variable<int>(doctorId.value);
    }
    if (doctorName.present) {
      map['doctor_name'] = Variable<String>(doctorName.value);
    }
    if (meatureValue.present) {
      map['meature_value'] = Variable<double>(meatureValue.value);
    }
    if (bloodGlucoseType.present) {
      map['blood_glucose_type'] = Variable<int>(bloodGlucoseType.value);
    }
    if (measureTime.present) {
      map['measure_time'] = Variable<String>(measureTime.value);
    }
    if (measurePeriod.present) {
      map['measure_period'] = Variable<String>(measurePeriod.value);
    }
    if (wristbandCode.present) {
      map['wristband_code'] = Variable<String>(wristbandCode.value);
    }
    if (hospitalizedNum.present) {
      map['hospitalized_num'] = Variable<String>(hospitalizedNum.value);
    }
    if (deptName.present) {
      map['dept_name'] = Variable<String>(deptName.value);
    }
    if (parentDeptId.present) {
      map['parent_dept_id'] = Variable<int>(parentDeptId.value);
    }
    if (deptId.present) {
      map['dept_id'] = Variable<String>(deptId.value);
    }
    if (measurePeriodName.present) {
      map['measure_period_name'] = Variable<String>(measurePeriodName.value);
    }
    if (adviceName.present) {
      map['advice_name'] = Variable<String>(adviceName.value);
    }
    if (taskNumber.present) {
      map['task_number'] = Variable<int>(taskNumber.value);
    }
    if (birth.present) {
      map['birth'] = Variable<String>(birth.value);
    }
    if (age.present) {
      map['age'] = Variable<int>(age.value);
    }
    if (cgmSn.present) {
      map['cgm_sn'] = Variable<String>(cgmSn.value);
    }
    if (cgmStartTime.present) {
      map['cgm_start_time'] = Variable<String>(cgmStartTime.value);
    }
    if (cgmStudyStatus.present) {
      map['cgm_study_status'] = Variable<int>(cgmStudyStatus.value);
    }
    if (cgmDataOffset.present) {
      map['cgm_data_offset'] = Variable<int>(cgmDataOffset.value);
    }
    if (cgmStatus.present) {
      map['cgm_status'] = Variable<int>(cgmStatus.value);
    }
    if (sex.present) {
      map['sex'] = Variable<String>(sex.value);
    }
    if (idCard.present) {
      map['id_card'] = Variable<String>(idCard.value);
    }
    if (identificationCode.present) {
      map['identification_code'] = Variable<String>(identificationCode.value);
    }
    if (diabetesType.present) {
      map['diabetes_type'] = Variable<String>(diabetesType.value);
    }
    if (hospitalId.present) {
      map['hospital_id'] = Variable<String>(hospitalId.value);
    }
    if (hospitalName.present) {
      map['hospital_name'] = Variable<String>(hospitalName.value);
    }
    if (sensorType.present) {
      map['sensor_type'] = Variable<int>(sensorType.value);
    }
    if (aiUserId.present) {
      map['ai_user_id'] = Variable<String>(aiUserId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HSPatientModelCompanion(')
          ..write('id: $id, ')
          ..write('patientId: $patientId, ')
          ..write('patientName: $patientName, ')
          ..write('mobile: $mobile, ')
          ..write('bedNum: $bedNum, ')
          ..write('doctorId: $doctorId, ')
          ..write('doctorName: $doctorName, ')
          ..write('meatureValue: $meatureValue, ')
          ..write('bloodGlucoseType: $bloodGlucoseType, ')
          ..write('measureTime: $measureTime, ')
          ..write('measurePeriod: $measurePeriod, ')
          ..write('wristbandCode: $wristbandCode, ')
          ..write('hospitalizedNum: $hospitalizedNum, ')
          ..write('deptName: $deptName, ')
          ..write('parentDeptId: $parentDeptId, ')
          ..write('deptId: $deptId, ')
          ..write('measurePeriodName: $measurePeriodName, ')
          ..write('adviceName: $adviceName, ')
          ..write('taskNumber: $taskNumber, ')
          ..write('birth: $birth, ')
          ..write('age: $age, ')
          ..write('cgmSn: $cgmSn, ')
          ..write('cgmStartTime: $cgmStartTime, ')
          ..write('cgmStudyStatus: $cgmStudyStatus, ')
          ..write('cgmDataOffset: $cgmDataOffset, ')
          ..write('cgmStatus: $cgmStatus, ')
          ..write('sex: $sex, ')
          ..write('idCard: $idCard, ')
          ..write('identificationCode: $identificationCode, ')
          ..write('diabetesType: $diabetesType, ')
          ..write('hospitalId: $hospitalId, ')
          ..write('hospitalName: $hospitalName, ')
          ..write('sensorType: $sensorType, ')
          ..write('aiUserId: $aiUserId')
          ..write(')'))
        .toString();
  }
}

class $DeviceTable extends Device with TableInfo<$DeviceTable, DeviceData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DeviceTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _categoryTypeMeta =
      const VerificationMeta('categoryType');
  @override
  late final GeneratedColumn<String> categoryType = GeneratedColumn<String>(
      'category_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _categoryNameMeta =
      const VerificationMeta('categoryName');
  @override
  late final GeneratedColumn<String> categoryName = GeneratedColumn<String>(
      'category_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _equipmentTypeMeta =
      const VerificationMeta('equipmentType');
  @override
  late final GeneratedColumn<String> equipmentType = GeneratedColumn<String>(
      'equipment_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _equipmentNameMeta =
      const VerificationMeta('equipmentName');
  @override
  late final GeneratedColumn<String> equipmentName = GeneratedColumn<String>(
      'equipment_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _manufacturerMeta =
      const VerificationMeta('manufacturer');
  @override
  late final GeneratedColumn<String> manufacturer = GeneratedColumn<String>(
      'manufacturer', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _communicationMethodMeta =
      const VerificationMeta('communicationMethod');
  @override
  late final GeneratedColumn<String> communicationMethod =
      GeneratedColumn<String>('communication_method', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        categoryType,
        categoryName,
        equipmentType,
        equipmentName,
        manufacturer,
        communicationMethod
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'device';
  @override
  VerificationContext validateIntegrity(Insertable<DeviceData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('category_type')) {
      context.handle(
          _categoryTypeMeta,
          categoryType.isAcceptableOrUnknown(
              data['category_type']!, _categoryTypeMeta));
    } else if (isInserting) {
      context.missing(_categoryTypeMeta);
    }
    if (data.containsKey('category_name')) {
      context.handle(
          _categoryNameMeta,
          categoryName.isAcceptableOrUnknown(
              data['category_name']!, _categoryNameMeta));
    } else if (isInserting) {
      context.missing(_categoryNameMeta);
    }
    if (data.containsKey('equipment_type')) {
      context.handle(
          _equipmentTypeMeta,
          equipmentType.isAcceptableOrUnknown(
              data['equipment_type']!, _equipmentTypeMeta));
    } else if (isInserting) {
      context.missing(_equipmentTypeMeta);
    }
    if (data.containsKey('equipment_name')) {
      context.handle(
          _equipmentNameMeta,
          equipmentName.isAcceptableOrUnknown(
              data['equipment_name']!, _equipmentNameMeta));
    } else if (isInserting) {
      context.missing(_equipmentNameMeta);
    }
    if (data.containsKey('manufacturer')) {
      context.handle(
          _manufacturerMeta,
          manufacturer.isAcceptableOrUnknown(
              data['manufacturer']!, _manufacturerMeta));
    } else if (isInserting) {
      context.missing(_manufacturerMeta);
    }
    if (data.containsKey('communication_method')) {
      context.handle(
          _communicationMethodMeta,
          communicationMethod.isAcceptableOrUnknown(
              data['communication_method']!, _communicationMethodMeta));
    } else if (isInserting) {
      context.missing(_communicationMethodMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DeviceData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DeviceData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      categoryType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_type'])!,
      categoryName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_name'])!,
      equipmentType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}equipment_type'])!,
      equipmentName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}equipment_name'])!,
      manufacturer: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}manufacturer'])!,
      communicationMethod: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}communication_method'])!,
    );
  }

  @override
  $DeviceTable createAlias(String alias) {
    return $DeviceTable(attachedDatabase, alias);
  }
}

class DeviceData extends DataClass implements Insertable<DeviceData> {
  final int? id;
  final String categoryType;
  final String categoryName;
  final String equipmentType;
  final String equipmentName;
  final String manufacturer;
  final String communicationMethod;
  const DeviceData(
      {this.id,
      required this.categoryType,
      required this.categoryName,
      required this.equipmentType,
      required this.equipmentName,
      required this.manufacturer,
      required this.communicationMethod});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    map['category_type'] = Variable<String>(categoryType);
    map['category_name'] = Variable<String>(categoryName);
    map['equipment_type'] = Variable<String>(equipmentType);
    map['equipment_name'] = Variable<String>(equipmentName);
    map['manufacturer'] = Variable<String>(manufacturer);
    map['communication_method'] = Variable<String>(communicationMethod);
    return map;
  }

  DeviceCompanion toCompanion(bool nullToAbsent) {
    return DeviceCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      categoryType: Value(categoryType),
      categoryName: Value(categoryName),
      equipmentType: Value(equipmentType),
      equipmentName: Value(equipmentName),
      manufacturer: Value(manufacturer),
      communicationMethod: Value(communicationMethod),
    );
  }

  factory DeviceData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DeviceData(
      id: serializer.fromJson<int?>(json['id']),
      categoryType: serializer.fromJson<String>(json['categoryType']),
      categoryName: serializer.fromJson<String>(json['categoryName']),
      equipmentType: serializer.fromJson<String>(json['equipmentType']),
      equipmentName: serializer.fromJson<String>(json['equipmentName']),
      manufacturer: serializer.fromJson<String>(json['manufacturer']),
      communicationMethod:
          serializer.fromJson<String>(json['communicationMethod']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'categoryType': serializer.toJson<String>(categoryType),
      'categoryName': serializer.toJson<String>(categoryName),
      'equipmentType': serializer.toJson<String>(equipmentType),
      'equipmentName': serializer.toJson<String>(equipmentName),
      'manufacturer': serializer.toJson<String>(manufacturer),
      'communicationMethod': serializer.toJson<String>(communicationMethod),
    };
  }

  DeviceData copyWith(
          {Value<int?> id = const Value.absent(),
          String? categoryType,
          String? categoryName,
          String? equipmentType,
          String? equipmentName,
          String? manufacturer,
          String? communicationMethod}) =>
      DeviceData(
        id: id.present ? id.value : this.id,
        categoryType: categoryType ?? this.categoryType,
        categoryName: categoryName ?? this.categoryName,
        equipmentType: equipmentType ?? this.equipmentType,
        equipmentName: equipmentName ?? this.equipmentName,
        manufacturer: manufacturer ?? this.manufacturer,
        communicationMethod: communicationMethod ?? this.communicationMethod,
      );
  DeviceData copyWithCompanion(DeviceCompanion data) {
    return DeviceData(
      id: data.id.present ? data.id.value : this.id,
      categoryType: data.categoryType.present
          ? data.categoryType.value
          : this.categoryType,
      categoryName: data.categoryName.present
          ? data.categoryName.value
          : this.categoryName,
      equipmentType: data.equipmentType.present
          ? data.equipmentType.value
          : this.equipmentType,
      equipmentName: data.equipmentName.present
          ? data.equipmentName.value
          : this.equipmentName,
      manufacturer: data.manufacturer.present
          ? data.manufacturer.value
          : this.manufacturer,
      communicationMethod: data.communicationMethod.present
          ? data.communicationMethod.value
          : this.communicationMethod,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DeviceData(')
          ..write('id: $id, ')
          ..write('categoryType: $categoryType, ')
          ..write('categoryName: $categoryName, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('equipmentName: $equipmentName, ')
          ..write('manufacturer: $manufacturer, ')
          ..write('communicationMethod: $communicationMethod')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, categoryType, categoryName, equipmentType,
      equipmentName, manufacturer, communicationMethod);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeviceData &&
          other.id == this.id &&
          other.categoryType == this.categoryType &&
          other.categoryName == this.categoryName &&
          other.equipmentType == this.equipmentType &&
          other.equipmentName == this.equipmentName &&
          other.manufacturer == this.manufacturer &&
          other.communicationMethod == this.communicationMethod);
}

class DeviceCompanion extends UpdateCompanion<DeviceData> {
  final Value<int?> id;
  final Value<String> categoryType;
  final Value<String> categoryName;
  final Value<String> equipmentType;
  final Value<String> equipmentName;
  final Value<String> manufacturer;
  final Value<String> communicationMethod;
  const DeviceCompanion({
    this.id = const Value.absent(),
    this.categoryType = const Value.absent(),
    this.categoryName = const Value.absent(),
    this.equipmentType = const Value.absent(),
    this.equipmentName = const Value.absent(),
    this.manufacturer = const Value.absent(),
    this.communicationMethod = const Value.absent(),
  });
  DeviceCompanion.insert({
    this.id = const Value.absent(),
    required String categoryType,
    required String categoryName,
    required String equipmentType,
    required String equipmentName,
    required String manufacturer,
    required String communicationMethod,
  })  : categoryType = Value(categoryType),
        categoryName = Value(categoryName),
        equipmentType = Value(equipmentType),
        equipmentName = Value(equipmentName),
        manufacturer = Value(manufacturer),
        communicationMethod = Value(communicationMethod);
  static Insertable<DeviceData> custom({
    Expression<int>? id,
    Expression<String>? categoryType,
    Expression<String>? categoryName,
    Expression<String>? equipmentType,
    Expression<String>? equipmentName,
    Expression<String>? manufacturer,
    Expression<String>? communicationMethod,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (categoryType != null) 'category_type': categoryType,
      if (categoryName != null) 'category_name': categoryName,
      if (equipmentType != null) 'equipment_type': equipmentType,
      if (equipmentName != null) 'equipment_name': equipmentName,
      if (manufacturer != null) 'manufacturer': manufacturer,
      if (communicationMethod != null)
        'communication_method': communicationMethod,
    });
  }

  DeviceCompanion copyWith(
      {Value<int?>? id,
      Value<String>? categoryType,
      Value<String>? categoryName,
      Value<String>? equipmentType,
      Value<String>? equipmentName,
      Value<String>? manufacturer,
      Value<String>? communicationMethod}) {
    return DeviceCompanion(
      id: id ?? this.id,
      categoryType: categoryType ?? this.categoryType,
      categoryName: categoryName ?? this.categoryName,
      equipmentType: equipmentType ?? this.equipmentType,
      equipmentName: equipmentName ?? this.equipmentName,
      manufacturer: manufacturer ?? this.manufacturer,
      communicationMethod: communicationMethod ?? this.communicationMethod,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (categoryType.present) {
      map['category_type'] = Variable<String>(categoryType.value);
    }
    if (categoryName.present) {
      map['category_name'] = Variable<String>(categoryName.value);
    }
    if (equipmentType.present) {
      map['equipment_type'] = Variable<String>(equipmentType.value);
    }
    if (equipmentName.present) {
      map['equipment_name'] = Variable<String>(equipmentName.value);
    }
    if (manufacturer.present) {
      map['manufacturer'] = Variable<String>(manufacturer.value);
    }
    if (communicationMethod.present) {
      map['communication_method'] = Variable<String>(communicationMethod.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DeviceCompanion(')
          ..write('id: $id, ')
          ..write('categoryType: $categoryType, ')
          ..write('categoryName: $categoryName, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('equipmentName: $equipmentName, ')
          ..write('manufacturer: $manufacturer, ')
          ..write('communicationMethod: $communicationMethod')
          ..write(')'))
        .toString();
  }
}

class $PumpStatusInfoTable extends PumpStatusInfo
    with TableInfo<$PumpStatusInfoTable, PumpStatusInfoData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PumpStatusInfoTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _pumpSNMeta = const VerificationMeta('pumpSN');
  @override
  late final GeneratedColumn<String> pumpSN = GeneratedColumn<String>(
      'pump_s_n', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _pumpBatteryMeta =
      const VerificationMeta('pumpBattery');
  @override
  late final GeneratedColumn<double> pumpBattery = GeneratedColumn<double>(
      'pump_battery', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _pumpTimeMeta =
      const VerificationMeta('pumpTime');
  @override
  late final GeneratedColumn<String> pumpTime = GeneratedColumn<String>(
      'pump_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _pumpRemainingDosageMeta =
      const VerificationMeta('pumpRemainingDosage');
  @override
  late final GeneratedColumn<double> pumpRemainingDosage =
      GeneratedColumn<double>('pump_remaining_dosage', aliasedName, true,
          type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _pumpStatusMeta =
      const VerificationMeta('pumpStatus');
  @override
  late final GeneratedColumn<int> pumpStatus = GeneratedColumn<int>(
      'pump_status', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _pumpTotalDosageMeta =
      const VerificationMeta('pumpTotalDosage');
  @override
  late final GeneratedColumn<double> pumpTotalDosage = GeneratedColumn<double>(
      'pump_total_dosage', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        pumpSN,
        pumpBattery,
        pumpTime,
        pumpRemainingDosage,
        pumpStatus,
        pumpTotalDosage
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pump_status_info';
  @override
  VerificationContext validateIntegrity(Insertable<PumpStatusInfoData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('pump_s_n')) {
      context.handle(_pumpSNMeta,
          pumpSN.isAcceptableOrUnknown(data['pump_s_n']!, _pumpSNMeta));
    } else if (isInserting) {
      context.missing(_pumpSNMeta);
    }
    if (data.containsKey('pump_battery')) {
      context.handle(
          _pumpBatteryMeta,
          pumpBattery.isAcceptableOrUnknown(
              data['pump_battery']!, _pumpBatteryMeta));
    }
    if (data.containsKey('pump_time')) {
      context.handle(_pumpTimeMeta,
          pumpTime.isAcceptableOrUnknown(data['pump_time']!, _pumpTimeMeta));
    } else if (isInserting) {
      context.missing(_pumpTimeMeta);
    }
    if (data.containsKey('pump_remaining_dosage')) {
      context.handle(
          _pumpRemainingDosageMeta,
          pumpRemainingDosage.isAcceptableOrUnknown(
              data['pump_remaining_dosage']!, _pumpRemainingDosageMeta));
    }
    if (data.containsKey('pump_status')) {
      context.handle(
          _pumpStatusMeta,
          pumpStatus.isAcceptableOrUnknown(
              data['pump_status']!, _pumpStatusMeta));
    }
    if (data.containsKey('pump_total_dosage')) {
      context.handle(
          _pumpTotalDosageMeta,
          pumpTotalDosage.isAcceptableOrUnknown(
              data['pump_total_dosage']!, _pumpTotalDosageMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PumpStatusInfoData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PumpStatusInfoData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      pumpSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pump_s_n'])!,
      pumpBattery: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}pump_battery']),
      pumpTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pump_time'])!,
      pumpRemainingDosage: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}pump_remaining_dosage']),
      pumpStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}pump_status']),
      pumpTotalDosage: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}pump_total_dosage']),
    );
  }

  @override
  $PumpStatusInfoTable createAlias(String alias) {
    return $PumpStatusInfoTable(attachedDatabase, alias);
  }
}

class PumpStatusInfoData extends DataClass
    implements Insertable<PumpStatusInfoData> {
  final int? id;
  final String pumpSN;
  final double? pumpBattery;
  final String pumpTime;
  final double? pumpRemainingDosage;
  final int? pumpStatus;
  final double? pumpTotalDosage;
  const PumpStatusInfoData(
      {this.id,
      required this.pumpSN,
      this.pumpBattery,
      required this.pumpTime,
      this.pumpRemainingDosage,
      this.pumpStatus,
      this.pumpTotalDosage});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    map['pump_s_n'] = Variable<String>(pumpSN);
    if (!nullToAbsent || pumpBattery != null) {
      map['pump_battery'] = Variable<double>(pumpBattery);
    }
    map['pump_time'] = Variable<String>(pumpTime);
    if (!nullToAbsent || pumpRemainingDosage != null) {
      map['pump_remaining_dosage'] = Variable<double>(pumpRemainingDosage);
    }
    if (!nullToAbsent || pumpStatus != null) {
      map['pump_status'] = Variable<int>(pumpStatus);
    }
    if (!nullToAbsent || pumpTotalDosage != null) {
      map['pump_total_dosage'] = Variable<double>(pumpTotalDosage);
    }
    return map;
  }

  PumpStatusInfoCompanion toCompanion(bool nullToAbsent) {
    return PumpStatusInfoCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      pumpSN: Value(pumpSN),
      pumpBattery: pumpBattery == null && nullToAbsent
          ? const Value.absent()
          : Value(pumpBattery),
      pumpTime: Value(pumpTime),
      pumpRemainingDosage: pumpRemainingDosage == null && nullToAbsent
          ? const Value.absent()
          : Value(pumpRemainingDosage),
      pumpStatus: pumpStatus == null && nullToAbsent
          ? const Value.absent()
          : Value(pumpStatus),
      pumpTotalDosage: pumpTotalDosage == null && nullToAbsent
          ? const Value.absent()
          : Value(pumpTotalDosage),
    );
  }

  factory PumpStatusInfoData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PumpStatusInfoData(
      id: serializer.fromJson<int?>(json['id']),
      pumpSN: serializer.fromJson<String>(json['pumpSN']),
      pumpBattery: serializer.fromJson<double?>(json['pumpBattery']),
      pumpTime: serializer.fromJson<String>(json['pumpTime']),
      pumpRemainingDosage:
          serializer.fromJson<double?>(json['pumpRemainingDosage']),
      pumpStatus: serializer.fromJson<int?>(json['pumpStatus']),
      pumpTotalDosage: serializer.fromJson<double?>(json['pumpTotalDosage']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'pumpSN': serializer.toJson<String>(pumpSN),
      'pumpBattery': serializer.toJson<double?>(pumpBattery),
      'pumpTime': serializer.toJson<String>(pumpTime),
      'pumpRemainingDosage': serializer.toJson<double?>(pumpRemainingDosage),
      'pumpStatus': serializer.toJson<int?>(pumpStatus),
      'pumpTotalDosage': serializer.toJson<double?>(pumpTotalDosage),
    };
  }

  PumpStatusInfoData copyWith(
          {Value<int?> id = const Value.absent(),
          String? pumpSN,
          Value<double?> pumpBattery = const Value.absent(),
          String? pumpTime,
          Value<double?> pumpRemainingDosage = const Value.absent(),
          Value<int?> pumpStatus = const Value.absent(),
          Value<double?> pumpTotalDosage = const Value.absent()}) =>
      PumpStatusInfoData(
        id: id.present ? id.value : this.id,
        pumpSN: pumpSN ?? this.pumpSN,
        pumpBattery: pumpBattery.present ? pumpBattery.value : this.pumpBattery,
        pumpTime: pumpTime ?? this.pumpTime,
        pumpRemainingDosage: pumpRemainingDosage.present
            ? pumpRemainingDosage.value
            : this.pumpRemainingDosage,
        pumpStatus: pumpStatus.present ? pumpStatus.value : this.pumpStatus,
        pumpTotalDosage: pumpTotalDosage.present
            ? pumpTotalDosage.value
            : this.pumpTotalDosage,
      );
  PumpStatusInfoData copyWithCompanion(PumpStatusInfoCompanion data) {
    return PumpStatusInfoData(
      id: data.id.present ? data.id.value : this.id,
      pumpSN: data.pumpSN.present ? data.pumpSN.value : this.pumpSN,
      pumpBattery:
          data.pumpBattery.present ? data.pumpBattery.value : this.pumpBattery,
      pumpTime: data.pumpTime.present ? data.pumpTime.value : this.pumpTime,
      pumpRemainingDosage: data.pumpRemainingDosage.present
          ? data.pumpRemainingDosage.value
          : this.pumpRemainingDosage,
      pumpStatus:
          data.pumpStatus.present ? data.pumpStatus.value : this.pumpStatus,
      pumpTotalDosage: data.pumpTotalDosage.present
          ? data.pumpTotalDosage.value
          : this.pumpTotalDosage,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PumpStatusInfoData(')
          ..write('id: $id, ')
          ..write('pumpSN: $pumpSN, ')
          ..write('pumpBattery: $pumpBattery, ')
          ..write('pumpTime: $pumpTime, ')
          ..write('pumpRemainingDosage: $pumpRemainingDosage, ')
          ..write('pumpStatus: $pumpStatus, ')
          ..write('pumpTotalDosage: $pumpTotalDosage')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, pumpSN, pumpBattery, pumpTime,
      pumpRemainingDosage, pumpStatus, pumpTotalDosage);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PumpStatusInfoData &&
          other.id == this.id &&
          other.pumpSN == this.pumpSN &&
          other.pumpBattery == this.pumpBattery &&
          other.pumpTime == this.pumpTime &&
          other.pumpRemainingDosage == this.pumpRemainingDosage &&
          other.pumpStatus == this.pumpStatus &&
          other.pumpTotalDosage == this.pumpTotalDosage);
}

class PumpStatusInfoCompanion extends UpdateCompanion<PumpStatusInfoData> {
  final Value<int?> id;
  final Value<String> pumpSN;
  final Value<double?> pumpBattery;
  final Value<String> pumpTime;
  final Value<double?> pumpRemainingDosage;
  final Value<int?> pumpStatus;
  final Value<double?> pumpTotalDosage;
  const PumpStatusInfoCompanion({
    this.id = const Value.absent(),
    this.pumpSN = const Value.absent(),
    this.pumpBattery = const Value.absent(),
    this.pumpTime = const Value.absent(),
    this.pumpRemainingDosage = const Value.absent(),
    this.pumpStatus = const Value.absent(),
    this.pumpTotalDosage = const Value.absent(),
  });
  PumpStatusInfoCompanion.insert({
    this.id = const Value.absent(),
    required String pumpSN,
    this.pumpBattery = const Value.absent(),
    required String pumpTime,
    this.pumpRemainingDosage = const Value.absent(),
    this.pumpStatus = const Value.absent(),
    this.pumpTotalDosage = const Value.absent(),
  })  : pumpSN = Value(pumpSN),
        pumpTime = Value(pumpTime);
  static Insertable<PumpStatusInfoData> custom({
    Expression<int>? id,
    Expression<String>? pumpSN,
    Expression<double>? pumpBattery,
    Expression<String>? pumpTime,
    Expression<double>? pumpRemainingDosage,
    Expression<int>? pumpStatus,
    Expression<double>? pumpTotalDosage,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pumpSN != null) 'pump_s_n': pumpSN,
      if (pumpBattery != null) 'pump_battery': pumpBattery,
      if (pumpTime != null) 'pump_time': pumpTime,
      if (pumpRemainingDosage != null)
        'pump_remaining_dosage': pumpRemainingDosage,
      if (pumpStatus != null) 'pump_status': pumpStatus,
      if (pumpTotalDosage != null) 'pump_total_dosage': pumpTotalDosage,
    });
  }

  PumpStatusInfoCompanion copyWith(
      {Value<int?>? id,
      Value<String>? pumpSN,
      Value<double?>? pumpBattery,
      Value<String>? pumpTime,
      Value<double?>? pumpRemainingDosage,
      Value<int?>? pumpStatus,
      Value<double?>? pumpTotalDosage}) {
    return PumpStatusInfoCompanion(
      id: id ?? this.id,
      pumpSN: pumpSN ?? this.pumpSN,
      pumpBattery: pumpBattery ?? this.pumpBattery,
      pumpTime: pumpTime ?? this.pumpTime,
      pumpRemainingDosage: pumpRemainingDosage ?? this.pumpRemainingDosage,
      pumpStatus: pumpStatus ?? this.pumpStatus,
      pumpTotalDosage: pumpTotalDosage ?? this.pumpTotalDosage,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (pumpSN.present) {
      map['pump_s_n'] = Variable<String>(pumpSN.value);
    }
    if (pumpBattery.present) {
      map['pump_battery'] = Variable<double>(pumpBattery.value);
    }
    if (pumpTime.present) {
      map['pump_time'] = Variable<String>(pumpTime.value);
    }
    if (pumpRemainingDosage.present) {
      map['pump_remaining_dosage'] =
          Variable<double>(pumpRemainingDosage.value);
    }
    if (pumpStatus.present) {
      map['pump_status'] = Variable<int>(pumpStatus.value);
    }
    if (pumpTotalDosage.present) {
      map['pump_total_dosage'] = Variable<double>(pumpTotalDosage.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PumpStatusInfoCompanion(')
          ..write('id: $id, ')
          ..write('pumpSN: $pumpSN, ')
          ..write('pumpBattery: $pumpBattery, ')
          ..write('pumpTime: $pumpTime, ')
          ..write('pumpRemainingDosage: $pumpRemainingDosage, ')
          ..write('pumpStatus: $pumpStatus, ')
          ..write('pumpTotalDosage: $pumpTotalDosage')
          ..write(')'))
        .toString();
  }
}

class $BindDeviceTable extends BindDevice
    with TableInfo<$BindDeviceTable, BindDeviceData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BindDeviceTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _patientIdMeta =
      const VerificationMeta('patientId');
  @override
  late final GeneratedColumn<int> patientId = GeneratedColumn<int>(
      'patient_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _deviceSNMeta =
      const VerificationMeta('deviceSN');
  @override
  late final GeneratedColumn<String> deviceSN = GeneratedColumn<String>(
      'device_s_n', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _categoryNameMeta =
      const VerificationMeta('categoryName');
  @override
  late final GeneratedColumn<String> categoryName = GeneratedColumn<String>(
      'category_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _categoryTypeMeta =
      const VerificationMeta('categoryType');
  @override
  late final GeneratedColumn<String> categoryType = GeneratedColumn<String>(
      'category_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _equipmentNameMeta =
      const VerificationMeta('equipmentName');
  @override
  late final GeneratedColumn<String> equipmentName = GeneratedColumn<String>(
      'equipment_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _manufacturerMeta =
      const VerificationMeta('manufacturer');
  @override
  late final GeneratedColumn<String> manufacturer = GeneratedColumn<String>(
      'manufacturer', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _equipmentTypeMeta =
      const VerificationMeta('equipmentType');
  @override
  late final GeneratedColumn<String> equipmentType = GeneratedColumn<String>(
      'equipment_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _bindTimeMeta =
      const VerificationMeta('bindTime');
  @override
  late final GeneratedColumn<String> bindTime = GeneratedColumn<String>(
      'bind_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _communicationMethodMeta =
      const VerificationMeta('communicationMethod');
  @override
  late final GeneratedColumn<int> communicationMethod = GeneratedColumn<int>(
      'communication_method', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('1'));
  static const VerificationMeta _unBindTimeMeta =
      const VerificationMeta('unBindTime');
  @override
  late final GeneratedColumn<String> unBindTime = GeneratedColumn<String>(
      'un_bind_time', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _deviceNameMeta =
      const VerificationMeta('deviceName');
  @override
  late final GeneratedColumn<String> deviceName = GeneratedColumn<String>(
      'device_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _deviceMacMeta =
      const VerificationMeta('deviceMac');
  @override
  late final GeneratedColumn<String> deviceMac = GeneratedColumn<String>(
      'device_mac', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _needUploadMeta =
      const VerificationMeta('needUpload');
  @override
  late final GeneratedColumn<bool> needUpload = GeneratedColumn<bool>(
      'need_upload', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("need_upload" IN (0, 1))'),
      defaultValue: Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        patientId,
        deviceSN,
        categoryName,
        categoryType,
        equipmentName,
        manufacturer,
        equipmentType,
        bindTime,
        communicationMethod,
        status,
        unBindTime,
        deviceName,
        deviceMac,
        needUpload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bind_device';
  @override
  VerificationContext validateIntegrity(Insertable<BindDeviceData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('patient_id')) {
      context.handle(_patientIdMeta,
          patientId.isAcceptableOrUnknown(data['patient_id']!, _patientIdMeta));
    } else if (isInserting) {
      context.missing(_patientIdMeta);
    }
    if (data.containsKey('device_s_n')) {
      context.handle(_deviceSNMeta,
          deviceSN.isAcceptableOrUnknown(data['device_s_n']!, _deviceSNMeta));
    } else if (isInserting) {
      context.missing(_deviceSNMeta);
    }
    if (data.containsKey('category_name')) {
      context.handle(
          _categoryNameMeta,
          categoryName.isAcceptableOrUnknown(
              data['category_name']!, _categoryNameMeta));
    } else if (isInserting) {
      context.missing(_categoryNameMeta);
    }
    if (data.containsKey('category_type')) {
      context.handle(
          _categoryTypeMeta,
          categoryType.isAcceptableOrUnknown(
              data['category_type']!, _categoryTypeMeta));
    } else if (isInserting) {
      context.missing(_categoryTypeMeta);
    }
    if (data.containsKey('equipment_name')) {
      context.handle(
          _equipmentNameMeta,
          equipmentName.isAcceptableOrUnknown(
              data['equipment_name']!, _equipmentNameMeta));
    } else if (isInserting) {
      context.missing(_equipmentNameMeta);
    }
    if (data.containsKey('manufacturer')) {
      context.handle(
          _manufacturerMeta,
          manufacturer.isAcceptableOrUnknown(
              data['manufacturer']!, _manufacturerMeta));
    } else if (isInserting) {
      context.missing(_manufacturerMeta);
    }
    if (data.containsKey('equipment_type')) {
      context.handle(
          _equipmentTypeMeta,
          equipmentType.isAcceptableOrUnknown(
              data['equipment_type']!, _equipmentTypeMeta));
    } else if (isInserting) {
      context.missing(_equipmentTypeMeta);
    }
    if (data.containsKey('bind_time')) {
      context.handle(_bindTimeMeta,
          bindTime.isAcceptableOrUnknown(data['bind_time']!, _bindTimeMeta));
    } else if (isInserting) {
      context.missing(_bindTimeMeta);
    }
    if (data.containsKey('communication_method')) {
      context.handle(
          _communicationMethodMeta,
          communicationMethod.isAcceptableOrUnknown(
              data['communication_method']!, _communicationMethodMeta));
    } else if (isInserting) {
      context.missing(_communicationMethodMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('un_bind_time')) {
      context.handle(
          _unBindTimeMeta,
          unBindTime.isAcceptableOrUnknown(
              data['un_bind_time']!, _unBindTimeMeta));
    }
    if (data.containsKey('device_name')) {
      context.handle(
          _deviceNameMeta,
          deviceName.isAcceptableOrUnknown(
              data['device_name']!, _deviceNameMeta));
    }
    if (data.containsKey('device_mac')) {
      context.handle(_deviceMacMeta,
          deviceMac.isAcceptableOrUnknown(data['device_mac']!, _deviceMacMeta));
    }
    if (data.containsKey('need_upload')) {
      context.handle(
          _needUploadMeta,
          needUpload.isAcceptableOrUnknown(
              data['need_upload']!, _needUploadMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BindDeviceData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BindDeviceData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      patientId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}patient_id'])!,
      deviceSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_s_n'])!,
      categoryName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_name'])!,
      categoryType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_type'])!,
      equipmentName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}equipment_name'])!,
      manufacturer: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}manufacturer'])!,
      equipmentType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}equipment_type'])!,
      bindTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}bind_time'])!,
      communicationMethod: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}communication_method'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      unBindTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}un_bind_time']),
      deviceName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_name']),
      deviceMac: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_mac']),
      needUpload: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}need_upload'])!,
    );
  }

  @override
  $BindDeviceTable createAlias(String alias) {
    return $BindDeviceTable(attachedDatabase, alias);
  }
}

class BindDeviceData extends DataClass implements Insertable<BindDeviceData> {
  final int id;
  final int patientId;
  final String deviceSN;
  final String categoryName;
  final String categoryType;
  final String equipmentName;
  final String manufacturer;
  final String equipmentType;
  final String bindTime;
  final int communicationMethod;
  final String status;
  final String? unBindTime;
  final String? deviceName;
  final String? deviceMac;
  final bool needUpload;
  const BindDeviceData(
      {required this.id,
      required this.patientId,
      required this.deviceSN,
      required this.categoryName,
      required this.categoryType,
      required this.equipmentName,
      required this.manufacturer,
      required this.equipmentType,
      required this.bindTime,
      required this.communicationMethod,
      required this.status,
      this.unBindTime,
      this.deviceName,
      this.deviceMac,
      required this.needUpload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['patient_id'] = Variable<int>(patientId);
    map['device_s_n'] = Variable<String>(deviceSN);
    map['category_name'] = Variable<String>(categoryName);
    map['category_type'] = Variable<String>(categoryType);
    map['equipment_name'] = Variable<String>(equipmentName);
    map['manufacturer'] = Variable<String>(manufacturer);
    map['equipment_type'] = Variable<String>(equipmentType);
    map['bind_time'] = Variable<String>(bindTime);
    map['communication_method'] = Variable<int>(communicationMethod);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || unBindTime != null) {
      map['un_bind_time'] = Variable<String>(unBindTime);
    }
    if (!nullToAbsent || deviceName != null) {
      map['device_name'] = Variable<String>(deviceName);
    }
    if (!nullToAbsent || deviceMac != null) {
      map['device_mac'] = Variable<String>(deviceMac);
    }
    map['need_upload'] = Variable<bool>(needUpload);
    return map;
  }

  BindDeviceCompanion toCompanion(bool nullToAbsent) {
    return BindDeviceCompanion(
      id: Value(id),
      patientId: Value(patientId),
      deviceSN: Value(deviceSN),
      categoryName: Value(categoryName),
      categoryType: Value(categoryType),
      equipmentName: Value(equipmentName),
      manufacturer: Value(manufacturer),
      equipmentType: Value(equipmentType),
      bindTime: Value(bindTime),
      communicationMethod: Value(communicationMethod),
      status: Value(status),
      unBindTime: unBindTime == null && nullToAbsent
          ? const Value.absent()
          : Value(unBindTime),
      deviceName: deviceName == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceName),
      deviceMac: deviceMac == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceMac),
      needUpload: Value(needUpload),
    );
  }

  factory BindDeviceData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BindDeviceData(
      id: serializer.fromJson<int>(json['id']),
      patientId: serializer.fromJson<int>(json['patientId']),
      deviceSN: serializer.fromJson<String>(json['deviceSN']),
      categoryName: serializer.fromJson<String>(json['categoryName']),
      categoryType: serializer.fromJson<String>(json['categoryType']),
      equipmentName: serializer.fromJson<String>(json['equipmentName']),
      manufacturer: serializer.fromJson<String>(json['manufacturer']),
      equipmentType: serializer.fromJson<String>(json['equipmentType']),
      bindTime: serializer.fromJson<String>(json['bindTime']),
      communicationMethod:
          serializer.fromJson<int>(json['communicationMethod']),
      status: serializer.fromJson<String>(json['status']),
      unBindTime: serializer.fromJson<String?>(json['unBindTime']),
      deviceName: serializer.fromJson<String?>(json['deviceName']),
      deviceMac: serializer.fromJson<String?>(json['deviceMac']),
      needUpload: serializer.fromJson<bool>(json['needUpload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'patientId': serializer.toJson<int>(patientId),
      'deviceSN': serializer.toJson<String>(deviceSN),
      'categoryName': serializer.toJson<String>(categoryName),
      'categoryType': serializer.toJson<String>(categoryType),
      'equipmentName': serializer.toJson<String>(equipmentName),
      'manufacturer': serializer.toJson<String>(manufacturer),
      'equipmentType': serializer.toJson<String>(equipmentType),
      'bindTime': serializer.toJson<String>(bindTime),
      'communicationMethod': serializer.toJson<int>(communicationMethod),
      'status': serializer.toJson<String>(status),
      'unBindTime': serializer.toJson<String?>(unBindTime),
      'deviceName': serializer.toJson<String?>(deviceName),
      'deviceMac': serializer.toJson<String?>(deviceMac),
      'needUpload': serializer.toJson<bool>(needUpload),
    };
  }

  BindDeviceData copyWith(
          {int? id,
          int? patientId,
          String? deviceSN,
          String? categoryName,
          String? categoryType,
          String? equipmentName,
          String? manufacturer,
          String? equipmentType,
          String? bindTime,
          int? communicationMethod,
          String? status,
          Value<String?> unBindTime = const Value.absent(),
          Value<String?> deviceName = const Value.absent(),
          Value<String?> deviceMac = const Value.absent(),
          bool? needUpload}) =>
      BindDeviceData(
        id: id ?? this.id,
        patientId: patientId ?? this.patientId,
        deviceSN: deviceSN ?? this.deviceSN,
        categoryName: categoryName ?? this.categoryName,
        categoryType: categoryType ?? this.categoryType,
        equipmentName: equipmentName ?? this.equipmentName,
        manufacturer: manufacturer ?? this.manufacturer,
        equipmentType: equipmentType ?? this.equipmentType,
        bindTime: bindTime ?? this.bindTime,
        communicationMethod: communicationMethod ?? this.communicationMethod,
        status: status ?? this.status,
        unBindTime: unBindTime.present ? unBindTime.value : this.unBindTime,
        deviceName: deviceName.present ? deviceName.value : this.deviceName,
        deviceMac: deviceMac.present ? deviceMac.value : this.deviceMac,
        needUpload: needUpload ?? this.needUpload,
      );
  BindDeviceData copyWithCompanion(BindDeviceCompanion data) {
    return BindDeviceData(
      id: data.id.present ? data.id.value : this.id,
      patientId: data.patientId.present ? data.patientId.value : this.patientId,
      deviceSN: data.deviceSN.present ? data.deviceSN.value : this.deviceSN,
      categoryName: data.categoryName.present
          ? data.categoryName.value
          : this.categoryName,
      categoryType: data.categoryType.present
          ? data.categoryType.value
          : this.categoryType,
      equipmentName: data.equipmentName.present
          ? data.equipmentName.value
          : this.equipmentName,
      manufacturer: data.manufacturer.present
          ? data.manufacturer.value
          : this.manufacturer,
      equipmentType: data.equipmentType.present
          ? data.equipmentType.value
          : this.equipmentType,
      bindTime: data.bindTime.present ? data.bindTime.value : this.bindTime,
      communicationMethod: data.communicationMethod.present
          ? data.communicationMethod.value
          : this.communicationMethod,
      status: data.status.present ? data.status.value : this.status,
      unBindTime:
          data.unBindTime.present ? data.unBindTime.value : this.unBindTime,
      deviceName:
          data.deviceName.present ? data.deviceName.value : this.deviceName,
      deviceMac: data.deviceMac.present ? data.deviceMac.value : this.deviceMac,
      needUpload:
          data.needUpload.present ? data.needUpload.value : this.needUpload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BindDeviceData(')
          ..write('id: $id, ')
          ..write('patientId: $patientId, ')
          ..write('deviceSN: $deviceSN, ')
          ..write('categoryName: $categoryName, ')
          ..write('categoryType: $categoryType, ')
          ..write('equipmentName: $equipmentName, ')
          ..write('manufacturer: $manufacturer, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('bindTime: $bindTime, ')
          ..write('communicationMethod: $communicationMethod, ')
          ..write('status: $status, ')
          ..write('unBindTime: $unBindTime, ')
          ..write('deviceName: $deviceName, ')
          ..write('deviceMac: $deviceMac, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      patientId,
      deviceSN,
      categoryName,
      categoryType,
      equipmentName,
      manufacturer,
      equipmentType,
      bindTime,
      communicationMethod,
      status,
      unBindTime,
      deviceName,
      deviceMac,
      needUpload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BindDeviceData &&
          other.id == this.id &&
          other.patientId == this.patientId &&
          other.deviceSN == this.deviceSN &&
          other.categoryName == this.categoryName &&
          other.categoryType == this.categoryType &&
          other.equipmentName == this.equipmentName &&
          other.manufacturer == this.manufacturer &&
          other.equipmentType == this.equipmentType &&
          other.bindTime == this.bindTime &&
          other.communicationMethod == this.communicationMethod &&
          other.status == this.status &&
          other.unBindTime == this.unBindTime &&
          other.deviceName == this.deviceName &&
          other.deviceMac == this.deviceMac &&
          other.needUpload == this.needUpload);
}

class BindDeviceCompanion extends UpdateCompanion<BindDeviceData> {
  final Value<int> id;
  final Value<int> patientId;
  final Value<String> deviceSN;
  final Value<String> categoryName;
  final Value<String> categoryType;
  final Value<String> equipmentName;
  final Value<String> manufacturer;
  final Value<String> equipmentType;
  final Value<String> bindTime;
  final Value<int> communicationMethod;
  final Value<String> status;
  final Value<String?> unBindTime;
  final Value<String?> deviceName;
  final Value<String?> deviceMac;
  final Value<bool> needUpload;
  const BindDeviceCompanion({
    this.id = const Value.absent(),
    this.patientId = const Value.absent(),
    this.deviceSN = const Value.absent(),
    this.categoryName = const Value.absent(),
    this.categoryType = const Value.absent(),
    this.equipmentName = const Value.absent(),
    this.manufacturer = const Value.absent(),
    this.equipmentType = const Value.absent(),
    this.bindTime = const Value.absent(),
    this.communicationMethod = const Value.absent(),
    this.status = const Value.absent(),
    this.unBindTime = const Value.absent(),
    this.deviceName = const Value.absent(),
    this.deviceMac = const Value.absent(),
    this.needUpload = const Value.absent(),
  });
  BindDeviceCompanion.insert({
    this.id = const Value.absent(),
    required int patientId,
    required String deviceSN,
    required String categoryName,
    required String categoryType,
    required String equipmentName,
    required String manufacturer,
    required String equipmentType,
    required String bindTime,
    required int communicationMethod,
    this.status = const Value.absent(),
    this.unBindTime = const Value.absent(),
    this.deviceName = const Value.absent(),
    this.deviceMac = const Value.absent(),
    this.needUpload = const Value.absent(),
  })  : patientId = Value(patientId),
        deviceSN = Value(deviceSN),
        categoryName = Value(categoryName),
        categoryType = Value(categoryType),
        equipmentName = Value(equipmentName),
        manufacturer = Value(manufacturer),
        equipmentType = Value(equipmentType),
        bindTime = Value(bindTime),
        communicationMethod = Value(communicationMethod);
  static Insertable<BindDeviceData> custom({
    Expression<int>? id,
    Expression<int>? patientId,
    Expression<String>? deviceSN,
    Expression<String>? categoryName,
    Expression<String>? categoryType,
    Expression<String>? equipmentName,
    Expression<String>? manufacturer,
    Expression<String>? equipmentType,
    Expression<String>? bindTime,
    Expression<int>? communicationMethod,
    Expression<String>? status,
    Expression<String>? unBindTime,
    Expression<String>? deviceName,
    Expression<String>? deviceMac,
    Expression<bool>? needUpload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (patientId != null) 'patient_id': patientId,
      if (deviceSN != null) 'device_s_n': deviceSN,
      if (categoryName != null) 'category_name': categoryName,
      if (categoryType != null) 'category_type': categoryType,
      if (equipmentName != null) 'equipment_name': equipmentName,
      if (manufacturer != null) 'manufacturer': manufacturer,
      if (equipmentType != null) 'equipment_type': equipmentType,
      if (bindTime != null) 'bind_time': bindTime,
      if (communicationMethod != null)
        'communication_method': communicationMethod,
      if (status != null) 'status': status,
      if (unBindTime != null) 'un_bind_time': unBindTime,
      if (deviceName != null) 'device_name': deviceName,
      if (deviceMac != null) 'device_mac': deviceMac,
      if (needUpload != null) 'need_upload': needUpload,
    });
  }

  BindDeviceCompanion copyWith(
      {Value<int>? id,
      Value<int>? patientId,
      Value<String>? deviceSN,
      Value<String>? categoryName,
      Value<String>? categoryType,
      Value<String>? equipmentName,
      Value<String>? manufacturer,
      Value<String>? equipmentType,
      Value<String>? bindTime,
      Value<int>? communicationMethod,
      Value<String>? status,
      Value<String?>? unBindTime,
      Value<String?>? deviceName,
      Value<String?>? deviceMac,
      Value<bool>? needUpload}) {
    return BindDeviceCompanion(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      deviceSN: deviceSN ?? this.deviceSN,
      categoryName: categoryName ?? this.categoryName,
      categoryType: categoryType ?? this.categoryType,
      equipmentName: equipmentName ?? this.equipmentName,
      manufacturer: manufacturer ?? this.manufacturer,
      equipmentType: equipmentType ?? this.equipmentType,
      bindTime: bindTime ?? this.bindTime,
      communicationMethod: communicationMethod ?? this.communicationMethod,
      status: status ?? this.status,
      unBindTime: unBindTime ?? this.unBindTime,
      deviceName: deviceName ?? this.deviceName,
      deviceMac: deviceMac ?? this.deviceMac,
      needUpload: needUpload ?? this.needUpload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (patientId.present) {
      map['patient_id'] = Variable<int>(patientId.value);
    }
    if (deviceSN.present) {
      map['device_s_n'] = Variable<String>(deviceSN.value);
    }
    if (categoryName.present) {
      map['category_name'] = Variable<String>(categoryName.value);
    }
    if (categoryType.present) {
      map['category_type'] = Variable<String>(categoryType.value);
    }
    if (equipmentName.present) {
      map['equipment_name'] = Variable<String>(equipmentName.value);
    }
    if (manufacturer.present) {
      map['manufacturer'] = Variable<String>(manufacturer.value);
    }
    if (equipmentType.present) {
      map['equipment_type'] = Variable<String>(equipmentType.value);
    }
    if (bindTime.present) {
      map['bind_time'] = Variable<String>(bindTime.value);
    }
    if (communicationMethod.present) {
      map['communication_method'] = Variable<int>(communicationMethod.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (unBindTime.present) {
      map['un_bind_time'] = Variable<String>(unBindTime.value);
    }
    if (deviceName.present) {
      map['device_name'] = Variable<String>(deviceName.value);
    }
    if (deviceMac.present) {
      map['device_mac'] = Variable<String>(deviceMac.value);
    }
    if (needUpload.present) {
      map['need_upload'] = Variable<bool>(needUpload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BindDeviceCompanion(')
          ..write('id: $id, ')
          ..write('patientId: $patientId, ')
          ..write('deviceSN: $deviceSN, ')
          ..write('categoryName: $categoryName, ')
          ..write('categoryType: $categoryType, ')
          ..write('equipmentName: $equipmentName, ')
          ..write('manufacturer: $manufacturer, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('bindTime: $bindTime, ')
          ..write('communicationMethod: $communicationMethod, ')
          ..write('status: $status, ')
          ..write('unBindTime: $unBindTime, ')
          ..write('deviceName: $deviceName, ')
          ..write('deviceMac: $deviceMac, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }
}

class $PumpBasalRecordsTable extends PumpBasalRecords
    with TableInfo<$PumpBasalRecordsTable, PumpBasalRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PumpBasalRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _pumpSNMeta = const VerificationMeta('pumpSN');
  @override
  late final GeneratedColumn<String> pumpSN = GeneratedColumn<String>(
      'pump_s_n', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _startTimeMeta =
      const VerificationMeta('startTime');
  @override
  late final GeneratedColumn<String> startTime = GeneratedColumn<String>(
      'start_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _endTimeMeta =
      const VerificationMeta('endTime');
  @override
  late final GeneratedColumn<String> endTime = GeneratedColumn<String>(
      'end_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _baseRateMeta =
      const VerificationMeta('baseRate');
  @override
  late final GeneratedColumn<double> baseRate = GeneratedColumn<double>(
      'base_rate', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _basalTypeMeta =
      const VerificationMeta('basalType');
  @override
  late final GeneratedColumn<int> basalType = GeneratedColumn<int>(
      'basal_type', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _recordIndexMeta =
      const VerificationMeta('recordIndex');
  @override
  late final GeneratedColumn<String> recordIndex = GeneratedColumn<String>(
      'record_index', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _needUploadMeta =
      const VerificationMeta('needUpload');
  @override
  late final GeneratedColumn<bool> needUpload = GeneratedColumn<bool>(
      'need_upload', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("need_upload" IN (0, 1))'),
      defaultValue: Constant(true));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        pumpSN,
        startTime,
        endTime,
        baseRate,
        basalType,
        recordIndex,
        needUpload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pump_basal_records';
  @override
  VerificationContext validateIntegrity(Insertable<PumpBasalRecord> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('pump_s_n')) {
      context.handle(_pumpSNMeta,
          pumpSN.isAcceptableOrUnknown(data['pump_s_n']!, _pumpSNMeta));
    } else if (isInserting) {
      context.missing(_pumpSNMeta);
    }
    if (data.containsKey('start_time')) {
      context.handle(_startTimeMeta,
          startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta));
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(_endTimeMeta,
          endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta));
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('base_rate')) {
      context.handle(_baseRateMeta,
          baseRate.isAcceptableOrUnknown(data['base_rate']!, _baseRateMeta));
    }
    if (data.containsKey('basal_type')) {
      context.handle(_basalTypeMeta,
          basalType.isAcceptableOrUnknown(data['basal_type']!, _basalTypeMeta));
    }
    if (data.containsKey('record_index')) {
      context.handle(
          _recordIndexMeta,
          recordIndex.isAcceptableOrUnknown(
              data['record_index']!, _recordIndexMeta));
    }
    if (data.containsKey('need_upload')) {
      context.handle(
          _needUploadMeta,
          needUpload.isAcceptableOrUnknown(
              data['need_upload']!, _needUploadMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PumpBasalRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PumpBasalRecord(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      pumpSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pump_s_n'])!,
      startTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}start_time'])!,
      endTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}end_time'])!,
      baseRate: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}base_rate']),
      basalType: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}basal_type'])!,
      recordIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}record_index'])!,
      needUpload: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}need_upload'])!,
    );
  }

  @override
  $PumpBasalRecordsTable createAlias(String alias) {
    return $PumpBasalRecordsTable(attachedDatabase, alias);
  }
}

class PumpBasalRecord extends DataClass implements Insertable<PumpBasalRecord> {
  final int? id;
  final String pumpSN;
  final String startTime;
  final String endTime;
  final double? baseRate;
  final int basalType;
  final String recordIndex;
  final bool needUpload;
  const PumpBasalRecord(
      {this.id,
      required this.pumpSN,
      required this.startTime,
      required this.endTime,
      this.baseRate,
      required this.basalType,
      required this.recordIndex,
      required this.needUpload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    map['pump_s_n'] = Variable<String>(pumpSN);
    map['start_time'] = Variable<String>(startTime);
    map['end_time'] = Variable<String>(endTime);
    if (!nullToAbsent || baseRate != null) {
      map['base_rate'] = Variable<double>(baseRate);
    }
    map['basal_type'] = Variable<int>(basalType);
    map['record_index'] = Variable<String>(recordIndex);
    map['need_upload'] = Variable<bool>(needUpload);
    return map;
  }

  PumpBasalRecordsCompanion toCompanion(bool nullToAbsent) {
    return PumpBasalRecordsCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      pumpSN: Value(pumpSN),
      startTime: Value(startTime),
      endTime: Value(endTime),
      baseRate: baseRate == null && nullToAbsent
          ? const Value.absent()
          : Value(baseRate),
      basalType: Value(basalType),
      recordIndex: Value(recordIndex),
      needUpload: Value(needUpload),
    );
  }

  factory PumpBasalRecord.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PumpBasalRecord(
      id: serializer.fromJson<int?>(json['id']),
      pumpSN: serializer.fromJson<String>(json['pumpSN']),
      startTime: serializer.fromJson<String>(json['startTime']),
      endTime: serializer.fromJson<String>(json['endTime']),
      baseRate: serializer.fromJson<double?>(json['baseRate']),
      basalType: serializer.fromJson<int>(json['basalType']),
      recordIndex: serializer.fromJson<String>(json['recordIndex']),
      needUpload: serializer.fromJson<bool>(json['needUpload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'pumpSN': serializer.toJson<String>(pumpSN),
      'startTime': serializer.toJson<String>(startTime),
      'endTime': serializer.toJson<String>(endTime),
      'baseRate': serializer.toJson<double?>(baseRate),
      'basalType': serializer.toJson<int>(basalType),
      'recordIndex': serializer.toJson<String>(recordIndex),
      'needUpload': serializer.toJson<bool>(needUpload),
    };
  }

  PumpBasalRecord copyWith(
          {Value<int?> id = const Value.absent(),
          String? pumpSN,
          String? startTime,
          String? endTime,
          Value<double?> baseRate = const Value.absent(),
          int? basalType,
          String? recordIndex,
          bool? needUpload}) =>
      PumpBasalRecord(
        id: id.present ? id.value : this.id,
        pumpSN: pumpSN ?? this.pumpSN,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        baseRate: baseRate.present ? baseRate.value : this.baseRate,
        basalType: basalType ?? this.basalType,
        recordIndex: recordIndex ?? this.recordIndex,
        needUpload: needUpload ?? this.needUpload,
      );
  PumpBasalRecord copyWithCompanion(PumpBasalRecordsCompanion data) {
    return PumpBasalRecord(
      id: data.id.present ? data.id.value : this.id,
      pumpSN: data.pumpSN.present ? data.pumpSN.value : this.pumpSN,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      baseRate: data.baseRate.present ? data.baseRate.value : this.baseRate,
      basalType: data.basalType.present ? data.basalType.value : this.basalType,
      recordIndex:
          data.recordIndex.present ? data.recordIndex.value : this.recordIndex,
      needUpload:
          data.needUpload.present ? data.needUpload.value : this.needUpload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PumpBasalRecord(')
          ..write('id: $id, ')
          ..write('pumpSN: $pumpSN, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('baseRate: $baseRate, ')
          ..write('basalType: $basalType, ')
          ..write('recordIndex: $recordIndex, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, pumpSN, startTime, endTime, baseRate,
      basalType, recordIndex, needUpload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PumpBasalRecord &&
          other.id == this.id &&
          other.pumpSN == this.pumpSN &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.baseRate == this.baseRate &&
          other.basalType == this.basalType &&
          other.recordIndex == this.recordIndex &&
          other.needUpload == this.needUpload);
}

class PumpBasalRecordsCompanion extends UpdateCompanion<PumpBasalRecord> {
  final Value<int?> id;
  final Value<String> pumpSN;
  final Value<String> startTime;
  final Value<String> endTime;
  final Value<double?> baseRate;
  final Value<int> basalType;
  final Value<String> recordIndex;
  final Value<bool> needUpload;
  const PumpBasalRecordsCompanion({
    this.id = const Value.absent(),
    this.pumpSN = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.baseRate = const Value.absent(),
    this.basalType = const Value.absent(),
    this.recordIndex = const Value.absent(),
    this.needUpload = const Value.absent(),
  });
  PumpBasalRecordsCompanion.insert({
    this.id = const Value.absent(),
    required String pumpSN,
    required String startTime,
    required String endTime,
    this.baseRate = const Value.absent(),
    this.basalType = const Value.absent(),
    this.recordIndex = const Value.absent(),
    this.needUpload = const Value.absent(),
  })  : pumpSN = Value(pumpSN),
        startTime = Value(startTime),
        endTime = Value(endTime);
  static Insertable<PumpBasalRecord> custom({
    Expression<int>? id,
    Expression<String>? pumpSN,
    Expression<String>? startTime,
    Expression<String>? endTime,
    Expression<double>? baseRate,
    Expression<int>? basalType,
    Expression<String>? recordIndex,
    Expression<bool>? needUpload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pumpSN != null) 'pump_s_n': pumpSN,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (baseRate != null) 'base_rate': baseRate,
      if (basalType != null) 'basal_type': basalType,
      if (recordIndex != null) 'record_index': recordIndex,
      if (needUpload != null) 'need_upload': needUpload,
    });
  }

  PumpBasalRecordsCompanion copyWith(
      {Value<int?>? id,
      Value<String>? pumpSN,
      Value<String>? startTime,
      Value<String>? endTime,
      Value<double?>? baseRate,
      Value<int>? basalType,
      Value<String>? recordIndex,
      Value<bool>? needUpload}) {
    return PumpBasalRecordsCompanion(
      id: id ?? this.id,
      pumpSN: pumpSN ?? this.pumpSN,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      baseRate: baseRate ?? this.baseRate,
      basalType: basalType ?? this.basalType,
      recordIndex: recordIndex ?? this.recordIndex,
      needUpload: needUpload ?? this.needUpload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (pumpSN.present) {
      map['pump_s_n'] = Variable<String>(pumpSN.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<String>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<String>(endTime.value);
    }
    if (baseRate.present) {
      map['base_rate'] = Variable<double>(baseRate.value);
    }
    if (basalType.present) {
      map['basal_type'] = Variable<int>(basalType.value);
    }
    if (recordIndex.present) {
      map['record_index'] = Variable<String>(recordIndex.value);
    }
    if (needUpload.present) {
      map['need_upload'] = Variable<bool>(needUpload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PumpBasalRecordsCompanion(')
          ..write('id: $id, ')
          ..write('pumpSN: $pumpSN, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('baseRate: $baseRate, ')
          ..write('basalType: $basalType, ')
          ..write('recordIndex: $recordIndex, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }
}

class $PumpBolusRecordsTable extends PumpBolusRecords
    with TableInfo<$PumpBolusRecordsTable, PumpBolusRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PumpBolusRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _pumpSNMeta = const VerificationMeta('pumpSN');
  @override
  late final GeneratedColumn<String> pumpSN = GeneratedColumn<String>(
      'pump_s_n', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _measureTimeMeta =
      const VerificationMeta('measureTime');
  @override
  late final GeneratedColumn<String> measureTime = GeneratedColumn<String>(
      'measure_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _doseMeta = const VerificationMeta('dose');
  @override
  late final GeneratedColumn<double> dose = GeneratedColumn<double>(
      'dose', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _measureEndTimeMeta =
      const VerificationMeta('measureEndTime');
  @override
  late final GeneratedColumn<String> measureEndTime = GeneratedColumn<String>(
      'measure_end_time', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _targetDosageMeta =
      const VerificationMeta('targetDosage');
  @override
  late final GeneratedColumn<double> targetDosage = GeneratedColumn<double>(
      'target_dosage', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _bolusTypeMeta =
      const VerificationMeta('bolusType');
  @override
  late final GeneratedColumn<int> bolusType = GeneratedColumn<int>(
      'bolus_type', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _recordIndexMeta =
      const VerificationMeta('recordIndex');
  @override
  late final GeneratedColumn<String> recordIndex = GeneratedColumn<String>(
      'record_index', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _needUploadMeta =
      const VerificationMeta('needUpload');
  @override
  late final GeneratedColumn<bool> needUpload = GeneratedColumn<bool>(
      'need_upload', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("need_upload" IN (0, 1))'),
      defaultValue: Constant(true));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        pumpSN,
        measureTime,
        dose,
        measureEndTime,
        targetDosage,
        bolusType,
        recordIndex,
        needUpload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pump_bolus_records';
  @override
  VerificationContext validateIntegrity(Insertable<PumpBolusRecord> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('pump_s_n')) {
      context.handle(_pumpSNMeta,
          pumpSN.isAcceptableOrUnknown(data['pump_s_n']!, _pumpSNMeta));
    } else if (isInserting) {
      context.missing(_pumpSNMeta);
    }
    if (data.containsKey('measure_time')) {
      context.handle(
          _measureTimeMeta,
          measureTime.isAcceptableOrUnknown(
              data['measure_time']!, _measureTimeMeta));
    } else if (isInserting) {
      context.missing(_measureTimeMeta);
    }
    if (data.containsKey('dose')) {
      context.handle(
          _doseMeta, dose.isAcceptableOrUnknown(data['dose']!, _doseMeta));
    }
    if (data.containsKey('measure_end_time')) {
      context.handle(
          _measureEndTimeMeta,
          measureEndTime.isAcceptableOrUnknown(
              data['measure_end_time']!, _measureEndTimeMeta));
    }
    if (data.containsKey('target_dosage')) {
      context.handle(
          _targetDosageMeta,
          targetDosage.isAcceptableOrUnknown(
              data['target_dosage']!, _targetDosageMeta));
    }
    if (data.containsKey('bolus_type')) {
      context.handle(_bolusTypeMeta,
          bolusType.isAcceptableOrUnknown(data['bolus_type']!, _bolusTypeMeta));
    }
    if (data.containsKey('record_index')) {
      context.handle(
          _recordIndexMeta,
          recordIndex.isAcceptableOrUnknown(
              data['record_index']!, _recordIndexMeta));
    }
    if (data.containsKey('need_upload')) {
      context.handle(
          _needUploadMeta,
          needUpload.isAcceptableOrUnknown(
              data['need_upload']!, _needUploadMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PumpBolusRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PumpBolusRecord(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      pumpSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pump_s_n'])!,
      measureTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measure_time'])!,
      dose: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}dose']),
      measureEndTime: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}measure_end_time']),
      targetDosage: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}target_dosage']),
      bolusType: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}bolus_type'])!,
      recordIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}record_index'])!,
      needUpload: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}need_upload'])!,
    );
  }

  @override
  $PumpBolusRecordsTable createAlias(String alias) {
    return $PumpBolusRecordsTable(attachedDatabase, alias);
  }
}

class PumpBolusRecord extends DataClass implements Insertable<PumpBolusRecord> {
  final int? id;
  final String pumpSN;
  final String measureTime;
  final double? dose;
  final String? measureEndTime;
  final double? targetDosage;
  final int bolusType;
  final String recordIndex;
  final bool needUpload;
  const PumpBolusRecord(
      {this.id,
      required this.pumpSN,
      required this.measureTime,
      this.dose,
      this.measureEndTime,
      this.targetDosage,
      required this.bolusType,
      required this.recordIndex,
      required this.needUpload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    map['pump_s_n'] = Variable<String>(pumpSN);
    map['measure_time'] = Variable<String>(measureTime);
    if (!nullToAbsent || dose != null) {
      map['dose'] = Variable<double>(dose);
    }
    if (!nullToAbsent || measureEndTime != null) {
      map['measure_end_time'] = Variable<String>(measureEndTime);
    }
    if (!nullToAbsent || targetDosage != null) {
      map['target_dosage'] = Variable<double>(targetDosage);
    }
    map['bolus_type'] = Variable<int>(bolusType);
    map['record_index'] = Variable<String>(recordIndex);
    map['need_upload'] = Variable<bool>(needUpload);
    return map;
  }

  PumpBolusRecordsCompanion toCompanion(bool nullToAbsent) {
    return PumpBolusRecordsCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      pumpSN: Value(pumpSN),
      measureTime: Value(measureTime),
      dose: dose == null && nullToAbsent ? const Value.absent() : Value(dose),
      measureEndTime: measureEndTime == null && nullToAbsent
          ? const Value.absent()
          : Value(measureEndTime),
      targetDosage: targetDosage == null && nullToAbsent
          ? const Value.absent()
          : Value(targetDosage),
      bolusType: Value(bolusType),
      recordIndex: Value(recordIndex),
      needUpload: Value(needUpload),
    );
  }

  factory PumpBolusRecord.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PumpBolusRecord(
      id: serializer.fromJson<int?>(json['id']),
      pumpSN: serializer.fromJson<String>(json['pumpSN']),
      measureTime: serializer.fromJson<String>(json['measureTime']),
      dose: serializer.fromJson<double?>(json['dose']),
      measureEndTime: serializer.fromJson<String?>(json['measureEndTime']),
      targetDosage: serializer.fromJson<double?>(json['targetDosage']),
      bolusType: serializer.fromJson<int>(json['bolusType']),
      recordIndex: serializer.fromJson<String>(json['recordIndex']),
      needUpload: serializer.fromJson<bool>(json['needUpload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'pumpSN': serializer.toJson<String>(pumpSN),
      'measureTime': serializer.toJson<String>(measureTime),
      'dose': serializer.toJson<double?>(dose),
      'measureEndTime': serializer.toJson<String?>(measureEndTime),
      'targetDosage': serializer.toJson<double?>(targetDosage),
      'bolusType': serializer.toJson<int>(bolusType),
      'recordIndex': serializer.toJson<String>(recordIndex),
      'needUpload': serializer.toJson<bool>(needUpload),
    };
  }

  PumpBolusRecord copyWith(
          {Value<int?> id = const Value.absent(),
          String? pumpSN,
          String? measureTime,
          Value<double?> dose = const Value.absent(),
          Value<String?> measureEndTime = const Value.absent(),
          Value<double?> targetDosage = const Value.absent(),
          int? bolusType,
          String? recordIndex,
          bool? needUpload}) =>
      PumpBolusRecord(
        id: id.present ? id.value : this.id,
        pumpSN: pumpSN ?? this.pumpSN,
        measureTime: measureTime ?? this.measureTime,
        dose: dose.present ? dose.value : this.dose,
        measureEndTime:
            measureEndTime.present ? measureEndTime.value : this.measureEndTime,
        targetDosage:
            targetDosage.present ? targetDosage.value : this.targetDosage,
        bolusType: bolusType ?? this.bolusType,
        recordIndex: recordIndex ?? this.recordIndex,
        needUpload: needUpload ?? this.needUpload,
      );
  PumpBolusRecord copyWithCompanion(PumpBolusRecordsCompanion data) {
    return PumpBolusRecord(
      id: data.id.present ? data.id.value : this.id,
      pumpSN: data.pumpSN.present ? data.pumpSN.value : this.pumpSN,
      measureTime:
          data.measureTime.present ? data.measureTime.value : this.measureTime,
      dose: data.dose.present ? data.dose.value : this.dose,
      measureEndTime: data.measureEndTime.present
          ? data.measureEndTime.value
          : this.measureEndTime,
      targetDosage: data.targetDosage.present
          ? data.targetDosage.value
          : this.targetDosage,
      bolusType: data.bolusType.present ? data.bolusType.value : this.bolusType,
      recordIndex:
          data.recordIndex.present ? data.recordIndex.value : this.recordIndex,
      needUpload:
          data.needUpload.present ? data.needUpload.value : this.needUpload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PumpBolusRecord(')
          ..write('id: $id, ')
          ..write('pumpSN: $pumpSN, ')
          ..write('measureTime: $measureTime, ')
          ..write('dose: $dose, ')
          ..write('measureEndTime: $measureEndTime, ')
          ..write('targetDosage: $targetDosage, ')
          ..write('bolusType: $bolusType, ')
          ..write('recordIndex: $recordIndex, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, pumpSN, measureTime, dose, measureEndTime,
      targetDosage, bolusType, recordIndex, needUpload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PumpBolusRecord &&
          other.id == this.id &&
          other.pumpSN == this.pumpSN &&
          other.measureTime == this.measureTime &&
          other.dose == this.dose &&
          other.measureEndTime == this.measureEndTime &&
          other.targetDosage == this.targetDosage &&
          other.bolusType == this.bolusType &&
          other.recordIndex == this.recordIndex &&
          other.needUpload == this.needUpload);
}

class PumpBolusRecordsCompanion extends UpdateCompanion<PumpBolusRecord> {
  final Value<int?> id;
  final Value<String> pumpSN;
  final Value<String> measureTime;
  final Value<double?> dose;
  final Value<String?> measureEndTime;
  final Value<double?> targetDosage;
  final Value<int> bolusType;
  final Value<String> recordIndex;
  final Value<bool> needUpload;
  const PumpBolusRecordsCompanion({
    this.id = const Value.absent(),
    this.pumpSN = const Value.absent(),
    this.measureTime = const Value.absent(),
    this.dose = const Value.absent(),
    this.measureEndTime = const Value.absent(),
    this.targetDosage = const Value.absent(),
    this.bolusType = const Value.absent(),
    this.recordIndex = const Value.absent(),
    this.needUpload = const Value.absent(),
  });
  PumpBolusRecordsCompanion.insert({
    this.id = const Value.absent(),
    required String pumpSN,
    required String measureTime,
    this.dose = const Value.absent(),
    this.measureEndTime = const Value.absent(),
    this.targetDosage = const Value.absent(),
    this.bolusType = const Value.absent(),
    this.recordIndex = const Value.absent(),
    this.needUpload = const Value.absent(),
  })  : pumpSN = Value(pumpSN),
        measureTime = Value(measureTime);
  static Insertable<PumpBolusRecord> custom({
    Expression<int>? id,
    Expression<String>? pumpSN,
    Expression<String>? measureTime,
    Expression<double>? dose,
    Expression<String>? measureEndTime,
    Expression<double>? targetDosage,
    Expression<int>? bolusType,
    Expression<String>? recordIndex,
    Expression<bool>? needUpload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pumpSN != null) 'pump_s_n': pumpSN,
      if (measureTime != null) 'measure_time': measureTime,
      if (dose != null) 'dose': dose,
      if (measureEndTime != null) 'measure_end_time': measureEndTime,
      if (targetDosage != null) 'target_dosage': targetDosage,
      if (bolusType != null) 'bolus_type': bolusType,
      if (recordIndex != null) 'record_index': recordIndex,
      if (needUpload != null) 'need_upload': needUpload,
    });
  }

  PumpBolusRecordsCompanion copyWith(
      {Value<int?>? id,
      Value<String>? pumpSN,
      Value<String>? measureTime,
      Value<double?>? dose,
      Value<String?>? measureEndTime,
      Value<double?>? targetDosage,
      Value<int>? bolusType,
      Value<String>? recordIndex,
      Value<bool>? needUpload}) {
    return PumpBolusRecordsCompanion(
      id: id ?? this.id,
      pumpSN: pumpSN ?? this.pumpSN,
      measureTime: measureTime ?? this.measureTime,
      dose: dose ?? this.dose,
      measureEndTime: measureEndTime ?? this.measureEndTime,
      targetDosage: targetDosage ?? this.targetDosage,
      bolusType: bolusType ?? this.bolusType,
      recordIndex: recordIndex ?? this.recordIndex,
      needUpload: needUpload ?? this.needUpload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (pumpSN.present) {
      map['pump_s_n'] = Variable<String>(pumpSN.value);
    }
    if (measureTime.present) {
      map['measure_time'] = Variable<String>(measureTime.value);
    }
    if (dose.present) {
      map['dose'] = Variable<double>(dose.value);
    }
    if (measureEndTime.present) {
      map['measure_end_time'] = Variable<String>(measureEndTime.value);
    }
    if (targetDosage.present) {
      map['target_dosage'] = Variable<double>(targetDosage.value);
    }
    if (bolusType.present) {
      map['bolus_type'] = Variable<int>(bolusType.value);
    }
    if (recordIndex.present) {
      map['record_index'] = Variable<String>(recordIndex.value);
    }
    if (needUpload.present) {
      map['need_upload'] = Variable<bool>(needUpload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PumpBolusRecordsCompanion(')
          ..write('id: $id, ')
          ..write('pumpSN: $pumpSN, ')
          ..write('measureTime: $measureTime, ')
          ..write('dose: $dose, ')
          ..write('measureEndTime: $measureEndTime, ')
          ..write('targetDosage: $targetDosage, ')
          ..write('bolusType: $bolusType, ')
          ..write('recordIndex: $recordIndex, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }
}

class $PumpAlertTable extends PumpAlert
    with TableInfo<$PumpAlertTable, PumpAlertData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PumpAlertTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _pumpSNMeta = const VerificationMeta('pumpSN');
  @override
  late final GeneratedColumn<String> pumpSN = GeneratedColumn<String>(
      'pump_s_n', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _alertTimeMeta =
      const VerificationMeta('alertTime');
  @override
  late final GeneratedColumn<String> alertTime = GeneratedColumn<String>(
      'alert_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _alertTypeMeta =
      const VerificationMeta('alertType');
  @override
  late final GeneratedColumn<int> alertType = GeneratedColumn<int>(
      'alert_type', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _alarmStatusMeta =
      const VerificationMeta('alarmStatus');
  @override
  late final GeneratedColumn<int> alarmStatus = GeneratedColumn<int>(
      'alarm_status', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _needUploadMeta =
      const VerificationMeta('needUpload');
  @override
  late final GeneratedColumn<bool> needUpload = GeneratedColumn<bool>(
      'need_upload', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("need_upload" IN (0, 1))'),
      defaultValue: Constant(true));
  @override
  List<GeneratedColumn> get $columns =>
      [id, pumpSN, alertTime, alertType, alarmStatus, needUpload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pump_alert';
  @override
  VerificationContext validateIntegrity(Insertable<PumpAlertData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('pump_s_n')) {
      context.handle(_pumpSNMeta,
          pumpSN.isAcceptableOrUnknown(data['pump_s_n']!, _pumpSNMeta));
    } else if (isInserting) {
      context.missing(_pumpSNMeta);
    }
    if (data.containsKey('alert_time')) {
      context.handle(_alertTimeMeta,
          alertTime.isAcceptableOrUnknown(data['alert_time']!, _alertTimeMeta));
    } else if (isInserting) {
      context.missing(_alertTimeMeta);
    }
    if (data.containsKey('alert_type')) {
      context.handle(_alertTypeMeta,
          alertType.isAcceptableOrUnknown(data['alert_type']!, _alertTypeMeta));
    } else if (isInserting) {
      context.missing(_alertTypeMeta);
    }
    if (data.containsKey('alarm_status')) {
      context.handle(
          _alarmStatusMeta,
          alarmStatus.isAcceptableOrUnknown(
              data['alarm_status']!, _alarmStatusMeta));
    }
    if (data.containsKey('need_upload')) {
      context.handle(
          _needUploadMeta,
          needUpload.isAcceptableOrUnknown(
              data['need_upload']!, _needUploadMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PumpAlertData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PumpAlertData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      pumpSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pump_s_n'])!,
      alertTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}alert_time'])!,
      alertType: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}alert_type'])!,
      alarmStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}alarm_status'])!,
      needUpload: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}need_upload'])!,
    );
  }

  @override
  $PumpAlertTable createAlias(String alias) {
    return $PumpAlertTable(attachedDatabase, alias);
  }
}

class PumpAlertData extends DataClass implements Insertable<PumpAlertData> {
  final int? id;
  final String pumpSN;
  final String alertTime;
  final int alertType;
  final int alarmStatus;
  final bool needUpload;
  const PumpAlertData(
      {this.id,
      required this.pumpSN,
      required this.alertTime,
      required this.alertType,
      required this.alarmStatus,
      required this.needUpload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    map['pump_s_n'] = Variable<String>(pumpSN);
    map['alert_time'] = Variable<String>(alertTime);
    map['alert_type'] = Variable<int>(alertType);
    map['alarm_status'] = Variable<int>(alarmStatus);
    map['need_upload'] = Variable<bool>(needUpload);
    return map;
  }

  PumpAlertCompanion toCompanion(bool nullToAbsent) {
    return PumpAlertCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      pumpSN: Value(pumpSN),
      alertTime: Value(alertTime),
      alertType: Value(alertType),
      alarmStatus: Value(alarmStatus),
      needUpload: Value(needUpload),
    );
  }

  factory PumpAlertData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PumpAlertData(
      id: serializer.fromJson<int?>(json['id']),
      pumpSN: serializer.fromJson<String>(json['pumpSN']),
      alertTime: serializer.fromJson<String>(json['alertTime']),
      alertType: serializer.fromJson<int>(json['alertType']),
      alarmStatus: serializer.fromJson<int>(json['alarmStatus']),
      needUpload: serializer.fromJson<bool>(json['needUpload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'pumpSN': serializer.toJson<String>(pumpSN),
      'alertTime': serializer.toJson<String>(alertTime),
      'alertType': serializer.toJson<int>(alertType),
      'alarmStatus': serializer.toJson<int>(alarmStatus),
      'needUpload': serializer.toJson<bool>(needUpload),
    };
  }

  PumpAlertData copyWith(
          {Value<int?> id = const Value.absent(),
          String? pumpSN,
          String? alertTime,
          int? alertType,
          int? alarmStatus,
          bool? needUpload}) =>
      PumpAlertData(
        id: id.present ? id.value : this.id,
        pumpSN: pumpSN ?? this.pumpSN,
        alertTime: alertTime ?? this.alertTime,
        alertType: alertType ?? this.alertType,
        alarmStatus: alarmStatus ?? this.alarmStatus,
        needUpload: needUpload ?? this.needUpload,
      );
  PumpAlertData copyWithCompanion(PumpAlertCompanion data) {
    return PumpAlertData(
      id: data.id.present ? data.id.value : this.id,
      pumpSN: data.pumpSN.present ? data.pumpSN.value : this.pumpSN,
      alertTime: data.alertTime.present ? data.alertTime.value : this.alertTime,
      alertType: data.alertType.present ? data.alertType.value : this.alertType,
      alarmStatus:
          data.alarmStatus.present ? data.alarmStatus.value : this.alarmStatus,
      needUpload:
          data.needUpload.present ? data.needUpload.value : this.needUpload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PumpAlertData(')
          ..write('id: $id, ')
          ..write('pumpSN: $pumpSN, ')
          ..write('alertTime: $alertTime, ')
          ..write('alertType: $alertType, ')
          ..write('alarmStatus: $alarmStatus, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, pumpSN, alertTime, alertType, alarmStatus, needUpload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PumpAlertData &&
          other.id == this.id &&
          other.pumpSN == this.pumpSN &&
          other.alertTime == this.alertTime &&
          other.alertType == this.alertType &&
          other.alarmStatus == this.alarmStatus &&
          other.needUpload == this.needUpload);
}

class PumpAlertCompanion extends UpdateCompanion<PumpAlertData> {
  final Value<int?> id;
  final Value<String> pumpSN;
  final Value<String> alertTime;
  final Value<int> alertType;
  final Value<int> alarmStatus;
  final Value<bool> needUpload;
  const PumpAlertCompanion({
    this.id = const Value.absent(),
    this.pumpSN = const Value.absent(),
    this.alertTime = const Value.absent(),
    this.alertType = const Value.absent(),
    this.alarmStatus = const Value.absent(),
    this.needUpload = const Value.absent(),
  });
  PumpAlertCompanion.insert({
    this.id = const Value.absent(),
    required String pumpSN,
    required String alertTime,
    required int alertType,
    this.alarmStatus = const Value.absent(),
    this.needUpload = const Value.absent(),
  })  : pumpSN = Value(pumpSN),
        alertTime = Value(alertTime),
        alertType = Value(alertType);
  static Insertable<PumpAlertData> custom({
    Expression<int>? id,
    Expression<String>? pumpSN,
    Expression<String>? alertTime,
    Expression<int>? alertType,
    Expression<int>? alarmStatus,
    Expression<bool>? needUpload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pumpSN != null) 'pump_s_n': pumpSN,
      if (alertTime != null) 'alert_time': alertTime,
      if (alertType != null) 'alert_type': alertType,
      if (alarmStatus != null) 'alarm_status': alarmStatus,
      if (needUpload != null) 'need_upload': needUpload,
    });
  }

  PumpAlertCompanion copyWith(
      {Value<int?>? id,
      Value<String>? pumpSN,
      Value<String>? alertTime,
      Value<int>? alertType,
      Value<int>? alarmStatus,
      Value<bool>? needUpload}) {
    return PumpAlertCompanion(
      id: id ?? this.id,
      pumpSN: pumpSN ?? this.pumpSN,
      alertTime: alertTime ?? this.alertTime,
      alertType: alertType ?? this.alertType,
      alarmStatus: alarmStatus ?? this.alarmStatus,
      needUpload: needUpload ?? this.needUpload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (pumpSN.present) {
      map['pump_s_n'] = Variable<String>(pumpSN.value);
    }
    if (alertTime.present) {
      map['alert_time'] = Variable<String>(alertTime.value);
    }
    if (alertType.present) {
      map['alert_type'] = Variable<int>(alertType.value);
    }
    if (alarmStatus.present) {
      map['alarm_status'] = Variable<int>(alarmStatus.value);
    }
    if (needUpload.present) {
      map['need_upload'] = Variable<bool>(needUpload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PumpAlertCompanion(')
          ..write('id: $id, ')
          ..write('pumpSN: $pumpSN, ')
          ..write('alertTime: $alertTime, ')
          ..write('alertType: $alertType, ')
          ..write('alarmStatus: $alarmStatus, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }
}

class $KetoneRecordTable extends KetoneRecord
    with TableInfo<$KetoneRecordTable, KetoneRecordData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KetoneRecordTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _indexMeta = const VerificationMeta('index');
  @override
  late final GeneratedColumn<int> index = GeneratedColumn<int>(
      'index', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _measureTimeMeta =
      const VerificationMeta('measureTime');
  @override
  late final GeneratedColumn<String> measureTime = GeneratedColumn<String>(
      'measure_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<double> value = GeneratedColumn<double>(
      'value', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _deviceSNMeta =
      const VerificationMeta('deviceSN');
  @override
  late final GeneratedColumn<String> deviceSN = GeneratedColumn<String>(
      'device_s_n', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _patientIdMeta =
      const VerificationMeta('patientId');
  @override
  late final GeneratedColumn<int> patientId = GeneratedColumn<int>(
      'patient_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _dataSourceMeta =
      const VerificationMeta('dataSource');
  @override
  late final GeneratedColumn<int> dataSource = GeneratedColumn<int>(
      'data_source', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _equipmentTypeMeta =
      const VerificationMeta('equipmentType');
  @override
  late final GeneratedColumn<String> equipmentType = GeneratedColumn<String>(
      'equipment_type', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _needUploadMeta =
      const VerificationMeta('needUpload');
  @override
  late final GeneratedColumn<bool> needUpload = GeneratedColumn<bool>(
      'need_upload', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("need_upload" IN (0, 1))'),
      defaultValue: Constant(true));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        index,
        measureTime,
        value,
        deviceSN,
        patientId,
        dataSource,
        equipmentType,
        needUpload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ketone_record';
  @override
  VerificationContext validateIntegrity(Insertable<KetoneRecordData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('index')) {
      context.handle(
          _indexMeta, index.isAcceptableOrUnknown(data['index']!, _indexMeta));
    }
    if (data.containsKey('measure_time')) {
      context.handle(
          _measureTimeMeta,
          measureTime.isAcceptableOrUnknown(
              data['measure_time']!, _measureTimeMeta));
    } else if (isInserting) {
      context.missing(_measureTimeMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    }
    if (data.containsKey('device_s_n')) {
      context.handle(_deviceSNMeta,
          deviceSN.isAcceptableOrUnknown(data['device_s_n']!, _deviceSNMeta));
    }
    if (data.containsKey('patient_id')) {
      context.handle(_patientIdMeta,
          patientId.isAcceptableOrUnknown(data['patient_id']!, _patientIdMeta));
    }
    if (data.containsKey('data_source')) {
      context.handle(
          _dataSourceMeta,
          dataSource.isAcceptableOrUnknown(
              data['data_source']!, _dataSourceMeta));
    } else if (isInserting) {
      context.missing(_dataSourceMeta);
    }
    if (data.containsKey('equipment_type')) {
      context.handle(
          _equipmentTypeMeta,
          equipmentType.isAcceptableOrUnknown(
              data['equipment_type']!, _equipmentTypeMeta));
    }
    if (data.containsKey('need_upload')) {
      context.handle(
          _needUploadMeta,
          needUpload.isAcceptableOrUnknown(
              data['need_upload']!, _needUploadMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  KetoneRecordData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KetoneRecordData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      index: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}index']),
      measureTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measure_time'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}value']),
      deviceSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_s_n']),
      patientId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}patient_id']),
      dataSource: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}data_source'])!,
      equipmentType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}equipment_type']),
      needUpload: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}need_upload'])!,
    );
  }

  @override
  $KetoneRecordTable createAlias(String alias) {
    return $KetoneRecordTable(attachedDatabase, alias);
  }
}

class KetoneRecordData extends DataClass
    implements Insertable<KetoneRecordData> {
  final int? id;
  final int? index;
  final String measureTime;
  final double? value;
  final String? deviceSN;
  final int? patientId;
  final int dataSource;
  final String? equipmentType;
  final bool needUpload;
  const KetoneRecordData(
      {this.id,
      this.index,
      required this.measureTime,
      this.value,
      this.deviceSN,
      this.patientId,
      required this.dataSource,
      this.equipmentType,
      required this.needUpload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    if (!nullToAbsent || index != null) {
      map['index'] = Variable<int>(index);
    }
    map['measure_time'] = Variable<String>(measureTime);
    if (!nullToAbsent || value != null) {
      map['value'] = Variable<double>(value);
    }
    if (!nullToAbsent || deviceSN != null) {
      map['device_s_n'] = Variable<String>(deviceSN);
    }
    if (!nullToAbsent || patientId != null) {
      map['patient_id'] = Variable<int>(patientId);
    }
    map['data_source'] = Variable<int>(dataSource);
    if (!nullToAbsent || equipmentType != null) {
      map['equipment_type'] = Variable<String>(equipmentType);
    }
    map['need_upload'] = Variable<bool>(needUpload);
    return map;
  }

  KetoneRecordCompanion toCompanion(bool nullToAbsent) {
    return KetoneRecordCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      index:
          index == null && nullToAbsent ? const Value.absent() : Value(index),
      measureTime: Value(measureTime),
      value:
          value == null && nullToAbsent ? const Value.absent() : Value(value),
      deviceSN: deviceSN == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceSN),
      patientId: patientId == null && nullToAbsent
          ? const Value.absent()
          : Value(patientId),
      dataSource: Value(dataSource),
      equipmentType: equipmentType == null && nullToAbsent
          ? const Value.absent()
          : Value(equipmentType),
      needUpload: Value(needUpload),
    );
  }

  factory KetoneRecordData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KetoneRecordData(
      id: serializer.fromJson<int?>(json['id']),
      index: serializer.fromJson<int?>(json['index']),
      measureTime: serializer.fromJson<String>(json['measureTime']),
      value: serializer.fromJson<double?>(json['value']),
      deviceSN: serializer.fromJson<String?>(json['deviceSN']),
      patientId: serializer.fromJson<int?>(json['patientId']),
      dataSource: serializer.fromJson<int>(json['dataSource']),
      equipmentType: serializer.fromJson<String?>(json['equipmentType']),
      needUpload: serializer.fromJson<bool>(json['needUpload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'index': serializer.toJson<int?>(index),
      'measureTime': serializer.toJson<String>(measureTime),
      'value': serializer.toJson<double?>(value),
      'deviceSN': serializer.toJson<String?>(deviceSN),
      'patientId': serializer.toJson<int?>(patientId),
      'dataSource': serializer.toJson<int>(dataSource),
      'equipmentType': serializer.toJson<String?>(equipmentType),
      'needUpload': serializer.toJson<bool>(needUpload),
    };
  }

  KetoneRecordData copyWith(
          {Value<int?> id = const Value.absent(),
          Value<int?> index = const Value.absent(),
          String? measureTime,
          Value<double?> value = const Value.absent(),
          Value<String?> deviceSN = const Value.absent(),
          Value<int?> patientId = const Value.absent(),
          int? dataSource,
          Value<String?> equipmentType = const Value.absent(),
          bool? needUpload}) =>
      KetoneRecordData(
        id: id.present ? id.value : this.id,
        index: index.present ? index.value : this.index,
        measureTime: measureTime ?? this.measureTime,
        value: value.present ? value.value : this.value,
        deviceSN: deviceSN.present ? deviceSN.value : this.deviceSN,
        patientId: patientId.present ? patientId.value : this.patientId,
        dataSource: dataSource ?? this.dataSource,
        equipmentType:
            equipmentType.present ? equipmentType.value : this.equipmentType,
        needUpload: needUpload ?? this.needUpload,
      );
  KetoneRecordData copyWithCompanion(KetoneRecordCompanion data) {
    return KetoneRecordData(
      id: data.id.present ? data.id.value : this.id,
      index: data.index.present ? data.index.value : this.index,
      measureTime:
          data.measureTime.present ? data.measureTime.value : this.measureTime,
      value: data.value.present ? data.value.value : this.value,
      deviceSN: data.deviceSN.present ? data.deviceSN.value : this.deviceSN,
      patientId: data.patientId.present ? data.patientId.value : this.patientId,
      dataSource:
          data.dataSource.present ? data.dataSource.value : this.dataSource,
      equipmentType: data.equipmentType.present
          ? data.equipmentType.value
          : this.equipmentType,
      needUpload:
          data.needUpload.present ? data.needUpload.value : this.needUpload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KetoneRecordData(')
          ..write('id: $id, ')
          ..write('index: $index, ')
          ..write('measureTime: $measureTime, ')
          ..write('value: $value, ')
          ..write('deviceSN: $deviceSN, ')
          ..write('patientId: $patientId, ')
          ..write('dataSource: $dataSource, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, index, measureTime, value, deviceSN,
      patientId, dataSource, equipmentType, needUpload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KetoneRecordData &&
          other.id == this.id &&
          other.index == this.index &&
          other.measureTime == this.measureTime &&
          other.value == this.value &&
          other.deviceSN == this.deviceSN &&
          other.patientId == this.patientId &&
          other.dataSource == this.dataSource &&
          other.equipmentType == this.equipmentType &&
          other.needUpload == this.needUpload);
}

class KetoneRecordCompanion extends UpdateCompanion<KetoneRecordData> {
  final Value<int?> id;
  final Value<int?> index;
  final Value<String> measureTime;
  final Value<double?> value;
  final Value<String?> deviceSN;
  final Value<int?> patientId;
  final Value<int> dataSource;
  final Value<String?> equipmentType;
  final Value<bool> needUpload;
  const KetoneRecordCompanion({
    this.id = const Value.absent(),
    this.index = const Value.absent(),
    this.measureTime = const Value.absent(),
    this.value = const Value.absent(),
    this.deviceSN = const Value.absent(),
    this.patientId = const Value.absent(),
    this.dataSource = const Value.absent(),
    this.equipmentType = const Value.absent(),
    this.needUpload = const Value.absent(),
  });
  KetoneRecordCompanion.insert({
    this.id = const Value.absent(),
    this.index = const Value.absent(),
    required String measureTime,
    this.value = const Value.absent(),
    this.deviceSN = const Value.absent(),
    this.patientId = const Value.absent(),
    required int dataSource,
    this.equipmentType = const Value.absent(),
    this.needUpload = const Value.absent(),
  })  : measureTime = Value(measureTime),
        dataSource = Value(dataSource);
  static Insertable<KetoneRecordData> custom({
    Expression<int>? id,
    Expression<int>? index,
    Expression<String>? measureTime,
    Expression<double>? value,
    Expression<String>? deviceSN,
    Expression<int>? patientId,
    Expression<int>? dataSource,
    Expression<String>? equipmentType,
    Expression<bool>? needUpload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (index != null) 'index': index,
      if (measureTime != null) 'measure_time': measureTime,
      if (value != null) 'value': value,
      if (deviceSN != null) 'device_s_n': deviceSN,
      if (patientId != null) 'patient_id': patientId,
      if (dataSource != null) 'data_source': dataSource,
      if (equipmentType != null) 'equipment_type': equipmentType,
      if (needUpload != null) 'need_upload': needUpload,
    });
  }

  KetoneRecordCompanion copyWith(
      {Value<int?>? id,
      Value<int?>? index,
      Value<String>? measureTime,
      Value<double?>? value,
      Value<String?>? deviceSN,
      Value<int?>? patientId,
      Value<int>? dataSource,
      Value<String?>? equipmentType,
      Value<bool>? needUpload}) {
    return KetoneRecordCompanion(
      id: id ?? this.id,
      index: index ?? this.index,
      measureTime: measureTime ?? this.measureTime,
      value: value ?? this.value,
      deviceSN: deviceSN ?? this.deviceSN,
      patientId: patientId ?? this.patientId,
      dataSource: dataSource ?? this.dataSource,
      equipmentType: equipmentType ?? this.equipmentType,
      needUpload: needUpload ?? this.needUpload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (index.present) {
      map['index'] = Variable<int>(index.value);
    }
    if (measureTime.present) {
      map['measure_time'] = Variable<String>(measureTime.value);
    }
    if (value.present) {
      map['value'] = Variable<double>(value.value);
    }
    if (deviceSN.present) {
      map['device_s_n'] = Variable<String>(deviceSN.value);
    }
    if (patientId.present) {
      map['patient_id'] = Variable<int>(patientId.value);
    }
    if (dataSource.present) {
      map['data_source'] = Variable<int>(dataSource.value);
    }
    if (equipmentType.present) {
      map['equipment_type'] = Variable<String>(equipmentType.value);
    }
    if (needUpload.present) {
      map['need_upload'] = Variable<bool>(needUpload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KetoneRecordCompanion(')
          ..write('id: $id, ')
          ..write('index: $index, ')
          ..write('measureTime: $measureTime, ')
          ..write('value: $value, ')
          ..write('deviceSN: $deviceSN, ')
          ..write('patientId: $patientId, ')
          ..write('dataSource: $dataSource, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }
}

class $BloodLipidRecordTable extends BloodLipidRecord
    with TableInfo<$BloodLipidRecordTable, BloodLipidRecordData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BloodLipidRecordTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _indexMeta = const VerificationMeta('index');
  @override
  late final GeneratedColumn<int> index = GeneratedColumn<int>(
      'index', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _measureTimeMeta =
      const VerificationMeta('measureTime');
  @override
  late final GeneratedColumn<String> measureTime = GeneratedColumn<String>(
      'measure_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _mTcMeta = const VerificationMeta('mTc');
  @override
  late final GeneratedColumn<double> mTc = GeneratedColumn<double>(
      'm_tc', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _mTgMeta = const VerificationMeta('mTg');
  @override
  late final GeneratedColumn<double> mTg = GeneratedColumn<double>(
      'm_tg', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _mHdlCMeta = const VerificationMeta('mHdlC');
  @override
  late final GeneratedColumn<double> mHdlC = GeneratedColumn<double>(
      'm_hdl_c', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _mLdlCMeta = const VerificationMeta('mLdlC');
  @override
  late final GeneratedColumn<double> mLdlC = GeneratedColumn<double>(
      'm_ldl_c', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _mTcHdlCMeta =
      const VerificationMeta('mTcHdlC');
  @override
  late final GeneratedColumn<double> mTcHdlC = GeneratedColumn<double>(
      'm_tc_hdl_c', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _mTemperatureMeta =
      const VerificationMeta('mTemperature');
  @override
  late final GeneratedColumn<double> mTemperature = GeneratedColumn<double>(
      'm_temperature', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _deviceSNMeta =
      const VerificationMeta('deviceSN');
  @override
  late final GeneratedColumn<String> deviceSN = GeneratedColumn<String>(
      'device_s_n', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _patientIdMeta =
      const VerificationMeta('patientId');
  @override
  late final GeneratedColumn<int> patientId = GeneratedColumn<int>(
      'patient_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _isQcMeta = const VerificationMeta('isQc');
  @override
  late final GeneratedColumn<bool> isQc = GeneratedColumn<bool>(
      'is_qc', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_qc" IN (0, 1))'),
      defaultValue: Constant(false));
  static const VerificationMeta _dataSourceMeta =
      const VerificationMeta('dataSource');
  @override
  late final GeneratedColumn<int> dataSource = GeneratedColumn<int>(
      'data_source', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _equipmentTypeMeta =
      const VerificationMeta('equipmentType');
  @override
  late final GeneratedColumn<String> equipmentType = GeneratedColumn<String>(
      'equipment_type', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _needUploadMeta =
      const VerificationMeta('needUpload');
  @override
  late final GeneratedColumn<bool> needUpload = GeneratedColumn<bool>(
      'need_upload', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("need_upload" IN (0, 1))'),
      defaultValue: Constant(true));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        index,
        measureTime,
        mTc,
        mTg,
        mHdlC,
        mLdlC,
        mTcHdlC,
        mTemperature,
        deviceSN,
        patientId,
        isQc,
        dataSource,
        equipmentType,
        needUpload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'blood_lipid_record';
  @override
  VerificationContext validateIntegrity(
      Insertable<BloodLipidRecordData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('index')) {
      context.handle(
          _indexMeta, index.isAcceptableOrUnknown(data['index']!, _indexMeta));
    }
    if (data.containsKey('measure_time')) {
      context.handle(
          _measureTimeMeta,
          measureTime.isAcceptableOrUnknown(
              data['measure_time']!, _measureTimeMeta));
    } else if (isInserting) {
      context.missing(_measureTimeMeta);
    }
    if (data.containsKey('m_tc')) {
      context.handle(
          _mTcMeta, mTc.isAcceptableOrUnknown(data['m_tc']!, _mTcMeta));
    }
    if (data.containsKey('m_tg')) {
      context.handle(
          _mTgMeta, mTg.isAcceptableOrUnknown(data['m_tg']!, _mTgMeta));
    }
    if (data.containsKey('m_hdl_c')) {
      context.handle(_mHdlCMeta,
          mHdlC.isAcceptableOrUnknown(data['m_hdl_c']!, _mHdlCMeta));
    }
    if (data.containsKey('m_ldl_c')) {
      context.handle(_mLdlCMeta,
          mLdlC.isAcceptableOrUnknown(data['m_ldl_c']!, _mLdlCMeta));
    }
    if (data.containsKey('m_tc_hdl_c')) {
      context.handle(_mTcHdlCMeta,
          mTcHdlC.isAcceptableOrUnknown(data['m_tc_hdl_c']!, _mTcHdlCMeta));
    }
    if (data.containsKey('m_temperature')) {
      context.handle(
          _mTemperatureMeta,
          mTemperature.isAcceptableOrUnknown(
              data['m_temperature']!, _mTemperatureMeta));
    }
    if (data.containsKey('device_s_n')) {
      context.handle(_deviceSNMeta,
          deviceSN.isAcceptableOrUnknown(data['device_s_n']!, _deviceSNMeta));
    }
    if (data.containsKey('patient_id')) {
      context.handle(_patientIdMeta,
          patientId.isAcceptableOrUnknown(data['patient_id']!, _patientIdMeta));
    }
    if (data.containsKey('is_qc')) {
      context.handle(
          _isQcMeta, isQc.isAcceptableOrUnknown(data['is_qc']!, _isQcMeta));
    }
    if (data.containsKey('data_source')) {
      context.handle(
          _dataSourceMeta,
          dataSource.isAcceptableOrUnknown(
              data['data_source']!, _dataSourceMeta));
    } else if (isInserting) {
      context.missing(_dataSourceMeta);
    }
    if (data.containsKey('equipment_type')) {
      context.handle(
          _equipmentTypeMeta,
          equipmentType.isAcceptableOrUnknown(
              data['equipment_type']!, _equipmentTypeMeta));
    }
    if (data.containsKey('need_upload')) {
      context.handle(
          _needUploadMeta,
          needUpload.isAcceptableOrUnknown(
              data['need_upload']!, _needUploadMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BloodLipidRecordData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BloodLipidRecordData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      index: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}index']),
      measureTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measure_time'])!,
      mTc: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}m_tc']),
      mTg: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}m_tg']),
      mHdlC: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}m_hdl_c']),
      mLdlC: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}m_ldl_c']),
      mTcHdlC: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}m_tc_hdl_c']),
      mTemperature: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}m_temperature']),
      deviceSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_s_n']),
      patientId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}patient_id']),
      isQc: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_qc'])!,
      dataSource: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}data_source'])!,
      equipmentType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}equipment_type']),
      needUpload: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}need_upload'])!,
    );
  }

  @override
  $BloodLipidRecordTable createAlias(String alias) {
    return $BloodLipidRecordTable(attachedDatabase, alias);
  }
}

class BloodLipidRecordData extends DataClass
    implements Insertable<BloodLipidRecordData> {
  final int? id;
  final int? index;
  final String measureTime;
  final double? mTc;
  final double? mTg;
  final double? mHdlC;
  final double? mLdlC;
  final double? mTcHdlC;
  final double? mTemperature;
  final String? deviceSN;
  final int? patientId;
  final bool isQc;
  final int dataSource;
  final String? equipmentType;
  final bool needUpload;
  const BloodLipidRecordData(
      {this.id,
      this.index,
      required this.measureTime,
      this.mTc,
      this.mTg,
      this.mHdlC,
      this.mLdlC,
      this.mTcHdlC,
      this.mTemperature,
      this.deviceSN,
      this.patientId,
      required this.isQc,
      required this.dataSource,
      this.equipmentType,
      required this.needUpload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    if (!nullToAbsent || index != null) {
      map['index'] = Variable<int>(index);
    }
    map['measure_time'] = Variable<String>(measureTime);
    if (!nullToAbsent || mTc != null) {
      map['m_tc'] = Variable<double>(mTc);
    }
    if (!nullToAbsent || mTg != null) {
      map['m_tg'] = Variable<double>(mTg);
    }
    if (!nullToAbsent || mHdlC != null) {
      map['m_hdl_c'] = Variable<double>(mHdlC);
    }
    if (!nullToAbsent || mLdlC != null) {
      map['m_ldl_c'] = Variable<double>(mLdlC);
    }
    if (!nullToAbsent || mTcHdlC != null) {
      map['m_tc_hdl_c'] = Variable<double>(mTcHdlC);
    }
    if (!nullToAbsent || mTemperature != null) {
      map['m_temperature'] = Variable<double>(mTemperature);
    }
    if (!nullToAbsent || deviceSN != null) {
      map['device_s_n'] = Variable<String>(deviceSN);
    }
    if (!nullToAbsent || patientId != null) {
      map['patient_id'] = Variable<int>(patientId);
    }
    map['is_qc'] = Variable<bool>(isQc);
    map['data_source'] = Variable<int>(dataSource);
    if (!nullToAbsent || equipmentType != null) {
      map['equipment_type'] = Variable<String>(equipmentType);
    }
    map['need_upload'] = Variable<bool>(needUpload);
    return map;
  }

  BloodLipidRecordCompanion toCompanion(bool nullToAbsent) {
    return BloodLipidRecordCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      index:
          index == null && nullToAbsent ? const Value.absent() : Value(index),
      measureTime: Value(measureTime),
      mTc: mTc == null && nullToAbsent ? const Value.absent() : Value(mTc),
      mTg: mTg == null && nullToAbsent ? const Value.absent() : Value(mTg),
      mHdlC:
          mHdlC == null && nullToAbsent ? const Value.absent() : Value(mHdlC),
      mLdlC:
          mLdlC == null && nullToAbsent ? const Value.absent() : Value(mLdlC),
      mTcHdlC: mTcHdlC == null && nullToAbsent
          ? const Value.absent()
          : Value(mTcHdlC),
      mTemperature: mTemperature == null && nullToAbsent
          ? const Value.absent()
          : Value(mTemperature),
      deviceSN: deviceSN == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceSN),
      patientId: patientId == null && nullToAbsent
          ? const Value.absent()
          : Value(patientId),
      isQc: Value(isQc),
      dataSource: Value(dataSource),
      equipmentType: equipmentType == null && nullToAbsent
          ? const Value.absent()
          : Value(equipmentType),
      needUpload: Value(needUpload),
    );
  }

  factory BloodLipidRecordData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BloodLipidRecordData(
      id: serializer.fromJson<int?>(json['id']),
      index: serializer.fromJson<int?>(json['index']),
      measureTime: serializer.fromJson<String>(json['measureTime']),
      mTc: serializer.fromJson<double?>(json['mTc']),
      mTg: serializer.fromJson<double?>(json['mTg']),
      mHdlC: serializer.fromJson<double?>(json['mHdlC']),
      mLdlC: serializer.fromJson<double?>(json['mLdlC']),
      mTcHdlC: serializer.fromJson<double?>(json['mTcHdlC']),
      mTemperature: serializer.fromJson<double?>(json['mTemperature']),
      deviceSN: serializer.fromJson<String?>(json['deviceSN']),
      patientId: serializer.fromJson<int?>(json['patientId']),
      isQc: serializer.fromJson<bool>(json['isQc']),
      dataSource: serializer.fromJson<int>(json['dataSource']),
      equipmentType: serializer.fromJson<String?>(json['equipmentType']),
      needUpload: serializer.fromJson<bool>(json['needUpload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'index': serializer.toJson<int?>(index),
      'measureTime': serializer.toJson<String>(measureTime),
      'mTc': serializer.toJson<double?>(mTc),
      'mTg': serializer.toJson<double?>(mTg),
      'mHdlC': serializer.toJson<double?>(mHdlC),
      'mLdlC': serializer.toJson<double?>(mLdlC),
      'mTcHdlC': serializer.toJson<double?>(mTcHdlC),
      'mTemperature': serializer.toJson<double?>(mTemperature),
      'deviceSN': serializer.toJson<String?>(deviceSN),
      'patientId': serializer.toJson<int?>(patientId),
      'isQc': serializer.toJson<bool>(isQc),
      'dataSource': serializer.toJson<int>(dataSource),
      'equipmentType': serializer.toJson<String?>(equipmentType),
      'needUpload': serializer.toJson<bool>(needUpload),
    };
  }

  BloodLipidRecordData copyWith(
          {Value<int?> id = const Value.absent(),
          Value<int?> index = const Value.absent(),
          String? measureTime,
          Value<double?> mTc = const Value.absent(),
          Value<double?> mTg = const Value.absent(),
          Value<double?> mHdlC = const Value.absent(),
          Value<double?> mLdlC = const Value.absent(),
          Value<double?> mTcHdlC = const Value.absent(),
          Value<double?> mTemperature = const Value.absent(),
          Value<String?> deviceSN = const Value.absent(),
          Value<int?> patientId = const Value.absent(),
          bool? isQc,
          int? dataSource,
          Value<String?> equipmentType = const Value.absent(),
          bool? needUpload}) =>
      BloodLipidRecordData(
        id: id.present ? id.value : this.id,
        index: index.present ? index.value : this.index,
        measureTime: measureTime ?? this.measureTime,
        mTc: mTc.present ? mTc.value : this.mTc,
        mTg: mTg.present ? mTg.value : this.mTg,
        mHdlC: mHdlC.present ? mHdlC.value : this.mHdlC,
        mLdlC: mLdlC.present ? mLdlC.value : this.mLdlC,
        mTcHdlC: mTcHdlC.present ? mTcHdlC.value : this.mTcHdlC,
        mTemperature:
            mTemperature.present ? mTemperature.value : this.mTemperature,
        deviceSN: deviceSN.present ? deviceSN.value : this.deviceSN,
        patientId: patientId.present ? patientId.value : this.patientId,
        isQc: isQc ?? this.isQc,
        dataSource: dataSource ?? this.dataSource,
        equipmentType:
            equipmentType.present ? equipmentType.value : this.equipmentType,
        needUpload: needUpload ?? this.needUpload,
      );
  BloodLipidRecordData copyWithCompanion(BloodLipidRecordCompanion data) {
    return BloodLipidRecordData(
      id: data.id.present ? data.id.value : this.id,
      index: data.index.present ? data.index.value : this.index,
      measureTime:
          data.measureTime.present ? data.measureTime.value : this.measureTime,
      mTc: data.mTc.present ? data.mTc.value : this.mTc,
      mTg: data.mTg.present ? data.mTg.value : this.mTg,
      mHdlC: data.mHdlC.present ? data.mHdlC.value : this.mHdlC,
      mLdlC: data.mLdlC.present ? data.mLdlC.value : this.mLdlC,
      mTcHdlC: data.mTcHdlC.present ? data.mTcHdlC.value : this.mTcHdlC,
      mTemperature: data.mTemperature.present
          ? data.mTemperature.value
          : this.mTemperature,
      deviceSN: data.deviceSN.present ? data.deviceSN.value : this.deviceSN,
      patientId: data.patientId.present ? data.patientId.value : this.patientId,
      isQc: data.isQc.present ? data.isQc.value : this.isQc,
      dataSource:
          data.dataSource.present ? data.dataSource.value : this.dataSource,
      equipmentType: data.equipmentType.present
          ? data.equipmentType.value
          : this.equipmentType,
      needUpload:
          data.needUpload.present ? data.needUpload.value : this.needUpload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BloodLipidRecordData(')
          ..write('id: $id, ')
          ..write('index: $index, ')
          ..write('measureTime: $measureTime, ')
          ..write('mTc: $mTc, ')
          ..write('mTg: $mTg, ')
          ..write('mHdlC: $mHdlC, ')
          ..write('mLdlC: $mLdlC, ')
          ..write('mTcHdlC: $mTcHdlC, ')
          ..write('mTemperature: $mTemperature, ')
          ..write('deviceSN: $deviceSN, ')
          ..write('patientId: $patientId, ')
          ..write('isQc: $isQc, ')
          ..write('dataSource: $dataSource, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      index,
      measureTime,
      mTc,
      mTg,
      mHdlC,
      mLdlC,
      mTcHdlC,
      mTemperature,
      deviceSN,
      patientId,
      isQc,
      dataSource,
      equipmentType,
      needUpload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BloodLipidRecordData &&
          other.id == this.id &&
          other.index == this.index &&
          other.measureTime == this.measureTime &&
          other.mTc == this.mTc &&
          other.mTg == this.mTg &&
          other.mHdlC == this.mHdlC &&
          other.mLdlC == this.mLdlC &&
          other.mTcHdlC == this.mTcHdlC &&
          other.mTemperature == this.mTemperature &&
          other.deviceSN == this.deviceSN &&
          other.patientId == this.patientId &&
          other.isQc == this.isQc &&
          other.dataSource == this.dataSource &&
          other.equipmentType == this.equipmentType &&
          other.needUpload == this.needUpload);
}

class BloodLipidRecordCompanion extends UpdateCompanion<BloodLipidRecordData> {
  final Value<int?> id;
  final Value<int?> index;
  final Value<String> measureTime;
  final Value<double?> mTc;
  final Value<double?> mTg;
  final Value<double?> mHdlC;
  final Value<double?> mLdlC;
  final Value<double?> mTcHdlC;
  final Value<double?> mTemperature;
  final Value<String?> deviceSN;
  final Value<int?> patientId;
  final Value<bool> isQc;
  final Value<int> dataSource;
  final Value<String?> equipmentType;
  final Value<bool> needUpload;
  const BloodLipidRecordCompanion({
    this.id = const Value.absent(),
    this.index = const Value.absent(),
    this.measureTime = const Value.absent(),
    this.mTc = const Value.absent(),
    this.mTg = const Value.absent(),
    this.mHdlC = const Value.absent(),
    this.mLdlC = const Value.absent(),
    this.mTcHdlC = const Value.absent(),
    this.mTemperature = const Value.absent(),
    this.deviceSN = const Value.absent(),
    this.patientId = const Value.absent(),
    this.isQc = const Value.absent(),
    this.dataSource = const Value.absent(),
    this.equipmentType = const Value.absent(),
    this.needUpload = const Value.absent(),
  });
  BloodLipidRecordCompanion.insert({
    this.id = const Value.absent(),
    this.index = const Value.absent(),
    required String measureTime,
    this.mTc = const Value.absent(),
    this.mTg = const Value.absent(),
    this.mHdlC = const Value.absent(),
    this.mLdlC = const Value.absent(),
    this.mTcHdlC = const Value.absent(),
    this.mTemperature = const Value.absent(),
    this.deviceSN = const Value.absent(),
    this.patientId = const Value.absent(),
    this.isQc = const Value.absent(),
    required int dataSource,
    this.equipmentType = const Value.absent(),
    this.needUpload = const Value.absent(),
  })  : measureTime = Value(measureTime),
        dataSource = Value(dataSource);
  static Insertable<BloodLipidRecordData> custom({
    Expression<int>? id,
    Expression<int>? index,
    Expression<String>? measureTime,
    Expression<double>? mTc,
    Expression<double>? mTg,
    Expression<double>? mHdlC,
    Expression<double>? mLdlC,
    Expression<double>? mTcHdlC,
    Expression<double>? mTemperature,
    Expression<String>? deviceSN,
    Expression<int>? patientId,
    Expression<bool>? isQc,
    Expression<int>? dataSource,
    Expression<String>? equipmentType,
    Expression<bool>? needUpload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (index != null) 'index': index,
      if (measureTime != null) 'measure_time': measureTime,
      if (mTc != null) 'm_tc': mTc,
      if (mTg != null) 'm_tg': mTg,
      if (mHdlC != null) 'm_hdl_c': mHdlC,
      if (mLdlC != null) 'm_ldl_c': mLdlC,
      if (mTcHdlC != null) 'm_tc_hdl_c': mTcHdlC,
      if (mTemperature != null) 'm_temperature': mTemperature,
      if (deviceSN != null) 'device_s_n': deviceSN,
      if (patientId != null) 'patient_id': patientId,
      if (isQc != null) 'is_qc': isQc,
      if (dataSource != null) 'data_source': dataSource,
      if (equipmentType != null) 'equipment_type': equipmentType,
      if (needUpload != null) 'need_upload': needUpload,
    });
  }

  BloodLipidRecordCompanion copyWith(
      {Value<int?>? id,
      Value<int?>? index,
      Value<String>? measureTime,
      Value<double?>? mTc,
      Value<double?>? mTg,
      Value<double?>? mHdlC,
      Value<double?>? mLdlC,
      Value<double?>? mTcHdlC,
      Value<double?>? mTemperature,
      Value<String?>? deviceSN,
      Value<int?>? patientId,
      Value<bool>? isQc,
      Value<int>? dataSource,
      Value<String?>? equipmentType,
      Value<bool>? needUpload}) {
    return BloodLipidRecordCompanion(
      id: id ?? this.id,
      index: index ?? this.index,
      measureTime: measureTime ?? this.measureTime,
      mTc: mTc ?? this.mTc,
      mTg: mTg ?? this.mTg,
      mHdlC: mHdlC ?? this.mHdlC,
      mLdlC: mLdlC ?? this.mLdlC,
      mTcHdlC: mTcHdlC ?? this.mTcHdlC,
      mTemperature: mTemperature ?? this.mTemperature,
      deviceSN: deviceSN ?? this.deviceSN,
      patientId: patientId ?? this.patientId,
      isQc: isQc ?? this.isQc,
      dataSource: dataSource ?? this.dataSource,
      equipmentType: equipmentType ?? this.equipmentType,
      needUpload: needUpload ?? this.needUpload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (index.present) {
      map['index'] = Variable<int>(index.value);
    }
    if (measureTime.present) {
      map['measure_time'] = Variable<String>(measureTime.value);
    }
    if (mTc.present) {
      map['m_tc'] = Variable<double>(mTc.value);
    }
    if (mTg.present) {
      map['m_tg'] = Variable<double>(mTg.value);
    }
    if (mHdlC.present) {
      map['m_hdl_c'] = Variable<double>(mHdlC.value);
    }
    if (mLdlC.present) {
      map['m_ldl_c'] = Variable<double>(mLdlC.value);
    }
    if (mTcHdlC.present) {
      map['m_tc_hdl_c'] = Variable<double>(mTcHdlC.value);
    }
    if (mTemperature.present) {
      map['m_temperature'] = Variable<double>(mTemperature.value);
    }
    if (deviceSN.present) {
      map['device_s_n'] = Variable<String>(deviceSN.value);
    }
    if (patientId.present) {
      map['patient_id'] = Variable<int>(patientId.value);
    }
    if (isQc.present) {
      map['is_qc'] = Variable<bool>(isQc.value);
    }
    if (dataSource.present) {
      map['data_source'] = Variable<int>(dataSource.value);
    }
    if (equipmentType.present) {
      map['equipment_type'] = Variable<String>(equipmentType.value);
    }
    if (needUpload.present) {
      map['need_upload'] = Variable<bool>(needUpload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BloodLipidRecordCompanion(')
          ..write('id: $id, ')
          ..write('index: $index, ')
          ..write('measureTime: $measureTime, ')
          ..write('mTc: $mTc, ')
          ..write('mTg: $mTg, ')
          ..write('mHdlC: $mHdlC, ')
          ..write('mLdlC: $mLdlC, ')
          ..write('mTcHdlC: $mTcHdlC, ')
          ..write('mTemperature: $mTemperature, ')
          ..write('deviceSN: $deviceSN, ')
          ..write('patientId: $patientId, ')
          ..write('isQc: $isQc, ')
          ..write('dataSource: $dataSource, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }
}

class $UricAcidRecordTable extends UricAcidRecord
    with TableInfo<$UricAcidRecordTable, UricAcidRecordData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UricAcidRecordTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _indexMeta = const VerificationMeta('index');
  @override
  late final GeneratedColumn<int> index = GeneratedColumn<int>(
      'index', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _measureTimeMeta =
      const VerificationMeta('measureTime');
  @override
  late final GeneratedColumn<String> measureTime = GeneratedColumn<String>(
      'measure_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<double> value = GeneratedColumn<double>(
      'value', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _deviceSNMeta =
      const VerificationMeta('deviceSN');
  @override
  late final GeneratedColumn<String> deviceSN = GeneratedColumn<String>(
      'device_s_n', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _patientIdMeta =
      const VerificationMeta('patientId');
  @override
  late final GeneratedColumn<int> patientId = GeneratedColumn<int>(
      'patient_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _isQcMeta = const VerificationMeta('isQc');
  @override
  late final GeneratedColumn<bool> isQc = GeneratedColumn<bool>(
      'is_qc', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_qc" IN (0, 1))'),
      defaultValue: Constant(false));
  static const VerificationMeta _dataSourceMeta =
      const VerificationMeta('dataSource');
  @override
  late final GeneratedColumn<int> dataSource = GeneratedColumn<int>(
      'data_source', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _equipmentTypeMeta =
      const VerificationMeta('equipmentType');
  @override
  late final GeneratedColumn<String> equipmentType = GeneratedColumn<String>(
      'equipment_type', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _needUploadMeta =
      const VerificationMeta('needUpload');
  @override
  late final GeneratedColumn<bool> needUpload = GeneratedColumn<bool>(
      'need_upload', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("need_upload" IN (0, 1))'),
      defaultValue: Constant(true));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        index,
        measureTime,
        value,
        deviceSN,
        patientId,
        isQc,
        dataSource,
        equipmentType,
        needUpload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'uric_acid_record';
  @override
  VerificationContext validateIntegrity(Insertable<UricAcidRecordData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('index')) {
      context.handle(
          _indexMeta, index.isAcceptableOrUnknown(data['index']!, _indexMeta));
    }
    if (data.containsKey('measure_time')) {
      context.handle(
          _measureTimeMeta,
          measureTime.isAcceptableOrUnknown(
              data['measure_time']!, _measureTimeMeta));
    } else if (isInserting) {
      context.missing(_measureTimeMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    }
    if (data.containsKey('device_s_n')) {
      context.handle(_deviceSNMeta,
          deviceSN.isAcceptableOrUnknown(data['device_s_n']!, _deviceSNMeta));
    }
    if (data.containsKey('patient_id')) {
      context.handle(_patientIdMeta,
          patientId.isAcceptableOrUnknown(data['patient_id']!, _patientIdMeta));
    }
    if (data.containsKey('is_qc')) {
      context.handle(
          _isQcMeta, isQc.isAcceptableOrUnknown(data['is_qc']!, _isQcMeta));
    }
    if (data.containsKey('data_source')) {
      context.handle(
          _dataSourceMeta,
          dataSource.isAcceptableOrUnknown(
              data['data_source']!, _dataSourceMeta));
    } else if (isInserting) {
      context.missing(_dataSourceMeta);
    }
    if (data.containsKey('equipment_type')) {
      context.handle(
          _equipmentTypeMeta,
          equipmentType.isAcceptableOrUnknown(
              data['equipment_type']!, _equipmentTypeMeta));
    }
    if (data.containsKey('need_upload')) {
      context.handle(
          _needUploadMeta,
          needUpload.isAcceptableOrUnknown(
              data['need_upload']!, _needUploadMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UricAcidRecordData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UricAcidRecordData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      index: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}index']),
      measureTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measure_time'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}value']),
      deviceSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_s_n']),
      patientId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}patient_id']),
      isQc: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_qc'])!,
      dataSource: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}data_source'])!,
      equipmentType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}equipment_type']),
      needUpload: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}need_upload'])!,
    );
  }

  @override
  $UricAcidRecordTable createAlias(String alias) {
    return $UricAcidRecordTable(attachedDatabase, alias);
  }
}

class UricAcidRecordData extends DataClass
    implements Insertable<UricAcidRecordData> {
  final int? id;
  final int? index;
  final String measureTime;
  final double? value;
  final String? deviceSN;
  final int? patientId;
  final bool isQc;
  final int dataSource;
  final String? equipmentType;
  final bool needUpload;
  const UricAcidRecordData(
      {this.id,
      this.index,
      required this.measureTime,
      this.value,
      this.deviceSN,
      this.patientId,
      required this.isQc,
      required this.dataSource,
      this.equipmentType,
      required this.needUpload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    if (!nullToAbsent || index != null) {
      map['index'] = Variable<int>(index);
    }
    map['measure_time'] = Variable<String>(measureTime);
    if (!nullToAbsent || value != null) {
      map['value'] = Variable<double>(value);
    }
    if (!nullToAbsent || deviceSN != null) {
      map['device_s_n'] = Variable<String>(deviceSN);
    }
    if (!nullToAbsent || patientId != null) {
      map['patient_id'] = Variable<int>(patientId);
    }
    map['is_qc'] = Variable<bool>(isQc);
    map['data_source'] = Variable<int>(dataSource);
    if (!nullToAbsent || equipmentType != null) {
      map['equipment_type'] = Variable<String>(equipmentType);
    }
    map['need_upload'] = Variable<bool>(needUpload);
    return map;
  }

  UricAcidRecordCompanion toCompanion(bool nullToAbsent) {
    return UricAcidRecordCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      index:
          index == null && nullToAbsent ? const Value.absent() : Value(index),
      measureTime: Value(measureTime),
      value:
          value == null && nullToAbsent ? const Value.absent() : Value(value),
      deviceSN: deviceSN == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceSN),
      patientId: patientId == null && nullToAbsent
          ? const Value.absent()
          : Value(patientId),
      isQc: Value(isQc),
      dataSource: Value(dataSource),
      equipmentType: equipmentType == null && nullToAbsent
          ? const Value.absent()
          : Value(equipmentType),
      needUpload: Value(needUpload),
    );
  }

  factory UricAcidRecordData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UricAcidRecordData(
      id: serializer.fromJson<int?>(json['id']),
      index: serializer.fromJson<int?>(json['index']),
      measureTime: serializer.fromJson<String>(json['measureTime']),
      value: serializer.fromJson<double?>(json['value']),
      deviceSN: serializer.fromJson<String?>(json['deviceSN']),
      patientId: serializer.fromJson<int?>(json['patientId']),
      isQc: serializer.fromJson<bool>(json['isQc']),
      dataSource: serializer.fromJson<int>(json['dataSource']),
      equipmentType: serializer.fromJson<String?>(json['equipmentType']),
      needUpload: serializer.fromJson<bool>(json['needUpload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'index': serializer.toJson<int?>(index),
      'measureTime': serializer.toJson<String>(measureTime),
      'value': serializer.toJson<double?>(value),
      'deviceSN': serializer.toJson<String?>(deviceSN),
      'patientId': serializer.toJson<int?>(patientId),
      'isQc': serializer.toJson<bool>(isQc),
      'dataSource': serializer.toJson<int>(dataSource),
      'equipmentType': serializer.toJson<String?>(equipmentType),
      'needUpload': serializer.toJson<bool>(needUpload),
    };
  }

  UricAcidRecordData copyWith(
          {Value<int?> id = const Value.absent(),
          Value<int?> index = const Value.absent(),
          String? measureTime,
          Value<double?> value = const Value.absent(),
          Value<String?> deviceSN = const Value.absent(),
          Value<int?> patientId = const Value.absent(),
          bool? isQc,
          int? dataSource,
          Value<String?> equipmentType = const Value.absent(),
          bool? needUpload}) =>
      UricAcidRecordData(
        id: id.present ? id.value : this.id,
        index: index.present ? index.value : this.index,
        measureTime: measureTime ?? this.measureTime,
        value: value.present ? value.value : this.value,
        deviceSN: deviceSN.present ? deviceSN.value : this.deviceSN,
        patientId: patientId.present ? patientId.value : this.patientId,
        isQc: isQc ?? this.isQc,
        dataSource: dataSource ?? this.dataSource,
        equipmentType:
            equipmentType.present ? equipmentType.value : this.equipmentType,
        needUpload: needUpload ?? this.needUpload,
      );
  UricAcidRecordData copyWithCompanion(UricAcidRecordCompanion data) {
    return UricAcidRecordData(
      id: data.id.present ? data.id.value : this.id,
      index: data.index.present ? data.index.value : this.index,
      measureTime:
          data.measureTime.present ? data.measureTime.value : this.measureTime,
      value: data.value.present ? data.value.value : this.value,
      deviceSN: data.deviceSN.present ? data.deviceSN.value : this.deviceSN,
      patientId: data.patientId.present ? data.patientId.value : this.patientId,
      isQc: data.isQc.present ? data.isQc.value : this.isQc,
      dataSource:
          data.dataSource.present ? data.dataSource.value : this.dataSource,
      equipmentType: data.equipmentType.present
          ? data.equipmentType.value
          : this.equipmentType,
      needUpload:
          data.needUpload.present ? data.needUpload.value : this.needUpload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UricAcidRecordData(')
          ..write('id: $id, ')
          ..write('index: $index, ')
          ..write('measureTime: $measureTime, ')
          ..write('value: $value, ')
          ..write('deviceSN: $deviceSN, ')
          ..write('patientId: $patientId, ')
          ..write('isQc: $isQc, ')
          ..write('dataSource: $dataSource, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, index, measureTime, value, deviceSN,
      patientId, isQc, dataSource, equipmentType, needUpload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UricAcidRecordData &&
          other.id == this.id &&
          other.index == this.index &&
          other.measureTime == this.measureTime &&
          other.value == this.value &&
          other.deviceSN == this.deviceSN &&
          other.patientId == this.patientId &&
          other.isQc == this.isQc &&
          other.dataSource == this.dataSource &&
          other.equipmentType == this.equipmentType &&
          other.needUpload == this.needUpload);
}

class UricAcidRecordCompanion extends UpdateCompanion<UricAcidRecordData> {
  final Value<int?> id;
  final Value<int?> index;
  final Value<String> measureTime;
  final Value<double?> value;
  final Value<String?> deviceSN;
  final Value<int?> patientId;
  final Value<bool> isQc;
  final Value<int> dataSource;
  final Value<String?> equipmentType;
  final Value<bool> needUpload;
  const UricAcidRecordCompanion({
    this.id = const Value.absent(),
    this.index = const Value.absent(),
    this.measureTime = const Value.absent(),
    this.value = const Value.absent(),
    this.deviceSN = const Value.absent(),
    this.patientId = const Value.absent(),
    this.isQc = const Value.absent(),
    this.dataSource = const Value.absent(),
    this.equipmentType = const Value.absent(),
    this.needUpload = const Value.absent(),
  });
  UricAcidRecordCompanion.insert({
    this.id = const Value.absent(),
    this.index = const Value.absent(),
    required String measureTime,
    this.value = const Value.absent(),
    this.deviceSN = const Value.absent(),
    this.patientId = const Value.absent(),
    this.isQc = const Value.absent(),
    required int dataSource,
    this.equipmentType = const Value.absent(),
    this.needUpload = const Value.absent(),
  })  : measureTime = Value(measureTime),
        dataSource = Value(dataSource);
  static Insertable<UricAcidRecordData> custom({
    Expression<int>? id,
    Expression<int>? index,
    Expression<String>? measureTime,
    Expression<double>? value,
    Expression<String>? deviceSN,
    Expression<int>? patientId,
    Expression<bool>? isQc,
    Expression<int>? dataSource,
    Expression<String>? equipmentType,
    Expression<bool>? needUpload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (index != null) 'index': index,
      if (measureTime != null) 'measure_time': measureTime,
      if (value != null) 'value': value,
      if (deviceSN != null) 'device_s_n': deviceSN,
      if (patientId != null) 'patient_id': patientId,
      if (isQc != null) 'is_qc': isQc,
      if (dataSource != null) 'data_source': dataSource,
      if (equipmentType != null) 'equipment_type': equipmentType,
      if (needUpload != null) 'need_upload': needUpload,
    });
  }

  UricAcidRecordCompanion copyWith(
      {Value<int?>? id,
      Value<int?>? index,
      Value<String>? measureTime,
      Value<double?>? value,
      Value<String?>? deviceSN,
      Value<int?>? patientId,
      Value<bool>? isQc,
      Value<int>? dataSource,
      Value<String?>? equipmentType,
      Value<bool>? needUpload}) {
    return UricAcidRecordCompanion(
      id: id ?? this.id,
      index: index ?? this.index,
      measureTime: measureTime ?? this.measureTime,
      value: value ?? this.value,
      deviceSN: deviceSN ?? this.deviceSN,
      patientId: patientId ?? this.patientId,
      isQc: isQc ?? this.isQc,
      dataSource: dataSource ?? this.dataSource,
      equipmentType: equipmentType ?? this.equipmentType,
      needUpload: needUpload ?? this.needUpload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (index.present) {
      map['index'] = Variable<int>(index.value);
    }
    if (measureTime.present) {
      map['measure_time'] = Variable<String>(measureTime.value);
    }
    if (value.present) {
      map['value'] = Variable<double>(value.value);
    }
    if (deviceSN.present) {
      map['device_s_n'] = Variable<String>(deviceSN.value);
    }
    if (patientId.present) {
      map['patient_id'] = Variable<int>(patientId.value);
    }
    if (isQc.present) {
      map['is_qc'] = Variable<bool>(isQc.value);
    }
    if (dataSource.present) {
      map['data_source'] = Variable<int>(dataSource.value);
    }
    if (equipmentType.present) {
      map['equipment_type'] = Variable<String>(equipmentType.value);
    }
    if (needUpload.present) {
      map['need_upload'] = Variable<bool>(needUpload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UricAcidRecordCompanion(')
          ..write('id: $id, ')
          ..write('index: $index, ')
          ..write('measureTime: $measureTime, ')
          ..write('value: $value, ')
          ..write('deviceSN: $deviceSN, ')
          ..write('patientId: $patientId, ')
          ..write('isQc: $isQc, ')
          ..write('dataSource: $dataSource, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }
}

class $BloodGlucoseRecordTable extends BloodGlucoseRecord
    with TableInfo<$BloodGlucoseRecordTable, BloodGlucoseRecordData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BloodGlucoseRecordTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _indexMeta = const VerificationMeta('index');
  @override
  late final GeneratedColumn<int> index = GeneratedColumn<int>(
      'index', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _measureTimeMeta =
      const VerificationMeta('measureTime');
  @override
  late final GeneratedColumn<String> measureTime = GeneratedColumn<String>(
      'measure_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<double> value = GeneratedColumn<double>(
      'value', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _deviceSNMeta =
      const VerificationMeta('deviceSN');
  @override
  late final GeneratedColumn<String> deviceSN = GeneratedColumn<String>(
      'device_s_n', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _patientIdMeta =
      const VerificationMeta('patientId');
  @override
  late final GeneratedColumn<int> patientId = GeneratedColumn<int>(
      'patient_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _isQcMeta = const VerificationMeta('isQc');
  @override
  late final GeneratedColumn<bool> isQc = GeneratedColumn<bool>(
      'is_qc', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_qc" IN (0, 1))'),
      defaultValue: Constant(false));
  static const VerificationMeta _dataSourceMeta =
      const VerificationMeta('dataSource');
  @override
  late final GeneratedColumn<int> dataSource = GeneratedColumn<int>(
      'data_source', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _equipmentTypeMeta =
      const VerificationMeta('equipmentType');
  @override
  late final GeneratedColumn<String> equipmentType = GeneratedColumn<String>(
      'equipment_type', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _measurePeriodMeta =
      const VerificationMeta('measurePeriod');
  @override
  late final GeneratedColumn<String> measurePeriod = GeneratedColumn<String>(
      'measure_period', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _glucoseIdMeta =
      const VerificationMeta('glucoseId');
  @override
  late final GeneratedColumn<int> glucoseId = GeneratedColumn<int>(
      'glucose_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _needUploadMeta =
      const VerificationMeta('needUpload');
  @override
  late final GeneratedColumn<bool> needUpload = GeneratedColumn<bool>(
      'need_upload', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("need_upload" IN (0, 1))'),
      defaultValue: Constant(true));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        index,
        measureTime,
        value,
        deviceSN,
        patientId,
        isQc,
        dataSource,
        equipmentType,
        measurePeriod,
        glucoseId,
        needUpload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'blood_glucose_record';
  @override
  VerificationContext validateIntegrity(
      Insertable<BloodGlucoseRecordData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('index')) {
      context.handle(
          _indexMeta, index.isAcceptableOrUnknown(data['index']!, _indexMeta));
    }
    if (data.containsKey('measure_time')) {
      context.handle(
          _measureTimeMeta,
          measureTime.isAcceptableOrUnknown(
              data['measure_time']!, _measureTimeMeta));
    } else if (isInserting) {
      context.missing(_measureTimeMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    }
    if (data.containsKey('device_s_n')) {
      context.handle(_deviceSNMeta,
          deviceSN.isAcceptableOrUnknown(data['device_s_n']!, _deviceSNMeta));
    }
    if (data.containsKey('patient_id')) {
      context.handle(_patientIdMeta,
          patientId.isAcceptableOrUnknown(data['patient_id']!, _patientIdMeta));
    }
    if (data.containsKey('is_qc')) {
      context.handle(
          _isQcMeta, isQc.isAcceptableOrUnknown(data['is_qc']!, _isQcMeta));
    }
    if (data.containsKey('data_source')) {
      context.handle(
          _dataSourceMeta,
          dataSource.isAcceptableOrUnknown(
              data['data_source']!, _dataSourceMeta));
    } else if (isInserting) {
      context.missing(_dataSourceMeta);
    }
    if (data.containsKey('equipment_type')) {
      context.handle(
          _equipmentTypeMeta,
          equipmentType.isAcceptableOrUnknown(
              data['equipment_type']!, _equipmentTypeMeta));
    }
    if (data.containsKey('measure_period')) {
      context.handle(
          _measurePeriodMeta,
          measurePeriod.isAcceptableOrUnknown(
              data['measure_period']!, _measurePeriodMeta));
    } else if (isInserting) {
      context.missing(_measurePeriodMeta);
    }
    if (data.containsKey('glucose_id')) {
      context.handle(_glucoseIdMeta,
          glucoseId.isAcceptableOrUnknown(data['glucose_id']!, _glucoseIdMeta));
    }
    if (data.containsKey('need_upload')) {
      context.handle(
          _needUploadMeta,
          needUpload.isAcceptableOrUnknown(
              data['need_upload']!, _needUploadMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BloodGlucoseRecordData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BloodGlucoseRecordData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      index: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}index']),
      measureTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measure_time'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}value']),
      deviceSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_s_n']),
      patientId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}patient_id']),
      isQc: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_qc'])!,
      dataSource: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}data_source'])!,
      equipmentType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}equipment_type']),
      measurePeriod: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measure_period'])!,
      glucoseId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}glucose_id']),
      needUpload: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}need_upload'])!,
    );
  }

  @override
  $BloodGlucoseRecordTable createAlias(String alias) {
    return $BloodGlucoseRecordTable(attachedDatabase, alias);
  }
}

class BloodGlucoseRecordData extends DataClass
    implements Insertable<BloodGlucoseRecordData> {
  final int? id;
  final int? index;
  final String measureTime;
  final double? value;
  final String? deviceSN;
  final int? patientId;
  final bool isQc;
  final int dataSource;
  final String? equipmentType;
  final String measurePeriod;
  final int? glucoseId;
  final bool needUpload;
  const BloodGlucoseRecordData(
      {this.id,
      this.index,
      required this.measureTime,
      this.value,
      this.deviceSN,
      this.patientId,
      required this.isQc,
      required this.dataSource,
      this.equipmentType,
      required this.measurePeriod,
      this.glucoseId,
      required this.needUpload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    if (!nullToAbsent || index != null) {
      map['index'] = Variable<int>(index);
    }
    map['measure_time'] = Variable<String>(measureTime);
    if (!nullToAbsent || value != null) {
      map['value'] = Variable<double>(value);
    }
    if (!nullToAbsent || deviceSN != null) {
      map['device_s_n'] = Variable<String>(deviceSN);
    }
    if (!nullToAbsent || patientId != null) {
      map['patient_id'] = Variable<int>(patientId);
    }
    map['is_qc'] = Variable<bool>(isQc);
    map['data_source'] = Variable<int>(dataSource);
    if (!nullToAbsent || equipmentType != null) {
      map['equipment_type'] = Variable<String>(equipmentType);
    }
    map['measure_period'] = Variable<String>(measurePeriod);
    if (!nullToAbsent || glucoseId != null) {
      map['glucose_id'] = Variable<int>(glucoseId);
    }
    map['need_upload'] = Variable<bool>(needUpload);
    return map;
  }

  BloodGlucoseRecordCompanion toCompanion(bool nullToAbsent) {
    return BloodGlucoseRecordCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      index:
          index == null && nullToAbsent ? const Value.absent() : Value(index),
      measureTime: Value(measureTime),
      value:
          value == null && nullToAbsent ? const Value.absent() : Value(value),
      deviceSN: deviceSN == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceSN),
      patientId: patientId == null && nullToAbsent
          ? const Value.absent()
          : Value(patientId),
      isQc: Value(isQc),
      dataSource: Value(dataSource),
      equipmentType: equipmentType == null && nullToAbsent
          ? const Value.absent()
          : Value(equipmentType),
      measurePeriod: Value(measurePeriod),
      glucoseId: glucoseId == null && nullToAbsent
          ? const Value.absent()
          : Value(glucoseId),
      needUpload: Value(needUpload),
    );
  }

  factory BloodGlucoseRecordData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BloodGlucoseRecordData(
      id: serializer.fromJson<int?>(json['id']),
      index: serializer.fromJson<int?>(json['index']),
      measureTime: serializer.fromJson<String>(json['measureTime']),
      value: serializer.fromJson<double?>(json['value']),
      deviceSN: serializer.fromJson<String?>(json['deviceSN']),
      patientId: serializer.fromJson<int?>(json['patientId']),
      isQc: serializer.fromJson<bool>(json['isQc']),
      dataSource: serializer.fromJson<int>(json['dataSource']),
      equipmentType: serializer.fromJson<String?>(json['equipmentType']),
      measurePeriod: serializer.fromJson<String>(json['measurePeriod']),
      glucoseId: serializer.fromJson<int?>(json['glucoseId']),
      needUpload: serializer.fromJson<bool>(json['needUpload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'index': serializer.toJson<int?>(index),
      'measureTime': serializer.toJson<String>(measureTime),
      'value': serializer.toJson<double?>(value),
      'deviceSN': serializer.toJson<String?>(deviceSN),
      'patientId': serializer.toJson<int?>(patientId),
      'isQc': serializer.toJson<bool>(isQc),
      'dataSource': serializer.toJson<int>(dataSource),
      'equipmentType': serializer.toJson<String?>(equipmentType),
      'measurePeriod': serializer.toJson<String>(measurePeriod),
      'glucoseId': serializer.toJson<int?>(glucoseId),
      'needUpload': serializer.toJson<bool>(needUpload),
    };
  }

  BloodGlucoseRecordData copyWith(
          {Value<int?> id = const Value.absent(),
          Value<int?> index = const Value.absent(),
          String? measureTime,
          Value<double?> value = const Value.absent(),
          Value<String?> deviceSN = const Value.absent(),
          Value<int?> patientId = const Value.absent(),
          bool? isQc,
          int? dataSource,
          Value<String?> equipmentType = const Value.absent(),
          String? measurePeriod,
          Value<int?> glucoseId = const Value.absent(),
          bool? needUpload}) =>
      BloodGlucoseRecordData(
        id: id.present ? id.value : this.id,
        index: index.present ? index.value : this.index,
        measureTime: measureTime ?? this.measureTime,
        value: value.present ? value.value : this.value,
        deviceSN: deviceSN.present ? deviceSN.value : this.deviceSN,
        patientId: patientId.present ? patientId.value : this.patientId,
        isQc: isQc ?? this.isQc,
        dataSource: dataSource ?? this.dataSource,
        equipmentType:
            equipmentType.present ? equipmentType.value : this.equipmentType,
        measurePeriod: measurePeriod ?? this.measurePeriod,
        glucoseId: glucoseId.present ? glucoseId.value : this.glucoseId,
        needUpload: needUpload ?? this.needUpload,
      );
  BloodGlucoseRecordData copyWithCompanion(BloodGlucoseRecordCompanion data) {
    return BloodGlucoseRecordData(
      id: data.id.present ? data.id.value : this.id,
      index: data.index.present ? data.index.value : this.index,
      measureTime:
          data.measureTime.present ? data.measureTime.value : this.measureTime,
      value: data.value.present ? data.value.value : this.value,
      deviceSN: data.deviceSN.present ? data.deviceSN.value : this.deviceSN,
      patientId: data.patientId.present ? data.patientId.value : this.patientId,
      isQc: data.isQc.present ? data.isQc.value : this.isQc,
      dataSource:
          data.dataSource.present ? data.dataSource.value : this.dataSource,
      equipmentType: data.equipmentType.present
          ? data.equipmentType.value
          : this.equipmentType,
      measurePeriod: data.measurePeriod.present
          ? data.measurePeriod.value
          : this.measurePeriod,
      glucoseId: data.glucoseId.present ? data.glucoseId.value : this.glucoseId,
      needUpload:
          data.needUpload.present ? data.needUpload.value : this.needUpload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BloodGlucoseRecordData(')
          ..write('id: $id, ')
          ..write('index: $index, ')
          ..write('measureTime: $measureTime, ')
          ..write('value: $value, ')
          ..write('deviceSN: $deviceSN, ')
          ..write('patientId: $patientId, ')
          ..write('isQc: $isQc, ')
          ..write('dataSource: $dataSource, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('measurePeriod: $measurePeriod, ')
          ..write('glucoseId: $glucoseId, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      index,
      measureTime,
      value,
      deviceSN,
      patientId,
      isQc,
      dataSource,
      equipmentType,
      measurePeriod,
      glucoseId,
      needUpload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BloodGlucoseRecordData &&
          other.id == this.id &&
          other.index == this.index &&
          other.measureTime == this.measureTime &&
          other.value == this.value &&
          other.deviceSN == this.deviceSN &&
          other.patientId == this.patientId &&
          other.isQc == this.isQc &&
          other.dataSource == this.dataSource &&
          other.equipmentType == this.equipmentType &&
          other.measurePeriod == this.measurePeriod &&
          other.glucoseId == this.glucoseId &&
          other.needUpload == this.needUpload);
}

class BloodGlucoseRecordCompanion
    extends UpdateCompanion<BloodGlucoseRecordData> {
  final Value<int?> id;
  final Value<int?> index;
  final Value<String> measureTime;
  final Value<double?> value;
  final Value<String?> deviceSN;
  final Value<int?> patientId;
  final Value<bool> isQc;
  final Value<int> dataSource;
  final Value<String?> equipmentType;
  final Value<String> measurePeriod;
  final Value<int?> glucoseId;
  final Value<bool> needUpload;
  const BloodGlucoseRecordCompanion({
    this.id = const Value.absent(),
    this.index = const Value.absent(),
    this.measureTime = const Value.absent(),
    this.value = const Value.absent(),
    this.deviceSN = const Value.absent(),
    this.patientId = const Value.absent(),
    this.isQc = const Value.absent(),
    this.dataSource = const Value.absent(),
    this.equipmentType = const Value.absent(),
    this.measurePeriod = const Value.absent(),
    this.glucoseId = const Value.absent(),
    this.needUpload = const Value.absent(),
  });
  BloodGlucoseRecordCompanion.insert({
    this.id = const Value.absent(),
    this.index = const Value.absent(),
    required String measureTime,
    this.value = const Value.absent(),
    this.deviceSN = const Value.absent(),
    this.patientId = const Value.absent(),
    this.isQc = const Value.absent(),
    required int dataSource,
    this.equipmentType = const Value.absent(),
    required String measurePeriod,
    this.glucoseId = const Value.absent(),
    this.needUpload = const Value.absent(),
  })  : measureTime = Value(measureTime),
        dataSource = Value(dataSource),
        measurePeriod = Value(measurePeriod);
  static Insertable<BloodGlucoseRecordData> custom({
    Expression<int>? id,
    Expression<int>? index,
    Expression<String>? measureTime,
    Expression<double>? value,
    Expression<String>? deviceSN,
    Expression<int>? patientId,
    Expression<bool>? isQc,
    Expression<int>? dataSource,
    Expression<String>? equipmentType,
    Expression<String>? measurePeriod,
    Expression<int>? glucoseId,
    Expression<bool>? needUpload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (index != null) 'index': index,
      if (measureTime != null) 'measure_time': measureTime,
      if (value != null) 'value': value,
      if (deviceSN != null) 'device_s_n': deviceSN,
      if (patientId != null) 'patient_id': patientId,
      if (isQc != null) 'is_qc': isQc,
      if (dataSource != null) 'data_source': dataSource,
      if (equipmentType != null) 'equipment_type': equipmentType,
      if (measurePeriod != null) 'measure_period': measurePeriod,
      if (glucoseId != null) 'glucose_id': glucoseId,
      if (needUpload != null) 'need_upload': needUpload,
    });
  }

  BloodGlucoseRecordCompanion copyWith(
      {Value<int?>? id,
      Value<int?>? index,
      Value<String>? measureTime,
      Value<double?>? value,
      Value<String?>? deviceSN,
      Value<int?>? patientId,
      Value<bool>? isQc,
      Value<int>? dataSource,
      Value<String?>? equipmentType,
      Value<String>? measurePeriod,
      Value<int?>? glucoseId,
      Value<bool>? needUpload}) {
    return BloodGlucoseRecordCompanion(
      id: id ?? this.id,
      index: index ?? this.index,
      measureTime: measureTime ?? this.measureTime,
      value: value ?? this.value,
      deviceSN: deviceSN ?? this.deviceSN,
      patientId: patientId ?? this.patientId,
      isQc: isQc ?? this.isQc,
      dataSource: dataSource ?? this.dataSource,
      equipmentType: equipmentType ?? this.equipmentType,
      measurePeriod: measurePeriod ?? this.measurePeriod,
      glucoseId: glucoseId ?? this.glucoseId,
      needUpload: needUpload ?? this.needUpload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (index.present) {
      map['index'] = Variable<int>(index.value);
    }
    if (measureTime.present) {
      map['measure_time'] = Variable<String>(measureTime.value);
    }
    if (value.present) {
      map['value'] = Variable<double>(value.value);
    }
    if (deviceSN.present) {
      map['device_s_n'] = Variable<String>(deviceSN.value);
    }
    if (patientId.present) {
      map['patient_id'] = Variable<int>(patientId.value);
    }
    if (isQc.present) {
      map['is_qc'] = Variable<bool>(isQc.value);
    }
    if (dataSource.present) {
      map['data_source'] = Variable<int>(dataSource.value);
    }
    if (equipmentType.present) {
      map['equipment_type'] = Variable<String>(equipmentType.value);
    }
    if (measurePeriod.present) {
      map['measure_period'] = Variable<String>(measurePeriod.value);
    }
    if (glucoseId.present) {
      map['glucose_id'] = Variable<int>(glucoseId.value);
    }
    if (needUpload.present) {
      map['need_upload'] = Variable<bool>(needUpload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BloodGlucoseRecordCompanion(')
          ..write('id: $id, ')
          ..write('index: $index, ')
          ..write('measureTime: $measureTime, ')
          ..write('value: $value, ')
          ..write('deviceSN: $deviceSN, ')
          ..write('patientId: $patientId, ')
          ..write('isQc: $isQc, ')
          ..write('dataSource: $dataSource, ')
          ..write('equipmentType: $equipmentType, ')
          ..write('measurePeriod: $measurePeriod, ')
          ..write('glucoseId: $glucoseId, ')
          ..write('needUpload: $needUpload')
          ..write(')'))
        .toString();
  }
}

class $MeasurePeriodModelTable extends MeasurePeriodModel
    with TableInfo<$MeasurePeriodModelTable, MeasurePeriodModelData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MeasurePeriodModelTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, true,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _measurePeriodMeta =
      const VerificationMeta('measurePeriod');
  @override
  late final GeneratedColumn<String> measurePeriod = GeneratedColumn<String>(
      'measure_period', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _displayNameMeta =
      const VerificationMeta('displayName');
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
      'display_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _startTimeMeta =
      const VerificationMeta('startTime');
  @override
  late final GeneratedColumn<String> startTime = GeneratedColumn<String>(
      'start_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _endTimeMeta =
      const VerificationMeta('endTime');
  @override
  late final GeneratedColumn<String> endTime = GeneratedColumn<String>(
      'end_time', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _maxValueMeta =
      const VerificationMeta('maxValue');
  @override
  late final GeneratedColumn<double> maxValue = GeneratedColumn<double>(
      'max_value', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _minValueMeta =
      const VerificationMeta('minValue');
  @override
  late final GeneratedColumn<double> minValue = GeneratedColumn<double>(
      'min_value', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _highColorMeta =
      const VerificationMeta('highColor');
  @override
  late final GeneratedColumn<String> highColor = GeneratedColumn<String>(
      'high_color', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _lowColorMeta =
      const VerificationMeta('lowColor');
  @override
  late final GeneratedColumn<String> lowColor = GeneratedColumn<String>(
      'low_color', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        measurePeriod,
        displayName,
        startTime,
        endTime,
        maxValue,
        minValue,
        highColor,
        lowColor
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'measure_period_model';
  @override
  VerificationContext validateIntegrity(
      Insertable<MeasurePeriodModelData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('measure_period')) {
      context.handle(
          _measurePeriodMeta,
          measurePeriod.isAcceptableOrUnknown(
              data['measure_period']!, _measurePeriodMeta));
    } else if (isInserting) {
      context.missing(_measurePeriodMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
          _displayNameMeta,
          displayName.isAcceptableOrUnknown(
              data['display_name']!, _displayNameMeta));
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('start_time')) {
      context.handle(_startTimeMeta,
          startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta));
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(_endTimeMeta,
          endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta));
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('max_value')) {
      context.handle(_maxValueMeta,
          maxValue.isAcceptableOrUnknown(data['max_value']!, _maxValueMeta));
    } else if (isInserting) {
      context.missing(_maxValueMeta);
    }
    if (data.containsKey('min_value')) {
      context.handle(_minValueMeta,
          minValue.isAcceptableOrUnknown(data['min_value']!, _minValueMeta));
    } else if (isInserting) {
      context.missing(_minValueMeta);
    }
    if (data.containsKey('high_color')) {
      context.handle(_highColorMeta,
          highColor.isAcceptableOrUnknown(data['high_color']!, _highColorMeta));
    } else if (isInserting) {
      context.missing(_highColorMeta);
    }
    if (data.containsKey('low_color')) {
      context.handle(_lowColorMeta,
          lowColor.isAcceptableOrUnknown(data['low_color']!, _lowColorMeta));
    } else if (isInserting) {
      context.missing(_lowColorMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MeasurePeriodModelData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MeasurePeriodModelData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id']),
      measurePeriod: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}measure_period'])!,
      displayName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}display_name'])!,
      startTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}start_time'])!,
      endTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}end_time'])!,
      maxValue: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}max_value'])!,
      minValue: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}min_value'])!,
      highColor: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}high_color'])!,
      lowColor: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}low_color'])!,
    );
  }

  @override
  $MeasurePeriodModelTable createAlias(String alias) {
    return $MeasurePeriodModelTable(attachedDatabase, alias);
  }
}

class MeasurePeriodModelData extends DataClass
    implements Insertable<MeasurePeriodModelData> {
  final int? id;
  final String measurePeriod;
  final String displayName;
  final String startTime;
  final String endTime;
  final double maxValue;
  final double minValue;
  final String highColor;
  final String lowColor;
  const MeasurePeriodModelData(
      {this.id,
      required this.measurePeriod,
      required this.displayName,
      required this.startTime,
      required this.endTime,
      required this.maxValue,
      required this.minValue,
      required this.highColor,
      required this.lowColor});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    map['measure_period'] = Variable<String>(measurePeriod);
    map['display_name'] = Variable<String>(displayName);
    map['start_time'] = Variable<String>(startTime);
    map['end_time'] = Variable<String>(endTime);
    map['max_value'] = Variable<double>(maxValue);
    map['min_value'] = Variable<double>(minValue);
    map['high_color'] = Variable<String>(highColor);
    map['low_color'] = Variable<String>(lowColor);
    return map;
  }

  MeasurePeriodModelCompanion toCompanion(bool nullToAbsent) {
    return MeasurePeriodModelCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      measurePeriod: Value(measurePeriod),
      displayName: Value(displayName),
      startTime: Value(startTime),
      endTime: Value(endTime),
      maxValue: Value(maxValue),
      minValue: Value(minValue),
      highColor: Value(highColor),
      lowColor: Value(lowColor),
    );
  }

  factory MeasurePeriodModelData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MeasurePeriodModelData(
      id: serializer.fromJson<int?>(json['id']),
      measurePeriod: serializer.fromJson<String>(json['measurePeriod']),
      displayName: serializer.fromJson<String>(json['displayName']),
      startTime: serializer.fromJson<String>(json['startTime']),
      endTime: serializer.fromJson<String>(json['endTime']),
      maxValue: serializer.fromJson<double>(json['maxValue']),
      minValue: serializer.fromJson<double>(json['minValue']),
      highColor: serializer.fromJson<String>(json['highColor']),
      lowColor: serializer.fromJson<String>(json['lowColor']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'measurePeriod': serializer.toJson<String>(measurePeriod),
      'displayName': serializer.toJson<String>(displayName),
      'startTime': serializer.toJson<String>(startTime),
      'endTime': serializer.toJson<String>(endTime),
      'maxValue': serializer.toJson<double>(maxValue),
      'minValue': serializer.toJson<double>(minValue),
      'highColor': serializer.toJson<String>(highColor),
      'lowColor': serializer.toJson<String>(lowColor),
    };
  }

  MeasurePeriodModelData copyWith(
          {Value<int?> id = const Value.absent(),
          String? measurePeriod,
          String? displayName,
          String? startTime,
          String? endTime,
          double? maxValue,
          double? minValue,
          String? highColor,
          String? lowColor}) =>
      MeasurePeriodModelData(
        id: id.present ? id.value : this.id,
        measurePeriod: measurePeriod ?? this.measurePeriod,
        displayName: displayName ?? this.displayName,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        maxValue: maxValue ?? this.maxValue,
        minValue: minValue ?? this.minValue,
        highColor: highColor ?? this.highColor,
        lowColor: lowColor ?? this.lowColor,
      );
  MeasurePeriodModelData copyWithCompanion(MeasurePeriodModelCompanion data) {
    return MeasurePeriodModelData(
      id: data.id.present ? data.id.value : this.id,
      measurePeriod: data.measurePeriod.present
          ? data.measurePeriod.value
          : this.measurePeriod,
      displayName:
          data.displayName.present ? data.displayName.value : this.displayName,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      maxValue: data.maxValue.present ? data.maxValue.value : this.maxValue,
      minValue: data.minValue.present ? data.minValue.value : this.minValue,
      highColor: data.highColor.present ? data.highColor.value : this.highColor,
      lowColor: data.lowColor.present ? data.lowColor.value : this.lowColor,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MeasurePeriodModelData(')
          ..write('id: $id, ')
          ..write('measurePeriod: $measurePeriod, ')
          ..write('displayName: $displayName, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('maxValue: $maxValue, ')
          ..write('minValue: $minValue, ')
          ..write('highColor: $highColor, ')
          ..write('lowColor: $lowColor')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, measurePeriod, displayName, startTime,
      endTime, maxValue, minValue, highColor, lowColor);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MeasurePeriodModelData &&
          other.id == this.id &&
          other.measurePeriod == this.measurePeriod &&
          other.displayName == this.displayName &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.maxValue == this.maxValue &&
          other.minValue == this.minValue &&
          other.highColor == this.highColor &&
          other.lowColor == this.lowColor);
}

class MeasurePeriodModelCompanion
    extends UpdateCompanion<MeasurePeriodModelData> {
  final Value<int?> id;
  final Value<String> measurePeriod;
  final Value<String> displayName;
  final Value<String> startTime;
  final Value<String> endTime;
  final Value<double> maxValue;
  final Value<double> minValue;
  final Value<String> highColor;
  final Value<String> lowColor;
  const MeasurePeriodModelCompanion({
    this.id = const Value.absent(),
    this.measurePeriod = const Value.absent(),
    this.displayName = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.maxValue = const Value.absent(),
    this.minValue = const Value.absent(),
    this.highColor = const Value.absent(),
    this.lowColor = const Value.absent(),
  });
  MeasurePeriodModelCompanion.insert({
    this.id = const Value.absent(),
    required String measurePeriod,
    required String displayName,
    required String startTime,
    required String endTime,
    required double maxValue,
    required double minValue,
    required String highColor,
    required String lowColor,
  })  : measurePeriod = Value(measurePeriod),
        displayName = Value(displayName),
        startTime = Value(startTime),
        endTime = Value(endTime),
        maxValue = Value(maxValue),
        minValue = Value(minValue),
        highColor = Value(highColor),
        lowColor = Value(lowColor);
  static Insertable<MeasurePeriodModelData> custom({
    Expression<int>? id,
    Expression<String>? measurePeriod,
    Expression<String>? displayName,
    Expression<String>? startTime,
    Expression<String>? endTime,
    Expression<double>? maxValue,
    Expression<double>? minValue,
    Expression<String>? highColor,
    Expression<String>? lowColor,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (measurePeriod != null) 'measure_period': measurePeriod,
      if (displayName != null) 'display_name': displayName,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (maxValue != null) 'max_value': maxValue,
      if (minValue != null) 'min_value': minValue,
      if (highColor != null) 'high_color': highColor,
      if (lowColor != null) 'low_color': lowColor,
    });
  }

  MeasurePeriodModelCompanion copyWith(
      {Value<int?>? id,
      Value<String>? measurePeriod,
      Value<String>? displayName,
      Value<String>? startTime,
      Value<String>? endTime,
      Value<double>? maxValue,
      Value<double>? minValue,
      Value<String>? highColor,
      Value<String>? lowColor}) {
    return MeasurePeriodModelCompanion(
      id: id ?? this.id,
      measurePeriod: measurePeriod ?? this.measurePeriod,
      displayName: displayName ?? this.displayName,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      maxValue: maxValue ?? this.maxValue,
      minValue: minValue ?? this.minValue,
      highColor: highColor ?? this.highColor,
      lowColor: lowColor ?? this.lowColor,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (measurePeriod.present) {
      map['measure_period'] = Variable<String>(measurePeriod.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<String>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<String>(endTime.value);
    }
    if (maxValue.present) {
      map['max_value'] = Variable<double>(maxValue.value);
    }
    if (minValue.present) {
      map['min_value'] = Variable<double>(minValue.value);
    }
    if (highColor.present) {
      map['high_color'] = Variable<String>(highColor.value);
    }
    if (lowColor.present) {
      map['low_color'] = Variable<String>(lowColor.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MeasurePeriodModelCompanion(')
          ..write('id: $id, ')
          ..write('measurePeriod: $measurePeriod, ')
          ..write('displayName: $displayName, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('maxValue: $maxValue, ')
          ..write('minValue: $minValue, ')
          ..write('highColor: $highColor, ')
          ..write('lowColor: $lowColor')
          ..write(')'))
        .toString();
  }
}

class $PatchPumpWearTable extends PatchPumpWear
    with TableInfo<$PatchPumpWearTable, PatchPumpWearData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PatchPumpWearTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _pumpSNMeta = const VerificationMeta('pumpSN');
  @override
  late final GeneratedColumn<String> pumpSN = GeneratedColumn<String>(
      'pump_s_n', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _insertedAtMeta =
      const VerificationMeta('insertedAt');
  @override
  late final GeneratedColumn<String> insertedAt = GeneratedColumn<String>(
      'inserted_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, pumpSN, insertedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'patch_pump_wear';
  @override
  VerificationContext validateIntegrity(Insertable<PatchPumpWearData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('pump_s_n')) {
      context.handle(_pumpSNMeta,
          pumpSN.isAcceptableOrUnknown(data['pump_s_n']!, _pumpSNMeta));
    } else if (isInserting) {
      context.missing(_pumpSNMeta);
    }
    if (data.containsKey('inserted_at')) {
      context.handle(
          _insertedAtMeta,
          insertedAt.isAcceptableOrUnknown(
              data['inserted_at']!, _insertedAtMeta));
    } else if (isInserting) {
      context.missing(_insertedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PatchPumpWearData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PatchPumpWearData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      pumpSN: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pump_s_n'])!,
      insertedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}inserted_at'])!,
    );
  }

  @override
  $PatchPumpWearTable createAlias(String alias) {
    return $PatchPumpWearTable(attachedDatabase, alias);
  }
}

class PatchPumpWearData extends DataClass
    implements Insertable<PatchPumpWearData> {
  final int id;
  final String pumpSN;

  /// 植入成功时间，格式 `yyyy-MM-dd HH:mm:ss`。
  final String insertedAt;
  const PatchPumpWearData(
      {required this.id, required this.pumpSN, required this.insertedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['pump_s_n'] = Variable<String>(pumpSN);
    map['inserted_at'] = Variable<String>(insertedAt);
    return map;
  }

  PatchPumpWearCompanion toCompanion(bool nullToAbsent) {
    return PatchPumpWearCompanion(
      id: Value(id),
      pumpSN: Value(pumpSN),
      insertedAt: Value(insertedAt),
    );
  }

  factory PatchPumpWearData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PatchPumpWearData(
      id: serializer.fromJson<int>(json['id']),
      pumpSN: serializer.fromJson<String>(json['pumpSN']),
      insertedAt: serializer.fromJson<String>(json['insertedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'pumpSN': serializer.toJson<String>(pumpSN),
      'insertedAt': serializer.toJson<String>(insertedAt),
    };
  }

  PatchPumpWearData copyWith({int? id, String? pumpSN, String? insertedAt}) =>
      PatchPumpWearData(
        id: id ?? this.id,
        pumpSN: pumpSN ?? this.pumpSN,
        insertedAt: insertedAt ?? this.insertedAt,
      );
  PatchPumpWearData copyWithCompanion(PatchPumpWearCompanion data) {
    return PatchPumpWearData(
      id: data.id.present ? data.id.value : this.id,
      pumpSN: data.pumpSN.present ? data.pumpSN.value : this.pumpSN,
      insertedAt:
          data.insertedAt.present ? data.insertedAt.value : this.insertedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PatchPumpWearData(')
          ..write('id: $id, ')
          ..write('pumpSN: $pumpSN, ')
          ..write('insertedAt: $insertedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, pumpSN, insertedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PatchPumpWearData &&
          other.id == this.id &&
          other.pumpSN == this.pumpSN &&
          other.insertedAt == this.insertedAt);
}

class PatchPumpWearCompanion extends UpdateCompanion<PatchPumpWearData> {
  final Value<int> id;
  final Value<String> pumpSN;
  final Value<String> insertedAt;
  const PatchPumpWearCompanion({
    this.id = const Value.absent(),
    this.pumpSN = const Value.absent(),
    this.insertedAt = const Value.absent(),
  });
  PatchPumpWearCompanion.insert({
    this.id = const Value.absent(),
    required String pumpSN,
    required String insertedAt,
  })  : pumpSN = Value(pumpSN),
        insertedAt = Value(insertedAt);
  static Insertable<PatchPumpWearData> custom({
    Expression<int>? id,
    Expression<String>? pumpSN,
    Expression<String>? insertedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pumpSN != null) 'pump_s_n': pumpSN,
      if (insertedAt != null) 'inserted_at': insertedAt,
    });
  }

  PatchPumpWearCompanion copyWith(
      {Value<int>? id, Value<String>? pumpSN, Value<String>? insertedAt}) {
    return PatchPumpWearCompanion(
      id: id ?? this.id,
      pumpSN: pumpSN ?? this.pumpSN,
      insertedAt: insertedAt ?? this.insertedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (pumpSN.present) {
      map['pump_s_n'] = Variable<String>(pumpSN.value);
    }
    if (insertedAt.present) {
      map['inserted_at'] = Variable<String>(insertedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PatchPumpWearCompanion(')
          ..write('id: $id, ')
          ..write('pumpSN: $pumpSN, ')
          ..write('insertedAt: $insertedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$DataBaseManage extends GeneratedDatabase {
  _$DataBaseManage(QueryExecutor e) : super(e);
  $DataBaseManageManager get managers => $DataBaseManageManager(this);
  late final $CgmDataTable cgmData = $CgmDataTable(this);
  late final $HSPatientModelTable hSPatientModel = $HSPatientModelTable(this);
  late final $DeviceTable device = $DeviceTable(this);
  late final $PumpStatusInfoTable pumpStatusInfo = $PumpStatusInfoTable(this);
  late final $BindDeviceTable bindDevice = $BindDeviceTable(this);
  late final $PumpBasalRecordsTable pumpBasalRecords =
      $PumpBasalRecordsTable(this);
  late final $PumpBolusRecordsTable pumpBolusRecords =
      $PumpBolusRecordsTable(this);
  late final $PumpAlertTable pumpAlert = $PumpAlertTable(this);
  late final $KetoneRecordTable ketoneRecord = $KetoneRecordTable(this);
  late final $BloodLipidRecordTable bloodLipidRecord =
      $BloodLipidRecordTable(this);
  late final $UricAcidRecordTable uricAcidRecord = $UricAcidRecordTable(this);
  late final $BloodGlucoseRecordTable bloodGlucoseRecord =
      $BloodGlucoseRecordTable(this);
  late final $MeasurePeriodModelTable measurePeriodModel =
      $MeasurePeriodModelTable(this);
  late final $PatchPumpWearTable patchPumpWear = $PatchPumpWearTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        cgmData,
        hSPatientModel,
        device,
        pumpStatusInfo,
        bindDevice,
        pumpBasalRecords,
        pumpBolusRecords,
        pumpAlert,
        ketoneRecord,
        bloodLipidRecord,
        uricAcidRecord,
        bloodGlucoseRecord,
        measurePeriodModel,
        patchPumpWear
      ];
}

typedef $$CgmDataTableCreateCompanionBuilder = CgmDataCompanion Function({
  Value<int?> id,
  Value<int?> appId,
  required int patientId,
  Value<int?> deptId,
  required int index,
  required double value,
  required String measureTime,
  Value<String?> startTime,
  required int dataType,
  required String cgmSN,
  Value<String?> readerSN,
  required String manufactor,
  Value<bool> needUpload,
  Value<double?> originalValue,
});
typedef $$CgmDataTableUpdateCompanionBuilder = CgmDataCompanion Function({
  Value<int?> id,
  Value<int?> appId,
  Value<int> patientId,
  Value<int?> deptId,
  Value<int> index,
  Value<double> value,
  Value<String> measureTime,
  Value<String?> startTime,
  Value<int> dataType,
  Value<String> cgmSN,
  Value<String?> readerSN,
  Value<String> manufactor,
  Value<bool> needUpload,
  Value<double?> originalValue,
});

class $$CgmDataTableFilterComposer
    extends Composer<_$DataBaseManage, $CgmDataTable> {
  $$CgmDataTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get appId => $composableBuilder(
      column: $table.appId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get deptId => $composableBuilder(
      column: $table.deptId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dataType => $composableBuilder(
      column: $table.dataType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cgmSN => $composableBuilder(
      column: $table.cgmSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get readerSN => $composableBuilder(
      column: $table.readerSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get manufactor => $composableBuilder(
      column: $table.manufactor, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get originalValue => $composableBuilder(
      column: $table.originalValue, builder: (column) => ColumnFilters(column));
}

class $$CgmDataTableOrderingComposer
    extends Composer<_$DataBaseManage, $CgmDataTable> {
  $$CgmDataTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get appId => $composableBuilder(
      column: $table.appId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get deptId => $composableBuilder(
      column: $table.deptId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dataType => $composableBuilder(
      column: $table.dataType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cgmSN => $composableBuilder(
      column: $table.cgmSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get readerSN => $composableBuilder(
      column: $table.readerSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get manufactor => $composableBuilder(
      column: $table.manufactor, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get originalValue => $composableBuilder(
      column: $table.originalValue,
      builder: (column) => ColumnOrderings(column));
}

class $$CgmDataTableAnnotationComposer
    extends Composer<_$DataBaseManage, $CgmDataTable> {
  $$CgmDataTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get appId =>
      $composableBuilder(column: $table.appId, builder: (column) => column);

  GeneratedColumn<int> get patientId =>
      $composableBuilder(column: $table.patientId, builder: (column) => column);

  GeneratedColumn<int> get deptId =>
      $composableBuilder(column: $table.deptId, builder: (column) => column);

  GeneratedColumn<int> get index =>
      $composableBuilder(column: $table.index, builder: (column) => column);

  GeneratedColumn<double> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => column);

  GeneratedColumn<String> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<int> get dataType =>
      $composableBuilder(column: $table.dataType, builder: (column) => column);

  GeneratedColumn<String> get cgmSN =>
      $composableBuilder(column: $table.cgmSN, builder: (column) => column);

  GeneratedColumn<String> get readerSN =>
      $composableBuilder(column: $table.readerSN, builder: (column) => column);

  GeneratedColumn<String> get manufactor => $composableBuilder(
      column: $table.manufactor, builder: (column) => column);

  GeneratedColumn<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => column);

  GeneratedColumn<double> get originalValue => $composableBuilder(
      column: $table.originalValue, builder: (column) => column);
}

class $$CgmDataTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $CgmDataTable,
    CgmDataData,
    $$CgmDataTableFilterComposer,
    $$CgmDataTableOrderingComposer,
    $$CgmDataTableAnnotationComposer,
    $$CgmDataTableCreateCompanionBuilder,
    $$CgmDataTableUpdateCompanionBuilder,
    (CgmDataData, BaseReferences<_$DataBaseManage, $CgmDataTable, CgmDataData>),
    CgmDataData,
    PrefetchHooks Function()> {
  $$CgmDataTableTableManager(_$DataBaseManage db, $CgmDataTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CgmDataTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CgmDataTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CgmDataTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<int?> appId = const Value.absent(),
            Value<int> patientId = const Value.absent(),
            Value<int?> deptId = const Value.absent(),
            Value<int> index = const Value.absent(),
            Value<double> value = const Value.absent(),
            Value<String> measureTime = const Value.absent(),
            Value<String?> startTime = const Value.absent(),
            Value<int> dataType = const Value.absent(),
            Value<String> cgmSN = const Value.absent(),
            Value<String?> readerSN = const Value.absent(),
            Value<String> manufactor = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
            Value<double?> originalValue = const Value.absent(),
          }) =>
              CgmDataCompanion(
            id: id,
            appId: appId,
            patientId: patientId,
            deptId: deptId,
            index: index,
            value: value,
            measureTime: measureTime,
            startTime: startTime,
            dataType: dataType,
            cgmSN: cgmSN,
            readerSN: readerSN,
            manufactor: manufactor,
            needUpload: needUpload,
            originalValue: originalValue,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<int?> appId = const Value.absent(),
            required int patientId,
            Value<int?> deptId = const Value.absent(),
            required int index,
            required double value,
            required String measureTime,
            Value<String?> startTime = const Value.absent(),
            required int dataType,
            required String cgmSN,
            Value<String?> readerSN = const Value.absent(),
            required String manufactor,
            Value<bool> needUpload = const Value.absent(),
            Value<double?> originalValue = const Value.absent(),
          }) =>
              CgmDataCompanion.insert(
            id: id,
            appId: appId,
            patientId: patientId,
            deptId: deptId,
            index: index,
            value: value,
            measureTime: measureTime,
            startTime: startTime,
            dataType: dataType,
            cgmSN: cgmSN,
            readerSN: readerSN,
            manufactor: manufactor,
            needUpload: needUpload,
            originalValue: originalValue,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CgmDataTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $CgmDataTable,
    CgmDataData,
    $$CgmDataTableFilterComposer,
    $$CgmDataTableOrderingComposer,
    $$CgmDataTableAnnotationComposer,
    $$CgmDataTableCreateCompanionBuilder,
    $$CgmDataTableUpdateCompanionBuilder,
    (CgmDataData, BaseReferences<_$DataBaseManage, $CgmDataTable, CgmDataData>),
    CgmDataData,
    PrefetchHooks Function()>;
typedef $$HSPatientModelTableCreateCompanionBuilder = HSPatientModelCompanion
    Function({
  Value<int> id,
  required int patientId,
  required String patientName,
  Value<String?> mobile,
  Value<String?> bedNum,
  Value<int?> doctorId,
  Value<String?> doctorName,
  Value<double?> meatureValue,
  Value<int?> bloodGlucoseType,
  Value<String?> measureTime,
  Value<String?> measurePeriod,
  Value<String?> wristbandCode,
  Value<String?> hospitalizedNum,
  Value<String?> deptName,
  Value<int?> parentDeptId,
  Value<String?> deptId,
  Value<String?> measurePeriodName,
  Value<String?> adviceName,
  Value<int?> taskNumber,
  Value<String?> birth,
  Value<int?> age,
  required String cgmSn,
  required String cgmStartTime,
  required int cgmStudyStatus,
  required int cgmDataOffset,
  Value<int?> cgmStatus,
  Value<String?> sex,
  Value<String?> idCard,
  Value<String?> identificationCode,
  Value<String?> diabetesType,
  Value<String?> hospitalId,
  Value<String?> hospitalName,
  Value<int?> sensorType,
  Value<String?> aiUserId,
});
typedef $$HSPatientModelTableUpdateCompanionBuilder = HSPatientModelCompanion
    Function({
  Value<int> id,
  Value<int> patientId,
  Value<String> patientName,
  Value<String?> mobile,
  Value<String?> bedNum,
  Value<int?> doctorId,
  Value<String?> doctorName,
  Value<double?> meatureValue,
  Value<int?> bloodGlucoseType,
  Value<String?> measureTime,
  Value<String?> measurePeriod,
  Value<String?> wristbandCode,
  Value<String?> hospitalizedNum,
  Value<String?> deptName,
  Value<int?> parentDeptId,
  Value<String?> deptId,
  Value<String?> measurePeriodName,
  Value<String?> adviceName,
  Value<int?> taskNumber,
  Value<String?> birth,
  Value<int?> age,
  Value<String> cgmSn,
  Value<String> cgmStartTime,
  Value<int> cgmStudyStatus,
  Value<int> cgmDataOffset,
  Value<int?> cgmStatus,
  Value<String?> sex,
  Value<String?> idCard,
  Value<String?> identificationCode,
  Value<String?> diabetesType,
  Value<String?> hospitalId,
  Value<String?> hospitalName,
  Value<int?> sensorType,
  Value<String?> aiUserId,
});

class $$HSPatientModelTableFilterComposer
    extends Composer<_$DataBaseManage, $HSPatientModelTable> {
  $$HSPatientModelTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get patientName => $composableBuilder(
      column: $table.patientName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mobile => $composableBuilder(
      column: $table.mobile, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get bedNum => $composableBuilder(
      column: $table.bedNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get doctorId => $composableBuilder(
      column: $table.doctorId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get doctorName => $composableBuilder(
      column: $table.doctorName, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get meatureValue => $composableBuilder(
      column: $table.meatureValue, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get bloodGlucoseType => $composableBuilder(
      column: $table.bloodGlucoseType,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measurePeriod => $composableBuilder(
      column: $table.measurePeriod, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get wristbandCode => $composableBuilder(
      column: $table.wristbandCode, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hospitalizedNum => $composableBuilder(
      column: $table.hospitalizedNum,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deptName => $composableBuilder(
      column: $table.deptName, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get parentDeptId => $composableBuilder(
      column: $table.parentDeptId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deptId => $composableBuilder(
      column: $table.deptId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measurePeriodName => $composableBuilder(
      column: $table.measurePeriodName,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get adviceName => $composableBuilder(
      column: $table.adviceName, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get taskNumber => $composableBuilder(
      column: $table.taskNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get birth => $composableBuilder(
      column: $table.birth, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get age => $composableBuilder(
      column: $table.age, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cgmSn => $composableBuilder(
      column: $table.cgmSn, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cgmStartTime => $composableBuilder(
      column: $table.cgmStartTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get cgmStudyStatus => $composableBuilder(
      column: $table.cgmStudyStatus,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get cgmDataOffset => $composableBuilder(
      column: $table.cgmDataOffset, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get cgmStatus => $composableBuilder(
      column: $table.cgmStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sex => $composableBuilder(
      column: $table.sex, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get idCard => $composableBuilder(
      column: $table.idCard, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get identificationCode => $composableBuilder(
      column: $table.identificationCode,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get diabetesType => $composableBuilder(
      column: $table.diabetesType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hospitalId => $composableBuilder(
      column: $table.hospitalId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hospitalName => $composableBuilder(
      column: $table.hospitalName, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sensorType => $composableBuilder(
      column: $table.sensorType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get aiUserId => $composableBuilder(
      column: $table.aiUserId, builder: (column) => ColumnFilters(column));
}

class $$HSPatientModelTableOrderingComposer
    extends Composer<_$DataBaseManage, $HSPatientModelTable> {
  $$HSPatientModelTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get patientName => $composableBuilder(
      column: $table.patientName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mobile => $composableBuilder(
      column: $table.mobile, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get bedNum => $composableBuilder(
      column: $table.bedNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get doctorId => $composableBuilder(
      column: $table.doctorId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get doctorName => $composableBuilder(
      column: $table.doctorName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get meatureValue => $composableBuilder(
      column: $table.meatureValue,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get bloodGlucoseType => $composableBuilder(
      column: $table.bloodGlucoseType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measurePeriod => $composableBuilder(
      column: $table.measurePeriod,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get wristbandCode => $composableBuilder(
      column: $table.wristbandCode,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hospitalizedNum => $composableBuilder(
      column: $table.hospitalizedNum,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deptName => $composableBuilder(
      column: $table.deptName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get parentDeptId => $composableBuilder(
      column: $table.parentDeptId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deptId => $composableBuilder(
      column: $table.deptId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measurePeriodName => $composableBuilder(
      column: $table.measurePeriodName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get adviceName => $composableBuilder(
      column: $table.adviceName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get taskNumber => $composableBuilder(
      column: $table.taskNumber, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get birth => $composableBuilder(
      column: $table.birth, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get age => $composableBuilder(
      column: $table.age, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cgmSn => $composableBuilder(
      column: $table.cgmSn, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cgmStartTime => $composableBuilder(
      column: $table.cgmStartTime,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get cgmStudyStatus => $composableBuilder(
      column: $table.cgmStudyStatus,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get cgmDataOffset => $composableBuilder(
      column: $table.cgmDataOffset,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get cgmStatus => $composableBuilder(
      column: $table.cgmStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sex => $composableBuilder(
      column: $table.sex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get idCard => $composableBuilder(
      column: $table.idCard, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get identificationCode => $composableBuilder(
      column: $table.identificationCode,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get diabetesType => $composableBuilder(
      column: $table.diabetesType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hospitalId => $composableBuilder(
      column: $table.hospitalId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hospitalName => $composableBuilder(
      column: $table.hospitalName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sensorType => $composableBuilder(
      column: $table.sensorType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get aiUserId => $composableBuilder(
      column: $table.aiUserId, builder: (column) => ColumnOrderings(column));
}

class $$HSPatientModelTableAnnotationComposer
    extends Composer<_$DataBaseManage, $HSPatientModelTable> {
  $$HSPatientModelTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get patientId =>
      $composableBuilder(column: $table.patientId, builder: (column) => column);

  GeneratedColumn<String> get patientName => $composableBuilder(
      column: $table.patientName, builder: (column) => column);

  GeneratedColumn<String> get mobile =>
      $composableBuilder(column: $table.mobile, builder: (column) => column);

  GeneratedColumn<String> get bedNum =>
      $composableBuilder(column: $table.bedNum, builder: (column) => column);

  GeneratedColumn<int> get doctorId =>
      $composableBuilder(column: $table.doctorId, builder: (column) => column);

  GeneratedColumn<String> get doctorName => $composableBuilder(
      column: $table.doctorName, builder: (column) => column);

  GeneratedColumn<double> get meatureValue => $composableBuilder(
      column: $table.meatureValue, builder: (column) => column);

  GeneratedColumn<int> get bloodGlucoseType => $composableBuilder(
      column: $table.bloodGlucoseType, builder: (column) => column);

  GeneratedColumn<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => column);

  GeneratedColumn<String> get measurePeriod => $composableBuilder(
      column: $table.measurePeriod, builder: (column) => column);

  GeneratedColumn<String> get wristbandCode => $composableBuilder(
      column: $table.wristbandCode, builder: (column) => column);

  GeneratedColumn<String> get hospitalizedNum => $composableBuilder(
      column: $table.hospitalizedNum, builder: (column) => column);

  GeneratedColumn<String> get deptName =>
      $composableBuilder(column: $table.deptName, builder: (column) => column);

  GeneratedColumn<int> get parentDeptId => $composableBuilder(
      column: $table.parentDeptId, builder: (column) => column);

  GeneratedColumn<String> get deptId =>
      $composableBuilder(column: $table.deptId, builder: (column) => column);

  GeneratedColumn<String> get measurePeriodName => $composableBuilder(
      column: $table.measurePeriodName, builder: (column) => column);

  GeneratedColumn<String> get adviceName => $composableBuilder(
      column: $table.adviceName, builder: (column) => column);

  GeneratedColumn<int> get taskNumber => $composableBuilder(
      column: $table.taskNumber, builder: (column) => column);

  GeneratedColumn<String> get birth =>
      $composableBuilder(column: $table.birth, builder: (column) => column);

  GeneratedColumn<int> get age =>
      $composableBuilder(column: $table.age, builder: (column) => column);

  GeneratedColumn<String> get cgmSn =>
      $composableBuilder(column: $table.cgmSn, builder: (column) => column);

  GeneratedColumn<String> get cgmStartTime => $composableBuilder(
      column: $table.cgmStartTime, builder: (column) => column);

  GeneratedColumn<int> get cgmStudyStatus => $composableBuilder(
      column: $table.cgmStudyStatus, builder: (column) => column);

  GeneratedColumn<int> get cgmDataOffset => $composableBuilder(
      column: $table.cgmDataOffset, builder: (column) => column);

  GeneratedColumn<int> get cgmStatus =>
      $composableBuilder(column: $table.cgmStatus, builder: (column) => column);

  GeneratedColumn<String> get sex =>
      $composableBuilder(column: $table.sex, builder: (column) => column);

  GeneratedColumn<String> get idCard =>
      $composableBuilder(column: $table.idCard, builder: (column) => column);

  GeneratedColumn<String> get identificationCode => $composableBuilder(
      column: $table.identificationCode, builder: (column) => column);

  GeneratedColumn<String> get diabetesType => $composableBuilder(
      column: $table.diabetesType, builder: (column) => column);

  GeneratedColumn<String> get hospitalId => $composableBuilder(
      column: $table.hospitalId, builder: (column) => column);

  GeneratedColumn<String> get hospitalName => $composableBuilder(
      column: $table.hospitalName, builder: (column) => column);

  GeneratedColumn<int> get sensorType => $composableBuilder(
      column: $table.sensorType, builder: (column) => column);

  GeneratedColumn<String> get aiUserId =>
      $composableBuilder(column: $table.aiUserId, builder: (column) => column);
}

class $$HSPatientModelTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $HSPatientModelTable,
    HSPatientModelData,
    $$HSPatientModelTableFilterComposer,
    $$HSPatientModelTableOrderingComposer,
    $$HSPatientModelTableAnnotationComposer,
    $$HSPatientModelTableCreateCompanionBuilder,
    $$HSPatientModelTableUpdateCompanionBuilder,
    (
      HSPatientModelData,
      BaseReferences<_$DataBaseManage, $HSPatientModelTable, HSPatientModelData>
    ),
    HSPatientModelData,
    PrefetchHooks Function()> {
  $$HSPatientModelTableTableManager(
      _$DataBaseManage db, $HSPatientModelTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HSPatientModelTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HSPatientModelTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HSPatientModelTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> patientId = const Value.absent(),
            Value<String> patientName = const Value.absent(),
            Value<String?> mobile = const Value.absent(),
            Value<String?> bedNum = const Value.absent(),
            Value<int?> doctorId = const Value.absent(),
            Value<String?> doctorName = const Value.absent(),
            Value<double?> meatureValue = const Value.absent(),
            Value<int?> bloodGlucoseType = const Value.absent(),
            Value<String?> measureTime = const Value.absent(),
            Value<String?> measurePeriod = const Value.absent(),
            Value<String?> wristbandCode = const Value.absent(),
            Value<String?> hospitalizedNum = const Value.absent(),
            Value<String?> deptName = const Value.absent(),
            Value<int?> parentDeptId = const Value.absent(),
            Value<String?> deptId = const Value.absent(),
            Value<String?> measurePeriodName = const Value.absent(),
            Value<String?> adviceName = const Value.absent(),
            Value<int?> taskNumber = const Value.absent(),
            Value<String?> birth = const Value.absent(),
            Value<int?> age = const Value.absent(),
            Value<String> cgmSn = const Value.absent(),
            Value<String> cgmStartTime = const Value.absent(),
            Value<int> cgmStudyStatus = const Value.absent(),
            Value<int> cgmDataOffset = const Value.absent(),
            Value<int?> cgmStatus = const Value.absent(),
            Value<String?> sex = const Value.absent(),
            Value<String?> idCard = const Value.absent(),
            Value<String?> identificationCode = const Value.absent(),
            Value<String?> diabetesType = const Value.absent(),
            Value<String?> hospitalId = const Value.absent(),
            Value<String?> hospitalName = const Value.absent(),
            Value<int?> sensorType = const Value.absent(),
            Value<String?> aiUserId = const Value.absent(),
          }) =>
              HSPatientModelCompanion(
            id: id,
            patientId: patientId,
            patientName: patientName,
            mobile: mobile,
            bedNum: bedNum,
            doctorId: doctorId,
            doctorName: doctorName,
            meatureValue: meatureValue,
            bloodGlucoseType: bloodGlucoseType,
            measureTime: measureTime,
            measurePeriod: measurePeriod,
            wristbandCode: wristbandCode,
            hospitalizedNum: hospitalizedNum,
            deptName: deptName,
            parentDeptId: parentDeptId,
            deptId: deptId,
            measurePeriodName: measurePeriodName,
            adviceName: adviceName,
            taskNumber: taskNumber,
            birth: birth,
            age: age,
            cgmSn: cgmSn,
            cgmStartTime: cgmStartTime,
            cgmStudyStatus: cgmStudyStatus,
            cgmDataOffset: cgmDataOffset,
            cgmStatus: cgmStatus,
            sex: sex,
            idCard: idCard,
            identificationCode: identificationCode,
            diabetesType: diabetesType,
            hospitalId: hospitalId,
            hospitalName: hospitalName,
            sensorType: sensorType,
            aiUserId: aiUserId,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int patientId,
            required String patientName,
            Value<String?> mobile = const Value.absent(),
            Value<String?> bedNum = const Value.absent(),
            Value<int?> doctorId = const Value.absent(),
            Value<String?> doctorName = const Value.absent(),
            Value<double?> meatureValue = const Value.absent(),
            Value<int?> bloodGlucoseType = const Value.absent(),
            Value<String?> measureTime = const Value.absent(),
            Value<String?> measurePeriod = const Value.absent(),
            Value<String?> wristbandCode = const Value.absent(),
            Value<String?> hospitalizedNum = const Value.absent(),
            Value<String?> deptName = const Value.absent(),
            Value<int?> parentDeptId = const Value.absent(),
            Value<String?> deptId = const Value.absent(),
            Value<String?> measurePeriodName = const Value.absent(),
            Value<String?> adviceName = const Value.absent(),
            Value<int?> taskNumber = const Value.absent(),
            Value<String?> birth = const Value.absent(),
            Value<int?> age = const Value.absent(),
            required String cgmSn,
            required String cgmStartTime,
            required int cgmStudyStatus,
            required int cgmDataOffset,
            Value<int?> cgmStatus = const Value.absent(),
            Value<String?> sex = const Value.absent(),
            Value<String?> idCard = const Value.absent(),
            Value<String?> identificationCode = const Value.absent(),
            Value<String?> diabetesType = const Value.absent(),
            Value<String?> hospitalId = const Value.absent(),
            Value<String?> hospitalName = const Value.absent(),
            Value<int?> sensorType = const Value.absent(),
            Value<String?> aiUserId = const Value.absent(),
          }) =>
              HSPatientModelCompanion.insert(
            id: id,
            patientId: patientId,
            patientName: patientName,
            mobile: mobile,
            bedNum: bedNum,
            doctorId: doctorId,
            doctorName: doctorName,
            meatureValue: meatureValue,
            bloodGlucoseType: bloodGlucoseType,
            measureTime: measureTime,
            measurePeriod: measurePeriod,
            wristbandCode: wristbandCode,
            hospitalizedNum: hospitalizedNum,
            deptName: deptName,
            parentDeptId: parentDeptId,
            deptId: deptId,
            measurePeriodName: measurePeriodName,
            adviceName: adviceName,
            taskNumber: taskNumber,
            birth: birth,
            age: age,
            cgmSn: cgmSn,
            cgmStartTime: cgmStartTime,
            cgmStudyStatus: cgmStudyStatus,
            cgmDataOffset: cgmDataOffset,
            cgmStatus: cgmStatus,
            sex: sex,
            idCard: idCard,
            identificationCode: identificationCode,
            diabetesType: diabetesType,
            hospitalId: hospitalId,
            hospitalName: hospitalName,
            sensorType: sensorType,
            aiUserId: aiUserId,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$HSPatientModelTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $HSPatientModelTable,
    HSPatientModelData,
    $$HSPatientModelTableFilterComposer,
    $$HSPatientModelTableOrderingComposer,
    $$HSPatientModelTableAnnotationComposer,
    $$HSPatientModelTableCreateCompanionBuilder,
    $$HSPatientModelTableUpdateCompanionBuilder,
    (
      HSPatientModelData,
      BaseReferences<_$DataBaseManage, $HSPatientModelTable, HSPatientModelData>
    ),
    HSPatientModelData,
    PrefetchHooks Function()>;
typedef $$DeviceTableCreateCompanionBuilder = DeviceCompanion Function({
  Value<int?> id,
  required String categoryType,
  required String categoryName,
  required String equipmentType,
  required String equipmentName,
  required String manufacturer,
  required String communicationMethod,
});
typedef $$DeviceTableUpdateCompanionBuilder = DeviceCompanion Function({
  Value<int?> id,
  Value<String> categoryType,
  Value<String> categoryName,
  Value<String> equipmentType,
  Value<String> equipmentName,
  Value<String> manufacturer,
  Value<String> communicationMethod,
});

class $$DeviceTableFilterComposer
    extends Composer<_$DataBaseManage, $DeviceTable> {
  $$DeviceTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get categoryType => $composableBuilder(
      column: $table.categoryType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get categoryName => $composableBuilder(
      column: $table.categoryName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get equipmentName => $composableBuilder(
      column: $table.equipmentName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get manufacturer => $composableBuilder(
      column: $table.manufacturer, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get communicationMethod => $composableBuilder(
      column: $table.communicationMethod,
      builder: (column) => ColumnFilters(column));
}

class $$DeviceTableOrderingComposer
    extends Composer<_$DataBaseManage, $DeviceTable> {
  $$DeviceTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get categoryType => $composableBuilder(
      column: $table.categoryType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get categoryName => $composableBuilder(
      column: $table.categoryName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get equipmentName => $composableBuilder(
      column: $table.equipmentName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get manufacturer => $composableBuilder(
      column: $table.manufacturer,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get communicationMethod => $composableBuilder(
      column: $table.communicationMethod,
      builder: (column) => ColumnOrderings(column));
}

class $$DeviceTableAnnotationComposer
    extends Composer<_$DataBaseManage, $DeviceTable> {
  $$DeviceTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get categoryType => $composableBuilder(
      column: $table.categoryType, builder: (column) => column);

  GeneratedColumn<String> get categoryName => $composableBuilder(
      column: $table.categoryName, builder: (column) => column);

  GeneratedColumn<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => column);

  GeneratedColumn<String> get equipmentName => $composableBuilder(
      column: $table.equipmentName, builder: (column) => column);

  GeneratedColumn<String> get manufacturer => $composableBuilder(
      column: $table.manufacturer, builder: (column) => column);

  GeneratedColumn<String> get communicationMethod => $composableBuilder(
      column: $table.communicationMethod, builder: (column) => column);
}

class $$DeviceTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $DeviceTable,
    DeviceData,
    $$DeviceTableFilterComposer,
    $$DeviceTableOrderingComposer,
    $$DeviceTableAnnotationComposer,
    $$DeviceTableCreateCompanionBuilder,
    $$DeviceTableUpdateCompanionBuilder,
    (DeviceData, BaseReferences<_$DataBaseManage, $DeviceTable, DeviceData>),
    DeviceData,
    PrefetchHooks Function()> {
  $$DeviceTableTableManager(_$DataBaseManage db, $DeviceTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DeviceTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DeviceTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DeviceTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<String> categoryType = const Value.absent(),
            Value<String> categoryName = const Value.absent(),
            Value<String> equipmentType = const Value.absent(),
            Value<String> equipmentName = const Value.absent(),
            Value<String> manufacturer = const Value.absent(),
            Value<String> communicationMethod = const Value.absent(),
          }) =>
              DeviceCompanion(
            id: id,
            categoryType: categoryType,
            categoryName: categoryName,
            equipmentType: equipmentType,
            equipmentName: equipmentName,
            manufacturer: manufacturer,
            communicationMethod: communicationMethod,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            required String categoryType,
            required String categoryName,
            required String equipmentType,
            required String equipmentName,
            required String manufacturer,
            required String communicationMethod,
          }) =>
              DeviceCompanion.insert(
            id: id,
            categoryType: categoryType,
            categoryName: categoryName,
            equipmentType: equipmentType,
            equipmentName: equipmentName,
            manufacturer: manufacturer,
            communicationMethod: communicationMethod,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$DeviceTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $DeviceTable,
    DeviceData,
    $$DeviceTableFilterComposer,
    $$DeviceTableOrderingComposer,
    $$DeviceTableAnnotationComposer,
    $$DeviceTableCreateCompanionBuilder,
    $$DeviceTableUpdateCompanionBuilder,
    (DeviceData, BaseReferences<_$DataBaseManage, $DeviceTable, DeviceData>),
    DeviceData,
    PrefetchHooks Function()>;
typedef $$PumpStatusInfoTableCreateCompanionBuilder = PumpStatusInfoCompanion
    Function({
  Value<int?> id,
  required String pumpSN,
  Value<double?> pumpBattery,
  required String pumpTime,
  Value<double?> pumpRemainingDosage,
  Value<int?> pumpStatus,
  Value<double?> pumpTotalDosage,
});
typedef $$PumpStatusInfoTableUpdateCompanionBuilder = PumpStatusInfoCompanion
    Function({
  Value<int?> id,
  Value<String> pumpSN,
  Value<double?> pumpBattery,
  Value<String> pumpTime,
  Value<double?> pumpRemainingDosage,
  Value<int?> pumpStatus,
  Value<double?> pumpTotalDosage,
});

class $$PumpStatusInfoTableFilterComposer
    extends Composer<_$DataBaseManage, $PumpStatusInfoTable> {
  $$PumpStatusInfoTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get pumpSN => $composableBuilder(
      column: $table.pumpSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get pumpBattery => $composableBuilder(
      column: $table.pumpBattery, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get pumpTime => $composableBuilder(
      column: $table.pumpTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get pumpRemainingDosage => $composableBuilder(
      column: $table.pumpRemainingDosage,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get pumpStatus => $composableBuilder(
      column: $table.pumpStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get pumpTotalDosage => $composableBuilder(
      column: $table.pumpTotalDosage,
      builder: (column) => ColumnFilters(column));
}

class $$PumpStatusInfoTableOrderingComposer
    extends Composer<_$DataBaseManage, $PumpStatusInfoTable> {
  $$PumpStatusInfoTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get pumpSN => $composableBuilder(
      column: $table.pumpSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get pumpBattery => $composableBuilder(
      column: $table.pumpBattery, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get pumpTime => $composableBuilder(
      column: $table.pumpTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get pumpRemainingDosage => $composableBuilder(
      column: $table.pumpRemainingDosage,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get pumpStatus => $composableBuilder(
      column: $table.pumpStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get pumpTotalDosage => $composableBuilder(
      column: $table.pumpTotalDosage,
      builder: (column) => ColumnOrderings(column));
}

class $$PumpStatusInfoTableAnnotationComposer
    extends Composer<_$DataBaseManage, $PumpStatusInfoTable> {
  $$PumpStatusInfoTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get pumpSN =>
      $composableBuilder(column: $table.pumpSN, builder: (column) => column);

  GeneratedColumn<double> get pumpBattery => $composableBuilder(
      column: $table.pumpBattery, builder: (column) => column);

  GeneratedColumn<String> get pumpTime =>
      $composableBuilder(column: $table.pumpTime, builder: (column) => column);

  GeneratedColumn<double> get pumpRemainingDosage => $composableBuilder(
      column: $table.pumpRemainingDosage, builder: (column) => column);

  GeneratedColumn<int> get pumpStatus => $composableBuilder(
      column: $table.pumpStatus, builder: (column) => column);

  GeneratedColumn<double> get pumpTotalDosage => $composableBuilder(
      column: $table.pumpTotalDosage, builder: (column) => column);
}

class $$PumpStatusInfoTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $PumpStatusInfoTable,
    PumpStatusInfoData,
    $$PumpStatusInfoTableFilterComposer,
    $$PumpStatusInfoTableOrderingComposer,
    $$PumpStatusInfoTableAnnotationComposer,
    $$PumpStatusInfoTableCreateCompanionBuilder,
    $$PumpStatusInfoTableUpdateCompanionBuilder,
    (
      PumpStatusInfoData,
      BaseReferences<_$DataBaseManage, $PumpStatusInfoTable, PumpStatusInfoData>
    ),
    PumpStatusInfoData,
    PrefetchHooks Function()> {
  $$PumpStatusInfoTableTableManager(
      _$DataBaseManage db, $PumpStatusInfoTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PumpStatusInfoTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PumpStatusInfoTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PumpStatusInfoTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<String> pumpSN = const Value.absent(),
            Value<double?> pumpBattery = const Value.absent(),
            Value<String> pumpTime = const Value.absent(),
            Value<double?> pumpRemainingDosage = const Value.absent(),
            Value<int?> pumpStatus = const Value.absent(),
            Value<double?> pumpTotalDosage = const Value.absent(),
          }) =>
              PumpStatusInfoCompanion(
            id: id,
            pumpSN: pumpSN,
            pumpBattery: pumpBattery,
            pumpTime: pumpTime,
            pumpRemainingDosage: pumpRemainingDosage,
            pumpStatus: pumpStatus,
            pumpTotalDosage: pumpTotalDosage,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            required String pumpSN,
            Value<double?> pumpBattery = const Value.absent(),
            required String pumpTime,
            Value<double?> pumpRemainingDosage = const Value.absent(),
            Value<int?> pumpStatus = const Value.absent(),
            Value<double?> pumpTotalDosage = const Value.absent(),
          }) =>
              PumpStatusInfoCompanion.insert(
            id: id,
            pumpSN: pumpSN,
            pumpBattery: pumpBattery,
            pumpTime: pumpTime,
            pumpRemainingDosage: pumpRemainingDosage,
            pumpStatus: pumpStatus,
            pumpTotalDosage: pumpTotalDosage,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PumpStatusInfoTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $PumpStatusInfoTable,
    PumpStatusInfoData,
    $$PumpStatusInfoTableFilterComposer,
    $$PumpStatusInfoTableOrderingComposer,
    $$PumpStatusInfoTableAnnotationComposer,
    $$PumpStatusInfoTableCreateCompanionBuilder,
    $$PumpStatusInfoTableUpdateCompanionBuilder,
    (
      PumpStatusInfoData,
      BaseReferences<_$DataBaseManage, $PumpStatusInfoTable, PumpStatusInfoData>
    ),
    PumpStatusInfoData,
    PrefetchHooks Function()>;
typedef $$BindDeviceTableCreateCompanionBuilder = BindDeviceCompanion Function({
  Value<int> id,
  required int patientId,
  required String deviceSN,
  required String categoryName,
  required String categoryType,
  required String equipmentName,
  required String manufacturer,
  required String equipmentType,
  required String bindTime,
  required int communicationMethod,
  Value<String> status,
  Value<String?> unBindTime,
  Value<String?> deviceName,
  Value<String?> deviceMac,
  Value<bool> needUpload,
});
typedef $$BindDeviceTableUpdateCompanionBuilder = BindDeviceCompanion Function({
  Value<int> id,
  Value<int> patientId,
  Value<String> deviceSN,
  Value<String> categoryName,
  Value<String> categoryType,
  Value<String> equipmentName,
  Value<String> manufacturer,
  Value<String> equipmentType,
  Value<String> bindTime,
  Value<int> communicationMethod,
  Value<String> status,
  Value<String?> unBindTime,
  Value<String?> deviceName,
  Value<String?> deviceMac,
  Value<bool> needUpload,
});

class $$BindDeviceTableFilterComposer
    extends Composer<_$DataBaseManage, $BindDeviceTable> {
  $$BindDeviceTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceSN => $composableBuilder(
      column: $table.deviceSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get categoryName => $composableBuilder(
      column: $table.categoryName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get categoryType => $composableBuilder(
      column: $table.categoryType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get equipmentName => $composableBuilder(
      column: $table.equipmentName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get manufacturer => $composableBuilder(
      column: $table.manufacturer, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get bindTime => $composableBuilder(
      column: $table.bindTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get communicationMethod => $composableBuilder(
      column: $table.communicationMethod,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get unBindTime => $composableBuilder(
      column: $table.unBindTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceName => $composableBuilder(
      column: $table.deviceName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceMac => $composableBuilder(
      column: $table.deviceMac, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnFilters(column));
}

class $$BindDeviceTableOrderingComposer
    extends Composer<_$DataBaseManage, $BindDeviceTable> {
  $$BindDeviceTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceSN => $composableBuilder(
      column: $table.deviceSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get categoryName => $composableBuilder(
      column: $table.categoryName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get categoryType => $composableBuilder(
      column: $table.categoryType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get equipmentName => $composableBuilder(
      column: $table.equipmentName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get manufacturer => $composableBuilder(
      column: $table.manufacturer,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get bindTime => $composableBuilder(
      column: $table.bindTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get communicationMethod => $composableBuilder(
      column: $table.communicationMethod,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get unBindTime => $composableBuilder(
      column: $table.unBindTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceName => $composableBuilder(
      column: $table.deviceName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceMac => $composableBuilder(
      column: $table.deviceMac, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnOrderings(column));
}

class $$BindDeviceTableAnnotationComposer
    extends Composer<_$DataBaseManage, $BindDeviceTable> {
  $$BindDeviceTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get patientId =>
      $composableBuilder(column: $table.patientId, builder: (column) => column);

  GeneratedColumn<String> get deviceSN =>
      $composableBuilder(column: $table.deviceSN, builder: (column) => column);

  GeneratedColumn<String> get categoryName => $composableBuilder(
      column: $table.categoryName, builder: (column) => column);

  GeneratedColumn<String> get categoryType => $composableBuilder(
      column: $table.categoryType, builder: (column) => column);

  GeneratedColumn<String> get equipmentName => $composableBuilder(
      column: $table.equipmentName, builder: (column) => column);

  GeneratedColumn<String> get manufacturer => $composableBuilder(
      column: $table.manufacturer, builder: (column) => column);

  GeneratedColumn<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => column);

  GeneratedColumn<String> get bindTime =>
      $composableBuilder(column: $table.bindTime, builder: (column) => column);

  GeneratedColumn<int> get communicationMethod => $composableBuilder(
      column: $table.communicationMethod, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get unBindTime => $composableBuilder(
      column: $table.unBindTime, builder: (column) => column);

  GeneratedColumn<String> get deviceName => $composableBuilder(
      column: $table.deviceName, builder: (column) => column);

  GeneratedColumn<String> get deviceMac =>
      $composableBuilder(column: $table.deviceMac, builder: (column) => column);

  GeneratedColumn<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => column);
}

class $$BindDeviceTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $BindDeviceTable,
    BindDeviceData,
    $$BindDeviceTableFilterComposer,
    $$BindDeviceTableOrderingComposer,
    $$BindDeviceTableAnnotationComposer,
    $$BindDeviceTableCreateCompanionBuilder,
    $$BindDeviceTableUpdateCompanionBuilder,
    (
      BindDeviceData,
      BaseReferences<_$DataBaseManage, $BindDeviceTable, BindDeviceData>
    ),
    BindDeviceData,
    PrefetchHooks Function()> {
  $$BindDeviceTableTableManager(_$DataBaseManage db, $BindDeviceTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BindDeviceTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BindDeviceTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BindDeviceTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> patientId = const Value.absent(),
            Value<String> deviceSN = const Value.absent(),
            Value<String> categoryName = const Value.absent(),
            Value<String> categoryType = const Value.absent(),
            Value<String> equipmentName = const Value.absent(),
            Value<String> manufacturer = const Value.absent(),
            Value<String> equipmentType = const Value.absent(),
            Value<String> bindTime = const Value.absent(),
            Value<int> communicationMethod = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> unBindTime = const Value.absent(),
            Value<String?> deviceName = const Value.absent(),
            Value<String?> deviceMac = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              BindDeviceCompanion(
            id: id,
            patientId: patientId,
            deviceSN: deviceSN,
            categoryName: categoryName,
            categoryType: categoryType,
            equipmentName: equipmentName,
            manufacturer: manufacturer,
            equipmentType: equipmentType,
            bindTime: bindTime,
            communicationMethod: communicationMethod,
            status: status,
            unBindTime: unBindTime,
            deviceName: deviceName,
            deviceMac: deviceMac,
            needUpload: needUpload,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int patientId,
            required String deviceSN,
            required String categoryName,
            required String categoryType,
            required String equipmentName,
            required String manufacturer,
            required String equipmentType,
            required String bindTime,
            required int communicationMethod,
            Value<String> status = const Value.absent(),
            Value<String?> unBindTime = const Value.absent(),
            Value<String?> deviceName = const Value.absent(),
            Value<String?> deviceMac = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              BindDeviceCompanion.insert(
            id: id,
            patientId: patientId,
            deviceSN: deviceSN,
            categoryName: categoryName,
            categoryType: categoryType,
            equipmentName: equipmentName,
            manufacturer: manufacturer,
            equipmentType: equipmentType,
            bindTime: bindTime,
            communicationMethod: communicationMethod,
            status: status,
            unBindTime: unBindTime,
            deviceName: deviceName,
            deviceMac: deviceMac,
            needUpload: needUpload,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$BindDeviceTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $BindDeviceTable,
    BindDeviceData,
    $$BindDeviceTableFilterComposer,
    $$BindDeviceTableOrderingComposer,
    $$BindDeviceTableAnnotationComposer,
    $$BindDeviceTableCreateCompanionBuilder,
    $$BindDeviceTableUpdateCompanionBuilder,
    (
      BindDeviceData,
      BaseReferences<_$DataBaseManage, $BindDeviceTable, BindDeviceData>
    ),
    BindDeviceData,
    PrefetchHooks Function()>;
typedef $$PumpBasalRecordsTableCreateCompanionBuilder
    = PumpBasalRecordsCompanion Function({
  Value<int?> id,
  required String pumpSN,
  required String startTime,
  required String endTime,
  Value<double?> baseRate,
  Value<int> basalType,
  Value<String> recordIndex,
  Value<bool> needUpload,
});
typedef $$PumpBasalRecordsTableUpdateCompanionBuilder
    = PumpBasalRecordsCompanion Function({
  Value<int?> id,
  Value<String> pumpSN,
  Value<String> startTime,
  Value<String> endTime,
  Value<double?> baseRate,
  Value<int> basalType,
  Value<String> recordIndex,
  Value<bool> needUpload,
});

class $$PumpBasalRecordsTableFilterComposer
    extends Composer<_$DataBaseManage, $PumpBasalRecordsTable> {
  $$PumpBasalRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get pumpSN => $composableBuilder(
      column: $table.pumpSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get baseRate => $composableBuilder(
      column: $table.baseRate, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get basalType => $composableBuilder(
      column: $table.basalType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recordIndex => $composableBuilder(
      column: $table.recordIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnFilters(column));
}

class $$PumpBasalRecordsTableOrderingComposer
    extends Composer<_$DataBaseManage, $PumpBasalRecordsTable> {
  $$PumpBasalRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get pumpSN => $composableBuilder(
      column: $table.pumpSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get baseRate => $composableBuilder(
      column: $table.baseRate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get basalType => $composableBuilder(
      column: $table.basalType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recordIndex => $composableBuilder(
      column: $table.recordIndex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnOrderings(column));
}

class $$PumpBasalRecordsTableAnnotationComposer
    extends Composer<_$DataBaseManage, $PumpBasalRecordsTable> {
  $$PumpBasalRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get pumpSN =>
      $composableBuilder(column: $table.pumpSN, builder: (column) => column);

  GeneratedColumn<String> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<String> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<double> get baseRate =>
      $composableBuilder(column: $table.baseRate, builder: (column) => column);

  GeneratedColumn<int> get basalType =>
      $composableBuilder(column: $table.basalType, builder: (column) => column);

  GeneratedColumn<String> get recordIndex => $composableBuilder(
      column: $table.recordIndex, builder: (column) => column);

  GeneratedColumn<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => column);
}

class $$PumpBasalRecordsTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $PumpBasalRecordsTable,
    PumpBasalRecord,
    $$PumpBasalRecordsTableFilterComposer,
    $$PumpBasalRecordsTableOrderingComposer,
    $$PumpBasalRecordsTableAnnotationComposer,
    $$PumpBasalRecordsTableCreateCompanionBuilder,
    $$PumpBasalRecordsTableUpdateCompanionBuilder,
    (
      PumpBasalRecord,
      BaseReferences<_$DataBaseManage, $PumpBasalRecordsTable, PumpBasalRecord>
    ),
    PumpBasalRecord,
    PrefetchHooks Function()> {
  $$PumpBasalRecordsTableTableManager(
      _$DataBaseManage db, $PumpBasalRecordsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PumpBasalRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PumpBasalRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PumpBasalRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<String> pumpSN = const Value.absent(),
            Value<String> startTime = const Value.absent(),
            Value<String> endTime = const Value.absent(),
            Value<double?> baseRate = const Value.absent(),
            Value<int> basalType = const Value.absent(),
            Value<String> recordIndex = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              PumpBasalRecordsCompanion(
            id: id,
            pumpSN: pumpSN,
            startTime: startTime,
            endTime: endTime,
            baseRate: baseRate,
            basalType: basalType,
            recordIndex: recordIndex,
            needUpload: needUpload,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            required String pumpSN,
            required String startTime,
            required String endTime,
            Value<double?> baseRate = const Value.absent(),
            Value<int> basalType = const Value.absent(),
            Value<String> recordIndex = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              PumpBasalRecordsCompanion.insert(
            id: id,
            pumpSN: pumpSN,
            startTime: startTime,
            endTime: endTime,
            baseRate: baseRate,
            basalType: basalType,
            recordIndex: recordIndex,
            needUpload: needUpload,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PumpBasalRecordsTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $PumpBasalRecordsTable,
    PumpBasalRecord,
    $$PumpBasalRecordsTableFilterComposer,
    $$PumpBasalRecordsTableOrderingComposer,
    $$PumpBasalRecordsTableAnnotationComposer,
    $$PumpBasalRecordsTableCreateCompanionBuilder,
    $$PumpBasalRecordsTableUpdateCompanionBuilder,
    (
      PumpBasalRecord,
      BaseReferences<_$DataBaseManage, $PumpBasalRecordsTable, PumpBasalRecord>
    ),
    PumpBasalRecord,
    PrefetchHooks Function()>;
typedef $$PumpBolusRecordsTableCreateCompanionBuilder
    = PumpBolusRecordsCompanion Function({
  Value<int?> id,
  required String pumpSN,
  required String measureTime,
  Value<double?> dose,
  Value<String?> measureEndTime,
  Value<double?> targetDosage,
  Value<int> bolusType,
  Value<String> recordIndex,
  Value<bool> needUpload,
});
typedef $$PumpBolusRecordsTableUpdateCompanionBuilder
    = PumpBolusRecordsCompanion Function({
  Value<int?> id,
  Value<String> pumpSN,
  Value<String> measureTime,
  Value<double?> dose,
  Value<String?> measureEndTime,
  Value<double?> targetDosage,
  Value<int> bolusType,
  Value<String> recordIndex,
  Value<bool> needUpload,
});

class $$PumpBolusRecordsTableFilterComposer
    extends Composer<_$DataBaseManage, $PumpBolusRecordsTable> {
  $$PumpBolusRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get pumpSN => $composableBuilder(
      column: $table.pumpSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get dose => $composableBuilder(
      column: $table.dose, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measureEndTime => $composableBuilder(
      column: $table.measureEndTime,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get targetDosage => $composableBuilder(
      column: $table.targetDosage, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get bolusType => $composableBuilder(
      column: $table.bolusType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recordIndex => $composableBuilder(
      column: $table.recordIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnFilters(column));
}

class $$PumpBolusRecordsTableOrderingComposer
    extends Composer<_$DataBaseManage, $PumpBolusRecordsTable> {
  $$PumpBolusRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get pumpSN => $composableBuilder(
      column: $table.pumpSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get dose => $composableBuilder(
      column: $table.dose, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measureEndTime => $composableBuilder(
      column: $table.measureEndTime,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get targetDosage => $composableBuilder(
      column: $table.targetDosage,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get bolusType => $composableBuilder(
      column: $table.bolusType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recordIndex => $composableBuilder(
      column: $table.recordIndex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnOrderings(column));
}

class $$PumpBolusRecordsTableAnnotationComposer
    extends Composer<_$DataBaseManage, $PumpBolusRecordsTable> {
  $$PumpBolusRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get pumpSN =>
      $composableBuilder(column: $table.pumpSN, builder: (column) => column);

  GeneratedColumn<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => column);

  GeneratedColumn<double> get dose =>
      $composableBuilder(column: $table.dose, builder: (column) => column);

  GeneratedColumn<String> get measureEndTime => $composableBuilder(
      column: $table.measureEndTime, builder: (column) => column);

  GeneratedColumn<double> get targetDosage => $composableBuilder(
      column: $table.targetDosage, builder: (column) => column);

  GeneratedColumn<int> get bolusType =>
      $composableBuilder(column: $table.bolusType, builder: (column) => column);

  GeneratedColumn<String> get recordIndex => $composableBuilder(
      column: $table.recordIndex, builder: (column) => column);

  GeneratedColumn<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => column);
}

class $$PumpBolusRecordsTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $PumpBolusRecordsTable,
    PumpBolusRecord,
    $$PumpBolusRecordsTableFilterComposer,
    $$PumpBolusRecordsTableOrderingComposer,
    $$PumpBolusRecordsTableAnnotationComposer,
    $$PumpBolusRecordsTableCreateCompanionBuilder,
    $$PumpBolusRecordsTableUpdateCompanionBuilder,
    (
      PumpBolusRecord,
      BaseReferences<_$DataBaseManage, $PumpBolusRecordsTable, PumpBolusRecord>
    ),
    PumpBolusRecord,
    PrefetchHooks Function()> {
  $$PumpBolusRecordsTableTableManager(
      _$DataBaseManage db, $PumpBolusRecordsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PumpBolusRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PumpBolusRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PumpBolusRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<String> pumpSN = const Value.absent(),
            Value<String> measureTime = const Value.absent(),
            Value<double?> dose = const Value.absent(),
            Value<String?> measureEndTime = const Value.absent(),
            Value<double?> targetDosage = const Value.absent(),
            Value<int> bolusType = const Value.absent(),
            Value<String> recordIndex = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              PumpBolusRecordsCompanion(
            id: id,
            pumpSN: pumpSN,
            measureTime: measureTime,
            dose: dose,
            measureEndTime: measureEndTime,
            targetDosage: targetDosage,
            bolusType: bolusType,
            recordIndex: recordIndex,
            needUpload: needUpload,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            required String pumpSN,
            required String measureTime,
            Value<double?> dose = const Value.absent(),
            Value<String?> measureEndTime = const Value.absent(),
            Value<double?> targetDosage = const Value.absent(),
            Value<int> bolusType = const Value.absent(),
            Value<String> recordIndex = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              PumpBolusRecordsCompanion.insert(
            id: id,
            pumpSN: pumpSN,
            measureTime: measureTime,
            dose: dose,
            measureEndTime: measureEndTime,
            targetDosage: targetDosage,
            bolusType: bolusType,
            recordIndex: recordIndex,
            needUpload: needUpload,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PumpBolusRecordsTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $PumpBolusRecordsTable,
    PumpBolusRecord,
    $$PumpBolusRecordsTableFilterComposer,
    $$PumpBolusRecordsTableOrderingComposer,
    $$PumpBolusRecordsTableAnnotationComposer,
    $$PumpBolusRecordsTableCreateCompanionBuilder,
    $$PumpBolusRecordsTableUpdateCompanionBuilder,
    (
      PumpBolusRecord,
      BaseReferences<_$DataBaseManage, $PumpBolusRecordsTable, PumpBolusRecord>
    ),
    PumpBolusRecord,
    PrefetchHooks Function()>;
typedef $$PumpAlertTableCreateCompanionBuilder = PumpAlertCompanion Function({
  Value<int?> id,
  required String pumpSN,
  required String alertTime,
  required int alertType,
  Value<int> alarmStatus,
  Value<bool> needUpload,
});
typedef $$PumpAlertTableUpdateCompanionBuilder = PumpAlertCompanion Function({
  Value<int?> id,
  Value<String> pumpSN,
  Value<String> alertTime,
  Value<int> alertType,
  Value<int> alarmStatus,
  Value<bool> needUpload,
});

class $$PumpAlertTableFilterComposer
    extends Composer<_$DataBaseManage, $PumpAlertTable> {
  $$PumpAlertTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get pumpSN => $composableBuilder(
      column: $table.pumpSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get alertTime => $composableBuilder(
      column: $table.alertTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get alertType => $composableBuilder(
      column: $table.alertType, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get alarmStatus => $composableBuilder(
      column: $table.alarmStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnFilters(column));
}

class $$PumpAlertTableOrderingComposer
    extends Composer<_$DataBaseManage, $PumpAlertTable> {
  $$PumpAlertTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get pumpSN => $composableBuilder(
      column: $table.pumpSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get alertTime => $composableBuilder(
      column: $table.alertTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get alertType => $composableBuilder(
      column: $table.alertType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get alarmStatus => $composableBuilder(
      column: $table.alarmStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnOrderings(column));
}

class $$PumpAlertTableAnnotationComposer
    extends Composer<_$DataBaseManage, $PumpAlertTable> {
  $$PumpAlertTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get pumpSN =>
      $composableBuilder(column: $table.pumpSN, builder: (column) => column);

  GeneratedColumn<String> get alertTime =>
      $composableBuilder(column: $table.alertTime, builder: (column) => column);

  GeneratedColumn<int> get alertType =>
      $composableBuilder(column: $table.alertType, builder: (column) => column);

  GeneratedColumn<int> get alarmStatus => $composableBuilder(
      column: $table.alarmStatus, builder: (column) => column);

  GeneratedColumn<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => column);
}

class $$PumpAlertTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $PumpAlertTable,
    PumpAlertData,
    $$PumpAlertTableFilterComposer,
    $$PumpAlertTableOrderingComposer,
    $$PumpAlertTableAnnotationComposer,
    $$PumpAlertTableCreateCompanionBuilder,
    $$PumpAlertTableUpdateCompanionBuilder,
    (
      PumpAlertData,
      BaseReferences<_$DataBaseManage, $PumpAlertTable, PumpAlertData>
    ),
    PumpAlertData,
    PrefetchHooks Function()> {
  $$PumpAlertTableTableManager(_$DataBaseManage db, $PumpAlertTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PumpAlertTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PumpAlertTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PumpAlertTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<String> pumpSN = const Value.absent(),
            Value<String> alertTime = const Value.absent(),
            Value<int> alertType = const Value.absent(),
            Value<int> alarmStatus = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              PumpAlertCompanion(
            id: id,
            pumpSN: pumpSN,
            alertTime: alertTime,
            alertType: alertType,
            alarmStatus: alarmStatus,
            needUpload: needUpload,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            required String pumpSN,
            required String alertTime,
            required int alertType,
            Value<int> alarmStatus = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              PumpAlertCompanion.insert(
            id: id,
            pumpSN: pumpSN,
            alertTime: alertTime,
            alertType: alertType,
            alarmStatus: alarmStatus,
            needUpload: needUpload,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PumpAlertTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $PumpAlertTable,
    PumpAlertData,
    $$PumpAlertTableFilterComposer,
    $$PumpAlertTableOrderingComposer,
    $$PumpAlertTableAnnotationComposer,
    $$PumpAlertTableCreateCompanionBuilder,
    $$PumpAlertTableUpdateCompanionBuilder,
    (
      PumpAlertData,
      BaseReferences<_$DataBaseManage, $PumpAlertTable, PumpAlertData>
    ),
    PumpAlertData,
    PrefetchHooks Function()>;
typedef $$KetoneRecordTableCreateCompanionBuilder = KetoneRecordCompanion
    Function({
  Value<int?> id,
  Value<int?> index,
  required String measureTime,
  Value<double?> value,
  Value<String?> deviceSN,
  Value<int?> patientId,
  required int dataSource,
  Value<String?> equipmentType,
  Value<bool> needUpload,
});
typedef $$KetoneRecordTableUpdateCompanionBuilder = KetoneRecordCompanion
    Function({
  Value<int?> id,
  Value<int?> index,
  Value<String> measureTime,
  Value<double?> value,
  Value<String?> deviceSN,
  Value<int?> patientId,
  Value<int> dataSource,
  Value<String?> equipmentType,
  Value<bool> needUpload,
});

class $$KetoneRecordTableFilterComposer
    extends Composer<_$DataBaseManage, $KetoneRecordTable> {
  $$KetoneRecordTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceSN => $composableBuilder(
      column: $table.deviceSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnFilters(column));
}

class $$KetoneRecordTableOrderingComposer
    extends Composer<_$DataBaseManage, $KetoneRecordTable> {
  $$KetoneRecordTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceSN => $composableBuilder(
      column: $table.deviceSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnOrderings(column));
}

class $$KetoneRecordTableAnnotationComposer
    extends Composer<_$DataBaseManage, $KetoneRecordTable> {
  $$KetoneRecordTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get index =>
      $composableBuilder(column: $table.index, builder: (column) => column);

  GeneratedColumn<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => column);

  GeneratedColumn<double> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<String> get deviceSN =>
      $composableBuilder(column: $table.deviceSN, builder: (column) => column);

  GeneratedColumn<int> get patientId =>
      $composableBuilder(column: $table.patientId, builder: (column) => column);

  GeneratedColumn<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => column);

  GeneratedColumn<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => column);

  GeneratedColumn<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => column);
}

class $$KetoneRecordTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $KetoneRecordTable,
    KetoneRecordData,
    $$KetoneRecordTableFilterComposer,
    $$KetoneRecordTableOrderingComposer,
    $$KetoneRecordTableAnnotationComposer,
    $$KetoneRecordTableCreateCompanionBuilder,
    $$KetoneRecordTableUpdateCompanionBuilder,
    (
      KetoneRecordData,
      BaseReferences<_$DataBaseManage, $KetoneRecordTable, KetoneRecordData>
    ),
    KetoneRecordData,
    PrefetchHooks Function()> {
  $$KetoneRecordTableTableManager(_$DataBaseManage db, $KetoneRecordTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KetoneRecordTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KetoneRecordTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KetoneRecordTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<int?> index = const Value.absent(),
            Value<String> measureTime = const Value.absent(),
            Value<double?> value = const Value.absent(),
            Value<String?> deviceSN = const Value.absent(),
            Value<int?> patientId = const Value.absent(),
            Value<int> dataSource = const Value.absent(),
            Value<String?> equipmentType = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              KetoneRecordCompanion(
            id: id,
            index: index,
            measureTime: measureTime,
            value: value,
            deviceSN: deviceSN,
            patientId: patientId,
            dataSource: dataSource,
            equipmentType: equipmentType,
            needUpload: needUpload,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<int?> index = const Value.absent(),
            required String measureTime,
            Value<double?> value = const Value.absent(),
            Value<String?> deviceSN = const Value.absent(),
            Value<int?> patientId = const Value.absent(),
            required int dataSource,
            Value<String?> equipmentType = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              KetoneRecordCompanion.insert(
            id: id,
            index: index,
            measureTime: measureTime,
            value: value,
            deviceSN: deviceSN,
            patientId: patientId,
            dataSource: dataSource,
            equipmentType: equipmentType,
            needUpload: needUpload,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$KetoneRecordTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $KetoneRecordTable,
    KetoneRecordData,
    $$KetoneRecordTableFilterComposer,
    $$KetoneRecordTableOrderingComposer,
    $$KetoneRecordTableAnnotationComposer,
    $$KetoneRecordTableCreateCompanionBuilder,
    $$KetoneRecordTableUpdateCompanionBuilder,
    (
      KetoneRecordData,
      BaseReferences<_$DataBaseManage, $KetoneRecordTable, KetoneRecordData>
    ),
    KetoneRecordData,
    PrefetchHooks Function()>;
typedef $$BloodLipidRecordTableCreateCompanionBuilder
    = BloodLipidRecordCompanion Function({
  Value<int?> id,
  Value<int?> index,
  required String measureTime,
  Value<double?> mTc,
  Value<double?> mTg,
  Value<double?> mHdlC,
  Value<double?> mLdlC,
  Value<double?> mTcHdlC,
  Value<double?> mTemperature,
  Value<String?> deviceSN,
  Value<int?> patientId,
  Value<bool> isQc,
  required int dataSource,
  Value<String?> equipmentType,
  Value<bool> needUpload,
});
typedef $$BloodLipidRecordTableUpdateCompanionBuilder
    = BloodLipidRecordCompanion Function({
  Value<int?> id,
  Value<int?> index,
  Value<String> measureTime,
  Value<double?> mTc,
  Value<double?> mTg,
  Value<double?> mHdlC,
  Value<double?> mLdlC,
  Value<double?> mTcHdlC,
  Value<double?> mTemperature,
  Value<String?> deviceSN,
  Value<int?> patientId,
  Value<bool> isQc,
  Value<int> dataSource,
  Value<String?> equipmentType,
  Value<bool> needUpload,
});

class $$BloodLipidRecordTableFilterComposer
    extends Composer<_$DataBaseManage, $BloodLipidRecordTable> {
  $$BloodLipidRecordTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get mTc => $composableBuilder(
      column: $table.mTc, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get mTg => $composableBuilder(
      column: $table.mTg, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get mHdlC => $composableBuilder(
      column: $table.mHdlC, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get mLdlC => $composableBuilder(
      column: $table.mLdlC, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get mTcHdlC => $composableBuilder(
      column: $table.mTcHdlC, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get mTemperature => $composableBuilder(
      column: $table.mTemperature, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceSN => $composableBuilder(
      column: $table.deviceSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isQc => $composableBuilder(
      column: $table.isQc, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnFilters(column));
}

class $$BloodLipidRecordTableOrderingComposer
    extends Composer<_$DataBaseManage, $BloodLipidRecordTable> {
  $$BloodLipidRecordTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get mTc => $composableBuilder(
      column: $table.mTc, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get mTg => $composableBuilder(
      column: $table.mTg, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get mHdlC => $composableBuilder(
      column: $table.mHdlC, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get mLdlC => $composableBuilder(
      column: $table.mLdlC, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get mTcHdlC => $composableBuilder(
      column: $table.mTcHdlC, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get mTemperature => $composableBuilder(
      column: $table.mTemperature,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceSN => $composableBuilder(
      column: $table.deviceSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isQc => $composableBuilder(
      column: $table.isQc, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnOrderings(column));
}

class $$BloodLipidRecordTableAnnotationComposer
    extends Composer<_$DataBaseManage, $BloodLipidRecordTable> {
  $$BloodLipidRecordTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get index =>
      $composableBuilder(column: $table.index, builder: (column) => column);

  GeneratedColumn<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => column);

  GeneratedColumn<double> get mTc =>
      $composableBuilder(column: $table.mTc, builder: (column) => column);

  GeneratedColumn<double> get mTg =>
      $composableBuilder(column: $table.mTg, builder: (column) => column);

  GeneratedColumn<double> get mHdlC =>
      $composableBuilder(column: $table.mHdlC, builder: (column) => column);

  GeneratedColumn<double> get mLdlC =>
      $composableBuilder(column: $table.mLdlC, builder: (column) => column);

  GeneratedColumn<double> get mTcHdlC =>
      $composableBuilder(column: $table.mTcHdlC, builder: (column) => column);

  GeneratedColumn<double> get mTemperature => $composableBuilder(
      column: $table.mTemperature, builder: (column) => column);

  GeneratedColumn<String> get deviceSN =>
      $composableBuilder(column: $table.deviceSN, builder: (column) => column);

  GeneratedColumn<int> get patientId =>
      $composableBuilder(column: $table.patientId, builder: (column) => column);

  GeneratedColumn<bool> get isQc =>
      $composableBuilder(column: $table.isQc, builder: (column) => column);

  GeneratedColumn<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => column);

  GeneratedColumn<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => column);

  GeneratedColumn<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => column);
}

class $$BloodLipidRecordTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $BloodLipidRecordTable,
    BloodLipidRecordData,
    $$BloodLipidRecordTableFilterComposer,
    $$BloodLipidRecordTableOrderingComposer,
    $$BloodLipidRecordTableAnnotationComposer,
    $$BloodLipidRecordTableCreateCompanionBuilder,
    $$BloodLipidRecordTableUpdateCompanionBuilder,
    (
      BloodLipidRecordData,
      BaseReferences<_$DataBaseManage, $BloodLipidRecordTable,
          BloodLipidRecordData>
    ),
    BloodLipidRecordData,
    PrefetchHooks Function()> {
  $$BloodLipidRecordTableTableManager(
      _$DataBaseManage db, $BloodLipidRecordTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BloodLipidRecordTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BloodLipidRecordTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BloodLipidRecordTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<int?> index = const Value.absent(),
            Value<String> measureTime = const Value.absent(),
            Value<double?> mTc = const Value.absent(),
            Value<double?> mTg = const Value.absent(),
            Value<double?> mHdlC = const Value.absent(),
            Value<double?> mLdlC = const Value.absent(),
            Value<double?> mTcHdlC = const Value.absent(),
            Value<double?> mTemperature = const Value.absent(),
            Value<String?> deviceSN = const Value.absent(),
            Value<int?> patientId = const Value.absent(),
            Value<bool> isQc = const Value.absent(),
            Value<int> dataSource = const Value.absent(),
            Value<String?> equipmentType = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              BloodLipidRecordCompanion(
            id: id,
            index: index,
            measureTime: measureTime,
            mTc: mTc,
            mTg: mTg,
            mHdlC: mHdlC,
            mLdlC: mLdlC,
            mTcHdlC: mTcHdlC,
            mTemperature: mTemperature,
            deviceSN: deviceSN,
            patientId: patientId,
            isQc: isQc,
            dataSource: dataSource,
            equipmentType: equipmentType,
            needUpload: needUpload,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<int?> index = const Value.absent(),
            required String measureTime,
            Value<double?> mTc = const Value.absent(),
            Value<double?> mTg = const Value.absent(),
            Value<double?> mHdlC = const Value.absent(),
            Value<double?> mLdlC = const Value.absent(),
            Value<double?> mTcHdlC = const Value.absent(),
            Value<double?> mTemperature = const Value.absent(),
            Value<String?> deviceSN = const Value.absent(),
            Value<int?> patientId = const Value.absent(),
            Value<bool> isQc = const Value.absent(),
            required int dataSource,
            Value<String?> equipmentType = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              BloodLipidRecordCompanion.insert(
            id: id,
            index: index,
            measureTime: measureTime,
            mTc: mTc,
            mTg: mTg,
            mHdlC: mHdlC,
            mLdlC: mLdlC,
            mTcHdlC: mTcHdlC,
            mTemperature: mTemperature,
            deviceSN: deviceSN,
            patientId: patientId,
            isQc: isQc,
            dataSource: dataSource,
            equipmentType: equipmentType,
            needUpload: needUpload,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$BloodLipidRecordTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $BloodLipidRecordTable,
    BloodLipidRecordData,
    $$BloodLipidRecordTableFilterComposer,
    $$BloodLipidRecordTableOrderingComposer,
    $$BloodLipidRecordTableAnnotationComposer,
    $$BloodLipidRecordTableCreateCompanionBuilder,
    $$BloodLipidRecordTableUpdateCompanionBuilder,
    (
      BloodLipidRecordData,
      BaseReferences<_$DataBaseManage, $BloodLipidRecordTable,
          BloodLipidRecordData>
    ),
    BloodLipidRecordData,
    PrefetchHooks Function()>;
typedef $$UricAcidRecordTableCreateCompanionBuilder = UricAcidRecordCompanion
    Function({
  Value<int?> id,
  Value<int?> index,
  required String measureTime,
  Value<double?> value,
  Value<String?> deviceSN,
  Value<int?> patientId,
  Value<bool> isQc,
  required int dataSource,
  Value<String?> equipmentType,
  Value<bool> needUpload,
});
typedef $$UricAcidRecordTableUpdateCompanionBuilder = UricAcidRecordCompanion
    Function({
  Value<int?> id,
  Value<int?> index,
  Value<String> measureTime,
  Value<double?> value,
  Value<String?> deviceSN,
  Value<int?> patientId,
  Value<bool> isQc,
  Value<int> dataSource,
  Value<String?> equipmentType,
  Value<bool> needUpload,
});

class $$UricAcidRecordTableFilterComposer
    extends Composer<_$DataBaseManage, $UricAcidRecordTable> {
  $$UricAcidRecordTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceSN => $composableBuilder(
      column: $table.deviceSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isQc => $composableBuilder(
      column: $table.isQc, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnFilters(column));
}

class $$UricAcidRecordTableOrderingComposer
    extends Composer<_$DataBaseManage, $UricAcidRecordTable> {
  $$UricAcidRecordTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceSN => $composableBuilder(
      column: $table.deviceSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isQc => $composableBuilder(
      column: $table.isQc, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnOrderings(column));
}

class $$UricAcidRecordTableAnnotationComposer
    extends Composer<_$DataBaseManage, $UricAcidRecordTable> {
  $$UricAcidRecordTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get index =>
      $composableBuilder(column: $table.index, builder: (column) => column);

  GeneratedColumn<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => column);

  GeneratedColumn<double> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<String> get deviceSN =>
      $composableBuilder(column: $table.deviceSN, builder: (column) => column);

  GeneratedColumn<int> get patientId =>
      $composableBuilder(column: $table.patientId, builder: (column) => column);

  GeneratedColumn<bool> get isQc =>
      $composableBuilder(column: $table.isQc, builder: (column) => column);

  GeneratedColumn<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => column);

  GeneratedColumn<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => column);

  GeneratedColumn<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => column);
}

class $$UricAcidRecordTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $UricAcidRecordTable,
    UricAcidRecordData,
    $$UricAcidRecordTableFilterComposer,
    $$UricAcidRecordTableOrderingComposer,
    $$UricAcidRecordTableAnnotationComposer,
    $$UricAcidRecordTableCreateCompanionBuilder,
    $$UricAcidRecordTableUpdateCompanionBuilder,
    (
      UricAcidRecordData,
      BaseReferences<_$DataBaseManage, $UricAcidRecordTable, UricAcidRecordData>
    ),
    UricAcidRecordData,
    PrefetchHooks Function()> {
  $$UricAcidRecordTableTableManager(
      _$DataBaseManage db, $UricAcidRecordTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UricAcidRecordTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UricAcidRecordTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UricAcidRecordTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<int?> index = const Value.absent(),
            Value<String> measureTime = const Value.absent(),
            Value<double?> value = const Value.absent(),
            Value<String?> deviceSN = const Value.absent(),
            Value<int?> patientId = const Value.absent(),
            Value<bool> isQc = const Value.absent(),
            Value<int> dataSource = const Value.absent(),
            Value<String?> equipmentType = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              UricAcidRecordCompanion(
            id: id,
            index: index,
            measureTime: measureTime,
            value: value,
            deviceSN: deviceSN,
            patientId: patientId,
            isQc: isQc,
            dataSource: dataSource,
            equipmentType: equipmentType,
            needUpload: needUpload,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<int?> index = const Value.absent(),
            required String measureTime,
            Value<double?> value = const Value.absent(),
            Value<String?> deviceSN = const Value.absent(),
            Value<int?> patientId = const Value.absent(),
            Value<bool> isQc = const Value.absent(),
            required int dataSource,
            Value<String?> equipmentType = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              UricAcidRecordCompanion.insert(
            id: id,
            index: index,
            measureTime: measureTime,
            value: value,
            deviceSN: deviceSN,
            patientId: patientId,
            isQc: isQc,
            dataSource: dataSource,
            equipmentType: equipmentType,
            needUpload: needUpload,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$UricAcidRecordTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $UricAcidRecordTable,
    UricAcidRecordData,
    $$UricAcidRecordTableFilterComposer,
    $$UricAcidRecordTableOrderingComposer,
    $$UricAcidRecordTableAnnotationComposer,
    $$UricAcidRecordTableCreateCompanionBuilder,
    $$UricAcidRecordTableUpdateCompanionBuilder,
    (
      UricAcidRecordData,
      BaseReferences<_$DataBaseManage, $UricAcidRecordTable, UricAcidRecordData>
    ),
    UricAcidRecordData,
    PrefetchHooks Function()>;
typedef $$BloodGlucoseRecordTableCreateCompanionBuilder
    = BloodGlucoseRecordCompanion Function({
  Value<int?> id,
  Value<int?> index,
  required String measureTime,
  Value<double?> value,
  Value<String?> deviceSN,
  Value<int?> patientId,
  Value<bool> isQc,
  required int dataSource,
  Value<String?> equipmentType,
  required String measurePeriod,
  Value<int?> glucoseId,
  Value<bool> needUpload,
});
typedef $$BloodGlucoseRecordTableUpdateCompanionBuilder
    = BloodGlucoseRecordCompanion Function({
  Value<int?> id,
  Value<int?> index,
  Value<String> measureTime,
  Value<double?> value,
  Value<String?> deviceSN,
  Value<int?> patientId,
  Value<bool> isQc,
  Value<int> dataSource,
  Value<String?> equipmentType,
  Value<String> measurePeriod,
  Value<int?> glucoseId,
  Value<bool> needUpload,
});

class $$BloodGlucoseRecordTableFilterComposer
    extends Composer<_$DataBaseManage, $BloodGlucoseRecordTable> {
  $$BloodGlucoseRecordTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceSN => $composableBuilder(
      column: $table.deviceSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isQc => $composableBuilder(
      column: $table.isQc, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measurePeriod => $composableBuilder(
      column: $table.measurePeriod, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get glucoseId => $composableBuilder(
      column: $table.glucoseId, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnFilters(column));
}

class $$BloodGlucoseRecordTableOrderingComposer
    extends Composer<_$DataBaseManage, $BloodGlucoseRecordTable> {
  $$BloodGlucoseRecordTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceSN => $composableBuilder(
      column: $table.deviceSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get patientId => $composableBuilder(
      column: $table.patientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isQc => $composableBuilder(
      column: $table.isQc, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measurePeriod => $composableBuilder(
      column: $table.measurePeriod,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get glucoseId => $composableBuilder(
      column: $table.glucoseId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => ColumnOrderings(column));
}

class $$BloodGlucoseRecordTableAnnotationComposer
    extends Composer<_$DataBaseManage, $BloodGlucoseRecordTable> {
  $$BloodGlucoseRecordTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get index =>
      $composableBuilder(column: $table.index, builder: (column) => column);

  GeneratedColumn<String> get measureTime => $composableBuilder(
      column: $table.measureTime, builder: (column) => column);

  GeneratedColumn<double> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<String> get deviceSN =>
      $composableBuilder(column: $table.deviceSN, builder: (column) => column);

  GeneratedColumn<int> get patientId =>
      $composableBuilder(column: $table.patientId, builder: (column) => column);

  GeneratedColumn<bool> get isQc =>
      $composableBuilder(column: $table.isQc, builder: (column) => column);

  GeneratedColumn<int> get dataSource => $composableBuilder(
      column: $table.dataSource, builder: (column) => column);

  GeneratedColumn<String> get equipmentType => $composableBuilder(
      column: $table.equipmentType, builder: (column) => column);

  GeneratedColumn<String> get measurePeriod => $composableBuilder(
      column: $table.measurePeriod, builder: (column) => column);

  GeneratedColumn<int> get glucoseId =>
      $composableBuilder(column: $table.glucoseId, builder: (column) => column);

  GeneratedColumn<bool> get needUpload => $composableBuilder(
      column: $table.needUpload, builder: (column) => column);
}

class $$BloodGlucoseRecordTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $BloodGlucoseRecordTable,
    BloodGlucoseRecordData,
    $$BloodGlucoseRecordTableFilterComposer,
    $$BloodGlucoseRecordTableOrderingComposer,
    $$BloodGlucoseRecordTableAnnotationComposer,
    $$BloodGlucoseRecordTableCreateCompanionBuilder,
    $$BloodGlucoseRecordTableUpdateCompanionBuilder,
    (
      BloodGlucoseRecordData,
      BaseReferences<_$DataBaseManage, $BloodGlucoseRecordTable,
          BloodGlucoseRecordData>
    ),
    BloodGlucoseRecordData,
    PrefetchHooks Function()> {
  $$BloodGlucoseRecordTableTableManager(
      _$DataBaseManage db, $BloodGlucoseRecordTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BloodGlucoseRecordTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BloodGlucoseRecordTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BloodGlucoseRecordTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<int?> index = const Value.absent(),
            Value<String> measureTime = const Value.absent(),
            Value<double?> value = const Value.absent(),
            Value<String?> deviceSN = const Value.absent(),
            Value<int?> patientId = const Value.absent(),
            Value<bool> isQc = const Value.absent(),
            Value<int> dataSource = const Value.absent(),
            Value<String?> equipmentType = const Value.absent(),
            Value<String> measurePeriod = const Value.absent(),
            Value<int?> glucoseId = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              BloodGlucoseRecordCompanion(
            id: id,
            index: index,
            measureTime: measureTime,
            value: value,
            deviceSN: deviceSN,
            patientId: patientId,
            isQc: isQc,
            dataSource: dataSource,
            equipmentType: equipmentType,
            measurePeriod: measurePeriod,
            glucoseId: glucoseId,
            needUpload: needUpload,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<int?> index = const Value.absent(),
            required String measureTime,
            Value<double?> value = const Value.absent(),
            Value<String?> deviceSN = const Value.absent(),
            Value<int?> patientId = const Value.absent(),
            Value<bool> isQc = const Value.absent(),
            required int dataSource,
            Value<String?> equipmentType = const Value.absent(),
            required String measurePeriod,
            Value<int?> glucoseId = const Value.absent(),
            Value<bool> needUpload = const Value.absent(),
          }) =>
              BloodGlucoseRecordCompanion.insert(
            id: id,
            index: index,
            measureTime: measureTime,
            value: value,
            deviceSN: deviceSN,
            patientId: patientId,
            isQc: isQc,
            dataSource: dataSource,
            equipmentType: equipmentType,
            measurePeriod: measurePeriod,
            glucoseId: glucoseId,
            needUpload: needUpload,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$BloodGlucoseRecordTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $BloodGlucoseRecordTable,
    BloodGlucoseRecordData,
    $$BloodGlucoseRecordTableFilterComposer,
    $$BloodGlucoseRecordTableOrderingComposer,
    $$BloodGlucoseRecordTableAnnotationComposer,
    $$BloodGlucoseRecordTableCreateCompanionBuilder,
    $$BloodGlucoseRecordTableUpdateCompanionBuilder,
    (
      BloodGlucoseRecordData,
      BaseReferences<_$DataBaseManage, $BloodGlucoseRecordTable,
          BloodGlucoseRecordData>
    ),
    BloodGlucoseRecordData,
    PrefetchHooks Function()>;
typedef $$MeasurePeriodModelTableCreateCompanionBuilder
    = MeasurePeriodModelCompanion Function({
  Value<int?> id,
  required String measurePeriod,
  required String displayName,
  required String startTime,
  required String endTime,
  required double maxValue,
  required double minValue,
  required String highColor,
  required String lowColor,
});
typedef $$MeasurePeriodModelTableUpdateCompanionBuilder
    = MeasurePeriodModelCompanion Function({
  Value<int?> id,
  Value<String> measurePeriod,
  Value<String> displayName,
  Value<String> startTime,
  Value<String> endTime,
  Value<double> maxValue,
  Value<double> minValue,
  Value<String> highColor,
  Value<String> lowColor,
});

class $$MeasurePeriodModelTableFilterComposer
    extends Composer<_$DataBaseManage, $MeasurePeriodModelTable> {
  $$MeasurePeriodModelTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get measurePeriod => $composableBuilder(
      column: $table.measurePeriod, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get maxValue => $composableBuilder(
      column: $table.maxValue, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get minValue => $composableBuilder(
      column: $table.minValue, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get highColor => $composableBuilder(
      column: $table.highColor, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lowColor => $composableBuilder(
      column: $table.lowColor, builder: (column) => ColumnFilters(column));
}

class $$MeasurePeriodModelTableOrderingComposer
    extends Composer<_$DataBaseManage, $MeasurePeriodModelTable> {
  $$MeasurePeriodModelTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measurePeriod => $composableBuilder(
      column: $table.measurePeriod,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get maxValue => $composableBuilder(
      column: $table.maxValue, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get minValue => $composableBuilder(
      column: $table.minValue, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get highColor => $composableBuilder(
      column: $table.highColor, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lowColor => $composableBuilder(
      column: $table.lowColor, builder: (column) => ColumnOrderings(column));
}

class $$MeasurePeriodModelTableAnnotationComposer
    extends Composer<_$DataBaseManage, $MeasurePeriodModelTable> {
  $$MeasurePeriodModelTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get measurePeriod => $composableBuilder(
      column: $table.measurePeriod, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => column);

  GeneratedColumn<String> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<String> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<double> get maxValue =>
      $composableBuilder(column: $table.maxValue, builder: (column) => column);

  GeneratedColumn<double> get minValue =>
      $composableBuilder(column: $table.minValue, builder: (column) => column);

  GeneratedColumn<String> get highColor =>
      $composableBuilder(column: $table.highColor, builder: (column) => column);

  GeneratedColumn<String> get lowColor =>
      $composableBuilder(column: $table.lowColor, builder: (column) => column);
}

class $$MeasurePeriodModelTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $MeasurePeriodModelTable,
    MeasurePeriodModelData,
    $$MeasurePeriodModelTableFilterComposer,
    $$MeasurePeriodModelTableOrderingComposer,
    $$MeasurePeriodModelTableAnnotationComposer,
    $$MeasurePeriodModelTableCreateCompanionBuilder,
    $$MeasurePeriodModelTableUpdateCompanionBuilder,
    (
      MeasurePeriodModelData,
      BaseReferences<_$DataBaseManage, $MeasurePeriodModelTable,
          MeasurePeriodModelData>
    ),
    MeasurePeriodModelData,
    PrefetchHooks Function()> {
  $$MeasurePeriodModelTableTableManager(
      _$DataBaseManage db, $MeasurePeriodModelTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MeasurePeriodModelTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MeasurePeriodModelTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MeasurePeriodModelTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            Value<String> measurePeriod = const Value.absent(),
            Value<String> displayName = const Value.absent(),
            Value<String> startTime = const Value.absent(),
            Value<String> endTime = const Value.absent(),
            Value<double> maxValue = const Value.absent(),
            Value<double> minValue = const Value.absent(),
            Value<String> highColor = const Value.absent(),
            Value<String> lowColor = const Value.absent(),
          }) =>
              MeasurePeriodModelCompanion(
            id: id,
            measurePeriod: measurePeriod,
            displayName: displayName,
            startTime: startTime,
            endTime: endTime,
            maxValue: maxValue,
            minValue: minValue,
            highColor: highColor,
            lowColor: lowColor,
          ),
          createCompanionCallback: ({
            Value<int?> id = const Value.absent(),
            required String measurePeriod,
            required String displayName,
            required String startTime,
            required String endTime,
            required double maxValue,
            required double minValue,
            required String highColor,
            required String lowColor,
          }) =>
              MeasurePeriodModelCompanion.insert(
            id: id,
            measurePeriod: measurePeriod,
            displayName: displayName,
            startTime: startTime,
            endTime: endTime,
            maxValue: maxValue,
            minValue: minValue,
            highColor: highColor,
            lowColor: lowColor,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MeasurePeriodModelTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $MeasurePeriodModelTable,
    MeasurePeriodModelData,
    $$MeasurePeriodModelTableFilterComposer,
    $$MeasurePeriodModelTableOrderingComposer,
    $$MeasurePeriodModelTableAnnotationComposer,
    $$MeasurePeriodModelTableCreateCompanionBuilder,
    $$MeasurePeriodModelTableUpdateCompanionBuilder,
    (
      MeasurePeriodModelData,
      BaseReferences<_$DataBaseManage, $MeasurePeriodModelTable,
          MeasurePeriodModelData>
    ),
    MeasurePeriodModelData,
    PrefetchHooks Function()>;
typedef $$PatchPumpWearTableCreateCompanionBuilder = PatchPumpWearCompanion
    Function({
  Value<int> id,
  required String pumpSN,
  required String insertedAt,
});
typedef $$PatchPumpWearTableUpdateCompanionBuilder = PatchPumpWearCompanion
    Function({
  Value<int> id,
  Value<String> pumpSN,
  Value<String> insertedAt,
});

class $$PatchPumpWearTableFilterComposer
    extends Composer<_$DataBaseManage, $PatchPumpWearTable> {
  $$PatchPumpWearTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get pumpSN => $composableBuilder(
      column: $table.pumpSN, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get insertedAt => $composableBuilder(
      column: $table.insertedAt, builder: (column) => ColumnFilters(column));
}

class $$PatchPumpWearTableOrderingComposer
    extends Composer<_$DataBaseManage, $PatchPumpWearTable> {
  $$PatchPumpWearTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get pumpSN => $composableBuilder(
      column: $table.pumpSN, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get insertedAt => $composableBuilder(
      column: $table.insertedAt, builder: (column) => ColumnOrderings(column));
}

class $$PatchPumpWearTableAnnotationComposer
    extends Composer<_$DataBaseManage, $PatchPumpWearTable> {
  $$PatchPumpWearTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get pumpSN =>
      $composableBuilder(column: $table.pumpSN, builder: (column) => column);

  GeneratedColumn<String> get insertedAt => $composableBuilder(
      column: $table.insertedAt, builder: (column) => column);
}

class $$PatchPumpWearTableTableManager extends RootTableManager<
    _$DataBaseManage,
    $PatchPumpWearTable,
    PatchPumpWearData,
    $$PatchPumpWearTableFilterComposer,
    $$PatchPumpWearTableOrderingComposer,
    $$PatchPumpWearTableAnnotationComposer,
    $$PatchPumpWearTableCreateCompanionBuilder,
    $$PatchPumpWearTableUpdateCompanionBuilder,
    (
      PatchPumpWearData,
      BaseReferences<_$DataBaseManage, $PatchPumpWearTable, PatchPumpWearData>
    ),
    PatchPumpWearData,
    PrefetchHooks Function()> {
  $$PatchPumpWearTableTableManager(
      _$DataBaseManage db, $PatchPumpWearTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PatchPumpWearTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PatchPumpWearTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PatchPumpWearTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> pumpSN = const Value.absent(),
            Value<String> insertedAt = const Value.absent(),
          }) =>
              PatchPumpWearCompanion(
            id: id,
            pumpSN: pumpSN,
            insertedAt: insertedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String pumpSN,
            required String insertedAt,
          }) =>
              PatchPumpWearCompanion.insert(
            id: id,
            pumpSN: pumpSN,
            insertedAt: insertedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PatchPumpWearTableProcessedTableManager = ProcessedTableManager<
    _$DataBaseManage,
    $PatchPumpWearTable,
    PatchPumpWearData,
    $$PatchPumpWearTableFilterComposer,
    $$PatchPumpWearTableOrderingComposer,
    $$PatchPumpWearTableAnnotationComposer,
    $$PatchPumpWearTableCreateCompanionBuilder,
    $$PatchPumpWearTableUpdateCompanionBuilder,
    (
      PatchPumpWearData,
      BaseReferences<_$DataBaseManage, $PatchPumpWearTable, PatchPumpWearData>
    ),
    PatchPumpWearData,
    PrefetchHooks Function()>;

class $DataBaseManageManager {
  final _$DataBaseManage _db;
  $DataBaseManageManager(this._db);
  $$CgmDataTableTableManager get cgmData =>
      $$CgmDataTableTableManager(_db, _db.cgmData);
  $$HSPatientModelTableTableManager get hSPatientModel =>
      $$HSPatientModelTableTableManager(_db, _db.hSPatientModel);
  $$DeviceTableTableManager get device =>
      $$DeviceTableTableManager(_db, _db.device);
  $$PumpStatusInfoTableTableManager get pumpStatusInfo =>
      $$PumpStatusInfoTableTableManager(_db, _db.pumpStatusInfo);
  $$BindDeviceTableTableManager get bindDevice =>
      $$BindDeviceTableTableManager(_db, _db.bindDevice);
  $$PumpBasalRecordsTableTableManager get pumpBasalRecords =>
      $$PumpBasalRecordsTableTableManager(_db, _db.pumpBasalRecords);
  $$PumpBolusRecordsTableTableManager get pumpBolusRecords =>
      $$PumpBolusRecordsTableTableManager(_db, _db.pumpBolusRecords);
  $$PumpAlertTableTableManager get pumpAlert =>
      $$PumpAlertTableTableManager(_db, _db.pumpAlert);
  $$KetoneRecordTableTableManager get ketoneRecord =>
      $$KetoneRecordTableTableManager(_db, _db.ketoneRecord);
  $$BloodLipidRecordTableTableManager get bloodLipidRecord =>
      $$BloodLipidRecordTableTableManager(_db, _db.bloodLipidRecord);
  $$UricAcidRecordTableTableManager get uricAcidRecord =>
      $$UricAcidRecordTableTableManager(_db, _db.uricAcidRecord);
  $$BloodGlucoseRecordTableTableManager get bloodGlucoseRecord =>
      $$BloodGlucoseRecordTableTableManager(_db, _db.bloodGlucoseRecord);
  $$MeasurePeriodModelTableTableManager get measurePeriodModel =>
      $$MeasurePeriodModelTableTableManager(_db, _db.measurePeriodModel);
  $$PatchPumpWearTableTableManager get patchPumpWear =>
      $$PatchPumpWearTableTableManager(_db, _db.patchPumpWear);
}
