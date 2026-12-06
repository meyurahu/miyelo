import 'package:flutter_test/flutter_test.dart';
import 'package:miyelo/main.dart';

void main() {
  testWidgets('MiyeloApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MiyeloApp());
    expect(find.byType(MiyeloApp), findsOneWidget);
  });
}