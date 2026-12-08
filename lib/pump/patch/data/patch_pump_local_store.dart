import 'dart:convert';

import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_models.dart';
import 'package:ecare_health_flutter/pump/patch/domain/patch_pump_sn.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class PatchPumpLocalStore {
  Future<PatchPumpPersistedState?> load(String sn);
  Future<void> save(String sn, PatchPumpPersistedState state);
  Future<void> clear(String sn);
  Future<PatchPumpBoundIdentity?> loadLastIdentity();
  Future<void> saveLastIdentity(PatchPumpBoundIdentity identity);
  Future<void> clearLastIdentity();
}

class PatchPumpBoundIdentity {
  const PatchPumpBoundIdentity({required this.sn, required this.mac});

  final String sn;
  final String mac;

  bool get isValid => sn.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'sn': sn,
        'mac': mac,
      };

  factory PatchPumpBoundIdentity.fromJson(Map<String, dynamic> json) {
    return PatchPumpBoundIdentity(
      sn: (json['sn'] as String? ?? '').trim().toUpperCase(),
      mac: (json['mac'] as String? ?? '').trim().toUpperCase(),
    );
  }
}

class SharedPreferencesPatchPumpLocalStore implements PatchPumpLocalStore {
  SharedPreferencesPatchPumpLocalStore(this._preferences);

  static const String _prefix = 'patch_pump.runtime.v1.';
  static const String _identityKey = 'patch_pump.last_identity.v1';
  final SharedPreferences _preferences;

  static Future<SharedPreferencesPatchPumpLocalStore> create() async {
    return SharedPreferencesPatchPumpLocalStore(
      await SharedPreferences.getInstance(),
    );
  }

  String _storageKey(String sn) =>
      PatchPumpSn.normalize(sn) ?? sn.trim().toUpperCase();

  @override
  Future<PatchPumpPersistedState?> load(String sn) async {
    if (sn.trim().isEmpty) return null;
    final raw = _preferences.getString('$_prefix${_storageKey(sn)}');
    if (raw == null || raw.isEmpty) return null;
    try {
      return PatchPumpPersistedState.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<void> save(String sn, PatchPumpPersistedState state) async {
    if (sn.trim().isEmpty) return;
    await _preferences.setString(
      '$_prefix${_storageKey(sn)}',
      jsonEncode(state.toJson()),
    );
  }

  @override
  Future<void> clear(String sn) async {
    if (sn.trim().isEmpty) return;
    await _preferences.remove('$_prefix${_storageKey(sn)}');
  }

  @override
  Future<PatchPumpBoundIdentity?> loadLastIdentity() async {
    final raw = _preferences.getString(_identityKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final identity = PatchPumpBoundIdentity.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      return identity.isValid ? identity : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> saveLastIdentity(PatchPumpBoundIdentity identity) async {
    if (!identity.isValid) return;
    await _preferences.setString(_identityKey, jsonEncode(identity.toJson()));
  }

  @override
  Future<void> clearLastIdentity() async {
    await _preferences.remove(_identityKey);
  }
}

class MemoryPatchPumpLocalStore implements PatchPumpLocalStore {
  final Map<String, PatchPumpPersistedState> _values = {};
  PatchPumpBoundIdentity? _lastIdentity;

  String _storageKey(String sn) =>
      PatchPumpSn.normalize(sn) ?? sn.trim().toUpperCase();

  @override
  Future<PatchPumpPersistedState?> load(String sn) async =>
      _values[_storageKey(sn)];

  @override
  Future<void> save(String sn, PatchPumpPersistedState state) async {
    _values[_storageKey(sn)] = state;
  }

  @override
  Future<void> clear(String sn) async {
    _values.remove(_storageKey(sn));
  }

  @override
  Future<PatchPumpBoundIdentity?> loadLastIdentity() async => _lastIdentity;

  @override
  Future<void> saveLastIdentity(PatchPumpBoundIdentity identity) async {
    if (!identity.isValid) return;
    _lastIdentity = identity;
  }

  @override
  Future<void> clearLastIdentity() async {
    _lastIdentity = null;
  }
}
