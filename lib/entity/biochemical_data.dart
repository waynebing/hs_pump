//血脂/其他 历史数据
class BiochemicalData {
  //数据类型 1:血脂 2:尿酸 3:血酮
  int? type;
  //测量序号
  int? index;
  //测量时间
  String? measureTime;
  //总胆固醇 2位小数（mmol/l）
  double? mTc;
  //甘油三酯 2位小数 （mmol/l）
  double? mTg;
  //高密度脂蛋白胆固醇 2位小数 （mmol/l）
  double? mHdlC;
  //低密度脂蛋白胆固醇 2位小数 （mmol/l）
  double? mLdlC;
  //总胆固醇除以高密度脂蛋白胆固醇 2位小数
  double? mTcHdlC;
  //测量温度 1位小数
  double? mTemperature;
  //设备SN号
  String? deviceSN;
  //患者id
  int? patientId;
  //是否是质控
  bool? isQc;
  //测量值
  double? value;
}