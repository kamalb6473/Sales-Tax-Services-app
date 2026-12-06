import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Builds an annual archive from the officer's local return register.
/// Every calendar month is represented, including missing and nil returns.
class AnnualReturnExportService {
  static const annexureNames = <String, String>{
    'A': 'Purchases / local input tax',
    'B': 'Imports',
    'C': 'Sales / output tax',
    'D': 'Other adjustments',
    'E': 'Capital goods instalments',
  };

  static Map<String, dynamic> _form(Map<String, dynamic> record) {
    try {
      return Map<String, dynamic>.from(
        jsonDecode(record['form_data'] as String? ?? '{}') as Map,
      );
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Map<String, dynamic> _annexures(Map<String, dynamic> record) {
    final raw = _form(record)['annexures'];
    if (raw is! Map) return <String, dynamic>{};
    return Map<String, dynamic>.from(raw);
  }

  static List<Map<String, dynamic>> _entries(
    Map<String, dynamic> record,
    String code,
  ) {
    final raw = _annexures(record)[code];
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static bool _zero(Object? value) =>
      ((value as num?)?.toDouble() ?? double.tryParse(value?.toString() ?? '') ?? 0) == 0;

  static bool _isNil(Map<String, dynamic> record) {
    if (!_zero(record['sales']) ||
        !_zero(record['purchases']) ||
        !_zero(record['output_tax']) ||
        !_zero(record['input_tax']) ||
        !_zero(record['payable'])) return false;
    for (final code in annexureNames.keys) {
      if (_entries(record, code).isNotEmpty) return false;
    }
    return true;
  }

  static String _monthStatus(List<Map<String, dynamic>> records) {
    final submitted = records.where((r) => r['status'] == 'Submitted').toList();
    if (submitted.isNotEmpty) {
      return submitted.every(_isNil) ? 'Nil return filed' : 'Return filed';
    }
    return records.any((r) => r['status'] == 'Draft')
        ? 'Draft only - not filed'
        : 'Not filed - no return record';
  }

  static List<Map<String, dynamic>> _yearMonths(
    int year,
    List<Map<String, dynamic>> records, {
    int startMonth = 1,
    int endMonth = 12,
  }) {
    return List.generate(endMonth - startMonth + 1, (index) {
      final monthNumber = startMonth + index;
      final period = '$year-${monthNumber.toString().padLeft(2, '0')}';
      final monthRecords = records.where((r) => r['period'] == period).toList();
      final submitted = monthRecords.where((r) => r['status'] == 'Submitted').toList();
      return <String, dynamic>{
        'period': period,
        'status': _monthStatus(monthRecords),
        'return_count': submitted.length,
        'sales': submitted.fold<double>(0, (s, r) => s + ((r['sales'] as num?)?.toDouble() ?? 0)),
        'purchases': submitted.fold<double>(0, (s, r) => s + ((r['purchases'] as num?)?.toDouble() ?? 0)),
        'output_tax': submitted.fold<double>(0, (s, r) => s + ((r['output_tax'] as num?)?.toDouble() ?? 0)),
        'input_tax': submitted.fold<double>(0, (s, r) => s + ((r['input_tax'] as num?)?.toDouble() ?? 0)),
        'payable': submitted.fold<double>(0, (s, r) => s + ((r['payable'] as num?)?.toDouble() ?? 0)),
      };
    });
  }

  static String _display(Object? value) {
    if (value == null) return '';
    if (value is Map || value is List) return jsonEncode(value);
    return value.toString();
  }

  static Future<Uint8List> buildExcel({
    required Map<String, dynamic> taxpayer,
    required int year,
    required List<Map<String, dynamic>> records,
    int startMonth = 1,
    int endMonth = 12,
  }) async {
    if (startMonth < 1 || endMonth > 12 || startMonth > endMonth) throw ArgumentError('Invalid month range');
    final workbook = Excel.createExcel();
    final summary = workbook['Annual Summary'];
    final months = _yearMonths(year, records, startMonth: startMonth, endMonth: endMonth);
    summary.appendRow([
      TextCellValue('BRA e-Portal - Annual return archive'),
    ]);
    summary.appendRow([TextCellValue('Taxpayer'), TextCellValue(_display(taxpayer['name']))]);
    summary.appendRow([TextCellValue('Business'), TextCellValue(_display(taxpayer['business_name']))]);
    summary.appendRow([TextCellValue('NTN'), TextCellValue(_display(taxpayer['ntn']))]);
    summary.appendRow([TextCellValue('Tax year'), IntCellValue(year)]);
    summary.appendRow([TextCellValue('LOCAL PROTOTYPE EXPORT - NOT AN OFFICIAL BRA FILING OR RECEIPT')]);
    summary.appendRow([]);
    summary.appendRow([
      for (final h in ['Tax period', 'Filing status', 'Submitted returns', 'Sales', 'Purchases', 'Output tax', 'Input tax', 'Payable'])
        TextCellValue(h),
    ]);
    for (final month in months) {
      summary.appendRow([
        TextCellValue(month['period'] as String),
        TextCellValue(month['status'] as String),
        IntCellValue(month['return_count'] as int),
        for (final key in ['sales', 'purchases', 'output_tax', 'input_tax', 'payable'])
          DoubleCellValue((month[key] as num).toDouble()),
      ]);
    }

    final returnsSheet = workbook['Monthly Returns'];
    final returnHeaders = [
      'Tax period', 'Record ID', 'Record status', 'Filing method',
      'Sales', 'Purchases', 'Output tax', 'Input tax', 'Payable',
      'Created at', 'Form data (JSON)',
    ];
    returnsSheet.appendRow(returnHeaders.map(TextCellValue.new).toList());
    for (final month in months) {
      final periodRecords = records.where((r) => r['period'] == month['period']).toList();
      if (periodRecords.isEmpty) {
        returnsSheet.appendRow([
          TextCellValue(month['period'] as String),
          TextCellValue(''),
          TextCellValue('Not filed - no return record'),
          for (var i = 0; i < 8; i++) TextCellValue(''),
        ]);
      } else {
        for (final record in periodRecords) {
          returnsSheet.appendRow([
            TextCellValue(_display(record['period'])),
            TextCellValue(_display(record['id'])),
            TextCellValue(_display(record['status'])),
            TextCellValue(_display(record['filing_method'] ?? _form(record)['filingMode'])),
            for (final key in ['sales', 'purchases', 'output_tax', 'input_tax', 'payable'])
              DoubleCellValue((record[key] as num?)?.toDouble() ?? 0),
            TextCellValue(_display(record['created_at'])),
            TextCellValue(record['form_data']?.toString() ?? '{}'),
          ]);
        }
      }
    }

    for (final code in annexureNames.keys) {
      final sheet = workbook['Annexure $code'];
      final allKeys = <String>{'Tax period', 'Return ID', 'Return status', 'Entry number'};
      for (final record in records.where((r) => r['period'].toString().startsWith('$year-'))) {
        for (final entry in _entries(record, code)) {
          allKeys.addAll(entry.keys.map((k) => k.toString()));
        }
      }
      final headers = allKeys.toList();
      sheet.appendRow(headers.map(TextCellValue.new).toList());
      for (final month in months) {
        final periodRecords = records.where((r) => r['period'] == month['period']).toList();
        final submitted = periodRecords.where((r) => r['status'] == 'Submitted').toList();
        var emitted = false;
        for (final record in periodRecords) {
          final entries = _entries(record, code);
          if (entries.isEmpty) continue;
          for (var i = 0; i < entries.length; i++) {
            final values = <String, dynamic>{
              'Tax period': record['period'],
              'Return ID': record['id'],
              'Return status': record['status'],
              'Entry number': i + 1,
              ...entries[i],
            };
            sheet.appendRow([
              for (final header in headers)
                _cell(values[header]),
            ]);
            emitted = true;
          }
        }
        if (!emitted) {
          final status = submitted.isEmpty
              ? (periodRecords.any((r) => r['status'] == 'Draft') ? 'Draft only - not filed' : 'Not filed - no return record')
              : submitted.every(_isNil) ? 'Nil return filed - no annexure entries' : 'Filed - no entries in this annexure';
          final values = <String, dynamic>{
            'Tax period': month['period'],
            'Return ID': '',
            'Return status': status,
            'Entry number': '',
          };
          sheet.appendRow([for (final header in headers) _cell(values[header])]);
        }
      }
    }

    if (workbook.tables.containsKey('Sheet1') && workbook.tables.length > 1) {
      workbook.delete('Sheet1');
    }
    final bytes = workbook.save();
    if (bytes == null) throw StateError('Excel workbook could not be generated.');
    return Uint8List.fromList(bytes);
  }

  static CellValue _cell(Object? value) {
    if (value == null) return TextCellValue('');
    if (value is bool) return TextCellValue(value ? 'Yes' : 'No');
    if (value is int) return IntCellValue(value);
    if (value is num) return DoubleCellValue(value.toDouble());
    return TextCellValue(_display(value));
  }

  static Future<Uint8List> buildPdf({
    required Map<String, dynamic> taxpayer,
    required int year,
    required List<Map<String, dynamic>> records,
    int startMonth = 1,
    int endMonth = 12,
  }) async {
    if (startMonth < 1 || endMonth > 12 || startMonth > endMonth) throw ArgumentError('Invalid month range');
    final document = pw.Document();
    final months = _yearMonths(year, records, startMonth: startMonth, endMonth: endMonth);
    document.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (context) => pw.Text('BRA e-Portal | Annual return archive',
          style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8)),
      ),
      build: (context) => [
        pw.Text('Sales Tax Return Archive - $year-${startMonth.toString().padLeft(2, '0')} to $year-${endMonth.toString().padLeft(2, '0')}',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.Text('Taxpayer: ${_display(taxpayer['name'])}'),
        pw.Text('Business: ${_display(taxpayer['business_name'])}'),
        pw.Text('NTN: ${_display(taxpayer['ntn'])}'),
        pw.Text('LOCAL PROTOTYPE EXPORT - NOT AN OFFICIAL BRA FILING OR RECEIPT',
            style: pw.TextStyle(fontSize: 8, color: PdfColors.red)),
        pw.SizedBox(height: 14),
        pw.Text('Monthly filing summary',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.TableHelper.fromTextArray(
          headers: ['Period', 'Filing status', 'Returns', 'Sales', 'Purchases', 'Output tax', 'Input tax', 'Payable'],
          data: [
            for (final m in months)
              [
                m['period'].toString(), m['status'].toString(), m['return_count'].toString(),
                for (final key in ['sales', 'purchases', 'output_tax', 'input_tax', 'payable'])
                  ((m[key] as num).toDouble()).toStringAsFixed(2),
              ],
          ],
          headerStyle: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 6),
          cellAlignment: pw.Alignment.centerLeft,
        ),
        pw.SizedBox(height: 14),
        for (final month in months) ...[
          pw.Text('${month['period']} - ${month['status']}',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          for (final record in records.where((r) => r['period'] == month['period'])) ...[
            pw.SizedBox(height: 4),
            pw.Text('Return #${record['id']} | ${record['status']} | Method: ${_display(record['filing_method'] ?? _form(record)['filingMode'])}',
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            pw.TableHelper.fromTextArray(
              headers: ['Particular', 'Amount (PKR)'],
              data: [
                for (final pair in <String, String>{
                  'Sales': _display(record['sales']),
                  'Purchases': _display(record['purchases']),
                  'Output tax': _display(record['output_tax']),
                  'Input tax': _display(record['input_tax']),
                  'Payable': _display(record['payable']),
                }.entries) [pair.key, pair.value],
              ],
              headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 8),
            ),
          ],
          for (final code in annexureNames.keys) ...[
            pw.SizedBox(height: 5),
            pw.Text('Annexure $code - ${annexureNames[code]}',
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            ..._annexureBlocks(month['period'] as String, code, records),
          ],
          pw.SizedBox(height: 10),
        ],
      ],
    ));
    return Uint8List.fromList(await document.save());
  }

  static List<pw.Widget> _annexureBlocks(
    String period,
    String code,
    List<Map<String, dynamic>> records,
  ) {
    final blocks = <pw.Widget>[];
    final monthRecords = records.where((r) => r['period'] == period).toList();
    var count = 0;
    for (final record in monthRecords) {
      final entries = _entries(record, code);
      for (var index = 0; index < entries.length; index++) {
        count++;
        final values = entries[index];
        blocks.add(pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 5),
          padding: const pw.EdgeInsets.all(5),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('Return #${record['id']} - ${record['status']} - Entry ${index + 1}',
                style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
            pw.TableHelper.fromTextArray(
              headers: ['Field', 'Value'],
              data: values.entries.map((e) => [e.key, _display(e.value)]).toList(),
              headerStyle: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 6),
            ),
          ]),
        ));
      }
    }
    if (count == 0) {
      final submitted = monthRecords.where((r) => r['status'] == 'Submitted').toList();
      final status = submitted.isEmpty
          ? (monthRecords.any((r) => r['status'] == 'Draft')
              ? 'Draft only - not filed'
              : 'Not filed - no return record')
          : submitted.every(_isNil)
              ? 'Nil return filed - no annexure entries'
              : 'Filed - no entries in this annexure';
      blocks.add(pw.Text(status, style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)));
    }
    return blocks;
  }
}
