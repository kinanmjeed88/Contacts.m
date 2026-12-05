import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted light/dark preference shared by every screen of the studio.
///
/// The controller is intentionally dependency-injected: production code uses
/// the singleton [ThemeController.instance] while widget tests can construct a
/// fresh controller (optionally with a storage stub) without touching disk.
class ThemeController extends ChangeNotifier {
  ThemeController._({
    required SharedPreferences? preferences,
    ThemeMode initialMode = ThemeMode.system,
  })  : _preferences = preferences,
        _mode = initialMode;

  static const String preferenceKey = 'kutub_theme_mode';

  static final ThemeController instance = ThemeController._(
    preferences: null,
  );

  SharedPreferences? _preferences;
  ThemeMode _mode;
  bool _loaded = false;

  /// Loads the persisted preference exactly once. Storage failures (desktop or
  /// CI environments without a preferences backend) silently fall back to the
  /// system theme instead of blocking startup.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      _preferences ??= await SharedPreferences.getInstance();
      final stored = _preferences!.getString(preferenceKey);
      final parsed = _parse(stored);
      if (parsed != null && parsed != _mode) {
        _mode = parsed;
        notifyListeners();
      }
    } catch (_) {
      // Missing platform implementation — keep the system default.
    }
  }

  ThemeMode get mode => _mode;

  bool get isDarkMode {
    if (_mode == ThemeMode.system) {
      final platform = WidgetsBinding.instance.platformDispatcher.platformBrightness;
      return platform == Brightness.dark;
    }
    return _mode == ThemeMode.dark;
  }

  /// Toggles between an explicit light and dark theme, then persists it.
  Future<void> toggle() async {
    await setMode(isDarkMode ? ThemeMode.light : ThemeMode.dark);
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    try {
      _preferences ??= await SharedPreferences.getInstance();
      await _preferences!.setString(preferenceKey, mode.name);
    } catch (_) {
      // Persisting is best-effort; the in-memory choice still applies.
    }
  }

  /// Useful for tests: replaces any previously cached preferences instance.
  @visibleForTesting
  void debugAttachPreferences(SharedPreferences preferences) {
    _preferences = preferences;
  }

  /// Restores the pristine singleton state so one test cannot leak a theme
  /// choice (or the "already loaded" latch) into the next one.
  @visibleForTesting
  void debugReset({ThemeMode mode = ThemeMode.system}) {
    _preferences = null;
    _loaded = false;
    _mode = mode;
  }

  static ThemeMode? _parse(String? raw) {
    if (raw == null) return null;
    for (final mode in ThemeMode.values) {
      if (mode.name == raw) return mode;
    }
    return null;
  }
}
