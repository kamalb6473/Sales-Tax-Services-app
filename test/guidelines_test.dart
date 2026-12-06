import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sales_tax_services/screens/guidelines_screen.dart';
import 'package:sales_tax_services/app_strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await AppStrings.load();
  });

  testWidgets('English taxpayer guidance renders registration and notice sections', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: GuidelinesScreen(urdu: false)));
    expect(find.text('Taxpayer guidance'), findsOneWidget);
    expect(find.text('Taxpayer registration'), findsOneWidget);
    expect(find.text('Understanding and responding to BRA notices'), findsOneWidget);
  });

  testWidgets('Urdu taxpayer guidance renders Urdu headings', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: GuidelinesScreen(urdu: true)));
    expect(find.text('ٹیکس دہندگان کے لیے رہنما اصول'), findsOneWidget);
    expect(find.text('رجسٹریشن کی رہنمائی'), findsOneWidget);
    expect(find.text('BRA کے نوٹس کو سمجھنا اور جواب دینا'), findsOneWidget);
  });
}
