import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:ecare_health_flutter/ble_platform/devices/eaglenos_cgm/eaglenos_cgm_bridge.dart';
import 'package:ecare_health_flutter/channels/ble_channel.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus.dart';
import 'package:ecare_health_flutter/common_plugin/common/event_bus/event_bus_name.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/date_utils.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/constants/constant_strings.dart';
import 'package:ecare_health_flutter/db/base/database_manage.dart';
import 'package:ecare_health_flutter/db/base/db_utils.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/algorithm_struct.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/api_algorithm_data.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/cgm_api_helper.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/device_status.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/measurement_data.dart';
import 'package:ecare_health_flutter/eaglenos/cgm/time_struct.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_frame_parser.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_hex_util.dart';
import 'package:ecare_health_flutter/eaglenos/eaglenos_parsed_frame.dart';
import 'package:ecare_health_flutter/entity/cgm_algorithm_data_entity.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/byte_utils.dart';

class EaglenosCgmOperator {
  static final String TAG = "EaglenosCgmOperator";

  static final EaglenosCgmOperator _instance = EaglenosCgmOperator._internal();
  factory EaglenosCgmOperator() => _instance;
  EaglenosCgmOperator._internal();
  static EaglenosCgmOperator get instance => _instance;

  //初始化完成后第一条血糖值的下标
  static final int INDEX_FIRST_GLU = 20;

  String? mStartTime;
  //每条记录产生周期：3分钟
  int mIntervalMills = 3 * 60 * 1000;
  //预热期间数据最后一条的序号
  int mWarmUpLastIndex = 20;
  String? mCgmMac;
  int retryCount = 0;

  //补偿系数
  double mK2 = 1.0;
  String mAddition = '';

  //算法参数
  AlgorithmStruct? mAlgorithmStruct;

  //cgm是否正在补数据
  bool mReadingCgmHistory = false;
  Timer? checkHistoryTimer;
  //重试次数
  int checkHistoryCount = 0;

  static const int CMD_GET_DEVICE_STATUS = 0;
  static const int CMD_GET_START_TIME = 1;
  static const int CMD_GET_RUNTIME = 2;
  static const int CMD_GET_MEASUREMENT_INTERVAL = 3;
  static const int CMD_WRITE_ALGORITHM = 4;
  static const int CMD_READ_ALGORITHM = 5;
  static const int CMD_WRITE_KEY = 6;
  static const int CMD_WRITE_HISTORICAL_OFFSET = 7;
  static const int CMD_STREAM_HISTORICAL_DATA = 8;
  static const int CMD_STREAM_REALTIME_DATA = 9;
  static const int CMD_START_COLLECTION = 10;
  static const int CMD_STOP_COLLECTION = 11;
  static const int CMD_GET_BATTERY_STATUS = 12;
  static const int CMD_WRITE_ARBITRARY_DATA = -6;
  static const int CMD_GET_FIRMWARE_VERSION = -1;
  static const int CMD_GET_DEVICE_MODEL = -2;
  static const int CMD_GET_DEVICE_MAC_ADDRESS = -3;
  static const List<int> START_BYTES = [-21, -112];
  static const List<int> END_BYTES = [13, 10];
  final List<int> DEFAULT_EXTEND_BYTES = [0, 0];
  static const int DEFAULT_TIMEOUT_MS = 5000;
  static const int MAX_RETRIES = 4;

  int frameSeqCounter = 2;
  //异步操作处理器
  Completer<bool>? versionCompleter;
  Completer<bool>? historyCompleter;
  int versionCode = -1;
  //历史值缓存
  List<MeasurementData> historicalDataBuffer = [];
  //异常实时值缓存
  List<MeasurementData> recentMeasurements = [];
  static const int BUFFER_SIZE = 3;
  //血糖值变化过快
  int glucoseChangeTooFastCount = 0;

  //获取开始时间
  Future<void> getStartTime(String deviceName,String macAddress) async {
    await _writeCgmCommand(
      deviceName: deviceName,
      macAddress: macAddress,
      commandHex: getStartTimeHex(),
    );
  }

  //获取开始时间 命令码
  String getStartTimeHex() {
    final now = DateTime.now();
    final time = TimeStruct.fromDateTime(now);
    print('Current Time for getStartTime payload: ${time.year}-${time.month}-${time.day} ${time.hour}:${time.minute}:${time.second}');
    final data = Uint8List.fromList([
      (time.year >> 8) & 0xFF,
      time.year & 0xFF,
      time.month,
      time.day,
      time.hour,
      time.minute,
      time.second,
      time.daylightSaving,
    ]);
    Uint8List commandList = constructRequest(data, DEFAULT_EXTEND_BYTES, 1);
    return HexUtil.bytesToHexString(commandList);
  }

  //获取运行时间
  Future<void> getRunTime(String deviceName,String macAddress) async {
    await _writeCgmCommand(
      deviceName: deviceName,
      macAddress: macAddress,
      commandHex: getRunTimeHex(),
    );
  }

  //获取运行时间 命令码
  String getRunTimeHex() {
    Uint8List commandList = constructRequest(Uint8List(0), DEFAULT_EXTEND_BYTES, 2);
    return HexUtil.bytesToHexString(commandList);
  }

