import 'package:flutter/material.dart';

abstract final class C {
  static const page = Color(0xff111319);
  static const card = Color(0xff1c1e24);
  static const input = Color(0xff242731);
  static const sakura = Color(0xfff27fb5);
  static const sakura2 = Color(0xfff8c1d5);
  static const onSakura = Color(0xff16131a);
  static const danger = Color(0xfffca5a5);
  static const g300 = Color(0xffd1d5db);
  static const g400 = Color(0xff9ca3af);
  static const g500 = Color(0xff6b7280);
  static const muted = Color(0xffaaaaaa);
  static const dim = Color(0xff888888);

  static Color white(double opacity) => Colors.white.withValues(alpha: opacity);
  static Color pink(double opacity) => sakura.withValues(alpha: opacity);
}

const fontFallback = ['PoppinsExt', 'Roboto'];

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Poppins',
    fontFamilyFallback: fontFallback,
    scaffoldBackgroundColor: C.page,
    canvasColor: C.card,
    colorScheme: const ColorScheme.dark(
      primary: C.sakura,
      onPrimary: C.onSakura,
      secondary: C.sakura,
      onSecondary: C.onSakura,
      surface: C.card,
      onSurface: Colors.white,
      error: C.danger,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      bodyMedium: base.textTheme.bodyMedium!.copyWith(
        fontSize: 14,
        height: 1.5,
        letterSpacing: 0,
        color: Colors.white,
      ),
      bodyLarge: base.textTheme.bodyLarge!.copyWith(
        fontSize: 14,
        letterSpacing: 0,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        disabledForegroundColor: C.white(.35),
        minimumSize: const Size(40, 40),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontFamilyFallback: fontFallback,
          fontSize: 14,
        ),
      ),
    ),
    dividerTheme: DividerThemeData(color: C.white(.08)),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(C.white(.25)),
      thickness: const WidgetStatePropertyAll(8),
      radius: const Radius.circular(4),
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 4,
      padding: EdgeInsets.symmetric(vertical: 8, horizontal: 6),
    ),
  );
}

/// Các mốc màn hình giống CSS gốc.
extension Screen on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  bool get compact => screenWidth < 1024;
  bool get phone => screenWidth < 600;
}
