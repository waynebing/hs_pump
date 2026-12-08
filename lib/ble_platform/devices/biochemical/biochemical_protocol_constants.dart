/// Biochemical analyzer BLE constants (shared FFF0 service with patch pump).
class BiochemicalProtocolConstants {
  BiochemicalProtocolConstants._();

  static const String serviceUuid = '0000fff0-0000-1000-8000-00805f9b34fb';
  static const String notifyCharacteristic =
      '0000fff1-0000-1000-8000-00805f9b34fb';
  static const String writeCharacteristic =
      '0000fff2-0000-1000-8000-00805f9b34fb';

  static const int packetHeader = 0x02;
  static const int packetEnd = 0x03;
  static const int cmdMeasureData = 0x01;
  static const int cmdStep = 0x02;
  static const int cmdAbnormalInfo = 0x03;

  static const String nameFilter = 'HS8';
}
