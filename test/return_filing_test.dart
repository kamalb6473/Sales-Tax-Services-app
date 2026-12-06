import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sales_tax_services/screens/returns_screen.dart';

void main() {
  testWidgets('BSTS-03 asks for a distinct filing mode before showing return fields', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Bsts03FormPage(user: {
        'id': 1,
        'name': 'Demo Taxpayer',
        'ntn': '1234567-8',
        'address': 'Demo address',
        'registration_data': '{}',
      }),
    ));

    expect(find.text('Select how you want to file'), findsOneWidget);
    expect(find.text('Easy Filing'), findsOneWidget);
    expect(find.text('1 Click Filing'), findsOneWidget);
    expect(find.text('Manual Filing'), findsOneWidget);
    expect(find.text('BNTN / NTN / FTN'), findsNothing);
    expect(find.text('Start filing'), findsOneWidget);
  });
}
