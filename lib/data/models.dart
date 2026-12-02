import 'dart:math';

final _rng = Random.secure();

/// Short unique id (time + random), safe for file names.
String newId() {
  final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final r =
      List.generate(4, (_) => _rng.nextInt(1 << 16).toRadixString(36)).join();
  return '$t$r';
}

double _d(Object? v, [double fallback = 0]) =>
    v is num ? v.toDouble() : fallback;

enum StickerKind { note, file }

/// Fixed connection points on a card: two on top, one on the bottom.
enum ThreadAnchor { top1, top2, bottom }

/// One end of a thread. Either snapped to an [anchor], or free-attached at a
/// relative point ([u], [v] in 0..1 of the card rect) on the card border.
class ThreadEnd {
  const ThreadEnd({
    required this.stickerId,
    this.anchor,
    this.u = 0.5,
    this.v = 0.5,
  });

  final String stickerId;
  final ThreadAnchor? anchor;
  final double u;
  final double v;

  Map<String, dynamic> toJson() => {
        'sticker': stickerId,
        if (anchor != null) 'anchor': anchor!.name,
        if (anchor == null) ...{'u': u, 'v': v},
      };

  factory ThreadEnd.fromJson(Map<String, dynamic> j) {
    final a = j['anchor'] as String?;
    return ThreadEnd(
      stickerId: j['sticker'] as String,
      anchor: a == null
          ? null
          : ThreadAnchor.values.firstWhere(
              (e) => e.name == a,
              orElse: () => ThreadAnchor.top1,
            ),
      u: _d(j['u'], 0.5),
      v: _d(j['v'], 0.5),
    );
  }
}

class Thread {
  const Thread({
    required this.id,
    required this.from,
    required this.to,
    this.color,
  });

  final String id;
  final ThreadEnd from;
  final ThreadEnd to;

  /// ARGB value; null = theme default.
  final int? color;

  Thread copyWith({
    ThreadEnd? from,
    ThreadEnd? to,
    int? color,
    bool clearColor = false,
  }) =>
      Thread(
        id: id,
        from: from ?? this.from,
        to: to ?? this.to,
        color: clearColor ? null : (color ?? this.color),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'from': from.toJson(),
        'to': to.toJson(),
        if (color != null) 'color': color,
      };

  factory Thread.fromJson(Map<String, dynamic> j) => Thread(
        id: j['id'] as String,
        from: ThreadEnd.fromJson(j['from'] as Map<String, dynamic>),
        to: ThreadEnd.fromJson(j['to'] as Map<String, dynamic>),
        color: j['color'] as int?,
      );
}

class Sticker {
  const Sticker({
    required this.id,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.kind = StickerKind.note,
    this.title = '',
    this.body = '',
    this.color,
    this.sheetId,
    this.previewAttachment,
    this.fileAttachment,
    this.fileName,
    this.fileSize,
    this.downloaded = false,
  });

  final String id;
  final double x, y, w, h;
  final StickerKind kind;
  final String title;
  final String body;
  final int? color;

  /// Sheet attached to this card (one per card), if any.
  final String? sheetId;

  /// Attachment name of a photo shown as the card preview.
  final String? previewAttachment;

  /// For [StickerKind.file]: stored attachment, display name and size (bytes).
  final String? fileAttachment;
  final String? fileName;
  final int? fileSize;
  final bool downloaded;

  Sticker copyWith({
    double? x,
    double? y,
    double? w,
    double? h,
    String? title,
    String? body,
    int? color,
    String? sheetId,
    String? previewAttachment,
    bool? downloaded,
    bool clearColor = false,
  }) =>
      Sticker(
        id: id,
        kind: kind,
        x: x ?? this.x,
        y: y ?? this.y,
        w: w ?? this.w,
        h: h ?? this.h,
        title: title ?? this.title,
        body: body ?? this.body,
        color: clearColor ? null : (color ?? this.color),
        sheetId: sheetId ?? this.sheetId,
        previewAttachment: previewAttachment ?? this.previewAttachment,
        fileAttachment: fileAttachment,
        fileName: fileName,
        fileSize: fileSize,
        downloaded: downloaded ?? this.downloaded,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'x': x,
        'y': y,
        'w': w,
        'h': h,
        'title': title,
        'body': body,
        if (color != null) 'color': color,
        if (sheetId != null) 'sheet': sheetId,
        if (previewAttachment != null) 'preview': previewAttachment,
        if (fileAttachment != null) 'file': fileAttachment,
        if (fileName != null) 'fileName': fileName,
        if (fileSize != null) 'fileSize': fileSize,
        if (downloaded) 'downloaded': true,
      };

