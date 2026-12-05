import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gather/Pages/create_gathering_screen.dart';

void main() {
  group('Create Gathering screen', () {
    testWidgets(
      'displays the main gathering form controls',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: CreateGathering(),
          ),
        );

        expect(find.text('Plan a Gathering'), findsOneWidget);
        expect(find.text('GATHERING NAME'), findsOneWidget);
        expect(find.text('DATE FROM'), findsOneWidget);
        expect(find.text('TO'), findsOneWidget);
        expect(find.text('BUDGET RANGE'), findsOneWidget);
        expect(find.text('ACTIVITIES'), findsOneWidget);
        expect(find.text('INVITE PEOPLE'), findsOneWidget);
        expect(find.text('Create'), findsOneWidget);
      },
      skip: true,
    );

    testWidgets(
      'contains the activity input and Add button',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: CreateGathering(),
          ),
        );

        expect(find.byType(TextField), findsOneWidget);
        expect(find.text('Add an activity'), findsOneWidget);
        expect(find.text('Add'), findsOneWidget);
      },
      skip: true,
    );

    testWidgets(
      'shows validation when the gathering name is empty',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: CreateGathering(),
          ),
        );

        await tester.tap(find.text('Create'));
        await tester.pump();

        expect(find.text('Please enter a gathering name.'), findsOneWidget);
      },
      skip: true,
    );
  });
}