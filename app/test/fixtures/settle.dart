import 'package:flutter_test/flutter_test.dart';

// Real wait for sqlite, then pump until no frame is pending.
// At least 5 rounds, the tests count on 500 ms of fake time.
Future<void> settleReal(WidgetTester tester) async {
  var quiet = 0;
  for (var i = 0; i < 40 && (i < 5 || quiet < 2); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    quiet = tester.binding.hasScheduledFrame ? 0 : quiet + 1;
  }
}
