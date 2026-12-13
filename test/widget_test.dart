import 'package:flutter_test/flutter_test.dart';
import 'package:murojaah_tracker/app.dart';

void main() {
  testWidgets('Dashboard renders 3 core navigation tabs', (tester) async {
    await tester.pumpWidget(const MurojaahApp());
    expect(find.text('Hafal'), findsOneWidget);
    expect(find.text('Audio'), findsOneWidget);
    expect(find.text('Murojaah'), findsOneWidget);
  });
}