  //读取已经写入的参数
  void readAlgorithm(String deviceName, String macAddress) {
    Uint8List commandList = constructRequest(Uint8List(0), DEFAULT_EXTEND_BYTES, 5);
    final commandHex = HexUtil.bytesToHexString(commandList);
    unawaited(_writeCgmCommand(
      deviceName: deviceName,
      macAddress: macAddress,
      commandHex: commandHex,
    ));
  }

  //写入参数
  void writeAlgorithm(String deviceName, String macAddress) {
    String commandHex = getAlgorithmHex();

    if (commandHex.isNotEmpty) {
      unawaited(_writeCgmCommand(
        deviceName: deviceName,
        macAddress: macAddress,
        commandHex: commandHex,
      ));
    } else {
      LogUtil().logW(tag: TAG, msg: 'writeAlgorithm, commandHex is empty');
    }
  }

  //获取写入算法参数 命令码
  String getAlgorithmHex() {
    if (mAlgorithmStruct != null) {
      final data = Uint8List.fromList([
        (mAlgorithmStruct!.getK1() >> 8) & 0xFF,
        mAlgorithmStruct!.getK1() & 0xFF,
        (mAlgorithmStruct!.getB1() >> 8) & 0xFF,
        mAlgorithmStruct!.getB1() & 0xFF,
        (mAlgorithmStruct!.getT1() >> 8) & 0xFF,
        mAlgorithmStruct!.getT1() & 0xFF,
        (mAlgorithmStruct!.getKv() >> 8) & 0xFF,
        mAlgorithmStruct!.getKv() & 0xFF,
        (mAlgorithmStruct!.getB0() >> 8) & 0xFF,
        mAlgorithmStruct!.getB0() & 0xFF,
        mAlgorithmStruct!.getTc(),
        (mAlgorithmStruct!.getE1() >> 8) & 0xFF,
        mAlgorithmStruct!.getE1() & 0xFF,
        mAlgorithmStruct!.getK1Flag(),
        0,
        0,
      ]);
      Uint8List commandList = constructRequest(data, DEFAULT_EXTEND_BYTES, 4);
      return HexUtil.bytesToHexString(commandList);
    } else {
      return '';
    }
  }

  /// 构造数据
  Uint8List constructRequest(Uint8List dataSegment, List<int> extend, int commandCode) {
    int totalLength = START_BYTES.length + 2 + 2 + 1 + extend.length + dataSegment.length + 2;
    int frameSeq = frameSeqCounter++;
    int checksumDataSize = START_BYTES.length + 2 + 2 + 1 + extend.length + dataSegment.length;

    Uint8List checksumBuffer = Uint8List(checksumDataSize);
    int pos = 0;

    for (int byte in START_BYTES) {
      checksumBuffer[pos++] = byte;
    }

    checksumBuffer[pos++] = (frameSeq >> 8) & 0xFF;
    checksumBuffer[pos++] = frameSeq & 0xFF;

    checksumBuffer[pos++] = (totalLength >> 8) & 0xFF;
    checksumBuffer[pos++] = totalLength & 0xFF;

    checksumBuffer[pos++] = commandCode;

    for (int byte in extend) {
      checksumBuffer[pos++] = byte;
    }

    for (int byte in dataSegment) {
      checksumBuffer[pos++] = byte;
    }

    Uint8List dataToChecksum = checksumBuffer;
    int checksum = calculateChecksum(dataToChecksum);

    int finalBufferSize = dataToChecksum.length + 2 + END_BYTES.length;
    Uint8List finalBuffer = Uint8List(finalBufferSize);
    int finalPos = 0;

    for (int byte in dataToChecksum) {
      finalBuffer[finalPos++] = byte;
    }

    finalBuffer[finalPos++] = (checksum >> 8) & 0xFF;
    finalBuffer[finalPos++] = checksum & 0xFF;

    for (int byte in END_BYTES) {
      finalBuffer[finalPos++] = byte;
    }

    Uint8List finalRequest = finalBuffer;
    LogUtil().logW(tag: TAG, msg: "Constructed request for cmd 0x${HexUtil.byteToHexString(commandCode)}: ${HexUtil.bytesToHexString(finalRequest)}");
    return finalRequest;
  }

  int calculateChecksum(List<int> data) {
    int sum = 0;
    for (int byte in data) {
      sum += byte;
    }
    return sum & 0xFFFF;
  }

  MeasurementData parseMeasurementData(List<int> data) {
    double? originalValue;
    int? timeOffset;
    int? measurementStatus;
    double? current;
    double? temperature;
    double? batteryVoltage;
    int? wePotential;
    int? rePotential;
    int? cePotential;

    if (data.length >= 10) {
      int glucoseRaw = ((data[0] & 0xFF) << 8) | (data[1] & 0xFF);
      originalValue = double.parse(((glucoseRaw * 0.01).toStringAsFixed(2)));
      timeOffset = ((data[2] & 0xFF) << 8) | (data[3] & 0xFF);
      measurementStatus = data[4];
      int currentRaw = ((data[5] & 0xFF) << 8) | (data[6] & 0xFF);
      double value = currentRaw / 100.0;
      if (timeOffset < 24) {
        if (value > 25.0) {
          value = 25.0;
        } else if (value < 2.2) {
          value = 2.2;
        }
      }

      current = value;
      int temperatureRaw = ((data[7] & 0xFF) << 8) | (data[8] & 0xFF);
      temperature = temperatureRaw / 100.0;
      batteryVoltage = (data[9] & 0xFF) / 10.0;
      if (data.length >= 16) {
        wePotential = ((data[10] & 0xFF) << 8) | (data[11] & 0xFF);
        rePotential = ((data[12] & 0xFF) << 8) | (data[13] & 0xFF);
        cePotential = ((data[14] & 0xFF) << 8) | (data[15] & 0xFF);
      } else {
        wePotential = 0;
        rePotential = 0;
        cePotential = 0;
      }
    } else {
      originalValue = 0.0;
      timeOffset = 0;
      measurementStatus = 0;
      current = 0.0;
      temperature = 0.0;
      batteryVoltage = 0.0;
      wePotential = 0;
      rePotential = 0;
      cePotential = 0;
    }
    MeasurementData measurementData = MeasurementData(measurementStatus);
    measurementData.originalValue = originalValue;
    measurementData.timeOffset = timeOffset;
    measurementData.current = current;
    measurementData.temperature = temperature;
    measurementData.batteryVoltage = batteryVoltage;
    measurementData.wePotential = wePotential;
    measurementData.rePotential = rePotential;
    measurementData.cePotential = cePotential;
    return measurementData;
  }

