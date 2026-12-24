import 'package:flutter_test/flutter_test.dart';
import 'package:alphamind/main.dart';

void main() {
  testWidgets('dashboard renders its market intelligence heading', (tester) async {
    await tester.pumpWidget(const AlphaMindApp());
    expect(find.text('Your market, understood.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('HISTORICAL STRATEGY TEST'), 400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('HISTORICAL STRATEGY TEST'), findsOneWidget);
    expect(find.text('LIVE US STOCK SCANNER'), findsOneWidget);
  });
}
