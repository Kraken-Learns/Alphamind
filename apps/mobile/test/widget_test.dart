import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alphamind/main.dart';

void main() {
  testWidgets('dashboard renders its market intelligence heading', (tester) async {
    await tester.pumpWidget(const AlphaMindApp());
    expect(find.text('Your market, understood.'), findsOneWidget);
    final dashboardList = find.byType(ListView).first;
    for (var attempt = 0;
        attempt < 8 && find.text('HISTORICAL STRATEGY TEST').evaluate().isEmpty;
        attempt++) {
      await tester.drag(dashboardList, const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    expect(find.text('HISTORICAL STRATEGY TEST'), findsOneWidget);
    expect(find.text('LIVE US STOCK SCANNER'), findsOneWidget);
  });
}