  void parseEaglenosCGMData (String data,bool isBindDevice) {
    List<int> dataList = ByteUtil.hexStringToBytes(data);
    ParsedFrame? parsedFrame = FrameParser.parseFrame(dataList);
    if(parsedFrame?.commandCode != EaglenosCgmOperator.CMD_STREAM_HISTORICAL_DATA) {
      LogUtil().logD(tag: TAG, msg: 'commandCode = ${parsedFrame?.commandCode}, statusCode = ${parsedFrame?.statusCode}');
    }

    if(parsedFrame?.statusCode != 0) {
      handleCommandError(parsedFrame?.commandCode);
    } else {
      if(parsedFrame?.commandCode != 7 && parsedFrame?.commandCode != 8) {
        retryCount = 0;
      }

      if(parsedFrame?.commandCode == EaglenosCgmOperator.CMD_STREAM_REALTIME_DATA) {
        handleRealtimeStream(parsedFrame);
      } else if(parsedFrame?.commandCode == EaglenosCgmOperator.CMD_STREAM_HISTORICAL_DATA) {
        // if(historicalDataBuffer.isEmpty) {
        //   LogUtil().logD(tag: TAG, msg: 'commandCode = 8, start historical data');
        // }
        //处理接收到的血糖历史数据，等全部接收完成后统一处理
        print('$TAG: process cgm historical data');
        _stopCheckHistoryTimer();
        checkHistoryCount =0;
        handleHistoricalStream(parsedFrame);
      } else if(parsedFrame?.commandCode == EaglenosCgmOperator.CMD_WRITE_HISTORICAL_OFFSET) {
        _stopCheckHistoryTimer();
        checkHistoryCount =0;
        //血糖历史数据传输完成标志
        LogUtil().logD(tag: TAG, msg: 'parse history offset ${parsedFrame?.frameSeq}');
        EventBus().emit(EventBusName.EAGLENOS_HISTORY_GLU_RESULT,historicalDataBuffer);
      } else if(parsedFrame?.commandCode == EaglenosCgmOperator.CMD_GET_RUNTIME) {
        List<int> dataSegment = parsedFrame?.dataSegment ?? [];
        int intValue = (dataSegment[0] << 24) | (dataSegment[1] << 16) | (dataSegment[2] << 8) | (dataSegment[3]);
        int seconds = intValue & 0xFFFFFFFF;
        String startTime = MyDateUtil.formatMillSecondsToMdHms(DateTime.now().millisecondsSinceEpoch - seconds * 1000);
        mStartTime = startTime;
        LogUtil().logD(tag: TAG, msg: 'get runtime = $seconds , startTime= $startTime');

        if(isBindDevice) {
          EventBus().emit(EventBusName.BIND_CGM_RUN_TIME_RESULT,mStartTime);
        } else {
          EventBus().emit(EventBusName.CGM_RUN_TIME_RESULT,mStartTime);
        }
      } else if(parsedFrame?.commandCode == CMD_GET_START_TIME) {
        TimeStruct result = TimeStruct.fromBytes(Uint8List.fromList(parsedFrame?.dataSegment??[]));
        String startTime = MyDateUtil.formatMillSecondsToMdHms(result.toDateTime().millisecondsSinceEpoch);
        LogUtil().logD(tag: TAG, msg: 'get startTime = $startTime');

        mStartTime = startTime;
        if(isBindDevice) {
          EventBus().emit(EventBusName.BIND_CGM_START_TIME_RESULT, mStartTime);
        } else {
          EventBus().emit(EventBusName.CGM_START_TIME_RESULT, mStartTime);
        }
      } else if(parsedFrame?.commandCode == CMD_WRITE_ALGORITHM) {
        EventBus().emit(EventBusName.CGM_WRITE_ALGORITHM_RESULT, mStartTime);
      } else if (parsedFrame?.commandCode == CMD_READ_ALGORITHM) {
        AlgorithmStruct result = AlgorithmStruct.fromBytes(parsedFrame?.dataSegment ?? []);
        EventBus().emit(EventBusName.CGM_READ_ALGORITHM_RESULT, result);
        LogUtil().logD(tag: TAG, msg: 'algorithm = $result');
      } else if (parsedFrame?.commandCode == CMD_GET_FIRMWARE_VERSION) {
        if((parsedFrame?.dataSegment.length ?? 0) > 0) {
          String versionStr = utf8.decode(parsedFrame?.dataSegment ?? []);
          if(versionStr.contains('v')) {
            List<String> codes = versionStr.split("v");
            String lastCode = codes[codes.length - 1];
            versionCode = versionToLongWeighted(lastCode, 1000);
            versionCompleter?.complete(true);
          }
        }
      } else if(parsedFrame?.commandCode == CMD_GET_DEVICE_STATUS) {
        DeviceStatus result = DeviceStatus(parsedFrame?.dataSegment ?? []);
        LogUtil().logD(tag: TAG, msg: 'DeviceStatus = $result');
        if(isBindDevice) {
          EventBus().emit(EventBusName.BIND_CGM_DEVICE_STATUS_RESULT, result);
        } else {
          EventBus().emit(EventBusName.CGM_DEVICE_STATUS_RESULT, result);
        }
      } else {
        LogUtil().logD(tag: TAG, msg: 'parse data other $parsedFrame');
      }
    }
  }

