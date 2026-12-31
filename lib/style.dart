import 'package:material_ui/material_ui.dart';

// The colours at the top of site/index.html.
const page = Color(0xFF0F1110),
    field = Color(0xFF1A1916),
    olive = Color(0xFF332D24),
    deep = Color(0xFF3B1C13),
    rust = Color(0xFF6A321E),
    tan = Color(0xFF906B4E),
    ink = Color(0xFFEEE1D1),
    softInk = Color(0xFFB49B85),
    gold = Color(0xFFD8AE84),
    line = Color(0xFF2A2620);

const body = TextStyle(
  fontFamily: 'EB Garamond',
  fontSize: 19,
  height: 1.5,
  color: ink,
);
const soft = TextStyle(
  fontFamily: 'EB Garamond',
  fontSize: 17,
  height: 1.4,
  color: softInk,
);
const title = TextStyle(
  fontFamily: 'Cormorant Garamond',
  fontWeight: FontWeight.w500,
  fontSize: 40,
  height: 1.05,
  color: ink,
);

final theme = ThemeData(
  fontFamily: 'EB Garamond',
  scaffoldBackgroundColor: page,
  colorScheme: const ColorScheme.dark(
    surface: page,
    surfaceContainer: field,
    surfaceContainerHighest: olive,
    onSurface: ink,
    onSurfaceVariant: softInk,
    primary: gold,
    onPrimary: page,
    secondaryContainer: deep,
    onSecondaryContainer: ink,
    outline: tan,
    outlineVariant: line,
  ),
  dividerTheme: const DividerThemeData(color: line, space: 1),
  appBarTheme: const AppBarTheme(
    backgroundColor: page,
    surfaceTintColor: Colors.transparent,
  ),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: field,
    indicatorColor: rust,
    labelTextStyle: WidgetStatePropertyAll(soft.copyWith(fontSize: 15)),
  ),
  chipTheme: ChipThemeData(
    backgroundColor: page,
    selectedColor: deep,
    showCheckmark: false,
    labelStyle: soft.copyWith(color: ink),
    side: const BorderSide(color: olive),
    shape: const StadiumBorder(),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: gold,
      side: const BorderSide(color: tan),
      textStyle: soft,
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(foregroundColor: gold, textStyle: soft),
  ),
);

/// "1 word", "2,300 words"
String count(int n, String one) =>
    '${n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',')} $one${n == 1 ? '' : 's'}';

InputDecoration box(String hint, {Widget? end}) {
  OutlineInputBorder edge(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(99),
    borderSide: BorderSide(color: c),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: soft,
    filled: true,
    fillColor: field,
    contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
    enabledBorder: edge(tan),
    focusedBorder: edge(gold),
    suffixIcon: end,
  );
}
