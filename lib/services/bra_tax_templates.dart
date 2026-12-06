import '../app_strings.dart';

/// Reduced/fixed-rate presets transcribed from the Balochistan Sales Tax
/// on Services Act, 2015, schedules as amended through the Finance Act 2026.
/// These are assisted calculations, not a determination of legal eligibility.
enum BraTaxFormula { percentage, monthlyMinimumOrPercentage, fixedPerUnit, fixedPerUnitOrPercentage }

class BraTaxTemplate {
  const BraTaxTemplate({
    required this.id,
    required this.title,
    required this.tariffHeading,
    required this.ratePercent,
    required this.formula,
    required this.legalBasis,
    required this.conditions,
    this.monthlyMinimum = 0,
    this.fixedAmount = 0,
    this.unitLabel = 'unit',
    this.requiresConfirmation = false,
  });

  final String id;
  final String title;
  final String tariffHeading;
  final double ratePercent;
  final BraTaxFormula formula;
  final double monthlyMinimum;
  final double fixedAmount;
  final String unitLabel;
  final String legalBasis;
  final String conditions;
  final bool requiresConfirmation;

  double calculate({required double grossReceipts, double units = 1}) {
    final percentageTax = grossReceipts * ratePercent / 100;
    if (formula == BraTaxFormula.monthlyMinimumOrPercentage) {
      return percentageTax > monthlyMinimum ? percentageTax : monthlyMinimum;
    }
    if (formula == BraTaxFormula.fixedPerUnit) return fixedAmount * units;
    if (formula == BraTaxFormula.fixedPerUnitOrPercentage) {
      final fixedTax = fixedAmount * units;
      return percentageTax > fixedTax ? percentageTax : fixedTax;
    }
    return percentageTax;
  }

  String get formulaLabel {
    if (formula == BraTaxFormula.monthlyMinimumOrPercentage) {
      return AppStrings.format('Higher of Rs. {minimum} per month or {rate}% of gross receipts', {'minimum': monthlyMinimum.toStringAsFixed(0), 'rate': ratePercent.toStringAsFixed(0)});
    }
    if (formula == BraTaxFormula.fixedPerUnit) {
      return AppStrings.format('Rs. {amount} per {unit}', {'amount': fixedAmount.toStringAsFixed(0), 'unit': AppStrings.t(unitLabel)});
    }
    if (formula == BraTaxFormula.fixedPerUnitOrPercentage) {
      return AppStrings.format('Higher of Rs. {amount} per {unit} or {rate}% of gross service fees', {'amount': fixedAmount.toStringAsFixed(0), 'unit': AppStrings.t(unitLabel), 'rate': ratePercent.toStringAsFixed(0)});
    }
    return AppStrings.format('{rate}% of gross receipts', {'rate': ratePercent.toStringAsFixed(ratePercent.truncateToDouble() == ratePercent ? 0 : 2)});
  }
}

