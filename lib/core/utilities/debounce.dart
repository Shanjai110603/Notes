import 'dart:async';

/// Utility to debounce fast repetitive invocations (e.g., autosave, live search).
class Debouncer {
  final Duration delay;
  Timer? _timer;

  Debouncer({required this.delay});

  void run(void Function() action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  void cancel() {
    _timer?.cancel();
  }

  bool get isRunning => _timer?.isActive ?? false;
}
