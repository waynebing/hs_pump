/// Filters BlePlatform scan results for Eaglenos CGM devices.
class EaglenosCgmScanFilter {
  const EaglenosCgmScanFilter();

  bool matches({required String name, required String mac}) {
    if (name.isEmpty || mac.isEmpty) return false;
    return name.toLowerCase().startsWith('eaglenos cgm');
  }
}
