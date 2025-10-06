import 'package:flutter/material.dart';

/// Paleta (0 = celeste del logo)
const List<Color> listColors = [
  Color(0xFF2FA9B1), // ajustá si tu hex exacto es otro
];

class AppTheme {
  final int selectedColor;
  final bool isDarkMode;
  const AppTheme({this.selectedColor = 0, this.isDarkMode = true}); // oscuro por defecto

  // Colores base
  static const _brandTeal   = Color(0xFF2FA9B1); // celeste marca
  static const _bgDark      = Color(0xFF2B2B2B); // gris oscuro del fondo del logo
  static const _textOnDark  = Colors.white;
  static const _textOnDark2 = Colors.white70;
ThemeData theme() {
  const _brandTeal   = Color(0xFF2FA9B1); // marca
  const _bgLight     = Color(0xFFF5F7F8); // fondo app claro
  const _surface     = Colors.white;      // tarjetas / tablas
  const _onSurface   = Color(0xFF1F2629); // texto principal
  const _onSurface2  = Color(0xFF5D6A70); // texto secundario
  const _border      = Color(0xFFE5EBEE); // bordes sutiles

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    applyElevationOverlayColor: false,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _brandTeal,
      brightness: Brightness.light,
      primary: _brandTeal,
      onPrimary: Colors.white,
      surface: _surface,
      onSurface: _onSurface,
      background: _bgLight,
      onBackground: _onSurface,
    ),
    scaffoldBackgroundColor: _bgLight,

    appBarTheme: const AppBarTheme(
      elevation: 0,
      backgroundColor: _bgLight,
      foregroundColor: _onSurface,
    ),

    cardTheme: CardThemeData(
      color: _surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: _border),
      ),
      margin: const EdgeInsets.all(12),
    ),

    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderSide: BorderSide(color: _border),
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: _border),
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: _brandTeal, width: 1.4),
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
    ),

    tabBarTheme: const TabBarThemeData(
      dividerColor: Colors.transparent,
      labelColor: _onSurface,
      unselectedLabelColor: _onSurface2,
      indicatorColor: _brandTeal,
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.disabled)) return _brandTeal.withOpacity(.45);
          return _brandTeal;
        }),
        foregroundColor: const MaterialStatePropertyAll(Colors.white),
        shape: const MaterialStatePropertyAll(StadiumBorder()),
        padding: const MaterialStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
        elevation: const MaterialStatePropertyAll(0),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        side: MaterialStatePropertyAll(BorderSide(color: _border)),
        shape: const MaterialStatePropertyAll(StadiumBorder()),
        foregroundColor: const MaterialStatePropertyAll(_onSurface),
        overlayColor: MaterialStatePropertyAll(_brandTeal.withOpacity(.08)),
        padding: const MaterialStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
    ),

    dataTableTheme: DataTableThemeData(
      headingRowColor: MaterialStatePropertyAll(_bgLight),
      headingTextStyle: const TextStyle(fontWeight: FontWeight.w600, color: _onSurface),
      dataTextStyle: const TextStyle(color: _onSurface),
      dividerThickness: 0.6,
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(12),
      ),
    ),

    chipTheme: const ChipThemeData(
      color: MaterialStatePropertyAll(Color(0xFFEFF7F7)),
      labelStyle: TextStyle(color: _brandTeal, fontWeight: FontWeight.w600),
      side: BorderSide(color: _border),
      shape: StadiumBorder(),
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: _onSurface,
      displayColor: _onSurface,
    ),
  );
}


  AppTheme copyWith({bool? isDarkMode, int? selectedColor}) => AppTheme(
        isDarkMode: isDarkMode ?? this.isDarkMode,
        selectedColor: selectedColor ?? this.selectedColor,
      );
}
