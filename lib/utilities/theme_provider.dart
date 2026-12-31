import 'package:flutter/material.dart';
import '../services/hive_service.dart';
import 'app_theme.dart';

class ThemeProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.dark;
  bool _isOledTheme = true;

  ThemeProvider() {
    _loadThemePreference();
  }

  ThemeMode get themeMode => _themeMode;
  bool get isOledTheme => _isOledTheme;
  ThemeData get activeTheme =>
      _isOledTheme ? AppTheme.oledTheme : AppTheme.darkTheme;

  Future<void> _loadThemePreference() async {
    try {
      final saved = await HiveService().getOledTheme();
      if (saved != null && saved != _isOledTheme) {
        _isOledTheme = saved;
        notifyListeners();
      }
    } catch (_) {
      // Hive may not be initialized in isolated unit tests
    }
  }

  Future<void> setOledTheme(bool enabled) async {
    if (_isOledTheme == enabled) return;
    _isOledTheme = enabled;
    notifyListeners();
    try {
      await HiveService().saveOledTheme(enabled);
    } catch (_) {}
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  bool get isDarkMode {
    if (_themeMode == ThemeMode.system) {
      final window = WidgetsBinding.instance.platformDispatcher;
      return window.platformBrightness == Brightness.dark;
    }
    return _themeMode == ThemeMode.dark;
  }
}
