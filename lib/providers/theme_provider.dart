import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeMode { dark, light, system }

extension AppThemeModeX on AppThemeMode {
  String get spokenLabel => switch (this) {
        AppThemeMode.dark => 'dark',
        AppThemeMode.light => 'light',
        AppThemeMode.system => 'system',
      };

  ThemeMode get materialMode => switch (this) {
        AppThemeMode.dark => ThemeMode.dark,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.system => ThemeMode.system,
      };
}

class ThemeProvider extends ChangeNotifier {
  ThemeProvider() {
    _load();
  }

  static const String _prefsKey = 'theme_mode_v1';

  AppThemeMode _mode = AppThemeMode.dark;
  AppThemeMode get mode => _mode;
  ThemeMode get materialMode => _mode.materialMode;

  Future<void> setMode(AppThemeMode m) async {
    if (m == _mode) return;
    _mode = m;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, m.name);
    } catch (e) {
      debugPrint('[Theme] persist failed: $e');
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final m = AppThemeMode.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => AppThemeMode.dark,
      );
      if (m != _mode) {
        _mode = m;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[Theme] load failed: $e');
    }
  }

  String? tryHandleVoiceCommand(String text) {
    final s = text.toLowerCase();
    final wantsDark = RegExp(
            r'\b(dark|night|black)\b.*\b(mode|theme)\b|'
            r'\b(mode|theme)\b.*\b(dark|night|black)\b|'
            r'^\s*(dark|night)\s*(mode|theme)?\s*$')
        .hasMatch(s);
    final wantsLight = RegExp(
            r'\b(light|day|white|bright)\b.*\b(mode|theme)\b|'
            r'\b(mode|theme)\b.*\b(light|day|white|bright)\b|'
            r'^\s*(light|day)\s*(mode|theme)?\s*$')
        .hasMatch(s);
    final wantsSystem = RegExp(
            r'\b(system|auto|automatic|default)\b\s*(mode|theme)?')
        .hasMatch(s);
    final wantsToggle = RegExp(
            r'\b(toggle|switch|change|flip)\b.*\b(theme|mode)\b')
        .hasMatch(s);

    if (wantsDark) {
      setMode(AppThemeMode.dark);
      return 'Dark theme on.';
    }
    if (wantsLight) {
      setMode(AppThemeMode.light);
      return 'Light theme on.';
    }
    if (wantsSystem) {
      setMode(AppThemeMode.system);
      return 'Theme follows the system setting.';
    }
    if (wantsToggle) {
      final next = _mode == AppThemeMode.dark
          ? AppThemeMode.light
          : AppThemeMode.dark;
      setMode(next);
      return '${next.spokenLabel} theme on.';
    }
    return null;
  }
}
