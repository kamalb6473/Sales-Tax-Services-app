import 'package:flutter/material.dart';
import '../app_strings.dart';

class GuidelinesScreen extends StatelessWidget {
  const GuidelinesScreen({super.key, required this.urdu});
  final bool urdu;

  @override
  Widget build(BuildContext context) {
    String tr(String source) => AppStrings.tFor(source, languageCode: urdu ? 'ur' : 'en');
    final sections = <(String, IconData, List<String>)>[
      ('Taxpayer registration', Icons.person_add_alt_1, [
        'First determine whether your services are taxable under the Balochistan Sales Tax on Services Act. Confirm the nature of your service and the applicable legal schedule.',
        'Prepare your CNIC, NTN (if available), business name, complete address, mobile number, email, business activities and bank-account details. Companies and AOPs may also need registration documents and authorised-representative details.',
        'Complete the registration form accurately, select all relevant services/activities, review attachments and declarations, and verify every entry before submitting.',
        'Keep your password secure and do not share it. Retain your registration number and application acknowledgement.',
      ]),
      ('Monthly sales tax return filing', Icons.receipt_long, [
        'Select the relevant tax period and collect records for taxable services/sales, input tax, adjustments, withholding and tax already paid.',
        'Answer the Easy Mode questions or enter figures and annexures in the detailed mode. Use a profession-specific or fixed-tax template only if your activity and legal eligibility match it.',
        'Choose a nil return only when there was genuinely no reportable activity or tax payable for that period under applicable law. Verify prefilled information and filing requirements first.',
        'Review output tax, admissible input tax, adjustments and the final payable/refundable amount. Keep invoices, receipts and supporting records.',
        'File before the applicable due date. Save the acknowledgement/reference after filing and retain the period records for future verification.',
      ]),
      ('Challans and payments', Icons.payments_outlined, [
        'Confirm the amount due and payment deadline shown for the relevant return. Use only officially authorised payment channels and the correct tax/challan reference.',
        'After payment, retain the bank receipt, transaction reference and challan. Reconcile the payment against your tax records.',
        'The challan and payment features in this app create local demonstration records only; they do not transfer real money.',
      ]),
      ('Understanding and responding to BRA notices', Icons.notifications_active_outlined, [
        'When a notice arrives, identify the issuing office, notice number, tax period, legal basis, information requested and response deadline. Keep the complete notice and its envelope/email.',
        'Do not ignore the notice. Gather the relevant returns, invoices, bank records, payment receipts and other evidence. Prepare a clear, documented response to each point before the deadline.',
        'If you need clarification or more time, contact the relevant office in writing before the deadline and ask about the applicable procedure. Do not assume an extension has been granted unless confirmed in writing.',
        'For complex, disputed or penalty-related matters, consult a qualified tax practitioner or lawyer. Keep a copy of your response and proof of delivery.',
        'Marking a notice as read or resolved in this app changes only its local demonstration record; it does not submit a response to BRA or close a legal proceeding.',
      ]),
      ('Records, changes and deregistration', Icons.folder_open, [
        'Keep returns, invoices, accounts, bank statements, challans, payment receipts and correspondence with BRA. Check the applicable law/rules for record-retention periods and requirements.',
        'Notify the relevant authority of changes to business name, address, contact details, ownership, partners or services within the prescribed procedure and time.',
        'Before closing a business or seeking deregistration, check outstanding liabilities, pending returns, notices and legal conditions. Deregistration does not automatically cancel earlier liabilities.',
      ]),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Taxpayer guidance'),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(tr('Practical, step-by-step guidance for registration, returns, payments and notices.')),
              ],
            ),
          ),
        ),
        for (final section in sections)
          Card(
            margin: const EdgeInsets.only(top: 10),
            child: ExpansionTile(
              leading: Icon(section.$2),
              initiallyExpanded: false,
              title: Text(tr(section.$1), style: const TextStyle(fontWeight: FontWeight.w700)),
              childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              children: [
                for (var i = 0; i < section.$3.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${i + 1}. ', style: const TextStyle(fontWeight: FontWeight.bold)),
                        Expanded(child: Text(tr(section.$3[i]), textAlign: TextAlign.start)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Card(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(tr('Important: This is an independent offline prototype, not an official BRA system. Applications, returns, challans, payments and notice actions saved here are not transmitted to or verified by BRA. Confirm current legal requirements, rates and deadlines against the applicable law, rules and official BRA sources.')),
          ),
        ),
      ],
    );
  }
}
