import 'package:flutter_test/flutter_test.dart';
import 'package:sales_tax_services/services/cpc_catalog.dart';

void main() {
  test('CPC service index has selectable categories and subclasses', () {
    expect(cpcServiceCatalog, isNotEmpty);
    for (final category in cpcServiceCatalog.entries) {
      expect(category.value, isNotEmpty);
      for (final subcategory in category.value.entries) {
        expect(subcategory.value, isNotEmpty);
        for (final code in subcategory.value.entries) {
          expect(code.key, matches(RegExp(r'^[0-9]{5}));
          expect(code.value, isNotEmpty);
        }
      }
    }
  });

  test('common BRA service activities have relevant CPC suggestions', () {
    expect(cpcCodes('Hotels, restaurants and catering', 'Accommodation and lodging'),
        contains('63110'));
    expect(cpcCodes('Transport, courier and logistics', 'Cargo, warehousing, travel and courier'),
        contains('68120'));
    expect(cpcCodes('Professional, legal, accounting and advertising', 'Advertising, research and technical services'),
        contains('83610'));
    expect(cpcCodes('Telecommunications, IT and information', 'Telephony, mobile, internet and data'),
        contains('84220'));
    expect(cpcCodes('Education, healthcare and personal services', 'Beauty, laundry and personal services'),
        contains('97220'));
  });
}
)));
          expect(code.value, isNotEmpty);
        }
      }
    }
  });

  test('common BRA service activities have relevant CPC suggestions', () {
    expect(cpcCodes('Hotels, restaurants and catering', 'Accommodation and lodging'),
        contains('63110'));
    expect(cpcCodes('Transport, courier and logistics', 'Cargo, warehousing, travel and courier'),
        contains('68120'));
    expect(cpcCodes('Professional, legal, accounting and advertising', 'Advertising, research and technical services'),
        contains('83610'));
    expect(cpcCodes('Telecommunications, IT and information', 'Telephony, mobile, internet and data'),
        contains('84220'));
    expect(cpcCodes('Education, healthcare and personal services', 'Beauty, laundry and personal services'),
        contains('97220'));
  });
}