  int versionToLongWeighted(String? versionStr, int base) {
    if (versionStr == null) {
      return 0;
    } else {
      List<String> parts = versionStr.split('.');
      if (parts.length > 4) {
        LogUtil().logD(tag: TAG, msg: 'Version string has more than 4 parts: $versionStr');
        return 0;
      } else {
        int result = 0;
        for (int i = 0; i < parts.length; i++) {
          try {
            int partValue = int.parse(parts[i]);
            if (partValue >= base) {
              LogUtil().logD(tag: TAG, msg: 'Version part $partValue is not less than base $base');
              return 0;
            }
            result = result + partValue * pow(base, 3 - i).toInt();
          } catch(exception) {
            LogUtil().logD(tag: TAG, msg: 'Invalid number in version string: ${parts[i]}');
            return 0;
          }
        }
        return result;
      }
    }
  }

  void handleCommandError(int? commandCode) {
    if (commandCode != 7 && commandCode != 8 && retryCount < 4) {
      retryCount+=1;
      EventBus().emit(EventBusName.HANDLE_COMMAND_ERROR,commandCode);
    }
  }

  //解析3分钟一条的蓝牙数据
  void handleRealtimeStream(ParsedFrame? frame) async {
    if (frame?.statusCode != 0) {
      String errorDescription = getStatusCodeDescription(frame?.statusCode);
      LogUtil().logD(tag: TAG, msg: "Realtime data stream failed with status: $errorDescription");
    } else {
      int diffSecond = MyDateUtil.calculateTimeDiffSecond(DateTime.parse(mStartTime ?? ''), DateTime.now());
      if(diffSecond < EaglenosCgmConstant.TREATMENT_PERIOD) {
        MeasurementData result = parseMeasurementData(frame?.dataSegment??[]);
        LogUtil().logD(tag: TAG, msg: "Realtime Measurement: Original=${result.originalValue} mmol/L, Seq=${result.timeOffset}, Status=${result.measurementStatus}");
        if(result.isNormal()) {
          glucoseChangeTooFastCount = 0;
          recentMeasurements.clear();
          EventBus().emit(EventBusName.EAGLENOS_REALTIME_VALUE,result);
        } else if(result.isAfeAbnormal()) {
          glucoseChangeTooFastCount = 0;
          recentMeasurements.clear();
          EventBus().emit(EventBusName.EAGLENOS_SENSOR_FAILURE);
        } else if(result.isLowBattery()) {
          glucoseChangeTooFastCount = 0;
          recentMeasurements.clear();
          EventBus().emit(EventBusName.EAGLENOS_SENSOR_FAILURE);
        } else if(result.isGlucoseChangeTooFast()) {
          recentMeasurements.clear();
          glucoseChangeTooFastCount++;
          if(glucoseChangeTooFastCount >= 4) {
            EventBus().emit(EventBusName.EAGLENOS_SENSOR_FAILURE);
          } else {
            EventBus().emit(EventBusName.EAGLENOS_REALTIME_VALUE,result);
          }
        } else {
          glucoseChangeTooFastCount = 0;
          // 将当前测量数据加入缓冲区
          recentMeasurements.add(result);
          if (recentMeasurements.length > BUFFER_SIZE) {
            recentMeasurements.removeAt(0);
          }
          bool normalMeasureData = _checkForAnomalies();
          if(normalMeasureData) {
            EventBus().emit(EventBusName.EAGLENOS_REALTIME_VALUE,result);
          }
        }
      } else {
        LogUtil().logD(tag: TAG, msg: "cgm is finish");
        EventBus().emit(EventBusName.EAGLENOS_CGM_FINISH,[0]);
      }
    }
  }

  // 检查是否存在异常情况
  bool _checkForAnomalies() {
    if (recentMeasurements.length < BUFFER_SIZE) {
      return true;
    }

    // 统计连续异常状态的数量
    int tempHighCount = 0;
    int tempLowCount = 0;
    int currentInvalidCount = 0;

    for (var measurement in recentMeasurements) {
      if (measurement.isTemperatureTooHigh()) {
        tempHighCount++;
      } else if (measurement.isTemperatureTooLow()) {
        tempLowCount++;
      } else if (measurement.isCurrentInvalid()) {
        currentInvalidCount++;
      }
    }

    //判断是否连续三次
    if (tempHighCount == BUFFER_SIZE || tempLowCount == BUFFER_SIZE) {
      EventBus().emit(EventBusName.EAGLENOS_TEMPERATURE_ABNORMAL);
      return false;
    } else if (currentInvalidCount == BUFFER_SIZE) {
      EventBus().emit(EventBusName.EAGLENOS_SENSOR_FAILURE);
      return false;
    } else {
      return true;
    }
  }

