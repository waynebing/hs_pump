class DeviceStatus {
  int? timeOffset;
  int? firstMeasurementAfterReset;
  int? resetSource;

  DeviceStatus(List<int> data) {
    if (data.length >= 5) {
      timeOffset = (data[0] & 255) << 8 | data[1] & 255;
      firstMeasurementAfterReset = (data[2] & 255) << 8 | data[3] & 255;
      resetSource = data[4] & 255;
    } else {
      timeOffset = 0;
      firstMeasurementAfterReset = 0;
      resetSource = 0;
    }
  }

  @override
  String toString() {
    return 'DeviceStatus{timeOffset=$timeOffset, firstMeasurementAfterReset=$firstMeasurementAfterReset, resetSource=$resetSource}';
  }
}