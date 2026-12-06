import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sales_tax_services/screens/returns_screen.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfiNoIsolate;
  });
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


  testWidgets('Easy Filing asks one plain-language question at a time', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Bsts03FormPage(user: {
      'id': 1, 'name': 'Demo Taxpayer', 'ntn': '1234567-8',
      'address': 'Demo address',
      'registration_data': '{"registeredName":"Demo Taxpayer","taxpayerType":"Individual","residency":"Resident","address":{"city":"Karachi","province":"Sindh"},"principalService":"Consultancy","serviceCode":"9983"}',
    })));
    await tester.tap(find.byType(RadioListTile<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start filing'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome to the Balochistan Revenue Authority'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Registered person'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Does your BRA registration or official tax record show an exempt service, reduced rate or fixed monthly / per-service tax amount?'), findsOneWidget);
    expect(find.textContaining('input tax'), findsNothing);
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Did you provide any services during this tax month?'), findsOneWidget);
    expect(find.textContaining('Annexure'), findsNothing);
  });

  testWidgets('Easy Filing skips customer and purchase questions for a nil month', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Bsts03FormPage(user: {
      'id': 1, 'name': 'Demo Taxpayer', 'ntn': '1234567-8',
      'address': 'Demo address',
      'registration_data': '{"registeredName":"Demo Taxpayer","taxpayerType":"Individual","residency":"Resident","address":{"city":"Karachi","province":"Sindh"},"principalService":"Consultancy","serviceCode":"9983"}',
    })));
    await tester.tap(find.byType(RadioListTile<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start filing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Does your official BRA account show approved unused tax credit from an earlier month?'), findsOneWidget);
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('You reported no services this month. A nil return will be prepared.'), findsOneWidget);
    expect(find.text('Add customer'), findsNothing);
    expect(find.text('Add purchase'), findsNothing);
  });

  testWidgets('Easy Filing customer dialog explains missing required fields', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Bsts03FormPage(user: {
      'id': 1, 'name': 'Demo Taxpayer', 'ntn': '1234567-8',
      'address': 'Demo address',
      'registration_data': '{"registeredName":"Demo Taxpayer","taxpayerType":"Individual","residency":"Resident","address":{"city":"Karachi","province":"Sindh"},"principalService":"Consultancy","serviceCode":"9983"}',
    })));
    await tester.tap(find.byType(RadioListTile<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start filing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add').last);
    await tester.pumpAndSettle();

    expect(find.text('Enter the customer or seller name.'), findsOneWidget);
    expect(find.text('Enter the NTN or select the unregistered option.'), findsOneWidget);
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);
    expect(find.text('Add customer'), findsOneWidget);
  });

  testWidgets('registered taxpayer particulars are displayed as locked records', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Bsts03FormPage(user: {
        'id': 1,
        'name': 'Demo Taxpayer',
        'ntn': '1234567-8',
        'address': 'Demo address',
        'registration_data': '{"registeredName":"Demo Taxpayer","taxpayerType":"Individual","residency":"Resident","address":{"city":"Karachi","province":"Sindh"},"principalService":"Consultancy","serviceCode":"9983"}',
      }),
    ));
    await tester.tap(find.byType(RadioListTile<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start filing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Registered person'), findsOneWidget);
    expect(find.text('1234567-8'), findsOneWidget);
    expect(find.text('Consultancy'), findsOneWidget);
    expect(find.text('Karachi, Sindh'), findsWidgets);
    expect(find.text('Name of registered person'), findsNothing);
    expect(find.text('BNTN / NTN / FTN'), findsOneWidget);
    expect(find.text('Registered address'), findsOneWidget);
    await tester.ensureVisible(find.text('View all registered details'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View all registered details'));
    await tester.pumpAndSettle();
    expect(find.text('Registered bank account'), findsOneWidget);
    expect(find.text('Open profile to update particulars'), findsOneWidget);

    // The only editable inputs at this stage are filing choices, not taxpayer
    // identity or registration particulars. Those come from the master record.
    final editableLabels = tester.widgetList<InputDecorator>(find.byType(InputDecorator))
        .map((field) => field.decoration.labelText ?? '')
        .toList();
    expect(editableLabels, contains('Tax period (YYYY-MM)'));
    expect(editableLabels, isNot(contains('Registered person')));
    expect(editableLabels, isNot(contains('BNTN / NTN / FTN')));
    expect(editableLabels, isNot(contains('CNIC / Passport')));
    expect(editableLabels, isNot(contains('Registered address')));
    expect(editableLabels, isNot(contains('Registered bank account')));
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
  });
}
