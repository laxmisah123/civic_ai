// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';

import 'package:civic_ai/main.dart';
import 'package:civic_ai/models/civic_report.dart';

void main() {
  testWidgets('dashboard opens the report composer', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('CivicAI'), findsOneWidget);
    expect(find.text('See a problem?\nHelp make it better.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('new_report_button')));
    await tester.pumpAndSettle();

    expect(find.text('Create a civic report'), findsOneWidget);
    expect(find.text('Analyze with Gemini'), findsOneWidget);
  });

  testWidgets('report tab explains the unconfigured backend', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reports').last);
    await tester.pumpAndSettle();

    expect(find.text('Your reports will appear here'), findsOneWidget);
    expect(find.text('Create a report'), findsOneWidget);
  });

  test('issue analysis parses the supported civic categories', () {
    final analysis = IssueAnalysis.fromJson({
      'category': 'water leakage',
      'severity': 'High',
      'description': 'A pipe is leaking onto the road.',
      'recommendedDepartment': 'Water Supply Department',
    });

    expect(analysis.category, IssueCategory.waterLeakage);
    expect(analysis.severity, IssueSeverity.high);
    expect(analysis.description, contains('pipe'));
  });
}
