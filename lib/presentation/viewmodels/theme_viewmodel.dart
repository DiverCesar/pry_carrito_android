import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/haptic_helper.dart';

class ThemeViewModel extends ChangeNotifier {
  static const _prefKey = 'htmlstore_theme_mode';
  static const _hapticsPrefKey = 'htmlstore_haptics_enabled';

  ThemeMode _themeMode = ThemeMode.system;
  bool _hapticsEnabled = true;

  ThemeMode get themeMode => _themeMode;
  bool get hapticsEnabled => _hapticsEnabled;

  Future<void> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    _themeMode = switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    _hapticsEnabled = prefs.getBool(_hapticsPrefKey) ?? true;
    HapticHelper.enabled = _hapticsEnabled;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final encoded = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await prefs.setString(_prefKey, encoded);
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    _hapticsEnabled = enabled;
    HapticHelper.enabled = enabled;
    notifyListeners();
    if (enabled) {
      await HapticHelper.selection();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hapticsPrefKey, enabled);
  }
}
