import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sunset_redline/game/storage/persistence.dart';
import 'package:sunset_redline/main.dart';

void main() {
  for (final size in const [
    Size(360, 640),
    Size(390, 844),
    Size(1280, 900),
  ]) {
    testWidgets('SunsetRedlineApp builds cleanly without overflow at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = PersistenceStore();
      await tester.pumpWidget(SunsetRedlineApp(store: store));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('SUNSET REDLINE'), findsOneWidget);
      expect(find.text('GAS'), findsOneWidget);
      expect(find.text('BRK'), findsOneWidget);
      expect(find.text('N2O'), findsOneWidget);
      expect(find.text('STEER'), findsOneWidget);
    });
  }
}
