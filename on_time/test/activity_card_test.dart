import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/layout/widgets/activity_card.dart';

void main() {
  // exit at 02:00 of a shift started on the day before
  final point = Point(
    id: 1,
    date: DateTime(2026, 11, 4, 2),
    sessionId: '20261103',
    getIn: false,
  );

  Future<void> show(WidgetTester tester, DateTime day) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: ActivityCard(point: point, index: 0, day: day)),
    ),
  );

  testWidgets('No proprio dia indica que a sessao e da vespera', (
    tester,
  ) async {
    await show(tester, DateTime(2026, 11, 4, 9));

    expect(find.text('session_of_day'), findsOneWidget); // no translations here
    expect(find.text('02:00'), findsOneWidget);
  });

  testWidgets('No dia da sessao indica que e do dia seguinte', (tester) async {
    await show(tester, DateTime(2026, 11, 3));

    expect(find.text('session_of_day'), findsNothing);
    expect(find.text('next_day'), findsOneWidget);
    expect(find.text('02:00'), findsOneWidget);
  });
}
