import 'package:flutter/animation.dart';

/// Animation timings shared across the app (see project brief).
class WnMotion {
  const WnMotion._();

  /// Screen / state transitions.
  static const Duration transition = Duration(milliseconds: 180);

  /// Sliding panels (toolbars, context panels).
  static const Duration panel = Duration(milliseconds: 250);

  static const Curve curve = Curves.easeOutCubic;
}

/// Sticker (card) content limits.
class WnLimits {
  const WnLimits._();

  static const int titleMaxChars = 20;
  static const int bodyMaxChars = 150;
  static const double stickerAspect = 16 / 9;

  /// Card size in world units (16:9); cards scale uniformly when resized.
  static const double stickerW = 240;
  static const double stickerH = 135;
  static const double minStickerW = 180;
  static const double maxStickerW = 480;
  static const double fileCardSize = 160;

  static const double minZoom = 0.15;
  static const double maxZoom = 3.0;

  /// Photos larger than this (either side, px) create a sheet.
  static const int photoSheetThreshold = 512;
}

/// Desktop grid breakpoint: >= this width -> 6 columns, otherwise 4.
const double kDesktopWideBreakpoint = 1400;
