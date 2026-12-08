enum PumpBindScanOwner { utouch, patchPump }

class BleScanLease {
  PumpBindScanOwner? _owner;

  PumpBindScanOwner? get owner => _owner;
  bool get isActive => _owner != null;

  bool acquire(PumpBindScanOwner owner) {
    if (_owner != null && _owner != owner) return false;
    _owner = owner;
    return true;
  }

  bool release(PumpBindScanOwner owner) {
    if (_owner != owner) return false;
    _owner = null;
    return true;
  }
}
