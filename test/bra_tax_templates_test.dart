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

    test('marriage hall uses higher of per-event minimum or percentage', () {
      final template = braTaxTemplateById('marriage_hall_event')!;
      expect(template.calculate(grossReceipts: 100000, units: 1), 10000);
      expect(template.calculate(grossReceipts: 300000, units: 1), 12000);
    });

    test('customs agent fixed amount is calculated per goods declaration', () {
      final template = braTaxTemplateById('customs_agent_gd')!;
      expect(template.calculate(grossReceipts: 0, units: 3), 3000);
    });

    test('travel agent fixed amount is calculated per air ticket', () {
      final template = braTaxTemplateById('travel_agent_ticket')!;
      expect(template.calculate(grossReceipts: 0, units: 4), 400);
    });

    test('templates with special statutory conditions are flagged', () {
      expect(braTaxTemplateById('software_it_election')!.requiresConfirmation, isTrue);
      expect(braTaxTemplateById('beauty_pos')!.requiresConfirmation, isTrue);
      expect(braTaxTemplateById('construction_gov')!.requiresConfirmation, isTrue);
    });
  });
}
