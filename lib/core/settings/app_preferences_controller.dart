import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/theme_controller.dart';
import '../../features/markup/domain/models/drawing_calibration.dart';
import '../../features/markup/domain/models/drawing_lifecycle.dart';

@immutable
class AppPreferencesState {
  final String engineerName;
  final UserRole userRole;
  final bool defaultStylusOnly;
  final bool defaultPressureEnabled;
  final bool offlineOnlyMode;
  final bool includeExportAppendix;
  final MeasurementUnit defaultMeasurementUnit;
  final DateTime? lastSyncAt;

  const AppPreferencesState({
    this.engineerName = 'Field Engineer',
    this.userRole = UserRole.fieldEngineer,
    this.defaultStylusOnly = false,
    this.defaultPressureEnabled = true,
    this.offlineOnlyMode = false,
    this.includeExportAppendix = true,
    this.defaultMeasurementUnit = MeasurementUnit.mm,
    this.lastSyncAt,
  });

  AppPreferencesState copyWith({
    String? engineerName,
    UserRole? userRole,
    bool? defaultStylusOnly,
    bool? defaultPressureEnabled,
    bool? offlineOnlyMode,
    bool? includeExportAppendix,
    MeasurementUnit? defaultMeasurementUnit,
    DateTime? lastSyncAt,
  }) {
    return AppPreferencesState(
      engineerName: engineerName ?? this.engineerName,
      userRole: userRole ?? this.userRole,
      defaultStylusOnly: defaultStylusOnly ?? this.defaultStylusOnly,
      defaultPressureEnabled: defaultPressureEnabled ?? this.defaultPressureEnabled,
      offlineOnlyMode: offlineOnlyMode ?? this.offlineOnlyMode,
      includeExportAppendix: includeExportAppendix ?? this.includeExportAppendix,
      defaultMeasurementUnit: defaultMeasurementUnit ?? this.defaultMeasurementUnit,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    );
  }
}

class AppPreferencesController extends StateNotifier<AppPreferencesState> {
  final SharedPreferences? _prefs;

  AppPreferencesController(this._prefs) : super(const AppPreferencesState()) {
    _load();
  }

  void _load() {
    final p = _prefs;
    if (p == null) return;
    final roleCode = p.getString('fd_user_role');
    final savedRole = UserRole.values.firstWhere(
      (r) => r.name == roleCode,
      orElse: () => UserRole.fieldEngineer,
    );
    state = AppPreferencesState(
      engineerName: p.getString('fd_engineer_name') ?? 'Field Engineer',
      userRole: savedRole,
      defaultStylusOnly: p.getBool('fd_stylus_only') ?? false,
      defaultPressureEnabled: p.getBool('fd_pressure_enabled') ?? true,
      offlineOnlyMode: p.getBool('fd_offline_only') ?? false,
      includeExportAppendix: p.getBool('fd_export_appendix') ?? true,
      defaultMeasurementUnit: MeasurementUnit.fromCode(p.getString('fd_default_unit')),
      lastSyncAt: DateTime.tryParse(p.getString('fd_last_sync') ?? ''),
    );
  }

  Future<void> setEngineerName(String name) async {
    final cleaned = name.trim().isEmpty ? 'Field Engineer' : name.trim();
    state = state.copyWith(engineerName: cleaned);
    await _prefs?.setString('fd_engineer_name', cleaned);
  }

  Future<void> setUserRole(UserRole role) async {
    state = state.copyWith(userRole: role);
    await _prefs?.setString('fd_user_role', role.name);
  }

  Future<void> setDefaultStylusOnly(bool value) async {
    state = state.copyWith(defaultStylusOnly: value);
    await _prefs?.setBool('fd_stylus_only', value);
  }

  Future<void> setDefaultPressureEnabled(bool value) async {
    state = state.copyWith(defaultPressureEnabled: value);
    await _prefs?.setBool('fd_pressure_enabled', value);
  }

  Future<void> setOfflineOnlyMode(bool value) async {
    state = state.copyWith(offlineOnlyMode: value);
    await _prefs?.setBool('fd_offline_only', value);
  }

  Future<void> setIncludeExportAppendix(bool value) async {
    state = state.copyWith(includeExportAppendix: value);
    await _prefs?.setBool('fd_export_appendix', value);
  }

  Future<void> setDefaultMeasurementUnit(MeasurementUnit unit) async {
    state = state.copyWith(defaultMeasurementUnit: unit);
    await _prefs?.setString('fd_default_unit', unit.name);
  }

  Future<void> markSynced([DateTime? when]) async {
    final ts = when ?? DateTime.now();
    state = state.copyWith(lastSyncAt: ts);
    await _prefs?.setString('fd_last_sync', ts.toIso8601String());
  }
}

final appPreferencesProvider =
    StateNotifierProvider<AppPreferencesController, AppPreferencesState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return AppPreferencesController(prefs);
});
