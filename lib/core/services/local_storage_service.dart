import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../errors/app_exception.dart';

/// Manages Hive CE initialization and box access (local source of truth).
class LocalStorageService {
  bool _initialized = false;

  bool get isInitialized => _initialized;

  Future<void> init({String? subDir}) async {
    if (_initialized) return;
    try {
      await Hive.initFlutter(subDir);
      for (final boxName in AppConstants.allBoxes) {
        if (!Hive.isBoxOpen(boxName)) {
          await Hive.openBox<dynamic>(boxName);
        }
      }
      _initialized = true;
    } catch (e) {
      throw StorageException(
        'Failed to initialize local storage.',
        cause: e,
      );
    }
  }

  Box<dynamic> box(String name) {
    if (!_initialized || !Hive.isBoxOpen(name)) {
      throw StorageException('Local storage box "$name" is not open.');
    }
    return Hive.box<dynamic>(name);
  }

  Box<dynamic> get preferencesBox => box(AppConstants.boxPreferences);

  ThemeMode loadThemeMode() {
    if (!_initialized) return ThemeMode.light;
    final raw = preferencesBox.get(AppConstants.prefThemeMode) as String?;
    return switch (raw) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    if (!_initialized) return;
    await preferencesBox.put(AppConstants.prefThemeMode, mode.name);
  }

  bool get hasSeenOnboarding {
    if (!_initialized) return false;
    return (preferencesBox.get(AppConstants.prefHasSeenOnboarding) as bool?) ??
        false;
  }

  Future<void> setHasSeenOnboarding(bool value) async {
    if (!_initialized) return;
    await preferencesBox.put(AppConstants.prefHasSeenOnboarding, value);
  }

  Future<void> close() async {
    await Hive.close();
    _initialized = false;
  }
}
