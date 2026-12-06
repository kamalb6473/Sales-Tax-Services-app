import 'package:flutter_test/flutter_test.dart';
import 'package:sales_tax_services/services/cpc_catalog.dart';

void main() {
  test('CPC service index has selectable categories and subclasses', () {
    expect(cpcServiceCatalog, isNotEmpty);
    final allCodes = <String>[];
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
    expect(allCodes.toSet().length, allCodes.length);
  });

  test('common BRA service activities have relevant CPC suggestions', () {
    expect(cpcCodes('Hotels, restaurants and catering', 'Accommodation and lodging'),
        .containsKey('63110'), isTrue);
    expect(cpcCodes('Transport, courier and logistics', 'Cargo, warehousing, travel and courier'),
        .containsKey('68120'), isTrue);
    expect(cpcCodes('Professional, legal, accounting and advertising', 'Advertising, research and technical services'),
        .containsKey('83610'), isTrue);
    expect(cpcCodes('Telecommunications, IT and information', 'Telephony, mobile, internet and data'),
        .containsKey('84220'), isTrue);
    expect(cpcCodes('Education, healthcare and personal services', 'Beauty, laundry and personal services'),
        .containsKey('97220'), isTrue);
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
