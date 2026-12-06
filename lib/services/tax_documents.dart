import 'dart:convert';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

const Map<int, String> _returnLabels = {
  1:'Domestic purchases',2:'Imports',3:'Capital goods input tax',4:'Non-creditable inputs',
  5:'Input tax for the month',6:'Credit carried forward',7:'Tax withheld by buyer',
  8:'Accumulated credit',9:'Services provided/rendered',10:'Services exported',
  11:'Output tax for the month',12:'Admissible input for the month',
  13:'Available balance (credit/debit)',14:'Capital goods credit balance',
  15:'Tax withheld by filer',16:'Reverse charge tax',17:'Sales tax payable',
  18:'Capital/fixed assets refund claim',19:'Credit carried forward',
  20:'End-of-year refund claim',21:'Net credit carried forward',
  22:'Penalty, additional tax and arrears',23:'Penalty/fine (S.48)',
  24:'Additional tax/default surcharge (S.49)',25:'Arrears',
  26:'Total amount to be paid',27:'Tax paid on previous return',
  28:'Waiver',29:'Balance payable/(refundable)',30:'Refund bank account',
};

const Map<String, String> _annexureTitles = {
  'A':'Annex-A • Domestic purchases',
  'B':'Annex-B • Detail of imports',
  'C':'Annex-C • Domestic sales',
  'D':'Annex-D • Detail of exports',
  'E':'Annex-E • Capital goods, plant, machinery and fixed assets',
};

