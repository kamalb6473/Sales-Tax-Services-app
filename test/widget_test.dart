import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sales_tax_services/main.dart';

void main() {
  testWidgets('taxpayer sign-in screen and registration entry are available',
      (tester) async {
    await tester.pumpWidget(const SalesTaxApp());

    expect(find.text('Taxpayer Services'), findsOneWidget);
    expect(find.text('Prepare and organize your provincial tax records'),
        findsOneWidget);
    expect(find.text('Taxpayer login'), findsOneWidget);
    expect(find.text('New taxpayer? Register using BRA BSTS-01'),
        findsOneWidget);
    expect(find.text('Admin / Staff access'), findsOneWidget);
  });

  testWidgets('staff login mode is separate from taxpayer registration',
      (tester) async {
    await tester.pumpWidget(const SalesTaxApp());

    await tester.tap(find.text('Admin / Staff access'));
    await tester.pumpAndSettle();

    expect(find.text('Staff / Admin login'), findsOneWidget);
    expect(find.text('Switch to taxpayer login'), findsOneWidget);
    expect(find.text('New taxpayer? Register using BRA BSTS-01'),
        findsNothing);
    expect(find.textContaining('Change the temporary password at sign-in'), findsOneWidget);

    await tester.tap(find.text('Switch to taxpayer login'));
    await tester.pumpAndSettle();

    expect(find.text('Taxpayer login'), findsOneWidget);
    expect(find.text('New taxpayer? Register using BRA BSTS-01'),
        findsOneWidget);
  });
}
