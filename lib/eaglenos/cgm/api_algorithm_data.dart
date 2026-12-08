class ApiAlgorithmData {
  String? connCode;
  String? k1;
  String? b1;
  String? t1;
  String? kv;
  String? b0;
  String? tc;
  String? e1;

  ApiAlgorithmData({
    required this.k1,
    required this.b1,
    required this.t1,
    required this.kv,
    required this.b0,
    required this.tc,
    required this.e1,
    required this.connCode,
  });

  // Getter方法在Dart中是自动提供的，因为字段是公共的
  String? getConnCode() => connCode;

  String? getK1() => k1;

  String? getB1() => b1;

  String? getT1() => t1;

  String? getKv() => kv;

  String? getB0() => b0;

  String? getTc() => tc;

  String? getE1() => e1;

  // Setter方法
  void setConnCode(String connCode) {
    this.connCode = connCode;
  }

  void setK1(String k1) {
    this.k1 = k1;
  }

  void setB1(String b1) {
    this.b1 = b1;
  }

  void setT1(String t1) {
    this.t1 = t1;
  }

  void setKv(String kv) {
    this.kv = kv;
  }

  void setB0(String b0) {
    this.b0 = b0;
  }

  void setTc(String tc) {
    this.tc = tc;
  }

  void setE1(String e1) {
    this.e1 = e1;
  }
}