const List<BraTaxTemplate> braTaxTemplates = [
  BraTaxTemplate(
    id: 'restaurant_pos',
    title: 'Restaurant / cafe with BRA-linked POS',
    tariffHeading: '9801.2000',
    ratePercent: 4,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 1 (rate amended by Finance Act 2026)',
    conditions: 'Requires POS linked to BRA portal and electronic issuance of all invoices/receipts only through that POS. No input-tax credit or adjustment.',
    requiresConfirmation: true,
  ),
  BraTaxTemplate(
    id: 'restaurant_general',
    title: 'Restaurant / cafe without qualifying POS reduced rate',
    tariffHeading: '9801.2000',
    ratePercent: 8,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 1',
    conditions: '8% treatment. No input-tax credit or adjustment. Hotel/motel/guest-house/club premises and franchise arrangements may be excluded from the POS rate.',
  ),
  BraTaxTemplate(
    id: 'tour_operator',
    title: 'Tour operator',
    tariffHeading: 'Third Schedule item 5',
    ratePercent: 5,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 5',
    conditions: '5% of gross service amount. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'overseas_recruitment',
    title: 'Standalone overseas recruiting agent',
    tariffHeading: 'Third Schedule item 6',
    ratePercent: 5,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 6',
    conditions: 'Only standalone recruiting agents recruiting individuals/groups for employment outside Pakistan. No input-tax adjustment.',
    requiresConfirmation: true,
  ),
  BraTaxTemplate(
    id: 'rent_immovable',
    title: 'Renting of immovable property',
    tariffHeading: 'Third Schedule item 8',
    ratePercent: 3,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 8',
    conditions: '3% of gross service amount. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'money_exchanger',
    title: 'Money exchanger / foreign-exchange dealer',
    tariffHeading: 'Third Schedule items 14 and 25',
    ratePercent: 3,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, items 14 and 25',
    conditions: 'Applies to qualifying spread charges on currency buying/selling as permitted by the State Bank of Pakistan. No input-tax adjustment.',
    requiresConfirmation: true,
  ),
  BraTaxTemplate(
    id: 'call_center_election',
    title: 'Call centre (electronic election required)',
    tariffHeading: 'Third Schedule item 35',
    ratePercent: 2,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 35',
    conditions: 'Registered person must electronically submit the election/option. No input-tax credit or adjustment.',
    requiresConfirmation: true,
  ),
  BraTaxTemplate(
    id: 'commission_agent',
    title: 'Commission agent',
    tariffHeading: 'Third Schedule item 24',
    ratePercent: 8,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 24 (rate amended by Finance Act 2026)',
    conditions: '8% of gross service amount. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'corporate_law_consultant',
    title: 'Corporate-law consultant',
    tariffHeading: '9815.8000',
    ratePercent: 8,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 34',
    conditions: 'Separate corporate-law consultant treatment; the per-case legal-practitioner amount does not apply. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'health_fitness_pos',
    title: 'Health-care centre / gym / fitness centre with BRA-linked POS',
    tariffHeading: 'Third Schedule item 29',
    ratePercent: 2,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 29',
    conditions: 'Requires POS linked to BRA portal and electronic issuance of all invoices/receipts only through POS. No input-tax credit or adjustment.',
    requiresConfirmation: true,
  ),
  BraTaxTemplate(
    id: 'franchise',
    title: 'Franchise services',
    tariffHeading: 'Third Schedule item 32',
    ratePercent: 10,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 32',
    conditions: '10% of gross service amount. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'marriage_hall_event',
    title: 'Marriage hall / lawn / marquee / event service',
    tariffHeading: 'Third Schedule item 2',
    ratePercent: 4,
    formula: BraTaxFormula.fixedPerUnitOrPercentage,
    fixedAmount: 10000,
    unitLabel: 'event',
    legalBasis: 'Third Schedule, item 2',
    conditions: 'Higher of Rs. 10,000 per event or 4% of service fees. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'customs_agent_gd',
    title: 'Customs agent • goods declaration',
    tariffHeading: 'Third Schedule item 3',
    ratePercent: 0,
    formula: BraTaxFormula.fixedPerUnit,
    fixedAmount: 1000,
    unitLabel: 'goods declaration',
    legalBasis: 'Third Schedule, item 3',
    conditions: 'Rs. 1,000 for each goods declaration issued by the customs agent. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'travel_agent_ticket',
    title: 'Travel agent • air ticket',
    tariffHeading: 'Third Schedule item 4',
    ratePercent: 0,
    formula: BraTaxFormula.fixedPerUnit,
    fixedAmount: 100,
    unitLabel: 'air ticket',
    legalBasis: 'Third Schedule, item 4',
    conditions: 'Rs. 100 for each domestic or international air ticket issued by the travel agent. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'medical_practitioner',
    title: 'Doctor / medical practitioner or consultant',
    tariffHeading: '9815.1000',
    ratePercent: 2,
    formula: BraTaxFormula.monthlyMinimumOrPercentage,
    monthlyMinimum: 3000,
    legalBasis: 'Third Schedule, tariff heading 9815.1000',
    conditions: 'Monthly minimum or percentage, whichever is higher. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'healthcare_consultant',
    title: 'Healthcare consultant',
    tariffHeading: '9815.9100',
    ratePercent: 2,
    formula: BraTaxFormula.monthlyMinimumOrPercentage,
    monthlyMinimum: 3000,
    legalBasis: 'Second Schedule, tariff heading 9815.9100',
    conditions: 'Higher of Rs. 3,000 per month or 2% of gross service amount. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'medical_diagnostics',
    title: 'Medical diagnostic / pathology / radiology laboratory',
    tariffHeading: '9817.1000–9817.3000',
    ratePercent: 2,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Second Schedule, tariff headings 9817.1000–9817.3000; Third Schedule item 22',
    conditions: '2% of gross service amount. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'accountants_auditors',
    title: 'Accountants and auditors',
    tariffHeading: '9815.3000',
    ratePercent: 8,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 18',
    conditions: 'Applies only to accounting and auditing services. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'technical_consultants_gov',
    title: 'Technical / scientific / engineering consultants (government-funded)',
    tariffHeading: '9815.5000',
    ratePercent: 8,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 19',
    conditions: 'Only where expenditure is paid from the specified Federal, Provincial, Local Government or Cantonment Board budget. No input-tax adjustment.',
    requiresConfirmation: true,
  ),
  BraTaxTemplate(
    id: 'software_it_election',
    title: 'Software / IT system development consultant (election required)',
    tariffHeading: '9815.6000',
    ratePercent: 2,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 20',
    conditions: 'Registered person must electronically submit the election/option. No input-tax credit or adjustment.',
    requiresConfirmation: true,
  ),
  BraTaxTemplate(
    id: 'other_consultants',
    title: 'Other consultants (including tax / HR consultants)',
    tariffHeading: '9815.7000 / 9815.9000',
    ratePercent: 8,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 21',
    conditions: 'No input-tax credit or adjustment. Check the precise service classification; corporate-law consultants have a separate entry.',
  ),
  BraTaxTemplate(
    id: 'beauty_pos',
    title: 'Beauty / personal-care business with BRA-linked POS',
    tariffHeading: '9810.0000',
    ratePercent: 2,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 12',
    conditions: 'Requires POS linked to BRA portal and electronic issuance of all invoices/receipts through that POS. No input-tax adjustment.',
    requiresConfirmation: true,
  ),
  BraTaxTemplate(
    id: 'beauty_standalone',
    title: 'Standalone beauty / personal-care business',
    tariffHeading: '9810.0000',
    ratePercent: 5,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 12',
    conditions: '5% reduced rate; no input-tax adjustment. Confirm that the business meets the schedule description.',
    requiresConfirmation: true
  ),
  BraTaxTemplate(
    id: 'laundry_standalone',
    title: 'Standalone laundry / dry-cleaning service',
    tariffHeading: '9811.0000',
    ratePercent: 5,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 13',
    conditions: 'Only standalone laundries and dry cleaners. No input-tax credit or adjustment.',
    requiresConfirmation: true
  ),
  BraTaxTemplate(
    id: 'rent_a_car',
    title: 'Rent-a-car / automobile rental',
    tariffHeading: 'Third Schedule item 26',
    ratePercent: 8,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 26',
    conditions: '8% of gross service amount. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'cable_tv',
    title: 'Standalone cable TV operator',
    tariffHeading: 'Third Schedule item 27',
    ratePercent: 2,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 27',
    conditions: 'Reduced rate applies only to stand-alone Cable TV Operators. No input-tax credit or adjustment.',
    requiresConfirmation: true
  ),
  BraTaxTemplate(
    id: 'janitorial',
    title: 'Janitorial services',
    tariffHeading: 'Third Schedule item 30',
    ratePercent: 10,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 30',
    conditions: '10% of gross service amount. No input-tax credit or adjustment.',
  ),
  BraTaxTemplate(
    id: 'construction_gov',
    title: 'Construction services for qualifying government civil works',
    tariffHeading: 'Third Schedule item 33',
    ratePercent: 1,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 33',
    conditions: 'Only qualifying Government Civil Works funded from the specified government expenditure budgets. No input-tax credit or adjustment.',
    requiresConfirmation: true,
  ),
  BraTaxTemplate(
    id: 'construction_general',
    title: 'Other construction services',
    tariffHeading: 'Third Schedule item 33',
    ratePercent: 8,
    formula: BraTaxFormula.percentage,
    legalBasis: 'Third Schedule, item 33',
    conditions: '8% of gross service amount. No input-tax credit or adjustment.',
  ),
];

BraTaxTemplate? braTaxTemplateById(String? id) {
  if (id == null) return null;
  for (final template in braTaxTemplates) {
    if (template.id == id) return template;
  }
  return null;
}
