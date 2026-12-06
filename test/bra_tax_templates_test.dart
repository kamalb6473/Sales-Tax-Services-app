import 'package:flutter_test/flutter_test.dart';
import 'package:sales_tax_services/services/bra_tax_templates.dart';

void main() {
  group('BRA reduced-rate templates', () {
    test('medical practitioner applies monthly minimum at low receipts', () {
      final template = braTaxTemplateById('medical_practitioner')!;
      expect(template.calculate(grossReceipts: 100000), 3000);
    });

    test('medical practitioner applies 2 percent when it exceeds minimum', () {
      final template = braTaxTemplateById('medical_practitioner')!;
      expect(template.calculate(grossReceipts: 200000), 4000);
    });

    test('medical practitioner boundary is exactly 150,000 receipts', () {
      final template = braTaxTemplateById('medical_practitioner')!;
      expect(template.calculate(grossReceipts: 150000), 3000);
    });

    test('diagnostic laboratory applies 2 percent', () {
      final template = braTaxTemplateById('medical_diagnostics')!;
      expect(template.calculate(grossReceipts: 100000), 2000);
    });

    test('templates with special statutory conditions are flagged', () {
      expect(braTaxTemplateById('software_it_election')!.requiresConfirmation, isTrue);
      expect(braTaxTemplateById('beauty_pos')!.requiresConfirmation, isTrue);
      expect(braTaxTemplateById('construction_gov')!.requiresConfirmation, isTrue);
    });
  });
}
