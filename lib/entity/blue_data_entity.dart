class BleDataEntity {
  //数据类型 1:血糖  2:血脂  3:尿酸  4:血酮
  int? type;
  //数据下标
  int? index;
  //是否是质控值
  bool? isQC;
  //测量值
  double? value;
  //总胆固醇
  double? tc;
  //甘油三酯
  double? tg;
  //高密度胆固醇
  double? hdlc;
  //低密度胆固醇
  double? ldlc;
  double? tcHdlc;
  String? measureTime;
}