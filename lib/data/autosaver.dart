import 'dart:async';

/// Debounced autosave: call [schedule] on every change; the latest value is
/// written after [delay] of silence. [flush] writes immediately (e.g. when
/// leaving a screen or when the app goes to background).
class Autosaver<T> {
  Autosaver(this._save, {this.delay = const Duration(milliseconds: 500)});

  final Future<void> Function(T value) _save;
  final Duration delay;

  Timer? _timer;
  T? _pending;
  Future<void> _inFlight = Future.value();

  void schedule(T value) {
    _pending = value;
    _timer?.cancel();
    _timer = Timer(delay, flush);
  }

  /// Writes the pending value (if any) and waits for all writes to finish.
  Future<void> flush() {
    _timer?.cancel();
    _timer = null;
    final value = _pending;
    if (value != null) {
      _pending = null;
      // Chain writes so they never overlap.
      _inFlight = _inFlight.then((_) => _save(value)).catchError((_) {});
    }
    return _inFlight;
  }

  void dispose() {
    _timer?.cancel();
  }
}