  String getStatusCodeDescription(int? statusCode) {
    switch (statusCode) {
      case 0:
        return "Success";
      case 1:
        return "CRC_ERR";
      case 2:
        return "Repeat_frame";
      case 3:
        return "System busy";
      case 4:
        return "Data format err";
      case 5:
        return "Invalid command";
      default:
        return "Unknown status code: $statusCode";
    }
  }

  //解析历史值
  void handleHistoricalStream(ParsedFrame? frame) {
    if (frame?.statusCode != 0) {
      String errorDescription = getStatusCodeDescription(frame?.statusCode);
      LogUtil().logD(tag: TAG, msg: "Historical data stream (0x08) failed with status: $errorDescription");
    } else {
      List<int> data = frame?.dataSegment ?? [];
      if(versionCode < 0) {
        mReadingCgmHistory = false;
        LogUtil().logD(tag: TAG, msg: "Received CGM historical data packet (0x08) without an active request. Discarding.");
      } else {
        int recordSize;
        if (versionCode >= versionToLongWeighted("1.1.0.0", 1000) &&
            versionCode != versionToLongWeighted("2.0.0.5", 1000) &&
            versionCode != versionToLongWeighted("2.0.0.3", 1000)) {
          recordSize = 12;
        } else {
          recordSize = 16;
        }

        if (data.length % recordSize != 0) {
          LogUtil().logD(tag: TAG, msg: 'Invalid historical data length recordSize = $recordSize, length = ${data.length}');
        }
        int recordCount = (data.length / recordSize).toInt();
        for (int i = 0; i < recordCount; ++i) {
          List<int> recordData = data.sublist(i * recordSize, (i + 1) * recordSize);
          MeasurementData result = parseMeasurementData(recordData);
          print('$TAG: Historical Rec [${i + 1}/$recordCount]: Orig=${result.originalValue} mmol/L, Seq=${result.timeOffset}');
          // if((result.timeOffset ?? 0) <= EaglenosCgmConstant.totalHistoryCount) {
          if((result.timeOffset ?? 0) < 0xFFFF) {
            historicalDataBuffer.add(result);
          } else {
            if(historicalDataBuffer.isNotEmpty) {
              EventBus().emit(EventBusName.EAGLENOS_HISTORY_GLU_RESULT,historicalDataBuffer);
            }
          }
        }
      }
    }
  }

  Future<void> setCgmAlgorithm(CgmAlgorithmDataEntity? algo, double k2,String addition) async {
    ApiAlgorithmData apiData = ApiAlgorithmData(
        k1: algo?.k1,
        b1: algo?.b1,
        t1: algo?.t1,
        kv: algo?.kv,
        b0: algo?.b0,
        tc: algo?.tc,
        e1: algo?.e1,
        connCode: algo?.connCode);
    mK2 = k2;
    mAddition = addition;
    await LocalStorage.save(LocalStorageKey.EAGLENOS_K2, '$k2');
    await LocalStorage.save(LocalStorageKey.EAGLENOS_ADDITION, mAddition);
    try {
      mAlgorithmStruct = CgmApiHelper.convertApiDataToStruct(apiData);
    } catch (e) {
      LogUtil().logD(tag: TAG, msg: "write algorithm error: ${e.toString()}");
    }
  }

  //获取历史数据
  Future<bool> checkHistoricalData(String deviceName,String macAddress) async {
    // 如果正在读取cgm历史数据就不再重复补充
    if (mReadingCgmHistory) {
      LogUtil().logD(tag: TAG, msg: 'is reading historical');
      return true;
    }
    _startCheckHistoryTimer(deviceName,macAddress);
    mReadingCgmHistory = true;
    historyCompleter = versionCompleter = Completer<bool>();
    HSPatientModelData? patient = await DBUtil().getSinglePatient();
    CgmDataData? latestGlu = await DBUtil().getLatestGlucose(patient?.cgmSn ?? '',INDEX_FIRST_GLU);

    if (latestGlu == null) {
      if ((mStartTime ?? '').isNotEmpty) {
        int startTimeMill = DateTime.parse(mStartTime!).millisecondsSinceEpoch;
        // 当前探头启动还不到3分钟，则还没有产生数据，则不需要执行读取历史数据
        if (DateTime.now().millisecondsSinceEpoch - startTimeMill > mIntervalMills) {
          LogUtil().logD(tag: TAG, msg: 'read historical(all)');
          await requestHistorical(1,deviceName,macAddress);
        } else {
          readHistoricalGlucoseFinish([]);
        }
      } else {
        readHistoricalGlucoseFinish([]);
      }
    } else {
      LogUtil().logD(tag: TAG, msg: 'latest glucose $latestGlu');
      int latestGluTimeMill = DateTime.parse(latestGlu.measureTime).millisecondsSinceEpoch;
      int timeDiffMill = DateTime.now().millisecondsSinceEpoch - latestGluTimeMill;
      // 如果本地最近一条血糖的时间 和 当前时间 差值大于每条记录出值周期，则需要获取历史记录
      // if (timeDiffMill > mIntervalMills && latestGlu.index < EaglenosCgmConstant.totalHistoryCount) {
      if (timeDiffMill > mIntervalMills) {
        await requestHistorical(latestGlu.index + 1,deviceName,macAddress);
      } else {
        readHistoricalGlucoseFinish([]);
      }
    }
    return historyCompleter?.future ?? true;
  }

