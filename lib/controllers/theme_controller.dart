
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ChangeNotifier {
  bool _isDark = false;
  bool _isLoaded = false;

  bool get isDark => _isDark;
  bool get isLoaded => _isLoaded;

  ThemeController() {
    loadTheme();
  }

  Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();

    _isDark = prefs.getBool('darkMode') ?? false;
    _isLoaded = true;

    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _isDark = !_isDark;

    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('darkMode', _isDark);
  }
}
