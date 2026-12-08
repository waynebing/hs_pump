import 'dart:async';

import 'package:mobile_scanner/mobile_scanner.dart';

class ScanState {
  ScanState() {
    ///Initialize variables
  }

  Barcode? barcode;
  String hospitalId = '';
  String hospitalName = '';
  String deptId = '';
  String deptName = '';
  String doctorId = '';
  String doctorName = '';
  String codeType = '';
  String barcodeStart = 'http://patientmp.hesicare.cn/qrcode/patient';

  int pageFrom = 0;

  String cgmBarcodeStart = 'https://www.eaglenos.com';

  Completer<bool> completer = Completer<bool>();
  Future<bool>? future;
  bool showScanner = false;
  bool isLeavingPage = false;
}