  void _startCheckHistoryTimer(String deviceName,String macAddress) {
    LogUtil().logD(tag: TAG, msg: '_startCheckHistoryTimer');
    checkHistoryTimer ??= Timer.periodic(Duration(seconds: 15), (time) async {
      _stopCheckHistoryTimer();
      readHistoricalGlucoseFinish([]);
      if(checkHistoryCount == 0) {
        checkHistoryCount++;
        checkHistoricalData(deviceName, macAddress);
      } else {
        checkHistoryCount =0;
      }
    });
  }

  void _stopCheckHistoryTimer() {
    if(checkHistoryTimer != null) {
      LogUtil().logD(tag: TAG, msg: '_stopCheckHistoryTimer');
      checkHistoryTimer?.cancel();
      checkHistoryTimer = null;
    }
  }

  /// 不走算法 2 的最后一条序号（暖机结束 + 正式前 6 条）= 26。
  int get _algoBoundaryIndex =>
      mWarmUpLastIndex + EaglenosCgmConstant.eaglenosPreCount;

  void _appendThresholdOnlyGlucose(
    List<CgmDataData> out,
    HSPatientModelData patient,
    List<MeasurementData> rawList,
  ) {
    for (final MeasurementData dataItem in rawList) {
      final double value = thresholdValueCheck(dataItem.originalValue);
      out.add(generateCgmGlucose(patient, dataItem, value));
    }
  }

  /// 算法段第一条序号 [nativeStart] 之前连续 [preCount] 条参考点。
  /// 大序号（数千/上万）同样适用：窗口始终是 `[nativeStart-preCount, nativeStart)`。
  Future<({List<double?> originals, double prevGlucoseVal, int preIndex})?>
      _buildNativePrevWindow({
    required String cgmSn,
    required int nativeStart,
    required int preCount,
    required List<MeasurementData> batchThresholdPart,
  }) async {
    if (nativeStart <= preCount) {
      LogUtil().logD(
        tag: TAG,
        msg: 'nativeStart=$nativeStart too small for prev window of $preCount',
      );
      return null;
    }
    final int prevStart = nativeStart - preCount;

    // index -> (originalValue, glucoseValue)
    final Map<int, ({double? original, double glucose})> byIndex = {};

    // 本地：[nativeStart-preCount, nativeStart)，与序号大小无关
    final List<CgmDataData> glucoseLocal =
        await DBUtil().getCgmGlucoseLimit(cgmSn, preCount, nativeStart);
    for (final CgmDataData g in glucoseLocal) {
      if (g.index >= prevStart && g.index < nativeStart) {
        byIndex[g.index] = (original: g.originalValue, glucose: g.value);
        LogUtil().logD(tag: TAG, msg: 'prev from local $g');
      }
    }

    // 本批阈值段补齐窗口内缺口（如 25、26 尚未入库）
    for (final MeasurementData m in batchThresholdPart) {
      final int idx = m.timeOffset ?? 0;
      if (idx >= prevStart && idx < nativeStart) {
        final double glu = thresholdValueCheck(m.originalValue);
        byIndex[idx] = (original: m.originalValue, glucose: glu);
        LogUtil().logD(
          tag: TAG,
          msg: 'prev from batch originalValue=${m.originalValue}, timeOffset=$idx',
        );
      }
    }

    final List<double?> originals = List<double?>.filled(preCount, 0.0);
    double prevGlucoseVal = 0.0;
    int preIndex = prevStart + preCount - 1;
    for (int i = 0; i < preCount; i++) {
      final int idx = prevStart + i;
      final point = byIndex[idx];
      if (point == null) {
        LogUtil().logD(
          tag: TAG,
          msg: 'prev window incomplete: missing index=$idx '
              '(need [$prevStart, $nativeStart), have=${byIndex.keys.toList()..sort()})',
        );
        return null;
      }
      originals[i] = point.original;
      prevGlucoseVal = point.glucose;
      preIndex = idx;
    }
    LogUtil().logD(
      tag: TAG,
      msg: 'prev window ok: [$prevStart, $nativeStart) preIndex=$preIndex '
          '(works for large seq as relative window)',
    );
    return (
      originals: originals,
      prevGlucoseVal: prevGlucoseVal,
      preIndex: preIndex,
    );
  }

