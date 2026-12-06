import 'package:ai_exercise/features/scan/photo_compare.dart';
import 'package:ai_exercise/pose/body_scan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('compare any two scans with slider or side by side', (tester) async {
    final scans = [
      BodyScanResult(date: DateTime(2026, 9, 1), waistCm: 90),
      BodyScanResult(date: DateTime(2026, 10, 1), waistCm: 88),
      BodyScanResult(date: DateTime(2026, 11, 3), waistCm: 86),
    ];
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: PhotoCompare(scans: scans)),
        ),
      ),
    );
    expect(find.text('9 weeks apart'), findsOneWidget);
    expect(find.textContaining('Drag the white line'), findsOneWidget);
    await tester.drag(find.byIcon(Icons.swap_horiz).first, const Offset(-100, 0));
    await tester.pump();
    await tester.tap(find.text('Show side by side instead'));
    await tester.pump();
    expect(find.text('Before'), findsWidgets);
    expect(find.text('No photo kept for this date'), findsNWidgets(2));
  });
}
