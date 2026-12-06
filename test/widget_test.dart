import 'package:flutter_test/flutter_test.dart';
import 'package:sales_tax_services/main.dart';

void main() {
  testWidgets('Taxpayer app starts', (tester) async {
    await tester.pumpWidget(const SalesTaxApp());
    await tester.pumpAndSettle();
    expect(find.text('Taxpayer Portal'), findsOneWidget);
  });
}
