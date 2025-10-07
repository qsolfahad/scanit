// app_theme.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppTheme with ChangeNotifier {
  bool _isDarkMode = true;
  int _colorIndex = 0;

  bool get isDarkMode => _isDarkMode;
  int get colorIndex => _colorIndex;

  final List<Color> _lightColors = [
    const Color(0xFF581BFF),
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.pink,
  ];

  final List<Color> _darkColors = [
    const Color(0xFF581BFF),
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.pink,
  ];

  AppTheme() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _isDarkMode = prefs.getBool('dark_mode') ?? true;
    _colorIndex = prefs.getInt('color_scheme') ?? 0;
    notifyListeners();
  }

  Color get primaryColor {
    return _isDarkMode ? _darkColors[_colorIndex] : _lightColors[_colorIndex];
  }

  ThemeData get themeData {
    return _isDarkMode ? _darkTheme : _lightTheme;
  }

  ThemeData get _darkTheme {
    return ThemeData.dark().copyWith(
      primaryColor: primaryColor,
      colorScheme: ColorScheme.dark(primary: primaryColor),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        iconTheme: IconThemeData(color: Colors.white),
      ),
      scaffoldBackgroundColor: Colors.black,
      iconTheme: IconThemeData(color: Colors.white),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: Colors.white),
        bodyMedium: TextStyle(color: Colors.white),
      ),
    );
  }

  ThemeData get _lightTheme {
    return ThemeData.light().copyWith(
      primaryColor: primaryColor,
      colorScheme: ColorScheme.light(primary: primaryColor),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        iconTheme: IconThemeData(color: Colors.black),
      ),
      scaffoldBackgroundColor: Colors.white,
      iconTheme: IconThemeData(color: Colors.black),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: Colors.black),
        bodyMedium: TextStyle(color: Colors.black),
      ),
    );
  }

  void updateTheme(bool isDarkMode, int colorIndex) async {
    _isDarkMode = isDarkMode;
    _colorIndex = colorIndex;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', isDarkMode);
    await prefs.setInt('color_scheme', colorIndex);
    
    notifyListeners();
  }
}