import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:ecare_health_flutter/appconfig.dart';
import 'package:ecare_health_flutter/common_plugin/common_utils/local_storage_util.dart';
import 'package:ecare_health_flutter/logcat/date_time_util.dart';
import 'package:ecare_health_flutter/logcat/logcat_plugin.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

class LogUtil {
  static final LogUtil _singleton = LogUtil._init();

  final String saveStorage = 'logLocalFile';

  File? _logFile;

  /// 当前日志文件对应的本地日期（yyyy-MM-dd）
  String? _currentLogDay;

  ///日志文件夹
  String? _logRootDir;

  Map<String, String> _localFileMap = {};

  ///失效时间(天)
  int _expireTime = 30;

  ///单个文件大小
  int _limitSize = 1024 * 1024 * 2;

  String? _packageVersion;

  /// 串行化磁盘写入，避免并发 `_log` 交错导致文件状态错乱
  Future<void> _writeQueue = Future<void>.value();

  static LogUtil _getInstance() {
    return _singleton;
  }

  factory LogUtil() {
    return _getInstance();
  }

  LogUtil._init();

  Future initLog() async {
    await _getDeviceInfo();
    await _getRootPath();
    await _checkFileExpire();
    await _initFile();
    initChannel();
  }

  void logV({required String tag, required String msg}) {
    _enqueueLog('V', tag, msg);
  }

  void logI({required String tag, required String msg}) {
    _enqueueLog('I', tag, msg);
  }

  void logD({required String tag, required String msg}) {
    _enqueueLog('D', tag, msg);
  }

  void logW({required String tag, required String msg}) {
    _enqueueLog('W', tag, msg);
  }

  void logE({required String tag, required String msg}) {
    _enqueueLog('E', tag, msg);
  }

  static int _developerLogLevel(String type) {
    switch (type) {
      case 'E':
        return 1000;
      case 'W':
        return 900;
      case 'I':
        return 800;
      case 'D':
        return 700;
      default:
        return 500;
    }
  }

  void _enqueueLog(String type, String tag, String msg) {
    _writeQueue = _writeQueue
        .then((_) => _writeLogLine(type, tag, msg))
        .catchError((Object _, StackTrace __) {});
  }

  Future<void> _writeLogLine(String type, String tag, String msg) async {
    final String now = DateTimeUtil.formartNowDate();
    final String line = '$now -$type | $tag： $msg\n';
    // Debug / DEV / TEST 打到 Logcat；用 developer.log 让 Android Studio
    // 能按业务 tag（如 PatchPumpBleTransport）过滤，而不是只看到 I/flutter。
    if (kDebugMode || AppConfig.env == Env.TEST || AppConfig.env == Env.DEV) {
      developer.log(msg, name: tag, level: _developerLogLevel(type));
      debugPrint(line.trimRight());
    }

    final String today = DateTimeUtil.formartDate(0);
    if (_logFile == null || _currentLogDay != today) {
      await _initFile();
    }

    final File? file = _logFile;
    if (file == null) return;

    try {
      // 异步写盘，避免 writeAsStringSync 长时间占用 isolate（大量日志时减轻卡顿）
      await file.writeAsString(line, mode: FileMode.append);
    } on FileSystemException {
      await _initFile();
      final File? retry = _logFile;
      if (retry != null) {
        await retry.writeAsString(line, mode: FileMode.append);
      }
    }
  }

  ///检测日志文件是否失效,失效则删除
  Future _checkFileExpire() async {
    String? fileSaveMapStr = await LocalStorage.get(saveStorage);

    if (fileSaveMapStr == null ||
        fileSaveMapStr.isEmpty ||
        Directory(_logRootDir!).listSync().isEmpty) {
      LocalStorage.remove(saveStorage);
      return;
    }

    final Map<String, String> fileSaveMap;
    try {
      final decoded = jsonDecode(fileSaveMapStr);
      if (decoded is! Map) {
        await LocalStorage.remove(saveStorage);
        return;
      }
      fileSaveMap = decoded.map<String, String>(
        (dynamic k, dynamic v) => MapEntry('$k', '$v'),
      );
    } catch (_) {
      await LocalStorage.remove(saveStorage);
      return;
    }

    if (fileSaveMap.isEmpty) {
      return;
    }

    final fileSaveMapCopy = Map<String, String>.of(fileSaveMap);

    fileSaveMapCopy.forEach((key, value) {
      final File expireFile = File(value);

      if (!expireFile.existsSync()) {
        fileSaveMap.remove(key);
        return;
      }

      if (expireFile.lengthSync() <= 0) {
        expireFile.deleteSync();
        fileSaveMap.remove(key);
        return;
      }

      final int? ms = int.tryParse(key);
      if (ms == null) {
        fileSaveMap.remove(key);
        return;
      }

      if (DateTime.now()
              .difference(DateTime.fromMillisecondsSinceEpoch(ms))
              .inDays >
          _expireTime) {
        expireFile.deleteSync();
        fileSaveMap.remove(key);
      }
    });

    await LocalStorage.save(saveStorage, jsonEncode(fileSaveMap));
    _localFileMap = Map<String, String>.from(fileSaveMap);
  }

  Future _getRootPath() async {
    if (Platform.isAndroid) {
      _logRootDir = '${(await getExternalStorageDirectory())!.path}/logs';
    } else {
      _logRootDir = '${(await getApplicationDocumentsDirectory()).path}/logs';
    }
    Directory rootDir = Directory(_logRootDir!);
    if (!rootDir.existsSync()) {
      rootDir.createSync(recursive: true);
    }
    if (kDebugMode || AppConfig.env == Env.TEST || AppConfig.env == Env.DEV) {
      debugPrint('_getRootPath === $_logRootDir $rootDir');
    }
  }

  _initFile() async {
    int timeStamp = DateTimeUtil.getTimeStamp();
    String timeStampStr = DateTimeUtil.formartDate(timeStamp);
    String filePath = '$_logRootDir/${timeStampStr}_version_$_packageVersion.log';
    _currentLogDay = timeStampStr;
    _logFile = File(filePath);
    if (!_logFile!.existsSync()) {
      _logFile!.createSync(recursive: true);
    }
    _localFileMap[timeStamp.toString()] = filePath;
    if (kDebugMode || AppConfig.env == Env.TEST || AppConfig.env == Env.DEV) {
      debugPrint('${_logFile!.existsSync()}');
    }
    await LocalStorage.save(saveStorage, jsonEncode(_localFileMap));
  }

  void setExpireTime(int value) {
    this._expireTime = value;
  }

  void setLimitSize(int value) {
    this._limitSize = value;
  }

  Future _getDeviceInfo() async {
    var packageInfo = await PackageInfo.fromPlatform();
    _packageVersion = '${packageInfo.version}_${packageInfo.buildNumber}';
  }

  initChannel() {
    LogcatPlugin.init(rootDir: _logRootDir!);
  }
}