  factory Sticker.fromJson(Map<String, dynamic> j) => Sticker(
        id: j['id'] as String,
        kind: StickerKind.values.firstWhere(
          (e) => e.name == j['kind'],
          orElse: () => StickerKind.note,
        ),
        x: _d(j['x']),
        y: _d(j['y']),
        w: _d(j['w'], 240),
        h: _d(j['h'], 135),
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        color: j['color'] as int?,
        sheetId: j['sheet'] as String?,
        previewAttachment: j['preview'] as String?,
        fileAttachment: j['file'] as String?,
        fileName: j['fileName'] as String?,
        fileSize: j['fileSize'] as int?,
        downloaded: j['downloaded'] as bool? ?? false,
      );
}

class Camera {
  const Camera({this.x = 0, this.y = 0, this.zoom = 1});

  final double x, y, zoom;

  Map<String, dynamic> toJson() => {'x': x, 'y': y, 'zoom': zoom};

  factory Camera.fromJson(Map<String, dynamic> j) =>
      Camera(x: _d(j['x']), y: _d(j['y']), zoom: _d(j['zoom'], 1));
}

class Board {
  const Board({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.color,
    this.stickers = const [],
    this.threads = const [],
    this.camera = const Camera(),
  });

  final String id;
  final String name;
  final int? color;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<Sticker> stickers;
  final List<Thread> threads;
  final Camera camera;

  Board copyWith({
    String? id,
    String? name,
    int? color,
    DateTime? updatedAt,
    List<Sticker>? stickers,
    List<Thread>? threads,
    Camera? camera,
    bool clearColor = false,
  }) =>
      Board(
        id: id ?? this.id,
        name: name ?? this.name,
        color: clearColor ? null : (color ?? this.color),
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        stickers: stickers ?? this.stickers,
        threads: threads ?? this.threads,
        camera: camera ?? this.camera,
      );

  /// `format`/`version` make this file double as the .winote manifest.
  Map<String, dynamic> toJson() => {
        'format': 'winote',
        'version': 1,
        'id': id,
        'name': name,
        if (color != null) 'color': color,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'camera': camera.toJson(),
        'stickers': stickers.map((s) => s.toJson()).toList(),
        'threads': threads.map((t) => t.toJson()).toList(),
      };

  factory Board.fromJson(Map<String, dynamic> j) {
    if (j['format'] != 'winote') {
      throw const FormatException('Not a Wireless Note board');
    }
    final version = j['version'];
    if (version is! int || version > 1) {
      throw FormatException('Unsupported board version: $version');
    }
    return Board(
      id: j['id'] as String,
      name: j['name'] as String? ?? '',
      color: j['color'] as int?,
      createdAt: DateTime.parse(j['createdAt'] as String),
      updatedAt: DateTime.parse(j['updatedAt'] as String),
      camera: j['camera'] is Map<String, dynamic>
          ? Camera.fromJson(j['camera'] as Map<String, dynamic>)
          : const Camera(),
      stickers: [
        for (final s in (j['stickers'] as List? ?? const []))
          Sticker.fromJson(s as Map<String, dynamic>),
      ],
      threads: [
        for (final t in (j['threads'] as List? ?? const []))
          Thread.fromJson(t as Map<String, dynamic>),
      ],
    );
  }
}

/// Free-floating photo on a sheet's canvas.
class SheetImage {
  const SheetImage({
    required this.id,
    required this.attachment,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
  });

  final String id;
  final String attachment;
  final double x, y, w, h;

  Map<String, dynamic> toJson() =>
      {'id': id, 'attachment': attachment, 'x': x, 'y': y, 'w': w, 'h': h};

  factory SheetImage.fromJson(Map<String, dynamic> j) => SheetImage(
        id: j['id'] as String,
        attachment: j['attachment'] as String,
        x: _d(j['x']),
        y: _d(j['y']),
        w: _d(j['w'], 200),
        h: _d(j['h'], 200),
      );
}

/// A sheet: rich text stored as a Quill Delta (JSON ops) plus a free image layer.
class Sheet {
  const Sheet({
    required this.id,
    this.delta = const [],
    this.images = const [],
  });

  final String id;
  final List<dynamic> delta;
  final List<SheetImage> images;

  Sheet copyWith({List<dynamic>? delta, List<SheetImage>? images}) => Sheet(
        id: id,
        delta: delta ?? this.delta,
        images: images ?? this.images,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'delta': delta,
        'images': images.map((i) => i.toJson()).toList(),
      };

  factory Sheet.fromJson(Map<String, dynamic> j) => Sheet(
        id: j['id'] as String,
        delta: List<dynamic>.from(j['delta'] as List? ?? const []),
        images: [
          for (final i in (j['images'] as List? ?? const []))
            SheetImage.fromJson(i as Map<String, dynamic>),
        ],
      );
}
