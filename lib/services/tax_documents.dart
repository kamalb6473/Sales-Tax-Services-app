import 'dart:convert';
import '../app_strings.dart';
import 'dart:io' show Platform;
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:file_saver/file_saver.dart';
import 'package:open_filex/open_filex.dart';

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
  /// Android exports are saved as real .pdf files with the PDF MIME type,
  /// then opened through ACTION_VIEW so Android routes them to a PDF reader.
  /// Other platforms retain the native share/export flow.
  static Future<void> _exportPdf(Uint8List bytes, String filename) async {
    if (Platform.isAndroid) {
      final name = filename.toLowerCase().endsWith('.pdf')
          ? filename.substring(0, filename.length - 4)
          : filename;
      final path = await FileSaver.instance.saveFile(
        name: name,
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
      await OpenFilex.open(path, type: 'application/pdf');
      return;
    }
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }

  static Future<void> shareReturn(Map<String,dynamic> item, Map<String,dynamic> taxpayer) async {
    final doc = pw.Document();
    final logoBytes = await rootBundle.load('assets/images/bra_logo_full.png');
    final braLogo = pw.MemoryImage(logoBytes.buffer.asUint8List());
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
          pw.Center(child: pw.Image(braLogo, width: 300, height: 78, fit: pw.BoxFit.contain)),
          pw.Container(height: 1, color: PdfColor.fromInt(0xFF087044)),
        ],
      ),
      build: (_) => [
        pw.SizedBox(height: 12),
        pw.Center(child: pw.Text(AppStrings.t('SALES TAX ON SERVICES RETURN'),
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold))),
        pw.Center(child: pw.Text(AppStrings.t('BSTS-03 • Balochistan Sales Tax on Services Rules, 2018'))),
        pw.SizedBox(height: 5),
        _notice('OFFLINE DEMONSTRATION COPY — NOT AN OFFICIAL BRA RETURN'),
        pw.SizedBox(height: 10),
        pw.Text(AppStrings.t('Registry'), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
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
        pw.Text(AppStrings.t('Sales Tax Credit, Debit and Payable / Refundable'),
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.TableHelper.fromTextArray(
          headers: ['Sr.', AppStrings.t('Description'), AppStrings.t('Amount (PKR)')],
          data: [
            for (var n = 1; n <= 29; n++)
              [n.toString(), AppStrings.t(_returnLabels[n] ?? ''), _money(lines['$n'])],
          ],
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
          cellStyle: const pw.TextStyle(fontSize: 8),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          cellAlignment: pw.Alignment.centerLeft,
          columnWidths: {0: const pw.FixedColumnWidth(28), 2: const pw.FixedColumnWidth(100)},
        ),
        _line('30 • Refund bank account', data['refundBankAccount']),
        pw.SizedBox(height: 10),
        pw.Text(AppStrings.t('Declaration'), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.Text('${AppStrings.t('I,')} ${data['declaration']?['authorizedPerson'] ?? ''}, ${AppStrings.t('CNIC')} ${data['declaration']?['cnic'] ?? ''}, ${AppStrings.t('declare that the information is correct and complete to the best of my knowledge and belief. This declaration is recorded locally and is not an electronic signature accepted by BRA.')}'),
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
        header: (_) => pw.Text('BSTS-03 • ${AppStrings.t(entry.value)}',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        build: (_) => [
          pw.SizedBox(height: 8),
          _line('Taxpayer', registry['name'] ?? taxpayer['name']),
          _line('BNTN / NTN / FTN', registry['registration'] ?? taxpayer['ntn']),
          _line('Tax period', item['period']),
          pw.SizedBox(height: 8),
          if (rows.isEmpty)
            pw.Text(AppStrings.t('No entries recorded in this annexure.'))
          else
            pw.TableHelper.fromTextArray(
              headers: ['Party / importer', 'NTN / CNIC', 'District', 'Document type', 'Document / GD no.', 'Date', 'CPC code', 'Rate %', 'Value PKR', 'Tax PKR', 'Withheld PKR', 'Notes'].map(AppStrings.t).toList(),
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

    await _exportPdf(await doc.save(), 'BRA-BSTS-03-return-${item['id']}.pdf');
  }

  static Future<void> shareChallan(Map<String,dynamic> item, Map<String,dynamic> taxpayer) async {
    final doc = pw.Document();
    final logoBytes = await rootBundle.load('assets/images/bra_logo_full.png');
    final braLogo = pw.MemoryImage(logoBytes.buffer.asUint8List());
    doc.addPage(pw.Page(pageFormat: PdfPageFormat.a4, build: (_) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Center(child: pw.Image(braLogo, width: 300, height: 78, fit: pw.BoxFit.contain)),
        pw.SizedBox(height: 12),
        pw.Center(child: pw.Text(AppStrings.t('GOVERNMENT OF BALOCHISTAN'), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold))),
        pw.Center(child: pw.Text(AppStrings.t('BALOCHISTAN REVENUE AUTHORITY'), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold))),
        pw.Center(child: pw.Text(AppStrings.t('SALES TAX PAYMENT CHALLAN • BSTS-04'), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold))),
        pw.Center(child: pw.Text(AppStrings.t('Section 18 • Rule 17 / Form 165'))),
        pw.SizedBox(height: 8),
        _notice('LOCAL DRAFT ONLY — NOT AN OFFICIAL BRA CHALLAN OR VALID BANK PAYMENT SLIP'),
        pw.Divider(),
        _line('Local reference (not PSID)', item['number']),
        _line('BNTN / NTN / FTN', taxpayer['ntn']),
        _line('Tax period', item['tax_period'] ?? 'See linked return'),
        _line('Taxpayer name', taxpayer['name']),
        _line('Taxpayer type', 'Not verified in this local prototype'),
        _line('Status / residency', 'Not verified in this local prototype'),
        _line('Principal service / category / code', 'Not supplied by local registry'),
        _line('Address', taxpayer['address']),
        pw.SizedBox(height: 8),
        pw.Text(AppStrings.t('Head of Account: B02387 — Balochistan Sales Tax on Services'), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.TableHelper.fromTextArray(
          headers: const ['Sr.', 'Description', 'Amount (PKR)'],
          data: [
            ['1', 'Net balance payable per locally saved BSTS-03 (line 29)', _money(item['amount'])],
            ['2', 'Penalty / Fine (Section 48) — breakdown not available', '—'],
            ['3', 'Additional Tax / Default Surcharge (Section 49) — breakdown not available', '—'],
            ['4', 'Arrears — breakdown not available', '—'],
            ['','Total amount recorded locally', _money(item['amount'])],
          ],
          headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
        ),
        pw.SizedBox(height: 8),
        _line('Due date (rule-based reference)', (item['due_date'] as String).split('T').first),
        _line('Local record status', item['status']),
        _line('Generated locally', (item['created_at'] as String).split('T').first),
        pw.SizedBox(height: 16),
        pw.Container(
          width: double.infinity, padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey)),
          child: pw.Column(children: [
            pw.Text(AppStrings.t('PSID / BARCODE: NOT ISSUED'), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.Text(AppStrings.t('A valid PSID can only be issued by BRA’s authorised e-payment system after return verification. This local reference cannot be used at a bank, ATM, mobile wallet or payment gateway.'), textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 9)),
          ]),
        ),
        pw.Spacer(),
        pw.Text(AppStrings.t('Payment channels, CPR and payment confirmation are not connected to this application. Obtain the official BSTS-04/PSID from eBRA before making payment.'), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      ],
    )));
    await _exportPdf(await doc.save(), 'tax-challan-${item['id']}.pdf');
  }

  static pw.Widget _notice(String text) => pw.Container(
    padding: const pw.EdgeInsets.all(7),
    color: PdfColors.amber100,
    child: pw.Text(AppStrings.t(text), style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
  );

  static pw.Widget _line(String label, Object? value, {bool bold = false}) =>
    pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 3), child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(child: pw.Text(AppStrings.t(label), style: pw.TextStyle(fontSize: 8, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal))),
        pw.Expanded(child: pw.Text(value?.toString() ?? '', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 8, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal))),
      ],
    ));

  static String _money(Object? value) => 'Rs. ${(value as num? ?? 0).toStringAsFixed(2)}';
}
