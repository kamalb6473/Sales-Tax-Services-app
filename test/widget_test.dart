import 'package:flutter_test/flutter_test.dart';
import 'package:sales_tax_services/main.dart';

void main() {
  testWidgets('Taxpayer sign-in screen is available', (tester) async {
    await tester.pumpWidget(const SalesTaxApp());
    expect(find.text('Taxpayer Portal'), findsOneWidget);
    expect(find.text('Public Taxpayer Services'), findsOneWidget);
    expect(find.text('Create a taxpayer account'), findsOneWidget);
  });
}
