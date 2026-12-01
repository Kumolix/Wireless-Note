import 'package:flutter/material.dart';

/// App-specific colors that Material's ColorScheme does not cover.
/// Kept as a ThemeExtension so additional themes can be added later.
@immutable
class WnColors extends ThemeExtension<WnColors> {
  const WnColors({
    required this.boardBackground,
    required this.card,
    required this.cardAlt,
    required this.thread,
  });

  final Color boardBackground;

  /// The two base card colors (close shades of gray).
  final Color card;
  final Color cardAlt;
  final Color thread;

  static const dark = WnColors(
    boardBackground: Color(0xFF000000),
    card: Color(0xFF2A2A2A),
    cardAlt: Color(0xFF3A3A3A),
    thread: Color(0xFFB0B0B0),
  );

  static const light = WnColors(
    boardBackground: Color(0xFFFFFFFF),
    card: Color(0xFFE6E6E6),
    cardAlt: Color(0xFFD2D2D2),
    thread: Color(0xFF555555),
  );

  @override
  WnColors copyWith({
    Color? boardBackground,
    Color? card,
    Color? cardAlt,
    Color? thread,
  }) =>
      WnColors(
        boardBackground: boardBackground ?? this.boardBackground,
        card: card ?? this.card,
        cardAlt: cardAlt ?? this.cardAlt,
        thread: thread ?? this.thread,
      );

  @override
  WnColors lerp(ThemeExtension<WnColors>? other, double t) {
    if (other is! WnColors) return this;
    return WnColors(
      boardBackground: Color.lerp(boardBackground, other.boardBackground, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardAlt: Color.lerp(cardAlt, other.cardAlt, t)!,
      thread: Color.lerp(thread, other.thread, t)!,
    );
  }
}

extension WnThemeX on BuildContext {
  WnColors get wn => Theme.of(this).extension<WnColors>()!;
}

class AppTheme {
  const AppTheme._();

  static ThemeData dark() => _build(
        Brightness.dark,
        WnColors.dark,
        scaffold: const Color(0xFF000000),
      );

  static ThemeData light() => _build(
        Brightness.light,
        WnColors.light,
        scaffold: const Color(0xFFFFFFFF),
      );

  static ThemeData _build(
    Brightness brightness,
    WnColors colors, {
    required Color scaffold,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF808080),
      brightness: brightness,
      surface: scaffold,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffold,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      extensions: [colors],
    );
  }
}
