import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/controllers/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('light, dark and system preferences persist', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = ThemeController();
    await controller.loadTheme();

    await controller.setPreference(ThemePreference.dark);
    expect(controller.themeMode, ThemeMode.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('themePreference'), 'dark');

    await controller.setPreference(ThemePreference.light);
    expect(controller.themeMode, ThemeMode.light);
    await controller.setPreference(ThemePreference.system);
    expect(controller.themeMode, ThemeMode.system);
    controller.dispose();
  });

  test('legacy darkMode preference migrates backward compatibly', () async {
    SharedPreferences.setMockInitialValues({'darkMode': true});
    final controller = ThemeController();
    await controller.loadTheme();

    expect(controller.preference, ThemePreference.dark);
    expect(controller.themeMode, ThemeMode.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('themePreference'), 'dark');
    controller.dispose();
  });

  test('restores saved preference after controller recreation', () async {
    SharedPreferences.setMockInitialValues({'themePreference': 'light'});
    final controller = ThemeController();
    await controller.loadTheme();
    expect(controller.preference, ThemePreference.light);
    expect(controller.isDark, isFalse);
    controller.dispose();
  });
}
