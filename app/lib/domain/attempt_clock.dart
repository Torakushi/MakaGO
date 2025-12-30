import 'package:flutter/widgets.dart';

class AttemptClock with WidgetsBindingObserver {
  final Stopwatch _watch = Stopwatch();

  AttemptClock() {
    WidgetsBinding.instance.addObserver(this);
  }

  void restart() {
    _watch
      ..reset()
      ..start();
  }

  int stop() {
    _watch.stop();
    return _watch.elapsedMilliseconds;
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _watch.start();
    } else {
      _watch.stop();
    }
  }
}