class TaxDocuments {
  static Future<void> shareReturn(Map<String,dynamic> item, Map<String,dynamic> taxpayer) async {
    final doc = pw.Document();
    Map<String, dynamic> data = {};
    try {
      data = jsonDecode(item['form_data'] as String? ?? '{}') as Map<String, dynamic>;
    } catch (_) {}
    final registry = Map<String, dynamic>.from(data['registry'] as Map? ?? {});
    final lines = Map<String, dynamic>.from(data['lines'] as Map? ?? {});
    final annexures = Map<String, dynamic>.from(data['annexures'] as Map? ?? {});

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text('BRA', style: pw.TextStyle(
                color: PdfColor.fromInt(0xFF087044),
                fontSize: 22,
                fontWeight: pw.FontWeight.bold,
              )),
              pw.SizedBox(width: 8),
              pw.Container(width: 1.2, height: 28, color: PdfColor.fromInt(0xFFD6B45B)),
              pw.SizedBox(width: 8),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('BALOCHISTAN REVENUE AUTHORITY',
                    style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Generating Revenue for People of Balochistan',
                    style: const pw.TextStyle(fontSize: 7)),
                ],
              ),
            ],
          ),
          pw.Container(height: 1, color: PdfColor.fromInt(0xFF087044)),
        ],
      ),
      build: (_) => [
        pw.SizedBox(height: 12),
        pw.Center(child: pw.Text('SALES TAX ON SERVICES RETURN',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold))),
        pw.Center(child: pw.Text('BSTS-03 • Balochistan Sales Tax on Services Rules, 2018')),
        pw.SizedBox(height: 5),
        _notice('OFFLINE DEMONSTRATION COPY — NOT AN OFFICIAL BRA RETURN'),
        pw.SizedBox(height: 10),
        pw.Text('Registry', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        _line('BNTN / NTN / FTN', registry['registration'] ?? taxpayer['ntn']),
        _line('Registered person', registry['name'] ?? taxpayer['name']),
        _line('Tax period', item['period']),
        _line('Tax office', registry['taxOffice']),
        _line('Return type', registry['returnType']),
        _line('Submission date', registry['submissionDate']),
        _line('Taxpayer type / status', '${registry['taxpayerType'] ?? ''} / ${registry['residency'] ?? ''}'),
        _line('Principal service', registry['principalService']),
        _line('CPC version', registry['cpcVersion']),
        _line('Service category / subcategory', '${registry['serviceCategory'] ?? ''} / ${registry['serviceSubcategory'] ?? ''}'),
        _line('UN CPC code', registry['serviceCode']),
        if (registry['taxTemplateTitle'] != null) ...[
          _line('BRA tax template', registry['taxTemplateTitle']),
          _line('BRA tariff heading', registry['braTariffHeading']),
          _line('Tax calculation', registry['taxFormula']),
          _line('Gross service receipts', _money(registry['grossServiceReceipts'])),
          _line('Quantity / unit', registry['templateUnits'] == null ? null : '${registry['templateUnits']} ${registry['templateUnitLabel'] ?? ''}'),
          _line('Template output tax', _money(registry['templateTaxAmount'])),
          _line('Legal basis', registry['taxLegalBasis']),
          _line('Eligibility conditions', registry['taxTemplateConditions']),
        ],
        _line('Place of business', registry['placeOfBusiness']),
        _line('Office address', registry['officeAddress']),
        _line('CNIC / Passport', registry['cnic']),
        _line('Country', registry['country']),
        _line('Date of birth', registry['dateOfBirth']),
        _line('Registration / incorporation no.', registry['incorporation']),
        pw.SizedBox(height: 12),
        pw.Text('Sales Tax Credit, Debit and Payable / Refundable',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.TableHelper.fromTextArray(
          headers: const ['Sr.', 'Description', 'Amount (PKR)'],
          data: [
            for (var n = 1; n <= 29; n++)
              [n.toString(), _returnLabels[n] ?? '', _money(lines['$n'])],
          ],
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
          cellStyle: const pw.TextStyle(fontSize: 8),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          cellAlignment: pw.Alignment.centerLeft,
          columnWidths: {0: const pw.FixedColumnWidth(28), 2: const pw.FixedColumnWidth(100)},
        ),
        _line('30 • Refund bank account', data['refundBankAccount']),
        pw.SizedBox(height: 10),
        pw.Text('Declaration', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.Text('I, ${data['declaration']?['authorizedPerson'] ?? ''}, CNIC ${data['declaration']?['cnic'] ?? ''}, declare that the information is correct and complete to the best of my knowledge and belief. This declaration is recorded locally and is not an electronic signature accepted by BRA.'),
        _line('Declaration date', data['declaration']?['date']),
      ],
    ));

    for (final entry in _annexureTitles.entries) {
      final rows = List<Map<String, dynamic>>.from(
        (annexures[entry.key] as List? ?? []).map((row) => Map<String, dynamic>.from(row as Map)),
      );
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (_) => pw.Text('BSTS-03 • ${entry.value}',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        build: (_) => [
          pw.SizedBox(height: 8),
          _line('Taxpayer', registry['name'] ?? taxpayer['name']),
          _line('BNTN / NTN / FTN', registry['registration'] ?? taxpayer['ntn']),
          _line('Tax period', item['period']),
          pw.SizedBox(height: 8),
          if (rows.isEmpty)
            pw.Text('No entries recorded in this annexure.')
          else
            pw.TableHelper.fromTextArray(
              headers: const ['Party / importer', 'NTN / CNIC', 'District', 'Document type', 'Document / GD no.', 'Date', 'CPC code', 'Rate %', 'Value PKR', 'Tax PKR', 'Withheld PKR', 'Notes'],
              data: rows.map((r) => [
                r['party'] ?? '',r['identifier'] ?? '',r['district'] ?? '',
                r['documentType'] ?? '',r['documentNumber'] ?? '',r['documentDate'] ?? '',
                ((r['cpcCode']?.toString().isNotEmpty ?? false) ? r['cpcCode'] : r['category']) ?? '',r['rate'] ?? '',r['value'] ?? '',
                r['tax'] ?? '',r['withheld'] ?? '',r['notes'] ?? '',
              ]).toList(),
              headerStyle: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 7),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            ),
          pw.SizedBox(height: 14),
          _notice('Offline prototype annexure. Confirm the official BRA annexure requirements and applicable tax treatment before filing.'),
        ],
      ));
    }

    await Printing.sharePdf(bytes: await doc.save(), filename: 'BRA-BSTS-03-return-${item['id']}.pdf');
  }

  static Future<void> shareChallan(Map<String,dynamic> item, Map<String,dynamic> taxpayer) async {
    final doc = pw.Document();
    doc.addPage(pw.Page(pageFormat: PdfPageFormat.a4, build: (_) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('SALES TAX PAYMENT CHALLAN', style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        _notice('OFFLINE DEMONSTRATION — NOT VALID FOR BANK PAYMENT'),
        pw.Divider(),
        _line('Challan number', item['number']),
        _line('Taxpayer', taxpayer['name']),
        _line('NTN', taxpayer['ntn']),
        _line('Business', taxpayer['business_name']),
        _line('Amount', _money(item['amount']), bold: true),
        _line('Due date', (item['due_date'] as String).split('T').first),
        _line('Status', item['status']),
        _line('Generated', (item['created_at'] as String).split('T').first),
        pw.Spacer(),
        pw.Text('This is a locally generated sample challan. No payment reference is issued by a bank or tax authority.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      ],
    )));
    await Printing.sharePdf(bytes: await doc.save(), filename: 'tax-challan-${item['id']}.pdf');
  }

  static pw.Widget _notice(String text) => pw.Container(
    padding: const pw.EdgeInsets.all(7),
    color: PdfColors.amber100,
    child: pw.Text(text, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
  );

  static pw.Widget _line(String label, Object? value, {bool bold = false}) =>
    pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 3), child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(child: pw.Text(label, style: pw.TextStyle(fontSize: 8, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal))),
        pw.Expanded(child: pw.Text(value?.toString() ?? '', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 8, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal))),
      ],
    ));

  static String _money(Object? value) => 'Rs. ${(value as num? ?? 0).toStringAsFixed(2)}';
}
