/// 输注状态（协议 5.1）。
class PumpDeliveryStatus {
  const PumpDeliveryStatus({
    required this.status,
    required this.squareWaveSwitch,
  });

  final int status;
  final int squareWaveSwitch;

  bool get paused => status == 1;

  @override
  String toString() {
    return 'DeliveryStatus{${paused ? '暂停' : '恢复/输注'}, '
        'squareWaveSwitch=${squareWaveSwitch == 1 ? '开' : '关'}}';
  }
}
