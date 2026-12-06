import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show databaseFactoryFfi;
import 'package:sqflite/sqflite.dart' show databaseFactory;

import 'package:sales_tax_services/main.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('Taxpayer dashboard opens from local demo database', (tester) async {
    await tester.pumpWidget(const SalesTaxApp());
    await tester.pumpAndSettle();
    expect(find.text('Assalam-o-Alaikum, Demo Taxpayer'), findsOneWidget);
    expect(find.text('Taxpayer services'), findsOneWidget);
  });
}
