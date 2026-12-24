import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alphamind/main.dart';

void main() {
  testWidgets('dashboard renders its market intelligence sections', (tester) async {
    await tester.pumpWidget(const AlphaMindApp());
    expect(find.text('Your market, understood.'), findsOneWidget);

    final dashboard = find.byKey(const Key('dashboard-scroll'));
    final scrollable = find.descendant(
      of: dashboard,
      matching: find.byType(Scrollable),
    ).first;

    await tester.scrollUntilVisible(
      find.text('LIVE US STOCK SCANNER'), 400,
      scrollable: scrollable,
    );
    expect(find.text('LIVE US STOCK SCANNER'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('HISTORICAL STRATEGY TEST'), 400,
      scrollable: scrollable,
    );
    expect(find.text('HISTORICAL STRATEGY TEST'), findsOneWidget);
  });
}