  // 历史数据sdk本地算法过滤
  Future<void> historicalDataAlgorithmFilter(
    List<MeasurementData> rawList,
    String deviceName,
    String macAddress,
  ) async {
    final List<CgmDataData> finalCgmGlu = [];
    HSPatientModelData? patient;
    try {
      patient = await DBUtil().getSinglePatient();
      if (patient == null) {
        LogUtil().logD(tag: TAG, msg: 'no bind patient, no need process historical data');
        return;
      }
      if (rawList.isEmpty) {
        LogUtil().logD(tag: TAG, msg: 'no historical glucose');
        return;
      }

      final int preCount = EaglenosCgmConstant.eaglenosPreCount;
      final int algoBoundary = _algoBoundaryIndex;
      final int firstHistoricalDataSeq = rawList.first.timeOffset ?? 0;
      final int lastHistoricalSeq = rawList.last.timeOffset ?? 0;
      LogUtil().logD(
        tag: TAG,
        msg: 'historicalData, firstSeq=$firstHistoricalDataSeq, '
            'lastSeq=$lastHistoricalSeq, algoBoundary=$algoBoundary',
      );

      // 整批都在算法边界内：全部阈值入库（含暖机与正式前 6 条）
      if (lastHistoricalSeq <= algoBoundary) {
        LogUtil().logD(tag: TAG, msg: 'lastHistoricalSeq=$lastHistoricalSeq <= boundary, threshold only');
        _appendThresholdOnlyGlucose(finalCgmGlu, patient, rawList);
        return;
      }

      // 按序号拆分：与 firstSeq 大小无关，大序号时 thresholdPart 通常为空
      final List<MeasurementData> thresholdPart = <MeasurementData>[];
      final List<MeasurementData> nativePart = <MeasurementData>[];
      for (final MeasurementData item in rawList) {
        final int seq = item.timeOffset ?? 0;
        if (seq <= algoBoundary) {
          thresholdPart.add(item);
        } else {
          nativePart.add(item);
        }
      }

      _appendThresholdOnlyGlucose(finalCgmGlu, patient, thresholdPart);

      if (nativePart.isEmpty) {
        return;
      }

      final int nativeStart = nativePart.first.timeOffset ?? 0;
      final prev = await _buildNativePrevWindow(
        cgmSn: patient.cgmSn,
        nativeStart: nativeStart,
        preCount: preCount,
        batchThresholdPart: thresholdPart,
      );

      if (prev == null) {
        LogUtil().logD(
          tag: TAG,
          msg: 'insufficient prev for nativeStart=$nativeStart, fallback threshold for native',
        );
        _appendThresholdOnlyGlucose(finalCgmGlu, patient, nativePart);
        return;
      }

      final List<Map<String, dynamic>> originalValues =
          List<Map<String, dynamic>>.generate(nativePart.length, (i) {
        final MeasurementData item = nativePart[i];
        return <String, dynamic>{
          'originalValue': item.originalValue ?? 0.0,
          'timeOffset': item.getTimeOffset() ?? 0,
        };
      });

      LogUtil().logD(
        tag: TAG,
        msg: 'before native filter, thresholdNum=${finalCgmGlu.length}, '
            'nativeNum=${nativePart.length}, nativeStart=$nativeStart',
      );

      final String k2 = await LocalStorage.get(LocalStorageKey.EAGLENOS_K2) ?? '1.0';
      mK2 = double.parse(k2);
      mAddition = await LocalStorage.get(LocalStorageKey.EAGLENOS_ADDITION) ?? '';

      final Map<String, dynamic> filterMap = <String, dynamic>{
        'bluetoothName': deviceName,
        'macAddress': macAddress,
        'originalValues': originalValues,
        'prevOriginalValues': prev.originals,
        'prevGlucoseVal': prev.prevGlucoseVal,
        'preIndex': prev.preIndex,
        'mK2': mK2,
        'addition': mAddition,
      };
      LogUtil().logD(
        tag: TAG,
        msg: '修正血糖值传入参数: addition=$mAddition, preIndex=${prev.preIndex}',
      );

      final String gluResult = await BleChannel().correctEaglenosGlu(filterMap);
      final Map responseData = json.decode(gluResult);
      final String resultData = responseData['data'];
      final Map resultMap = json.decode(resultData);
      final List<dynamic> finalGluValues = resultMap['glucoseValue'];
      LogUtil().logD(tag: TAG, msg: 'native filter glu values num=${finalGluValues.length}');

      final int count = min(finalGluValues.length, nativePart.length);
      for (int i = 0; i < count; i++) {
        final dynamic rawValue = finalGluValues[i];
        double? convertedValue;
        if (rawValue is int) {
          convertedValue = rawValue.toDouble();
        } else if (rawValue is double) {
          convertedValue = rawValue;
        } else if (rawValue is String) {
          convertedValue = double.tryParse(rawValue) ?? 0.0;
        } else {
          convertedValue = 0.0;
        }
        final double value = thresholdValueCheck(convertedValue);
        finalCgmGlu.add(generateCgmGlucose(patient, nativePart[i], value));
      }
      // SDK 返回条数不足时，剩余点阈值落库，避免空洞
      if (count < nativePart.length) {
        LogUtil().logD(
          tag: TAG,
          msg: 'native filter shorter than batch: $count < ${nativePart.length}, threshold rest',
        );
        _appendThresholdOnlyGlucose(
          finalCgmGlu,
          patient,
          nativePart.sublist(count),
        );
      }
      LogUtil().logD(tag: TAG, msg: 'after native filter, glucose values num=${finalCgmGlu.length}');
    } catch (e, st) {
      LogUtil().logE(tag: TAG, msg: 'historicalDataAlgorithmFilter error: $e\n$st');
      // 异常时若尚未写入任何点，尽量阈值落库本批，避免永久丢数
      if (finalCgmGlu.isEmpty && rawList.isNotEmpty && patient != null) {
        try {
          _appendThresholdOnlyGlucose(finalCgmGlu, patient, rawList);
        } catch (_) {}
      }
    } finally {
      await readHistoricalGlucoseFinish(finalCgmGlu, patient: patient);
    }
  }

