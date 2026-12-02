/// Plain text from the beginning of a Quill delta (JSON ops), used for card previews.
String sheetPlainText(List<dynamic> delta, {int maxChars = 240}) {
  final buffer = StringBuffer();
  for (final op in delta) {
    if (op is Map && op['insert'] is String) {
      buffer.write(op['insert']);
      if (buffer.length >= maxChars * 2) break;
    }
  }
  final text = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  return text.length > maxChars ? text.substring(0, maxChars) : text;
}
