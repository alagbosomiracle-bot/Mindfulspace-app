import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ThemePreference { light, dark, system }

class ThemeController extends ChangeNotifier with WidgetsBindingObserver {
  static const _preferenceKey = 'themePreference';
  static const _legacyDarkModeKey = 'darkMode';

  ThemePreference _preference = ThemePreference.system;
  bool _isDark = false;
  bool _isLoaded = false;
  bool _isDisposed = false;
  Future<void> _preferenceWrites = Future.value();

  ThemePreference get preference => _preference;
  bool get isDark => _isDark;
  bool get isLoaded => _isLoaded;

  ThemeController() {
    WidgetsBinding.instance.addObserver(this);
    loadTheme();
  }

  Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPreference = prefs.getString(_preferenceKey);

    if (savedPreference != null) {
      _preference = ThemePreference.values.firstWhere(
        (value) => value.name == savedPreference,
        orElse: () => ThemePreference.system,
      );
    } else {
      final legacyDarkMode = prefs.getBool(_legacyDarkModeKey);
      _preference = legacyDarkMode == null
          ? ThemePreference.system
          : legacyDarkMode
          ? ThemePreference.dark
          : ThemePreference.light;
      await prefs.setString(_preferenceKey, _preference.name);
    }

    _updateResolvedBrightness();
    _isLoaded = true;
    if (!_isDisposed) notifyListeners();
  }

  void _updateResolvedBrightness() {
    if (_preference == ThemePreference.dark) {
      _isDark = true;
    } else if (_preference == ThemePreference.light) {
      _isDark = false;
    } else {
      _isDark =
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
    }
  }

  Future<void> setPreference(ThemePreference preference) {
    final write = _preferenceWrites.then((_) async {
      if (_isDisposed || _preference == preference) return;
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_preferenceKey, preference.name)) {
        throw StateError('Appearance preference could not be persisted.');
      }
      if (_isDisposed) return;
      _preference = preference;
      _updateResolvedBrightness();
      notifyListeners();
    });
    _preferenceWrites = write.catchError((Object _) {});
    return write;
  }

  ThemeMode get themeMode {
    if (_preference == ThemePreference.system) return ThemeMode.system;
    return _isDark ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> toggleTheme() async {
    await setPreference(_isDark ? ThemePreference.light : ThemePreference.dark);
  }

  @override
  void didChangePlatformBrightness() {
    if (_preference != ThemePreference.system) return;
    _updateResolvedBrightness();
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
