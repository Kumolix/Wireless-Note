import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Must be overridden in `main()` with the real instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider not overridden'),
);

enum ThreadStyle { rope, straight, curved }

/// Where a card takes its preview text from (applies to all cards).
enum PreviewSource { body, sheet }

enum SheetMode { infinite, paged }

class AppSettings {
  const AppSettings({
    required this.themeMode,
    required this.locale,
    this.threadStyle = ThreadStyle.rope,
    this.arrows = false,
    this.previewSource = PreviewSource.body,
    this.sheetMode = SheetMode.infinite,
    this.customColors = const [null, null],
    this.onboardingDone = false,
  });

  final ThemeMode themeMode;
  final Locale locale;
  final ThreadStyle threadStyle;
  final bool arrows;
  final PreviewSource previewSource;
  final SheetMode sheetMode;

  /// Two user-defined colors (ARGB), null = not set yet.
  final List<int?> customColors;
  final bool onboardingDone;

  AppSettings copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    ThreadStyle? threadStyle,
    bool? arrows,
    PreviewSource? previewSource,
    SheetMode? sheetMode,
    List<int?>? customColors,
    bool? onboardingDone,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        locale: locale ?? this.locale,
        threadStyle: threadStyle ?? this.threadStyle,
        arrows: arrows ?? this.arrows,
        previewSource: previewSource ?? this.previewSource,
        sheetMode: sheetMode ?? this.sheetMode,
        customColors: customColors ?? this.customColors,
        onboardingDone: onboardingDone ?? this.onboardingDone,
      );
}

class SettingsController extends Notifier<AppSettings> {
  static const supportedLanguages = ['en', 'ru'];

  late SharedPreferences _prefs;

  T _enum<T extends Enum>(List<T> values, String key, T fallback) {
    final name = _prefs.getString(key);
    return values.firstWhere((e) => e.name == name, orElse: () => fallback);
  }

  @override
  AppSettings build() {
    _prefs = ref.watch(sharedPreferencesProvider);
    final lang = _prefs.getString('locale');
    return AppSettings(
      themeMode:
          _prefs.getString('theme') == 'light' ? ThemeMode.light : ThemeMode.dark,
      locale: Locale(supportedLanguages.contains(lang) ? lang! : 'ru'),
      threadStyle: _enum(ThreadStyle.values, 'threadStyle', ThreadStyle.rope),
      arrows: _prefs.getBool('arrows') ?? false,
      previewSource:
          _enum(PreviewSource.values, 'previewSource', PreviewSource.body),
      sheetMode: _enum(SheetMode.values, 'sheetMode', SheetMode.infinite),
      customColors: [_prefs.getInt('custom1'), _prefs.getInt('custom2')],
      onboardingDone: _prefs.getBool('onboardingDone') ?? false,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _prefs.setString('theme', mode == ThemeMode.light ? 'light' : 'dark');
  }

  Future<void> setLocale(Locale locale) async {
    state = state.copyWith(locale: locale);
    await _prefs.setString('locale', locale.languageCode);
  }

  Future<void> setThreadStyle(ThreadStyle v) async {
    state = state.copyWith(threadStyle: v);
    await _prefs.setString('threadStyle', v.name);
  }

  Future<void> setArrows(bool v) async {
    state = state.copyWith(arrows: v);
    await _prefs.setBool('arrows', v);
  }

  Future<void> setPreviewSource(PreviewSource v) async {
    state = state.copyWith(previewSource: v);
    await _prefs.setString('previewSource', v.name);
  }

  Future<void> setSheetMode(SheetMode v) async {
    state = state.copyWith(sheetMode: v);
    await _prefs.setString('sheetMode', v.name);
  }

  /// [index] is 0 or 1.
  Future<void> setCustomColor(int index, int? argb) async {
    final colors = [...state.customColors];
    colors[index] = argb;
    state = state.copyWith(customColors: colors);
    final key = 'custom${index + 1}';
    if (argb == null) {
      await _prefs.remove(key);
    } else {
      await _prefs.setInt(key, argb);
    }
  }

  Future<void> dismissOnboarding() async {
    state = state.copyWith(onboardingDone: true);
    await _prefs.setBool('onboardingDone', true);
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
