class AlgorithmStruct {
  int? k1;
  int? b1;
  int? t1;
  int? kv;
  int? b0;
  int? tc;
  int? e1;
  int? k1Flag;

  AlgorithmStruct({
    this.k1,
    this.b1,
    this.t1,
    this.kv,
    this.b0,
    this.tc,
    this.e1,
  });

  AlgorithmStruct.fromBytes(List<int> data)
      : k1 = data.length < 14 ? 0 : ((data[0] << 8) | (data[1] & 0xFF)),
        b1 = data.length < 14 ? 0 : ((data[2] << 8) | (data[3] & 0xFF)),
        t1 = data.length < 14 ? 0 : ((data[4] << 8) | (data[5] & 0xFF)),
        kv = data.length < 14 ? 0 : ((data[6] << 8) | (data[7] & 0xFF)),
        b0 = data.length < 14 ? 0 : ((data[8] << 8) | (data[9] & 0xFF)),
        tc = data.length < 14 ? 0 : data[10],
        e1 = data.length < 14 ? 0 : ((data[11] << 8) | (data[12] & 0xFF)),
        k1Flag = data.length < 14 ? 0 : data[13];

  @override
  String toString() {
    return 'AlgorithmStruct{k1=$k1, b1=$b1, t1=$t1, kv=$kv, b0=$b0, tc=$tc, e1=$e1, k1Flag=$k1Flag}';
  }

  int getK1() => k1 ?? 0;
  int getB1() => b1 ?? 0;
  int getT1() => t1 ?? 0;
  int getKv() => kv ?? 0;
  int getB0() => b0 ?? 0;
  int getTc() => tc ?? 0;
  int getE1() => e1 ?? 0;
  int getK1Flag() => k1Flag ?? 0;

  void setK1(int value) => k1 = value;
  void setB1(int value) => b1 = value;
  void setT1(int value) => t1 = value;
  void setKv(int value) => kv = value;
  void setB0(int value) => b0 = value;
  void setTc(int value) => tc = value;
  void setE1(int value) => e1 = value;
  void setK1Flag(int value) => k1Flag = value;
}
