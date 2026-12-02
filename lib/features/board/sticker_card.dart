import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../core/constants.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';

Color onColorFor(Color bg) =>
    ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
        ? Colors.white
        : Colors.black87;

/// A note card. Content is laid out at a fixed 240x135 and scaled to the
/// card's actual size, so resizing scales text and keeps the 16:9 look.
class StickerCard extends StatelessWidget {
  const StickerCard({
    super.key,
    required this.sticker,
    required this.bodyText,
    required this.color,
    this.image,
  });

  final Sticker sticker;
  final String bodyText;
  final Color color;
  final File? image;

  @override
  Widget build(BuildContext context) {
    final onColor = onColorFor(color);
    return SizedBox(
      width: sticker.w,
      height: sticker.h,
      child: FittedBox(
        fit: BoxFit.fill,
        child: SizedBox(
          width: WnLimits.stickerW,
          height: WnLimits.stickerH,
          child: Material(
            color: color,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (sticker.title.isNotEmpty) ...[
                          Text(
                            sticker.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                              color: onColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Expanded(
                          child: Text(
                            bodyText,
                            maxLines: 6,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.25,
                              color: onColor.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (image != null) ...[
                    const SizedBox(width: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        image!,
                        width: 78,
                        height: 111,
                        fit: BoxFit.cover,
                        cacheWidth: 240,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String formatFileSize(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return i == 0 ? '$bytes B' : '${v.toStringAsFixed(1)} ${units[i]}';
}

/// File card: rounded square with icon, name.ext, size and a download button.
/// The button is only drawn here; taps are hit-tested by the canvas.
class FileCard extends StatelessWidget {
  const FileCard({super.key, required this.sticker, required this.color});

  final Sticker sticker;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onColor = onColorFor(color);
    final scheme = Theme.of(context).colorScheme;
    final name = sticker.fileName ?? '';
    final ext = p.extension(name).replaceFirst('.', '').toUpperCase();
    return SizedBox(
      width: sticker.w,
      height: sticker.h,
      child: FittedBox(
        fit: BoxFit.fill,
        child: SizedBox(
          width: WnLimits.fileCardSize,
          height: WnLimits.fileCardSize,
          child: Material(
            color: color,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.insert_drive_file_outlined,
                          size: 30, color: onColor),
                      const SizedBox(width: 6),
                      Text(
                        ext.isEmpty ? 'FILE' : ext,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: onColor.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                      color: onColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatFileSize(sticker.fileSize ?? 0),
                    style: TextStyle(
                      fontSize: 10.5,
                      color: onColor.withValues(alpha: 0.65),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: sticker.downloaded
                          ? onColor.withValues(alpha: 0.12)
                          : scheme.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      sticker.downloaded ? l10n.downloaded : l10n.download,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: sticker.downloaded ? onColor : scheme.onPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
