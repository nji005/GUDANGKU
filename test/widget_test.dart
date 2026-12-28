import 'package:flutter_test/flutter_test.dart';
import 'package:gudangku/main.dart';

void main() {
  testWidgets('GudangkuApp renders initial screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const GudangkuApp());
    await tester.pump();

    expect(find.text('Gudangku'), findsWidgets);
  });
}
