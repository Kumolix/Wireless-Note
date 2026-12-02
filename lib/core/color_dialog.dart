import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'settings.dart';
import 'theme.dart';

/// Result of [pickColor]; [value] == null means "default / theme color".
class ColorChoice {
  const ColorChoice(this.value);
  final int? value;
}

/// The palette: 2 base colors + the user's custom colors that are set.
List<Color> paletteColors(BuildContext context, AppSettings settings) {
  final wn = context.wn;
  return [
    wn.card,
    wn.cardAlt,
    for (final c in settings.customColors)
      if (c != null) Color(c),
  ];
}

/// Shows the color palette; returns null when cancelled.
Future<ColorChoice?> pickColor(
  BuildContext context,
  WidgetRef ref, {
  int? current,
  bool allowDefault = true,
}) {
  final l10n = AppLocalizations.of(context);
  final colors = paletteColors(context, ref.read(settingsProvider));
  return showDialog<ColorChoice>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.color),
      content: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          if (allowDefault)
            _Swatch(
              color: context.wn.card,
              selected: current == null,
              label: l10n.colorDefault,
              icon: Icons.format_color_reset_outlined,
              onTap: () => Navigator.pop(ctx, const ColorChoice(null)),
            ),
          for (final c in colors)
            _Swatch(
              color: c,
              selected: current == c.toARGB32(),
              onTap: () => Navigator.pop(ctx, ColorChoice(c.toARGB32())),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l10n.cancel),
        ),
      ],
    ),
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
    this.label,
    this.icon,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final String? label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final swatch = GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? scheme.primary : Theme.of(context).dividerColor,
            width: selected ? 3 : 1,
          ),
        ),
        child: icon == null ? null : Icon(icon, size: 20),
      ),
    );
    return label == null ? swatch : Tooltip(message: label!, child: swatch);
  }
}