  Future<void> requestHistorical(int index, String deviceName,String macAddress) async {
    if (index >= 0 && index <= 65535) {
      await requestFirmwareVersion(deviceName,macAddress);
      Uint8List data = Uint8List.fromList([(index >> 8) & 0xFF, index & 0xFF]);
      Uint8List commandList = constructRequest(data, DEFAULT_EXTEND_BYTES, 7);
      await _writeCgmCommand(
        deviceName: deviceName,
        macAddress: macAddress,
        commandHex: HexUtil.bytesToHexString(commandList),
      );
    }
  }

  //获取设备版本号
  Future<bool> requestFirmwareVersion(String deviceName,String macAddress) async {
    versionCompleter = Completer<bool>();
    await _writeCgmCommand(
      deviceName: deviceName,
      macAddress: macAddress,
      commandHex: getFirmwareVersionHex(),
    );
    return versionCompleter?.future ?? true;
  }

  String getFirmwareVersionHex() {
    Uint8List commandList = constructRequest(Uint8List(0), DEFAULT_EXTEND_BYTES, -1);
    return HexUtil.bytesToHexString(commandList);
  }

  Future<void> readHistoricalGlucoseFinish(List<CgmDataData> cgmGlu, {HSPatientModelData? patient}) async {
    LogUtil().logD(tag: TAG, msg: 'read historical glucose finish');
    mReadingCgmHistory = false;
    historicalDataBuffer.clear();
    if(!(historyCompleter?.isCompleted ?? true)) {
      historyCompleter?.complete(true);
    }
    if (cgmGlu.isNotEmpty) {
      //本地保存
      List<CgmDataCompanion> companionList = [];
      final String sn = patient?.cgmSn ?? cgmGlu.first.cgmSN;
      for (var cgmData in cgmGlu) {
        CgmDataData cgmDataData = CgmDataData(
            patientId: patient?.patientId ?? cgmData.patientId, index: cgmData.index,
            value: cgmData.value, measureTime: cgmData.measureTime,
            dataType: cgmData.dataType,
            cgmSN: cgmData.cgmSN.isNotEmpty ? cgmData.cgmSN : sn,
            originalValue: cgmData.originalValue,startTime: mStartTime,
            manufactor: EquipmentType.EQUIPMENT_EAGLENOS, needUpload: true);
        CgmDataCompanion companion = cgmDataData.toCompanion(false);
        companionList.add(companion);
      }
      await DBUtil().insertCgmDataList(companionList, sn);
      EventBus().emit(EventBusName.EAGLENOS_REFRESH_HISTORY_GLU);
    }
  }

  //获取要保存的血糖数据
  CgmDataData generateCgmGlucose(HSPatientModelData? patient, MeasurementData data, double gluVal) {
    if((mStartTime ?? '').isEmpty) {
      mStartTime = patient?.cgmStartTime;
    }
    //原始值保留2位小数
    double originalValue = double.parse((data.getOriginalValue() ?? 0).toStringAsFixed(2));
    String measureTime = calculateMeasurementTime(data.getTimeOffset(), mStartTime);

    CgmDataData glucose = CgmDataData(patientId: patient?.patientId ?? -1,
        cgmSN: patient?.cgmSn ?? '', startTime: mStartTime,
        index: data.getTimeOffset() ?? 0, originalValue: originalValue,value: gluVal,
        measureTime: measureTime, dataType: 1, manufactor: EquipmentType.EQUIPMENT_EAGLENOS,
        needUpload: true);
    return glucose;
  }

  String calculateMeasurementTime(int? offset, String? startTime) {
    try {
      int startTimeMill = DateTime.parse(startTime ?? '').millisecondsSinceEpoch;
      return MyDateUtil.formatMillSecondsToMdHms(startTimeMill + (offset ?? 0) * mIntervalMills);
    } catch (e) {
      return '';
    }
  }

  double thresholdValueCheck(double? value) {
    //四舍五入保留2位小数
    double multiplier = pow(10, 2).toDouble();
    value = ((value ?? 0) * multiplier).roundToDouble() / multiplier;
    if (value <= EaglenosCgmConstant.GLU_VALUE_LOWER_LIMIT) {
      value = EaglenosCgmConstant.GLU_VALUE_LOWER_LIMIT;
    } else if (value >= EaglenosCgmConstant.GLU_VALUE_UPPER_LIMIT) {
      value = EaglenosCgmConstant.GLU_VALUE_UPPER_LIMIT;
    }
    return value;
  }

  Future<void> getDeviceStatus(String deviceName,String macAddress) async {
    Uint8List commandList = constructRequest(Uint8List(0), DEFAULT_EXTEND_BYTES, 0);
    await _writeCgmCommand(
      deviceName: deviceName,
      macAddress: macAddress,
      commandHex: HexUtil.bytesToHexString(commandList),
    );
  }

  Future<void> _writeCgmCommand({
    required String deviceName,
    required String macAddress,
    required String commandHex,
  }) async {
    if (commandHex.isEmpty) return;
    if (EaglenosCgmBridge.instance.isPlatformManaged) {
      await EaglenosCgmBridge.instance.writeCharacteristic(commandHex);
      return;
    }
    final writeEntity = BleChannel().cgmWriteServiceEntity;
    final Map<String, String> writeMap = {
      'bluetoothName': deviceName,
      'macAddress': macAddress,
      'serviceUUID': writeEntity?.serviceUUID ?? '',
      'characteristicUUID': writeEntity?.characteristicUUID ?? '',
      'command': commandHex,
    };
    await BleChannel().writeCharacteristic(writeMap);
  }
}