import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// Simple HSV color picker. Returns the chosen ARGB value, or null if cancelled.
Future<int?> showColorPicker(BuildContext context, {int? initial}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _ColorPickerDialog(initial: initial),
  );
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({this.initial});

  final int? initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _hsv = HSVColor.fromColor(
    widget.initial != null ? Color(widget.initial!) : const Color(0xFF5B8DEF),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = _hsv.toColor();

    Widget slider(String label, double value, double max, Color active,
        void Function(double) onChanged) {
      return Row(
        children: [
          SizedBox(width: 20, child: Text(label)),
          Expanded(
            child: Slider(
              value: value.clamp(0, max),
              max: max,
              activeColor: active,
              onChanged: onChanged,
            ),
          ),
        ],
      );
    }

    return AlertDialog(
      title: Text(l10n.pickColor),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 56,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
            ),
            const SizedBox(height: 12),
            slider('H', _hsv.hue, 360, HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor(),
                (v) => setState(() => _hsv = _hsv.withHue(v))),
            slider('S', _hsv.saturation, 1, color,
                (v) => setState(() => _hsv = _hsv.withSaturation(v))),
            slider('V', _hsv.value, 1, color,
                (v) => setState(() => _hsv = _hsv.withValue(v))),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, color.toARGB32()),
          child: Text(l10n.ok),
        ),
      ],
    );
  }
}
