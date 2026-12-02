import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/color_picker_dialog.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final c = ref.read(settingsProvider.notifier);

    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              child,
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              section(
                l10n.theme,
                SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text(l10n.themeDark),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text(l10n.themeLight),
                    ),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (s) => c.setThemeMode(s.first),
                ),
              ),
              section(
                l10n.language,
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'ru', label: Text('Русский')),
                    ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {settings.locale.languageCode},
                  onSelectionChanged: (s) => c.setLocale(Locale(s.first)),
                ),
              ),
              section(
                l10n.customColors,
                Row(
                  children: [
                    for (var i = 0; i < 2; i++) ...[
                      _ColorSlot(
                        color: settings.customColors[i],
                        onPick: () async {
                          final v = await showColorPicker(
                            context,
                            initial: settings.customColors[i],
                          );
                          if (v != null) await c.setCustomColor(i, v);
                        },
                        onClear: () => c.setCustomColor(i, null),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ],
                ),
              ),
              section(
                l10n.threadStyle,
                SegmentedButton<ThreadStyle>(
                  segments: [
                    ButtonSegment(
                      value: ThreadStyle.rope,
                      label: Text(l10n.threadRope),
                    ),
                    ButtonSegment(
                      value: ThreadStyle.curved,
                      label: Text(l10n.threadCurved),
                    ),
                    ButtonSegment(
                      value: ThreadStyle.straight,
                      label: Text(l10n.threadStraight),
                    ),
                  ],
                  selected: {settings.threadStyle},
                  onSelectionChanged: (s) => c.setThreadStyle(s.first),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.arrows),
                value: settings.arrows,
                onChanged: c.setArrows,
              ),
              const SizedBox(height: 16),
              section(
                l10n.previewSource,
                SegmentedButton<PreviewSource>(
                  segments: [
                    ButtonSegment(
                      value: PreviewSource.body,
                      label: Text(l10n.previewBody),
                    ),
                    ButtonSegment(
                      value: PreviewSource.sheet,
                      label: Text(l10n.previewSheet),
                    ),
                  ],
                  selected: {settings.previewSource},
                  onSelectionChanged: (s) => c.setPreviewSource(s.first),
                ),
              ),
              section(
                l10n.sheetMode,
                SegmentedButton<SheetMode>(
                  segments: [
                    ButtonSegment(
                      value: SheetMode.infinite,
                      label: Text(l10n.sheetInfinite),
                    ),
                    ButtonSegment(
                      value: SheetMode.paged,
                      label: Text(l10n.sheetPaged),
                    ),
                  ],
                  selected: {settings.sheetMode},
                  onSelectionChanged: (s) => c.setSheetMode(s.first),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorSlot extends StatelessWidget {
  const _ColorSlot({
    required this.color,
    required this.onPick,
    required this.onClear,
  });

  final int? color;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final set = color != null;
    return Column(
      children: [
        GestureDetector(
          onTap: onPick,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: set ? Color(color!) : context.wn.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: set ? null : const Icon(Icons.add),
          ),
        ),
        const SizedBox(height: 4),
        if (set)
          GestureDetector(
            onTap: onClear,
            child: Text(
              l10n.clear,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          )
        else
          Text(l10n.emptySlot, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
