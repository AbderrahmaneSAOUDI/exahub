import 'package:flutter/material.dart';

const Color ink = Color(0xFF07090E);
const Color panel = Color(0xFF0D1117);
const Color accent = Color(0xFF80D6C2);

ThemeData buildAppTheme() => ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: ink,
  colorScheme: const ColorScheme.dark(
    primary: accent,
    secondary: Color(0xFF9FB9FF),
    surface: panel,
  ),
  useMaterial3: true,
  fontFamily: 'Roboto',
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.transparent,
    foregroundColor: Colors.white,
    elevation: 0,
    centerTitle: false,
  ),
);
