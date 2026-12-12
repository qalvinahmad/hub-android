import 'package:material_ui/material_ui.dart';

/// Colors of the hub website and terminal.
abstract final class HubColors {
  static const ink = Color(0xFF161A23);
  static const raised = Color(0xFF1C2130);
  static const line = Color(0xFF2C3242);
  static const text = Color(0xFFE8ECF6);
  static const dim = Color(0xFFA9B1C4);
  static const ultramarine = Color(0xFF2142E8);
  static const periwinkle = Color(0xFF93A8FF);
  static const green = Color(0xFF7BD88F);
  static const amber = Color(0xFFF5B935);
  static const red = Color(0xFFFF8B8B);
}

ThemeData hubTheme() {
  const scheme = ColorScheme.dark(
    primary: HubColors.ultramarine,
    onPrimary: Colors.white,
    secondary: HubColors.periwinkle,
    onSecondary: HubColors.ink,
    surface: HubColors.ink,
    onSurface: HubColors.text,
    onSurfaceVariant: HubColors.dim,
    error: HubColors.red,
    outline: HubColors.line,
  );
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(10)),
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: HubColors.ink,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: HubColors.periwinkle,
        minimumSize: const Size(48, 48),
        shape: shape,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.white
            : HubColors.dim,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? HubColors.ultramarine
            : HubColors.dim,
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      floatingLabelStyle: TextStyle(color: HubColors.periwinkle),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: HubColors.periwinkle, width: 2),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: HubColors.line,
      contentTextStyle: TextStyle(color: HubColors.text),
    ),
  );
}

const monoStyle = TextStyle(fontFamily: 'monospace');
