
import 'package:flutter_test/flutter_test.dart';
import 'package:madarino_ai/main.dart';

void main() {
  testWidgets('AmanYar app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const AmanYarApp());

    expect(find.byType(AmanYarApp), findsOneWidget);
  });
}
