import 'package:flutter_test/flutter_test.dart';
import 'package:sales_tax_services/app_strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await AppStrings.load();
  });

  test('English and Urdu catalogues contain exactly the same keys', () {
    expect(AppStrings.missingUrduKeys, isEmpty);
    expect(AppStrings.urduKeys.difference(AppStrings.englishKeys), isEmpty);
  });

  test('language switch resolves the same filing terms in both languages', () {
    AppStrings.languageCode = 'en';
    expect(AppStrings.t('Previous month tax credit balance'),
        'Previous month tax credit balance');

    AppStrings.languageCode = 'ur';
    expect(AppStrings.t('Previous month tax credit balance'),
        'پچھلے مہینے کا ٹیکس کریڈٹ بیلنس');
    expect(
      AppStrings.format('Higher of Rs. {minimum} per month or {rate}% of gross receipts',
          {'minimum': '3000', 'rate': '2'}),
      'ماہانہ 3000 روپے یا کل وصولیوں کا 2 فیصد، دونوں میں سے جو زیادہ ہو',
    );
    AppStrings.languageCode = 'en';
  });
}
