import 'dart:convert';
import 'package:flutter/material.dart';
import '../app_strings.dart';
import '../app_strings.dart';
import '../services/tax_database.dart';
import '../services/bra_tax_templates.dart';
import '../services/tax_documents.dart';
import '../widgets/cpc_service_picker.dart';

class ReturnsScreen extends StatefulWidget {
  const ReturnsScreen({super.key, required this.user});
  final Map<String, dynamic> user;
  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    final result = await TaxDatabase.instance.rows('returns', widget.user['id'] as int);
    if (mounted) setState(() { items = result; loading = false; });
  }

  void showDetails(Map<String, dynamic> item) {
    Map<String, dynamic> data = {};
    try { data = jsonDecode(item['form_data'] as String? ?? '{}') as Map<String, dynamic>; } catch (_) {}
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('BSTS-03 • ${item['period']}', style: Theme.of(context).textTheme.titleLarge),
            Text('${AppStrings.t('Return reference')} RET-${item['id']} • ${AppStrings.t(item['status'].toString())}'),
            Divider(),
            _detail('Registered person', data['registry']?['name']?.toString() ?? widget.user['name'].toString()),
            _detail('BNTN / NTN / FTN', data['registry']?['registration']?.toString() ?? widget.user['ntn'].toString()),
            _detail('Principal service', data['registry']?['principalService']?.toString() ?? '—'),
            _detail('CPC category', '${data['registry']?['serviceCategory'] ?? ''} / ${data['registry']?['serviceSubcategory'] ?? ''}'),
            _detail('CPC code', data['registry']?['serviceCode']?.toString() ?? '—'),
            _detail('Tax office', data['registry']?['taxOffice']?.toString() ?? '—'),
            SizedBox(height: 8),
            Text(AppStrings.t('Main return computation'), style: TextStyle(fontWeight: FontWeight.bold)),
            for (final n in [5, 8, 11, 12, 13, 17, 19, 20, 21, 22, 26, 29])
              _detail('Line $n • ${_labels[n]}', _money(data['lines']?['$n'] ?? 0)),
            SizedBox(height: 8),
            Text(AppStrings.t('Annexures'), style: TextStyle(fontWeight: FontWeight.bold)),
            for (final a in _annexures.entries)
              _detail(a.value, '${(data['annexures']?[a.key] as List? ?? []).length} entries'),
            if (item['status'] == 'Draft')
              FilledButton.icon(onPressed: () {
                Navigator.pop(sheetContext);
                resumeDraft(item, data);
              }, icon: const Icon(Icons.edit_note), label: Text(AppStrings.t('Continue saved draft'))),
            FilledButton.icon(
              onPressed: () => TaxDocuments.shareReturn(item, widget.user),
              icon: const Icon(Icons.picture_as_pdf), label: Text(AppStrings.t('Export PDF')),
            ),
          ],
        )),
      )),
    );
  }

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Text(AppStrings.t(label), style: const TextStyle(color: Colors.grey))),
      Expanded(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
    ]),
  );

  String _money(Object? value) => 'Rs. ${(value as num? ?? 0).toStringAsFixed(2)}';

  Future<void> resumeDraft(Map<String, dynamic> item, Map<String, dynamic> data) async {
    final master = await TaxDatabase.instance.taxpayerById(widget.user['id'] as int) ?? widget.user;
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => Bsts03FormPage(
        user: master,
        initialData: data,
        initialDraftId: item['id'] as int,
      )),
    );
    if (result == null) return;
    final lines = result['lines'] as Map<String, dynamic>;
    await TaxDatabase.instance.updateReturnRecord(item['id'] as int, {
      'taxpayer_id': widget.user['id'] as int,
      'period': result['period'],
      'sales': ((lines['9'] as num) + (lines['10'] as num)).toDouble(),
      'purchases': ((lines['1'] as num) + (lines['2'] as num) + (lines['3'] as num)).toDouble(),
      'output_tax': lines['11'], 'input_tax': lines['5'], 'payable': lines['29'],
      'status': result['status'], 'created_at': DateTime.now().toIso8601String(),
      'form_data': jsonEncode(result),
    });
    await load();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Saved return updated.'))));
  }

  Future<void> create() async {
    final master = await TaxDatabase.instance.taxpayerById(widget.user['id'] as int) ?? widget.user;
    final result = await Navigator.push<Map<String, dynamic>>(
      context, MaterialPageRoute(builder: (_) => Bsts03FormPage(user: master)),
    );
    if (result == null) return;
    final taxpayerId = widget.user['id'] as int;
    final period = result['period'] as String;
    final lines = result['lines'] as Map<String, dynamic>;
    final sales = ((lines['9'] as num) + (lines['10'] as num)).toDouble();
    final purchases = ((lines['1'] as num) + (lines['2'] as num) + (lines['3'] as num)).toDouble();
    final record = {
      'taxpayer_id': taxpayerId, 'period': period, 'sales': sales,
      'purchases': purchases, 'output_tax': lines['11'],
      'input_tax': lines['5'], 'payable': lines['29'],
      'status': result['status'], 'created_at': DateTime.now().toIso8601String(),
      'form_data': jsonEncode(result),
    };
    final draftId = result['draftId'] as int?;
    if (draftId != null) {
      await TaxDatabase.instance.updateReturnRecord(draftId, record);
    } else {
      if (await TaxDatabase.instance.returnPeriodExists(taxpayerId, period)) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.t('A return already exists for this tax period. Open the saved draft or choose another tax period.'))),
        );
        return;
      }
      await TaxDatabase.instance.saveReturn(record);
    }
    await load();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings.t(result['status'] == 'Draft' ? 'BSTS-03 draft saved locally.' : 'BSTS-03 return saved locally as submitted.'))),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton.extended(
      onPressed: create, icon: const Icon(Icons.add), label: Text(AppStrings.t('New BSTS-03 return')),
    ),
    body: loading ? Center(child: CircularProgressIndicator())
      : items.isEmpty ? Center(child: Text(AppStrings.t('No returns yet. Tap New BSTS-03 return to begin.')))
      : ListView(padding: const EdgeInsets.all(12), children: items.map((item) => Card(
        child: ListTile(
          leading: const Icon(Icons.receipt_long),
          title: Text('BSTS-03 • ${item['period']}'),
          subtitle: Text('${AppStrings.t('Balance payable / refundable:')} Rs. ${(item['payable'] as num).toStringAsFixed(2)} • ${AppStrings.t(item['status'].toString())}'),
          trailing: PopupMenuButton<String>(
            onSelected: (action) { if (action == 'pdf') TaxDocuments.shareReturn(item, widget.user); else showDetails(item); },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'details', child: Text(AppStrings.t('View return'))),
              PopupMenuItem(value: 'pdf', child: Text(AppStrings.t('Export PDF'))),
            ],
          ),
          onTap: () => showDetails(item),
        ),
      )).toList()),
  );
}

const Map<int, String> _labels = {
  1:'Domestic purchases', 2:'Imports', 3:'Capital goods input tax',
  4:'Non-creditable inputs', 5:'Input tax for the month', 6:'Credit brought forward',
  7:'Sales tax withheld by buyer', 8:'Accumulated credit', 9:'Services provided/rendered',
  10:'Services exported', 11:'Output tax for the month',
  12:'Input tax adjustment for the month (subject to 90% limit)', 13:'Available balance (credit/debit)',
  14:'Capital goods credit balance', 15:'Tax withheld as withholding agent',
  16:'Reverse charge tax', 17:'Sales tax payable', 18:'Refund claim on capital / fixed assets',
  19:'Credit to be carried forward', 20:'End-of-year refund claim (as determined periodically)',
  21:'Net credit carried forward', 22:'Penalty, additional tax and arrears',
  23:'Penalty/fine (Section 48)', 24:'Additional tax/default surcharge (Section 49)',
  25:'Arrears', 26:'Total amount to be paid', 27:'Tax paid on normal/previous return',
  28:'Waiver of penalty/additional tax', 29:'Balance tax payable/(refundable)',
  30:'Select bank account for refund',
};

const Map<String, String> _annexures = {
  'A':'Annex-A • Domestic purchases',
  'B':'Annex-B • Imports',
  'C':'Annex-C • Domestic sales',
  'D':'Annex-D • Exports',
  'E':'Annex-E • Capital goods, plant, machinery and fixed assets',
};

class Bsts03FormPage extends StatefulWidget {
  const Bsts03FormPage({super.key, required this.user, this.initialData, this.initialDraftId});
  final Map<String, dynamic> user;
  final Map<String, dynamic>? initialData;
  final int? initialDraftId;
  @override
  State<Bsts03FormPage> createState() => _Bsts03FormPageState();
}

class _Bsts03FormPageState extends State<Bsts03FormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _period;
  late final TextEditingController _name;
  late final TextEditingController _registration;
  late final TextEditingController _taxOffice;
  Map<String, String> _cpcService = {};
  late final TextEditingController _place;
  late final TextEditingController _officeAddress;
  late final TextEditingController _cnic;
  late final TextEditingController _dob;
  late final TextEditingController _incorporation;
  late final TextEditingController _country;
  late final TextEditingController _declarant;
  late final TextEditingController _declarantCnic;
  late final TextEditingController _bankAccount;
  late final TextEditingController _submissionDate;
  final Map<int, TextEditingController> _amounts = {};
  final Map<String, List<Map<String, String>>> _annexureRows = {for (final key in _annexures.keys) key: []};
  String _taxpayerType = 'Individual';
  String _residency = 'Resident';
  String _returnType = 'Normal';
  bool _busy = false;
  String _filingMode = '';
  int _step = 0;
  int? _draftId;
  bool _eligibilityConfirmed = false;
  String _taxTreatment = 'standard';
  bool _section16DConfirmed = false;
  late final TextEditingController _otherServiceValue;
  String? _selectedTaxTemplateId;
  late final TextEditingController _grossServiceReceipts;
  late final TextEditingController _templateUnits;
  late final TextEditingController _outputTax;

  // A template is opt-in and never changes the ordinary guided/manual return path.
  BraTaxTemplate? get _selectedTaxTemplate => _filingMode == 'one_click'
      ? braTaxTemplateById(_selectedTaxTemplateId)
      : null;

  double get _templateTax => _selectedTaxTemplate?.calculate(
    grossReceipts: double.tryParse(_grossServiceReceipts.text.trim()) ?? 0,
    units: double.tryParse(_templateUnits.text.trim()) ?? 0,
  ) ?? 0;

  static const Set<int> _editable = {1,2,3,4,6,7,9,10,14,15,16,18,23,24,25,27,28};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _period = TextEditingController(text: '${now.year}-${now.month.toString().padLeft(2, '0')}');
    _name = TextEditingController(text: widget.user['name']?.toString() ?? '');
    _registration = TextEditingController(text: widget.user['ntn']?.toString() ?? '');
    _taxOffice = TextEditingController();
    Map<String, dynamic> registration = {};
    try { registration = jsonDecode(widget.user['registration_data'] as String? ?? '{}') as Map<String, dynamic>; } catch (_) {}
    _name.text = registration['registeredName']?.toString() ?? widget.user['name']?.toString() ?? '';
    _registration.text = widget.user['ntn']?.toString() ?? '';
    _taxpayerType = registration['taxpayerType']?.toString() ?? 'Individual';
    _residency = registration['residency']?.toString() ?? 'Resident';
    _country = TextEditingController(text: registration['country']?.toString() ?? '');
    final registeredAddress = registration['address'];
    final addressText = registeredAddress is Map
      ? (registeredAddress['line']?.toString() ?? [registeredAddress['officeNo'], registeredAddress['street'], registeredAddress['block'], registeredAddress['area'], registeredAddress['city'], registeredAddress['district'], registeredAddress['province']].where((v) => v != null && v.toString().trim().isNotEmpty).join(', '))
      : (widget.user['address']?.toString() ?? '');
    _officeAddress = TextEditingController(text: addressText);
    _place = TextEditingController(text: addressText);
    _cnic = TextEditingController(text: registration['cnic']?.toString().isNotEmpty == true ? registration['cnic'].toString() : (registration['passport']?.toString() ?? ''));
    _dob = TextEditingController(text: registration['dob']?.toString() ?? '');
    _incorporation = TextEditingController(text: registration['incorporation']?.toString() ?? '');
    _taxOffice.text = registration['taxOffice']?.toString() ?? '';
    final service = registration;
    _cpcService = {
      'category': service['serviceCategory']?.toString() ?? '',
      'subcategory': service['serviceSubcategory']?.toString() ?? '',
      'code': service['serviceCode']?.toString() ?? '',
      'description': service['principalService']?.toString() ?? '',
      'cpcVersion': service['cpcVersion']?.toString() ?? 'UN CPC Version 1.1',
    };
    final accounts = registration['bankAccounts'] as List? ?? [];
    final declarant = registration['declaration'] as Map? ?? {};
    _declarant = TextEditingController(text: declarant['name']?.toString() ?? '');
    _declarantCnic = TextEditingController(text: declarant['cnic']?.toString() ?? '');
    _bankAccount = TextEditingController(text: accounts.isNotEmpty ? (accounts.first['account']?.toString() ?? '') : '');
    _submissionDate = TextEditingController(text: DateTime.now().toIso8601String().split('T').first);
    _grossServiceReceipts = TextEditingController(text: '0');
    _templateUnits = TextEditingController(text: '1');
    _outputTax = TextEditingController(text: '0');
    _otherServiceValue = TextEditingController(text: '0');
    for (final n in _editable) { _amounts[n] = TextEditingController(text: '0'); }
    _draftId = widget.initialDraftId;
    final saved = widget.initialData;
    if (saved != null) {
      final registry = Map<String, dynamic>.from(saved['registry'] as Map? ?? {});
      final lines = Map<String, dynamic>.from(saved['lines'] as Map? ?? {});
      _filingMode = saved['filingMode']?.toString() ?? 'easy';
      _step = ((saved['step'] as num?)?.toInt() ?? 1).clamp(1, 5).toInt();
      _period.text = saved['period']?.toString() ?? _period.text;
      _returnType = registry['returnType']?.toString() ?? _returnType;
      _selectedTaxTemplateId = registry['taxTemplateId']?.toString();
      _taxTreatment = registry['taxTreatment']?.toString() ?? 'standard';
      _section16DConfirmed = registry['section16DConfirmed'] == true;
      _otherServiceValue.text = registry['otherServiceValue']?.toString() ?? '0';
      _eligibilityConfirmed = registry['templateEligibilityConfirmed'] == true;
      _grossServiceReceipts.text = registry['grossServiceReceipts']?.toString() ?? '0';
      _templateUnits.text = registry['templateUnits']?.toString() ?? '1';
      _outputTax.text = lines['11']?.toString() ?? '0';
      for (final entry in lines.entries) {
        final number = int.tryParse(entry.key.toString());
        if (number != null && _amounts.containsKey(number)) _amounts[number]!.text = entry.value.toString();
      }
      final annexures = Map<String, dynamic>.from(saved['annexures'] as Map? ?? {});
      for (final key in _annexureRows.keys) {
        _annexureRows[key]!.addAll((annexures[key] as List? ?? []).map((row) => Map<String, String>.from(row as Map)));
      }
    }
  }

  @override
  void dispose() {
    for (final c in [_period,_name,_registration,_taxOffice,_place,_officeAddress,_cnic,_dob,_incorporation,_country,_declarant,_declarantCnic,_bankAccount,_submissionDate,_grossServiceReceipts,_templateUnits,_outputTax,_otherServiceValue,..._amounts.values]) { c.dispose(); }
    super.dispose();
  }

  double _v(int n) => double.tryParse(_amounts[n]?.text.trim() ?? '') ?? 0;
  Map<int, double> _calculate() {
    final v = <int, double>{for (final n in _editable) n: _v(n)};
    final template = _selectedTaxTemplate;
    final domesticRows = _annexureRows['A']!;
    final importRows = _annexureRows['B']!;
    final salesRows = _annexureRows['C']!;
    final serviceSales = salesRows.where((row) {
      final type = (row['saleType'] ?? '').toLowerCase();
      return type.isEmpty || type == 'services';
    }).toList();

    if (domesticRows.isNotEmpty) {
      v[1] = domesticRows.fold<double>(0, (total, row) => total + (double.tryParse(row['tax'] ?? '') ?? 0));
      v[4] = domesticRows.fold<double>(0, (total, row) => total + (double.tryParse(row['nonCreditable'] ?? '') ?? 0));
      v[15] = domesticRows.fold<double>(0, (total, row) => total + (double.tryParse(row['withheld'] ?? '') ?? 0));
    }
    if (importRows.isNotEmpty) {
      v[2] = importRows.fold<double>(0, (total, row) => total + (double.tryParse(row['tax'] ?? '') ?? 0));
      v[4] = v[4]! + importRows.fold<double>(0, (total, row) => total + (double.tryParse(row['nonCreditable'] ?? '') ?? 0));
    }
    if (salesRows.isNotEmpty) {
      v[9] = serviceSales.fold<double>(0, (total, row) => total + (double.tryParse(row['value'] ?? '') ?? 0));
      v[7] = serviceSales.fold<double>(0, (total, row) => total + (double.tryParse(row['withheld'] ?? '') ?? 0));
    }

    final treatmentAllowsCredit = template == null && (
        _taxTreatment == 'standard' ||
        (_taxTreatment == 'reduced_elected_standard' && _section16DConfirmed) ||
        _taxTreatment == 'mixed');
    final capitalRows = _annexureRows['E']!;
    if (capitalRows.isNotEmpty && treatmentAllowsCredit) {
      v[3] = capitalRows.fold<double>(0, (total, row) {
        final tax = double.tryParse(row['adjustableTax'] ?? '') ?? 0;
        final instalment = int.tryParse(row['instalmentNo'] ?? '') ?? 0;
        return total + (instalment >= 1 && instalment <= 12 ? tax / 12 : 0);
      });
      v[14] = capitalRows.fold<double>(0, (total, row) {
        final tax = double.tryParse(row['adjustableTax'] ?? '') ?? 0;
        final previous = double.tryParse(row['previousCreditClaimed'] ?? '') ?? 0;
        final instalment = int.tryParse(row['instalmentNo'] ?? '') ?? 0;
        final current = instalment >= 1 && instalment <= 12 ? tax / 12 : 0;
        return total + (tax - previous - current).clamp(0, double.infinity).toDouble();
      });
    } else if (!treatmentAllowsCredit) {
      v[3] = 0;
      v[4] = v[1]! + v[2]!;
      v[14] = 0;
      v[6] = 0;
    }

    v[5] = v[1]! + v[2]! + v[3]! - v[4]!;
    v[8] = v[5]! + v[6]! + v[7]!;

    final annexureOutputTax = serviceSales.fold<double>(
      0,
      (total, row) => total + (double.tryParse(row['tax'] ?? '') ?? 0),
    );
    v[11] = template != null
        ? _templateTax
        : (salesRows.isNotEmpty
            ? annexureOutputTax
            : (double.tryParse(_outputTax.text.trim()) ?? 0));

    // BSTS-03 line 12: current eligible input (line 5) plus credit
    // carried forward as determined by BRA (line 6), limited by s.16CC.
    final otherServiceValue = double.tryParse(_otherServiceValue.text.trim()) ?? 0.0;
    final taxableServiceValue = v[9]!;
    final apportionmentRatio = _taxTreatment == 'mixed'
        ? (taxableServiceValue + otherServiceValue + v[10]!) > 0
            ? (taxableServiceValue / (taxableServiceValue + otherServiceValue + v[10]!)).clamp(0, 1).toDouble()
            : 0.0
        : 1.0;
    final availableInput = treatmentAllowsCredit
        ? (v[6]! + (v[5]! * apportionmentRatio)).clamp(0, double.infinity).toDouble()
        : 0.0;
    final periodAdjustmentCeiling = (v[11]! * 0.90).clamp(0, double.infinity).toDouble();
    v[12] = availableInput < periodAdjustmentCeiling ? availableInput : periodAdjustmentCeiling;

    v[13] = v[11]! - (v[7]! + v[12]!);
    v[17] = (v[13]! > 0 ? v[13]! : 0) + v[15]! + v[16]!;

    final availableRefundBalance = v[13]! < 0 ? -v[13]! : 0.0;
    v[18] = treatmentAllowsCredit && v[14]! == 0
        ? (_v(18) < availableRefundBalance ? _v(18) : availableRefundBalance)
        : 0.0;

    v[19] = v[13]! < 0 && (v[13]! + v[18]!) < 0
        ? -(v[13]! + v[18]!)
        : 0.0;
    final isJune = _period.text.trim().endsWith('-06');
    v[20] = isJune && v[19]! > 0 ? v[19]! : 0.0;
    v[21] = isJune ? 0.0 : v[19]!;

    v[22] = v[23]! + v[24]! + v[25]!;
    v[26] = v[17]! + v[22]!;
    v[29] = v[26]! - v[27]! - v[28]!;
    return v;
  }

  String _fmt(double value) => 'Rs. ${value.toStringAsFixed(2)}';

  Widget _text(String label, TextEditingController controller, {String? hint}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(controller: controller, decoration: InputDecoration(labelText: AppStrings.t(label), hintText: hint == null ? null : AppStrings.t(hint))),
  );

  Widget _amountField(int n) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextFormField(
      controller: _amounts[n], keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: AppStrings.t(_labels[n] ?? ''), prefixText: 'Rs. '),
      validator: (value) { final x = double.tryParse(value ?? ''); return x == null || x < 0 ? AppStrings.t('Enter a non-negative amount') : null; },
      onChanged: (_) => setState(() {}),
    ),
  );

  Widget _questionAmountField(int n, String question) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.t(question), style: const TextStyle(fontWeight: FontWeight.w600)),
        SizedBox(height: 6),
        TextFormField(
          controller: _amounts[n],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: '${AppStrings.t('Amount for line')} $n', prefixText: 'Rs. '),
          validator: (value) {
            final amount = double.tryParse(value ?? '');
            return amount == null || amount < 0 ? AppStrings.t('Enter a non-negative amount') : null;
          },
          onChanged: (_) => setState(() {}),
        ),
      ],
    ),
  );

  Widget _outputTaxQuestion() {
    final hasAnnexureC = _annexureRows['C']!.isNotEmpty;
    final annexureTax = _annexureRows['C']!.fold<double>(
      0,
      (total, row) => total + ((row['saleType'] == null || row['saleType']!.isEmpty || row['saleType']!.toLowerCase() == 'services')
          ? (double.tryParse(row['tax'] ?? '') ?? 0)
          : 0),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppStrings.t('What is the total output tax on your taxable service invoices?'),
            style: TextStyle(fontWeight: FontWeight.w600)),
          SizedBox(height: 6),
          TextFormField(
            controller: _outputTax,
            readOnly: hasAnnexureC,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: AppStrings.t('Output tax for line 11'),
              prefixText: 'Rs. ',
              helperText: AppStrings.t(hasAnnexureC ? 'Calculated from the tax amounts recorded in Annexure C.' : 'Enter the total from your sales records if Annexure C is not itemized here.'),
            ),
            onChanged: (_) => setState(() {}),
            validator: (value) {
              final amount = double.tryParse(value ?? '');
              return amount == null || amount < 0 ? 'Enter a non-negative amount' : null;
            },
          ),
          if (hasAnnexureC)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${AppStrings.t('Annexure C total:')} Rs. ${annexureTax.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 12, color: Colors.black54)),
            ),
        ],
      ),
    );
  }

  Widget _computedLine(int n, Map<int, double> values) => Card(
    child: ListTile(
      dense: true,
      title: Text(AppStrings.t(_labels[n] ?? '')),
      trailing: Text(_fmt(values[n] ?? 0), style: const TextStyle(fontWeight: FontWeight.bold)),
    ),
  );

  Future<void> _addAnnexureRow(String key) async {
    final fields = <String, TextEditingController>{
      'party':TextEditingController(),'identifier':TextEditingController(),'district':TextEditingController(),'documentType':TextEditingController(),'documentNumber':TextEditingController(),
      'documentDate':TextEditingController(),'category':TextEditingController(),'rate':TextEditingController(),'value':TextEditingController(),'tax':TextEditingController(),'withheld':TextEditingController(),'notes':TextEditingController(),
      'taxAuthority':TextEditingController(),'paidFromRegisteredBank':TextEditingController(),'supplierActiveRegistration':TextEditingController(),
      'adjustableTax':TextEditingController(),'instalmentNo':TextEditingController(),'previousCreditClaimed':TextEditingController(),
      'nonCreditable':TextEditingController(),'saleType':TextEditingController(),
    };
    final labels = <String, String>{
      'party':'Supplier / buyer / importer name','identifier':'NTN or CNIC',
      'district':'District','documentType':'Invoice / GD / document type',
      'documentNumber':'Invoice / GD number','documentDate':'Document date (YYYY-MM-DD)',
      'category':'CPC code (optional; use picker below for services)','rate':'Tax rate (%)',
      'value':'Value excluding sales tax (PKR)','tax':'Sales tax involved (PKR)',
      'withheld':'Tax withheld (PKR)','notes':'Other particulars / notes',
      'taxAuthority':'Tax paid to (BRA / FBR / Customs / other provincial authority)',
      'paidFromRegisteredBank':'Was payment made from your BRA-registered bank account? (Yes / No / Not sure)',
      'supplierActiveRegistration':'Was the supplier registered and active with BRA or FBR? (Yes / No / Not sure)',
      'adjustableTax':'Adjustable input tax for this asset (PKR, after disallowed amounts)',
      'instalmentNo':'Current instalment number (1 to 12)',
      'previousCreditClaimed':'Input tax credit already claimed in earlier instalments (PKR)',
      'nonCreditable':'Non-creditable input tax for this purchase (PKR)',
      'saleType':'Sale type (enter Services or Goods)',
    };
    Map<String, String> annexureCpc = {};
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('${AppStrings.t('Add')} ${AppStrings.t(_annexures[key] ?? '')} ${AppStrings.t('entry')}'),
      content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final entry in fields.entries.where((entry) {
            const capitalFields = ['adjustableTax','instalmentNo','previousCreditClaimed'];
            if (key == 'E') return !['nonCreditable','saleType'].contains(entry.key);
            if (key == 'C') return !capitalFields.contains(entry.key) && entry.key != 'nonCreditable';
            if (key == 'A' || key == 'B') return !capitalFields.contains(entry.key) && entry.key != 'saleType';
            return !capitalFields.contains(entry.key) && entry.key != 'nonCreditable' && entry.key != 'saleType';
          })) Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextField(
              controller: entry.value,
              onChanged: entry.key == 'category' ? (_) => annexureCpc = {} : null,
              keyboardType: ['rate','value','tax','withheld','adjustableTax','previousCreditClaimed'].contains(entry.key) ? const TextInputType.numberWithOptions(decimal: true) : entry.key == 'instalmentNo' ? TextInputType.number : TextInputType.text,
              decoration: InputDecoration(labelText: AppStrings.t(labels[entry.key] ?? '')),
            ),
          ),
          SizedBox(height: 8),
          Text(AppStrings.t('Goods and services are classified under CPC. This service picker suggests service codes; use the official CPC catalogue for goods codes.')),
          CpcServicePicker(onChanged: (selection) {
            annexureCpc = selection;
            fields['category']!.text = selection['code'] ?? '';
          }),
        ],
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(AppStrings.t('Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(AppStrings.t('Add entry'))),
      ],
    ));
    if (saved == true) {
      final row = <String, String>{for (final e in fields.entries) e.key: e.value.text.trim(),
        'cpcVersion':annexureCpc['cpcVersion'] ?? 'UN CPC Version 1.1',
        'cpcCategory':annexureCpc['category'] ?? '',
        'cpcSubcategory':annexureCpc['subcategory'] ?? '',
        'cpcCode':annexureCpc['code'] ?? fields['category']!.text.trim(),
        'cpcDescription':annexureCpc['description'] ?? '',
      };
      final numberKeys = ['rate','value','tax','withheld','adjustableTax','previousCreditClaimed','nonCreditable'];
      for (final k in numberKeys.where((k) => row[k]!.isNotEmpty)) {
        if (row[k]!.isNotEmpty && (double.tryParse(row[k]!) == null || double.parse(row[k]!) < 0)) {
          for (final c in fields.values) { c.dispose(); }
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Annexure amounts must be valid non-negative numbers.'))));
          return;
        }
      }
      if (['A','B','E'].contains(key)) {
        final documentDate = DateTime.tryParse(row['documentDate'] ?? '');
        final taxPeriod = RegExp(r'^([0-9]{4})-(0[1-9]|1[0-2])
        if (double.tryParse(row['adjustableTax'] ?? '') == null || instalment == null || instalment < 1 || instalment > 12 ||
            (double.tryParse(row['previousCreditClaimed'] ?? '') ?? -1) < 0) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('For Annex-E, enter adjustable tax, an instalment number from 1 to 12, and a non-negative amount already claimed.'))));
          for (final c in fields.values) { c.dispose(); }
          return;
        }
      }
      setState(() {
        _annexureRows[key]!.add(row);
        if (key == 'C') {
          _outputTax.text = _annexureRows['C']!.fold<double>(
            0,
            (total, item) => total + (double.tryParse(item['tax'] ?? '') ?? 0),
          ).toStringAsFixed(2);
        }
      });
    }
    for (final c in fields.values) { c.dispose(); }
  }

  Map<String, dynamic> _makeResult(String status) {
    final values = _calculate();
    return {
      'form': 'BSTS-03',
      'period': _period.text.trim(),
      'status': status,
      'filingMode': _filingMode,
      'step': _step,
      'registry': {
        'name':_name.text.trim(),'registration':_registration.text.trim(),
        'taxOffice':_taxOffice.text.trim(),'returnType':_returnType,
        'submissionDate':_submissionDate.text.trim(),'taxpayerType':_taxpayerType,
        'residency':_residency,'country':_country.text.trim(),
        'principalService':(_cpcService['description'] ?? '').isNotEmpty ? _cpcService['description'] : (_selectedTaxTemplate?.title ?? ''),
        'serviceCategory':(_cpcService['category'] ?? '').isNotEmpty ? _cpcService['category'] : (_selectedTaxTemplate == null ? '' : 'BRA reduced-rate template'),
        'serviceSubcategory':(_cpcService['subcategory'] ?? '').isNotEmpty ? _cpcService['subcategory'] : (_selectedTaxTemplate?.tariffHeading ?? ''),
        'serviceCode':_cpcService['code'] ?? '',
        'cpcVersion':_cpcService['cpcVersion'] ?? 'UN CPC Version 1.1',
        'taxTemplateId':_selectedTaxTemplate?.id,
        'taxTreatment':_taxTreatment,
        'section16DConfirmed':_section16DConfirmed,
        'otherServiceValue':double.tryParse(_otherServiceValue.text.trim()) ?? 0,
        'taxTemplateTitle':_selectedTaxTemplate?.title,
        'braTariffHeading':_selectedTaxTemplate?.tariffHeading,
        'taxFormula':_selectedTaxTemplate?.formulaLabel,
        'grossServiceReceipts':_selectedTaxTemplate == null ? null : (double.tryParse(_grossServiceReceipts.text.trim()) ?? 0),
        'templateUnits':_selectedTaxTemplate == null ? null : (double.tryParse(_templateUnits.text.trim()) ?? 0),
        'templateUnitLabel':_selectedTaxTemplate?.unitLabel,
        'templateTaxAmount':_selectedTaxTemplate == null ? null : _templateTax,
        'templateEligibilityConfirmed':_selectedTaxTemplate == null ? null : _eligibilityConfirmed,
        'taxLegalBasis':_selectedTaxTemplate?.legalBasis,
        'taxTemplateConditions':_selectedTaxTemplate?.conditions,
        'placeOfBusiness':_place.text.trim(),
        'officeAddress':_officeAddress.text.trim(),'cnic':_cnic.text.trim(),
        'dateOfBirth':_dob.text.trim(),'incorporation':_incorporation.text.trim(),
      },
      'lines': {for (final e in values.entries) '${e.key}':e.value},
      'refundBankAccount':_bankAccount.text.trim(),
      'declaration': {'authorizedPerson':_declarant.text.trim(),'cnic':_declarantCnic.text.trim(),'date':_submissionDate.text.trim()},
      'annexures':_annexureRows,
    };
  }

  Future<bool> _persistDraftStep() async {
    if (_busy) return false;
    if (!RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$').hasMatch(_period.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter the tax period as YYYY-MM before saving this draft.'))));
      return false;
    }
    setState(() => _busy = true);
    try {
      final result = _makeResult('Draft');
      final lines = result['lines'] as Map<String, dynamic>;
      final values = _calculate();
      final id = await TaxDatabase.instance.saveReturnDraft({
        'taxpayer_id': widget.user['id'] as int,
        'period': _period.text.trim(),
        'sales': ((lines['9'] as num) + (lines['10'] as num)).toDouble(),
        'purchases': ((lines['1'] as num) + (lines['2'] as num) + (lines['3'] as num)).toDouble(),
        'output_tax': values[11], 'input_tax': values[5], 'payable': values[29],
        'status': 'Draft', 'created_at': DateTime.now().toIso8601String(),
        'form_data': jsonEncode(result),
      }, draftId: _draftId);
      _draftId = id;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppStrings.t('Draft saved after step')} ${_step}. ${AppStrings.t('You can continue or leave and resume later.')}')));
      return true;
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Draft could not be saved:') + ' $error')));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(String status) async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final hasCpcService = (_cpcService['code'] ?? '').isNotEmpty;
    if (_name.text.trim().isEmpty || _registration.text.trim().isEmpty ||
        (!hasCpcService && _selectedTaxTemplate == null)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Registered person name and BNTN/NTN/FTN are required. Select a CPC service or an eligible 1 Click Filing template.'))));
      return;
    }
    if (_filingMode == 'one_click' && _selectedTaxTemplate == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Select a template to use 1 Click Filing.'))));
      return;
    }
    if (_taxTreatment == 'reduced_elected_standard' && !_section16DConfirmed) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Confirm the section 16D permission or company advance-intimation condition before claiming input tax.'))));
      return;
    }
    if (_taxTreatment == 'mixed' && (double.tryParse(_otherServiceValue.text.trim()) == null || double.parse(_otherServiceValue.text.trim()) < 0)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter the value of the other service categories for Rule 26 apportionment.'))));
      return;
    }
    if (_selectedTaxTemplate != null && _selectedTaxTemplate!.requiresConfirmation && !_eligibilityConfirmed) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Confirm that you meet this reduced-rate template condition before saving.'))));
      return;
    }
    if (_selectedTaxTemplate != null && (double.tryParse(_grossServiceReceipts.text.trim()) == null || double.parse(_grossServiceReceipts.text.trim()) < 0)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter valid non-negative gross service receipts.'))));
      return;
    }
    if (!RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$').hasMatch(_period.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Tax period must use YYYY-MM format.'))));
      return;
    }
    final values = _calculate();
    if (values[5]! < 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Input tax for the month cannot be negative; review lines 1–4.'))));
      return;
    }
    setState(() => _busy = true);
    final result = _makeResult(status);
    if (_draftId != null) result['draftId'] = _draftId;
    if (mounted) Navigator.pop(context, result);
  }

  Widget _registryValue(String label, String value) => Card(
    child: ListTile(
      dense: true,
      title: Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      subtitle: Text(value.trim().isEmpty ? AppStrings.t('Not recorded in taxpayer register') : AppStrings.t(value), style: const TextStyle(fontWeight: FontWeight.w700)),
      trailing: const Icon(Icons.lock_outline, size: 17),
    ),
  );

  Widget _registryStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(AppStrings.t('These particulars are loaded from your taxpayer register and cannot be edited in a return. To correct them, submit the Particular Update Form from your profile.')),
    _registryValue('Registered person', _name.text),
    _registryValue('BNTN / NTN / FTN', _registration.text),
    _registryValue('Taxpayer type', _taxpayerType),
    _registryValue('Residency / status', _residency),
    _registryValue('Country', _country.text),
    _registryValue('CNIC / Passport', _cnic.text),
    _registryValue('Date of birth', _dob.text),
    _registryValue('Incorporation number', _incorporation.text),
    _registryValue('Principal service', _cpcService['description'] ?? ''),
    _registryValue('CPC category / subcategory', '${_cpcService['category'] ?? ''} / ${_cpcService['subcategory'] ?? ''}'),
    _registryValue('CPC service code', _cpcService['code'] ?? ''),
    _registryValue('Place of business', _place.text),
    _registryValue('Registered address', _officeAddress.text),
    _registryValue('Tax office', _taxOffice.text),
    _registryValue('Registered bank account', _bankAccount.text),
    SizedBox(height: 10),
    DropdownButtonFormField<String>(value: _returnType, decoration: InputDecoration(labelText: AppStrings.t('Return type')), items: [DropdownMenuItem(value:'Normal',child:Text(AppStrings.t('Normal'))),DropdownMenuItem(value:'Amended',child:Text(AppStrings.t('Amended')))], onChanged:(v)=>setState(()=>_returnType=v??'Normal')),
    TextFormField(
      controller: _period,
      decoration: InputDecoration(labelText: AppStrings.t('Tax period (YYYY-MM)')),
      validator: (value) {
        final period = value?.trim() ?? '';
        final parts = period.split('-');
        if (parts.length != 2 || parts[0].length != 4) {
          return AppStrings.t('Enter a valid tax period in YYYY-MM format');
        }
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        return year != null && month != null && month >= 1 && month <= 12
            ? null
            : AppStrings.t('Enter a valid tax period in YYYY-MM format');
      },
    ),
  ]);

  Widget _purchaseStep() {
    if (_filingMode == 'one_click') {
      final templates = braTaxTemplates;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(AppStrings.t('Choose the predefined service treatment that applies to this taxpayer. This mode is exclusively template-based; it does not show Easy or Manual filing questions.')),
        SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedTaxTemplateId ?? '',
          isExpanded: true,
          decoration: InputDecoration(labelText: AppStrings.t('1 Click Filing template')),
          items: [DropdownMenuItem(value: '', child: Text(AppStrings.t('Select a service / taxpayer template'))), for (final t in templates) DropdownMenuItem(value: t.id, child: Text(AppStrings.t(t.title)))],
          onChanged: (v) => setState(() { _selectedTaxTemplateId = v == null || v.isEmpty ? null : v; _eligibilityConfirmed = false; }),
        ),
        if (_selectedTaxTemplate case final t?) ...[
          SizedBox(height: 12),
          Text('${AppStrings.t('Tariff heading:')} ${AppStrings.t(t.tariffHeading)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(AppStrings.t(t.formulaLabel)),
          Text(AppStrings.t(t.conditions)),
          Text('${AppStrings.t('Legal basis:')} ${AppStrings.t(t.legalBasis)}', style: const TextStyle(fontSize: 12)),
          if (t.formula == BraTaxFormula.fixedPerUnit || t.formula == BraTaxFormula.fixedPerUnitOrPercentage)
            TextFormField(controller: _templateUnits, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: '${AppStrings.t('Number of')} ${AppStrings.t(t.unitLabel)}'), validator: (value) { final units = double.tryParse(value ?? ''); return units == null || units < 0 ? AppStrings.t('Enter a valid non-negative quantity') : null; }, onChanged: (_) => setState(() {})),
          TextFormField(controller: _grossServiceReceipts, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: AppStrings.t('Gross service receipts for this month'), prefixText: 'Rs. '), onChanged: (v) { _amounts[9]!.text = v; setState(() {}); }),
          if (t.requiresConfirmation) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _eligibilityConfirmed, onChanged: (v) => setState(() => _eligibilityConfirmed = v ?? false), title: Text(AppStrings.t('I confirm that this service meets the stated legal conditions'))),
          Card(child: ListTile(title: Text(AppStrings.t('Calculated output tax • BSTS-03 line 11')), trailing: Text(_fmt(_templateTax), style: const TextStyle(fontWeight: FontWeight.bold)))),
        ],
        Divider(height: 28),
        Card(child: ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(AppStrings.t('No input-tax adjustment under this reduced/fixed-rate template')),
          subtitle: Text(AppStrings.t('The selected statutory template expressly disallows input-tax credit or adjustment. Do not enter purchase tax as an adjustment or carry it forward under this template.')),
        )),
      ]);
    }
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy ? 'Answer each question in plain language. The app maps your answers to the BSTS-03 numbered lines.' : 'Enter the corresponding amounts directly against the BSTS-03 line numbers.')),
      SizedBox(height: 12),
            if (_filingMode != 'one_click') ...[
        DropdownButtonFormField<String>(
          value: _taxTreatment,
          isExpanded: true,
          decoration: InputDecoration(labelText: AppStrings.t('Which tax treatment applies to your services?')),
          items: [
            DropdownMenuItem(value: 'standard', child: Text(AppStrings.t('Standard / general rate taxable services'))),
            DropdownMenuItem(value: 'reduced', child: Text(AppStrings.t('Reduced, specific or fixed rate services'))),
            DropdownMenuItem(value: 'reduced_elected_standard', child: Text(AppStrings.t('Reduced-rate service with section 16D standard-rate election'))),
            DropdownMenuItem(value: 'exempt', child: Text(AppStrings.t('Exempt or non-taxable services'))),
            DropdownMenuItem(value: 'mixed', child: Text(AppStrings.t('Mixed: standard taxable plus exempt / reduced / outside-Balochistan services'))),
          ],
          onChanged: (value) => setState(() { _taxTreatment = value ?? 'standard'; _section16DConfirmed = false; }),
        ),
        if (_taxTreatment == 'reduced_elected_standard')
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _section16DConfirmed,
            onChanged: (value) => setState(() => _section16DConfirmed = value ?? false),
            title: Text(AppStrings.t('I have BRA permission for the standard-rate option, or (if the registered person is a company) gave the required one-month advance intimation, and this tax period is within its effective period.')),
          ),
        if (_taxTreatment == 'mixed')
          TextFormField(
            controller: _otherServiceValue,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: AppStrings.t('Value of exempt, non-taxable, reduced/specific-rate and outside-Balochistan services'),
              prefixText: 'Rs. ',
              helperText: AppStrings.t('Rule 26(4) apportions shared input tax by taxable-service value divided by total relevant service value. Exported services in line 10 are included in the non-Balochistan side of this calculation.'),
            ),
            validator: (value) { final amount = double.tryParse(value ?? ''); return amount == null || amount < 0 ? AppStrings.t('Enter a non-negative amount') : null; },
            onChanged: (_) => setState(() {}),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(AppStrings.t('Input-tax credit is generally unavailable for reduced, specific, fixed-rate and exempt services. A reduced-rate service may use input adjustment only where the standard-rate option under section 16D is valid and effective. Shared inputs must be apportioned under Rule 26(4).'), style: const TextStyle(fontSize: 12, color: Colors.black54)),
        ),
      ],
      if (easy) ...[
        Text(AppStrings.t('Did you buy any goods or services this month that you used to provide your own services? Add each purchase in Annexure A so its supplier, invoice and tax details can be recorded.')),
        SizedBox(height: 8),
        Text(AppStrings.t('If you did not claim an eligible invoice in its original tax period, Rule 26(1) allows it to be claimed in any of the next six tax periods, subject to all other conditions. Do not claim an invoice outside that period without BRA guidance.'), style: const TextStyle(fontSize: 12, color: Colors.black54)),
        SizedBox(height: 8),
        if (_annexureRows['A']!.isNotEmpty) _computedLine(1, _calculate()) else _questionAmountField(1, 'For purchases made in Pakistan: how much sales tax is shown on the supplier invoices? Enter the tax amount, not the purchase price.'),
        if (_annexureRows['B']!.isNotEmpty) _computedLine(2, _calculate()) else _questionAmountField(2, 'For imports: how much tax did you pay at import?'),
        if (_annexureRows['E']!.isEmpty) _questionAmountField(3, 'Enter this month’s creditable input-tax instalment only for qualifying capital goods, plant, machinery and fixed assets under PCT Chapters 84 and 85 (Annex-E). Section 16C spreads eligible tax over 12 equal monthly instalments.') else _computedLine(3, _calculate()),
        if (_annexureRows['A']!.isNotEmpty || _annexureRows['B']!.isNotEmpty || _taxTreatment == 'reduced' || _taxTreatment == 'exempt') _computedLine(4, _calculate()) else _questionAmountField(4, 'How much input tax is directly not claimable? Include personal/non-business use, exempt or reduced/fixed-rate activity inputs, blocked items, invalid invoices, unregistered or inactive suppliers, and tax not deposited where required. For shared inputs in mixed activities, do not enter the apportionment share here; the app applies the Rule 26(4) ratio separately.'),
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(AppStrings.t('Input-tax evidence check: claim only tax supported by a valid invoice or import document in your registered name/NTN, used for taxable services, from a registered active supplier, and declared by the supplier in their return. Utility bills should be in the registered person's name or supported by acceptable evidence of business consumption. For aggregate payments exceeding Rs. 50,000 to the same person in a tax period (including sales tax but excluding utilities), use the required crossed banking instrument from the registered business bank account; verifiable online transfers and credit-card payments qualify. Credit purchases must be paid within 180 days. Do not claim further/extra tax or tax above the statutory admissible rate.'), style: const TextStyle(fontSize: 12, color: Colors.black54))),
      ] else ...[
        if (_annexureRows['A']!.isNotEmpty) _computedLine(1, _calculate()) else _amountField(1),
        if (_annexureRows['B']!.isNotEmpty) _computedLine(2, _calculate()) else _amountField(2),
        if (_annexureRows['E']!.isNotEmpty) _computedLine(3, _calculate()) else _amountField(3),
        if (_annexureRows['A']!.isNotEmpty || _annexureRows['B']!.isNotEmpty || _taxTreatment == 'reduced' || _taxTreatment == 'exempt') _computedLine(4, _calculate()) else _amountField(4),
      ],
      _computedLine(5, _calculate()),
      if (easy) Card(child: ListTile(
        leading: const Icon(Icons.account_balance_wallet_outlined),
        title: Text(AppStrings.t('BRA-confirmed credit carried forward')),
        subtitle: Text(AppStrings.t('The prescribed BSTS-03 form says this amount is determined by the department where applicable. It is not automatically copied from an offline return.')),
        trailing: Text(_fmt(_calculate()[6] ?? 0), style: const TextStyle(fontWeight: FontWeight.bold)),
      )),
      if (easy) ...[
        if (_taxTreatment == 'reduced' || _taxTreatment == 'exempt') _computedLine(6, _calculate()) else _questionAmountField(6, 'Enter the input-tax credit carried forward from earlier tax periods only if BRA has determined or confirmed this amount in your official portal/assessment record. Do not calculate or carry forward an unverified balance yourself.'),
        if (_annexureRows['C']!.isNotEmpty) _computedLine(7, _calculate()) else _questionAmountField(7, 'How much BRA sales tax was withheld from payments to you by customers? Enter only tax supported by withholding evidence.'),
      ] else ...[
        if (_taxTreatment == 'reduced' || _taxTreatment == 'exempt') _computedLine(6, _calculate()) else _amountField(6),
        if (_annexureRows['C']!.isNotEmpty) _computedLine(7, _calculate()) else _amountField(7),
      ],
      _computedLine(8, _calculate()),
    ]);
  }

  Widget _salesStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy
        ? 'Tell us what services you provided this month. The app works out the tax on those services and subtracts eligible tax credit from your business purchases.'
        : 'Enter taxable service values and output tax against the return lines.')),
      SizedBox(height: 12),
      if (_filingMode == 'one_click') ...[
        _computedLine(9, _calculate()),
        _amountField(10),
        _computedLine(11, _calculate()),
        _computedLine(12, _calculate()),
        _amountField(15),
        _amountField(16),
      ] else ...[
        if (_annexureRows['C']!.isNotEmpty) _computedLine(9, _calculate()) else if (easy) _questionAmountField(9, 'What is the value of services you provided in Balochistan?') else _amountField(9),
        if (easy) _questionAmountField(10, 'What is the value of services exported, if any?') else _amountField(10),
        _outputTaxQuestion(),
        _computedLine(11, _calculate()),
        _computedLine(12, _calculate()),
        if (easy) Card(child: ListTile(leading: const Icon(Icons.info_outline), title: Text(AppStrings.t('90% input-tax adjustment ceiling')), subtitle: Text(AppStrings.t('The adjusted input tax cannot exceed 90% of this month’s output tax under section 16CC. Any unused eligible input credit is shown separately as carried forward.')))),
      ],
      _computedLine(13, _calculate()),
      if (_filingMode != 'one_click') ...[
        if (_annexureRows['E']!.isNotEmpty) _computedLine(14, _calculate()) else if (easy) _questionAmountField(14, 'Is there any capital-goods credit balance?') else _amountField(14),
        if (_annexureRows['A']!.isNotEmpty) _computedLine(15, _calculate()) else if (easy) _questionAmountField(15, 'How much tax did you collect as a withholding agent?') else _amountField(15),
        if (easy) _questionAmountField(16, 'Is any reverse-charge tax payable?') else _amountField(16),
      ],
      _computedLine(17, _calculate()),
    ]);
  }

  Widget _annexureStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(AppStrings.t('Add supporting transaction details to the relevant annexure. Each annexure can be expanded independently.')),
    for (final entry in _annexures.entries)
      Card(child: ExpansionTile(
        title: Text(AppStrings.t(entry.value)),
        subtitle: Text('${_annexureRows[entry.key]!.length} ${AppStrings.t('entries recorded')}'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Text(AppStrings.t('This prototype stores common transaction particulars; verify the annexure-specific columns against the official BRA form.')),
          for (final row in _annexureRows[entry.key]!)
            ListTile(title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!), subtitle: Text(entry.key == 'E'
              ? '${row['documentNumber']} • ${row['documentDate']} • ${AppStrings.t('Adjustable tax')} ${row['adjustableTax']} • ${AppStrings.t('Monthly instalment')} Rs. ${((double.tryParse(row['adjustableTax'] ?? '') ?? 0) / 12).toStringAsFixed(2)} • ${AppStrings.t('Balance after this instalment')} Rs. ${((double.tryParse(row['adjustableTax'] ?? '') ?? 0) - (double.tryParse(row['previousCreditClaimed'] ?? '') ?? 0) - ((double.tryParse(row['adjustableTax'] ?? '') ?? 0) / 12)).clamp(0, double.infinity).toStringAsFixed(2)}'
              : '${row['documentNumber']} • ${row['documentDate']} • ${AppStrings.t('Value')} ${row['value']} • ${AppStrings.t('Tax')} ${row['tax']}'), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _annexureRows[entry.key]!.remove(row)))),
          OutlinedButton.icon(onPressed: () => _addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: Text(AppStrings.t('Add annexure entry'))),
        ],
      )),
  ]);

  Widget _adjustmentStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_filingMode == 'one_click') Text(AppStrings.t('Review adjustments and final amount after applying the selected service template.')),
      if (easy) ...[
        _questionAmountField(23, 'Are there penalties or fines to include?'),
        _questionAmountField(24, 'Is additional tax or default surcharge due?'),
        _questionAmountField(25, 'Do you have tax arrears from an earlier period?'),
        _questionAmountField(27, 'Have you already paid any tax for this return period?'),
        _questionAmountField(28, 'Has any penalty or additional tax been waived?'),
      ] else ...[
        for (final n in [23,24,25,27,28]) _amountField(n),
      ],
      if (_filingMode != 'one_click') ...[
        if (easy) _questionAmountField(18, 'If Annex-E shows no remaining capital-goods input credit (line 14 is zero), enter the capital/fixed-asset refund amount you are claiming. The app will not allow a claim above the available credit balance.') else _amountField(18),
      ],
      _computedLine(22, _calculate()),
      _computedLine(18, _calculate()),
      _computedLine(19, _calculate()),
      _computedLine(20, _calculate()),
      _computedLine(21, _calculate()),
      _computedLine(26, _calculate()),
      _computedLine(29, _calculate()),
      if (_period.text.trim().endsWith('-06')) Text(AppStrings.t('The prescribed BSTS-03 form places the closing credit in the end-of-year refund claim line. This is a claim entry subject to BRA determination and verification; it is not confirmation that a refund has been approved.'), style: const TextStyle(fontSize: 12, color: Colors.black54)),
      _text('Bank account for refund (if applicable)', _bankAccount),
      Divider(height: 28),
      _text('Authorized person name', _declarant),
      _text('Authorized person CNIC', _declarantCnic),
      Text(AppStrings.t('Input tax not claimed in its original period may, subject to rule 26 and the Act, be claimed in any of the six succeeding tax periods. The prior-period credit in line 6 must be the amount determined by BRA where applicable. June closing credit is reported in line 20 as an end-of-year refund claim and line 21 becomes zero, as prescribed in BSTS-03; neither entry by itself means BRA has sanctioned payment.'), style: const TextStyle(fontSize: 12, color: Colors.black54)),
      Text(AppStrings.t('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete. This offline prototype does not submit the return to BRA.')),
    ]);
  }

  Widget _stepCard(String title, String subtitle, Widget content) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      SizedBox(height: 5),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      Divider(height: 24),
      content,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final titles = ['Choose filing mode', 'Taxpayer details', 'Purchases and input tax', 'Services and output tax', 'Annexures', 'Adjustments and declaration'];
    final progress = _step == 0 ? 0.0 : _step / 5;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t('BSTS-03 • Return filing')), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: Form(key: _formKey, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('${AppStrings.t('Step')} ${_step + 1} / 6', style: const TextStyle(fontWeight: FontWeight.w700))), Text(AppStrings.t(titles[_step]), style: const TextStyle(fontSize: 12, color: Colors.black54))]),
          SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(8)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
          if (_step == 0) _stepCard('Select how you want to file', 'Choose one mode. The three filing paths remain separate.', Column(children: [
            for (final mode in [
              ('easy','Easy Filing','Question-and-answer guidance with plain-language prompts.',Icons.chat_bubble_outline),
              ('one_click','1 Click Filing','Choose a predefined tax template and enter only its required figures.',Icons.flash_on_outlined),
              ('manual','Manual Filing','Enter the BSTS-03 numbered lines and supporting information yourself.',Icons.edit_note),
            ])
              Card(child: RadioListTile<String>(value: mode.$1, groupValue: _filingMode, onChanged: (v) => setState(() => _filingMode = v ?? ''), title: Text(AppStrings.t(mode.$2), style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(AppStrings.t(mode.$3)), secondary: Icon(mode.$4))),
          ])),
          if (_step == 1) _stepCard('Taxpayer registry', 'Confirm the identity and service details for this return.', _registryStep()),
          if (_step == 2) _stepCard(_filingMode == 'one_click' ? 'Select tax template' : 'Purchases and input tax', _filingMode == 'easy' ? 'Answer the questions below; totals are calculated for you.' : _filingMode == 'one_click' ? 'This is the dedicated template filing path.' : 'Enter values against the relevant BSTS-03 lines.', _purchaseStep()),
          if (_step == 3) _stepCard('Services and output tax', 'Review the service value and output tax calculation.', _salesStep()),
          if (_step == 4) _stepCard('Annexures A–E', 'Add purchase, import, sales, export and capital-goods details.', _annexureStep()),
          if (_step == 5) _stepCard('Final review', 'Review calculated totals and complete the declaration.', _adjustmentStep()),
        ])),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 12), child: Row(children: [
          if (_step > 0) Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => setState(() => _step--), icon: const Icon(Icons.arrow_back), label: Text(AppStrings.t('Back')))),
          if (_step > 0) SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () async { await _persistDraftStep(); }, icon: const Icon(Icons.save_outlined), label: Text(AppStrings.t('Save draft')))),
          SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: _busy ? null : _step == 0
              ? (_filingMode.isEmpty ? null : () => setState(() => _step = 1))
              : _step == 5 ? () => _save('Submitted')
              : () async { if (!_formKey.currentState!.validate()) return; final saved = await _persistDraftStep(); if (saved && mounted) setState(() => _step++); },
            icon: Icon(_step == 5 ? Icons.check_circle_outline : Icons.arrow_forward),
            label: Text(AppStrings.t(_step == 5 ? 'Review & finish' : _step == 0 ? 'Start filing' : 'Next step')),
          )),
        ]))),
      ])),
    );
  }

}
).hasMatch(v?.trim() ?? '')
          ? null
          : 'Enter a valid tax period in YYYY-MM format',
    ),
  ]);

  Widget _purchaseStep() {
    if (_filingMode == 'one_click') {
      final templates = braTaxTemplates;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(AppStrings.t('Choose the predefined service treatment that applies to this taxpayer. This mode is exclusively template-based; it does not show Easy or Manual filing questions.')),
        SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedTaxTemplateId ?? '',
          isExpanded: true,
          decoration: InputDecoration(labelText: AppStrings.t('1 Click Filing template')),
          items: [DropdownMenuItem(value: '', child: Text(AppStrings.t('Select a service / taxpayer template'))), for (final t in templates) DropdownMenuItem(value: t.id, child: Text(t.title))],
          onChanged: (v) => setState(() { _selectedTaxTemplateId = v == null || v.isEmpty ? null : v; _eligibilityConfirmed = false; }),
        ),
        if (_selectedTaxTemplate case final t?) ...[
          SizedBox(height: 12),
          Text('${AppStrings.t('Tariff heading:')} ${AppStrings.t(t.tariffHeading)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(t.formulaLabel),
          Text(t.conditions),
          Text('${AppStrings.t('Legal basis:')} ${AppStrings.t(t.legalBasis)}', style: const TextStyle(fontSize: 12)),
          if (t.formula == BraTaxFormula.fixedPerUnit || t.formula == BraTaxFormula.fixedPerUnitOrPercentage)
            TextFormField(controller: _templateUnits, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: '${AppStrings.t('Number of')} ${AppStrings.t(t.unitLabel)}'), validator: (value) { final units = double.tryParse(value ?? ''); return units == null || units < 0 ? 'Enter a valid non-negative quantity' : null; }, onChanged: (_) => setState(() {})),
          TextFormField(controller: _grossServiceReceipts, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: AppStrings.t('Gross service receipts for this month'), prefixText: 'Rs. '), onChanged: (v) { _amounts[9]!.text = v; setState(() {}); }),
          if (t.requiresConfirmation) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _eligibilityConfirmed, onChanged: (v) => setState(() => _eligibilityConfirmed = v ?? false), title: Text(AppStrings.t('I confirm that this service meets the stated legal conditions'))),
          Card(child: ListTile(title: Text(AppStrings.t('Calculated output tax • BSTS-03 line 11')), trailing: Text(_fmt(_templateTax), style: const TextStyle(fontWeight: FontWeight.bold)))),
        ],
        Divider(height: 28),
        Text(AppStrings.t('Additional input tax figures'), style: TextStyle(fontWeight: FontWeight.w700)),
        Text(AppStrings.t('The selected template calculates the service tax only. Enter any separately claimable input-tax figures that apply.'), style: TextStyle(fontSize: 12, color: Colors.black54)),
        for (final n in [1,2,3,4,6,7]) _amountField(n),
        _computedLine(5, _calculate()),
        _computedLine(8, _calculate()),
      ]);
    }
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy ? 'Answer each question in plain language. The app maps your answers to the BSTS-03 numbered lines.' : 'Enter the corresponding amounts directly against the BSTS-03 line numbers.')),
      SizedBox(height: 12),
      if (easy) ...[
        _questionAmountField(1, 'What is the input tax on domestic purchases this month?'),
        _questionAmountField(2, 'What is the input tax on imports this month?'),
        _questionAmountField(3, 'What is the input tax on capital goods?'),
        _questionAmountField(4, 'How much input tax is not claimable?'),
      ] else ...[for (final n in [1,2,3,4]) _amountField(n)],
      _computedLine(5, _calculate()),
      if (easy) ...[
        _questionAmountField(6, 'Is there input-tax credit brought forward?'),
        _questionAmountField(7, 'How much tax was withheld by customers?'),
      ] else ...[for (final n in [6,7]) _amountField(n)],
      _computedLine(8, _calculate()),
    ]);
  }

  Widget _salesStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy ? 'Tell us about services supplied and output tax.' : 'Enter taxable service values and output tax against the return lines.')),
      SizedBox(height: 12),
      if (_filingMode == 'one_click') ...[
        _computedLine(9, _calculate()),
        _amountField(10),
        _computedLine(11, _calculate()),
        _computedLine(12, _calculate()),
        _amountField(15),
        _amountField(16),
      ] else ...[
        if (easy) _questionAmountField(9, 'What is the value of services you provided in Balochistan?') else _amountField(9),
        if (easy) _questionAmountField(10, 'What is the value of services exported, if any?') else _amountField(10),
        _outputTaxQuestion(),
        _computedLine(11, _calculate()),
        if (easy) _questionAmountField(12, 'What other admissible input tax can you claim?') else _amountField(12),
      ],
      _computedLine(13, _calculate()),
      if (_filingMode != 'one_click') ...[
        if (easy) _questionAmountField(14, 'Is there any capital-goods credit balance?') else _amountField(14),
        if (easy) _questionAmountField(15, 'How much tax did you collect as a withholding agent?') else _amountField(15),
        if (easy) _questionAmountField(16, 'Is any reverse-charge tax payable?') else _amountField(16),
      ],
      _computedLine(17, _calculate()),
    ]);
  }

  Widget _annexureStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(AppStrings.t('Add supporting transaction details to the relevant annexure. Each annexure can be expanded independently.')),
    for (final entry in _annexures.entries)
      Card(child: ExpansionTile(
        title: Text(entry.value),
        subtitle: Text('${_annexureRows[entry.key]!.length} ${AppStrings.t('entries recorded')}'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Text(AppStrings.t('This prototype stores common transaction particulars; verify the annexure-specific columns against the official BRA form.')),
          for (final row in _annexureRows[entry.key]!)
            ListTile(title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!), subtitle: Text(entry.key == 'E'
              ? '${row['documentNumber']} • ${row['documentDate']} • ${AppStrings.t('Adjustable tax')} Rs. ${row['adjustableTax']} • ${AppStrings.t('Monthly instalment')} Rs. ${((double.tryParse(row['adjustableTax'] ?? '') ?? 0) / 12).toStringAsFixed(2)} • ${AppStrings.t('Balance after this instalment')} Rs. ${((double.tryParse(row['adjustableTax'] ?? '') ?? 0) - (double.tryParse(row['previousCreditClaimed'] ?? '') ?? 0) - ((double.tryParse(row['adjustableTax'] ?? '') ?? 0) / 12)).clamp(0, double.infinity).toStringAsFixed(2)}'
              : '${row['documentNumber']} • ${row['documentDate']} • ${AppStrings.t('Value')} ${row['value']} • ${AppStrings.t('Tax')} ${row['tax']}'), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _annexureRows[entry.key]!.remove(row)))),
          OutlinedButton.icon(onPressed: () => _addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: Text(AppStrings.t('Add annexure entry'))),
        ],
      )),
  ]);

  Widget _adjustmentStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_filingMode == 'one_click') Text(AppStrings.t('Review adjustments and final amount after applying the selected service template.')),
      if (easy) ...[
        _questionAmountField(23, 'Are there penalties or fines to include?'),
        _questionAmountField(24, 'Is additional tax or default surcharge due?'),
        _questionAmountField(25, 'Do you have tax arrears from an earlier period?'),
        _questionAmountField(27, 'Have you already paid any tax for this return period?'),
        _questionAmountField(28, 'Has any penalty or additional tax been waived?'),
      ] else ...[
        for (final n in [23,24,25,27,28]) _amountField(n),
      ],
      _computedLine(22, _calculate()),
      _computedLine(26, _calculate()),
      _computedLine(29, _calculate()),
      _registryValue('Registered bank account for refund', _bankAccount.text),
      Divider(height: 28),
      _registryValue('Registered authorised person', _declarant.text),
      _registryValue('Authorised person CNIC', _declarantCnic.text),
      Text(AppStrings.t('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete. This offline prototype does not submit the return to BRA.')),
    ]);
  }

  Widget _stepCard(String title, String subtitle, Widget content) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      SizedBox(height: 5),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      Divider(height: 24),
      content,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final titles = ['Choose filing mode', 'Taxpayer details', 'Purchases and input tax', 'Services and output tax', 'Annexures', 'Adjustments and declaration'];
    final progress = _step == 0 ? 0.0 : _step / 5;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t('BSTS-03 • Return filing')), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: Form(key: _formKey, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('${AppStrings.t('Step')} ${_step + 1} ${AppStrings.t('of')} 6', style: const TextStyle(fontWeight: FontWeight.w700))), Text(AppStrings.t(titles[_step]), style: const TextStyle(fontSize: 12, color: Colors.black54))]),
          SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(8)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
          if (_step == 0) _stepCard('Select how you want to file', 'Choose one mode. The three filing paths remain separate.', Column(children: [
            for (final mode in [
              ('easy','Easy Filing','Question-and-answer guidance with plain-language prompts.',Icons.chat_bubble_outline),
              ('one_click','1 Click Filing','Choose a predefined tax template and enter only its required figures.',Icons.flash_on_outlined),
              ('manual','Manual Filing','Enter the BSTS-03 numbered lines and supporting information yourself.',Icons.edit_note),
            ])
              Card(child: RadioListTile<String>(value: mode.$1, groupValue: _filingMode, onChanged: (v) => setState(() => _filingMode = v ?? ''), title: Text(AppStrings.t(mode.$2), style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(AppStrings.t(mode.$3)), secondary: Icon(mode.$4))),
          ])),
          if (_step == 1) _stepCard('Taxpayer registry', 'Confirm the identity and service details for this return.', _registryStep()),
          if (_step == 2) _stepCard(_filingMode == 'one_click' ? 'Select tax template' : 'Purchases and input tax', _filingMode == 'easy' ? 'Answer the questions below; totals are calculated for you.' : _filingMode == 'one_click' ? 'This is the dedicated template filing path.' : 'Enter values against the relevant BSTS-03 lines.', _purchaseStep()),
          if (_step == 3) _stepCard('Services and output tax', 'Review the service value and output tax calculation.', _salesStep()),
          if (_step == 4) _stepCard('Annexures A–E', 'Add purchase, import, sales, export and capital-goods details.', _annexureStep()),
          if (_step == 5) _stepCard('Final review', 'Review calculated totals and complete the declaration.', _adjustmentStep()),
        ])),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 12), child: Row(children: [
          if (_step > 0) Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => setState(() => _step--), icon: const Icon(Icons.arrow_back), label: Text(AppStrings.t('Back')))),
          if (_step > 0) SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () async { await _persistDraftStep(); }, icon: const Icon(Icons.save_outlined), label: Text(AppStrings.t('Save draft')))),
          SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: _busy ? null : _step == 0
              ? (_filingMode.isEmpty ? null : () => setState(() => _step = 1))
              : _step == 5 ? () => _save('Submitted')
              : () async { if (!_formKey.currentState!.validate()) return; final saved = await _persistDraftStep(); if (saved && mounted) setState(() => _step++); },
            icon: Icon(_step == 5 ? Icons.check_circle_outline : Icons.arrow_forward),
            label: Text(AppStrings.t(_step == 5 ? 'Review & finish' : _step == 0 ? 'Start filing' : 'Next step')),
          )),
        ]))),
      ])),
    );
  }

}
).hasMatch(v?.trim() ?? '') ? null : 'Use YYYY-MM'),
    _registryValue('Submission date (system generated)', _submissionDate.text),
    SizedBox(height: 8),
    Text(AppStrings.t('Need to change a registered particular? Use Profile → Particular Update Form.')),
  ]);

  Widget _purchaseStep() {
    if (_filingMode == 'one_click') {
      final templates = braTaxTemplates;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(AppStrings.t('Choose the predefined service treatment that applies to this taxpayer. This mode is exclusively template-based; it does not show Easy or Manual filing questions.')),
        SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedTaxTemplateId ?? '',
          isExpanded: true,
          decoration: InputDecoration(labelText: AppStrings.t('1 Click Filing template')),
          items: [DropdownMenuItem(value: '', child: Text(AppStrings.t('Select a service / taxpayer template'))), for (final t in templates) DropdownMenuItem(value: t.id, child: Text(t.title))],
          onChanged: (v) => setState(() { _selectedTaxTemplateId = v == null || v.isEmpty ? null : v; _eligibilityConfirmed = false; }),
        ),
        if (_selectedTaxTemplate case final t?) ...[
          SizedBox(height: 12),
          Text('${AppStrings.t('Tariff heading:')} ${AppStrings.t(t.tariffHeading)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(t.formulaLabel),
          Text(t.conditions),
          Text('${AppStrings.t('Legal basis:')} ${AppStrings.t(t.legalBasis)}', style: const TextStyle(fontSize: 12)),
          if (t.formula == BraTaxFormula.fixedPerUnit || t.formula == BraTaxFormula.fixedPerUnitOrPercentage)
            TextFormField(controller: _templateUnits, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: '${AppStrings.t('Number of')} ${AppStrings.t(t.unitLabel)}'), validator: (value) { final units = double.tryParse(value ?? ''); return units == null || units < 0 ? 'Enter a valid non-negative quantity' : null; }, onChanged: (_) => setState(() {})),
          TextFormField(controller: _grossServiceReceipts, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: AppStrings.t('Gross service receipts for this month'), prefixText: 'Rs. '), onChanged: (v) { _amounts[9]!.text = v; setState(() {}); }),
          if (t.requiresConfirmation) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _eligibilityConfirmed, onChanged: (v) => setState(() => _eligibilityConfirmed = v ?? false), title: Text(AppStrings.t('I confirm that this service meets the stated legal conditions'))),
          Card(child: ListTile(title: Text(AppStrings.t('Calculated output tax • BSTS-03 line 11')), trailing: Text(_fmt(_templateTax), style: const TextStyle(fontWeight: FontWeight.bold)))),
        ],
        Divider(height: 28),
        Text(AppStrings.t('Additional input tax figures'), style: TextStyle(fontWeight: FontWeight.w700)),
        Text(AppStrings.t('The selected template calculates the service tax only. Enter any separately claimable input-tax figures that apply.'), style: TextStyle(fontSize: 12, color: Colors.black54)),
        for (final n in [1,2,3,4,6,7]) _amountField(n),
        _computedLine(5, _calculate()),
        _computedLine(8, _calculate()),
      ]);
    }
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy ? 'Answer each question in plain language. The app maps your answers to the BSTS-03 numbered lines.' : 'Enter the corresponding amounts directly against the BSTS-03 line numbers.')),
      SizedBox(height: 12),
      if (easy) ...[
        _questionAmountField(1, 'What is the input tax on domestic purchases this month?'),
        _questionAmountField(2, 'What is the input tax on imports this month?'),
        _questionAmountField(3, 'What is the input tax on capital goods?'),
        _questionAmountField(4, 'How much input tax is not claimable?'),
      ] else ...[for (final n in [1,2,3,4]) _amountField(n)],
      _computedLine(5, _calculate()),
      if (easy) ...[
        _questionAmountField(6, 'Is there input-tax credit brought forward?'),
        _questionAmountField(7, 'How much tax was withheld by customers?'),
      ] else ...[for (final n in [6,7]) _amountField(n)],
      _computedLine(8, _calculate()),
    ]);
  }

  Widget _salesStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy ? 'Tell us about services supplied and output tax.' : 'Enter taxable service values and output tax against the return lines.')),
      SizedBox(height: 12),
      if (_filingMode == 'one_click') ...[
        _computedLine(9, _calculate()),
        _amountField(10),
        _computedLine(11, _calculate()),
        _amountField(12),
        _amountField(14),
        _amountField(15),
        _amountField(16),
        _amountField(18),
      ] else ...[
        if (easy) _questionAmountField(9, 'What is the value of services you provided in Balochistan?') else _amountField(9),
        if (easy) _questionAmountField(10, 'What is the value of services exported, if any?') else _amountField(10),
        _outputTaxQuestion(),
        _computedLine(11, _calculate()),
        if (easy) _questionAmountField(12, 'What other admissible input tax can you claim?') else _amountField(12),
      ],
      _computedLine(13, _calculate()),
      if (_filingMode != 'one_click') ...[
        if (easy) _questionAmountField(14, 'Is there any capital-goods credit balance?') else _amountField(14),
        if (easy) _questionAmountField(15, 'How much tax did you collect as a withholding agent?') else _amountField(15),
        if (easy) _questionAmountField(16, 'Is any reverse-charge tax payable?') else _amountField(16),
      ],
      _computedLine(17, _calculate()),
    ]);
  }

  Widget _annexureStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(AppStrings.t('Add supporting transaction details to the relevant annexure. Each annexure can be expanded independently.')),
    for (final entry in _annexures.entries)
      Card(child: ExpansionTile(
        title: Text(entry.value),
        subtitle: Text('${_annexureRows[entry.key]!.length} ${AppStrings.t('entries recorded')}'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Text(AppStrings.t('This prototype stores common transaction particulars; verify the annexure-specific columns against the official BRA form.')),
          for (final row in _annexureRows[entry.key]!)
            ListTile(title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!), subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • ${AppStrings.t('Value')} ${row['value']} • ${AppStrings.t('Tax')} ${row['tax']}'), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _annexureRows[entry.key]!.remove(row)))),
          OutlinedButton.icon(onPressed: () => _addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: Text(AppStrings.t('Add annexure entry'))),
        ],
      )),
  ]);

  Widget _adjustmentStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_filingMode == 'one_click') Text(AppStrings.t('Review adjustments and final amount after applying the selected service template.')),
      if (easy) ...[
        _questionAmountField(23, 'Are there penalties or fines to include?'),
        _questionAmountField(24, 'Is additional tax or default surcharge due?'),
        _questionAmountField(25, 'Do you have tax arrears from an earlier period?'),
        _questionAmountField(27, 'Have you already paid any tax for this return period?'),
        _questionAmountField(28, 'Has any penalty or additional tax been waived?'),
      ] else ...[
        for (final n in [23,24,25,27,28]) _amountField(n),
      ],
      _computedLine(22, _calculate()),
      _computedLine(26, _calculate()),
      _computedLine(29, _calculate()),
      _text('Bank account for refund (if applicable)', _bankAccount),
      Divider(height: 28),
      _text('Authorized person name', _declarant),
      _text('Authorized person CNIC', _declarantCnic),
      Text(AppStrings.t('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete. This offline prototype does not submit the return to BRA.')),
    ]);
  }

  Widget _stepCard(String title, String subtitle, Widget content) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      SizedBox(height: 5),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      Divider(height: 24),
      content,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final titles = ['Choose filing mode', 'Taxpayer details', 'Purchases and input tax', 'Services and output tax', 'Annexures', 'Adjustments and declaration'];
    final progress = _step == 0 ? 0.0 : _step / 5;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t('BSTS-03 • Return filing')), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: Form(key: _formKey, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('${AppStrings.t('Step')} ${_step + 1} ${AppStrings.t('of')} 6', style: const TextStyle(fontWeight: FontWeight.w700))), Text(AppStrings.t(titles[_step]), style: const TextStyle(fontSize: 12, color: Colors.black54))]),
          SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(8)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
          if (_step == 0) _stepCard('Select how you want to file', 'Choose one mode. The three filing paths remain separate.', Column(children: [
            for (final mode in [
              ('easy','Easy Filing','Question-and-answer guidance with plain-language prompts.',Icons.chat_bubble_outline),
              ('one_click','1 Click Filing','Choose a predefined tax template and enter only its required figures.',Icons.flash_on_outlined),
              ('manual','Manual Filing','Enter the BSTS-03 numbered lines and supporting information yourself.',Icons.edit_note),
            ])
              Card(child: RadioListTile<String>(value: mode.$1, groupValue: _filingMode, onChanged: (v) => setState(() => _filingMode = v ?? ''), title: Text(AppStrings.t(mode.$2), style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(AppStrings.t(mode.$3)), secondary: Icon(mode.$4))),
          ])),
          if (_step == 1) _stepCard('Taxpayer registry', 'Confirm the identity and service details for this return.', _registryStep()),
          if (_step == 2) _stepCard(_filingMode == 'one_click' ? 'Select tax template' : 'Purchases and input tax', _filingMode == 'easy' ? 'Answer the questions below; totals are calculated for you.' : _filingMode == 'one_click' ? 'This is the dedicated template filing path.' : 'Enter values against the relevant BSTS-03 lines.', _purchaseStep()),
          if (_step == 3) _stepCard('Services and output tax', 'Review the service value and output tax calculation.', _salesStep()),
          if (_step == 4) _stepCard('Annexures A–E', 'Add purchase, import, sales, export and capital-goods details.', _annexureStep()),
          if (_step == 5) _stepCard('Final review', 'Review calculated totals and complete the declaration.', _adjustmentStep()),
        ])),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 12), child: Row(children: [
          if (_step > 0) Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => setState(() => _step--), icon: const Icon(Icons.arrow_back), label: Text(AppStrings.t('Back')))),
          if (_step > 0) SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () async { await _persistDraftStep(); }, icon: const Icon(Icons.save_outlined), label: Text(AppStrings.t('Save draft')))),
          SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: _busy ? null : _step == 0
              ? (_filingMode.isEmpty ? null : () => setState(() => _step = 1))
              : _step == 5 ? () => _save('Submitted')
              : () async { if (!_formKey.currentState!.validate()) return; final saved = await _persistDraftStep(); if (saved && mounted) setState(() => _step++); },
            icon: Icon(_step == 5 ? Icons.check_circle_outline : Icons.arrow_forward),
            label: Text(AppStrings.t(_step == 5 ? 'Review & finish' : _step == 0 ? 'Start filing' : 'Next step')),
          )),
        ]))),
      ])),
    );
  }

}
).firstMatch(_period.text.trim());
        if (documentDate == null || row['documentNumber']!.isEmpty || taxPeriod == null) {
          for (final c in fields.values) { c.dispose(); }
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter a valid document date and invoice or goods-declaration number.'))));
          return;
        }
        if (key != 'E') {
          final monthsOld = (int.parse(taxPeriod.group(1)!) - documentDate.year) * 12 +
              (int.parse(taxPeriod.group(2)!) - documentDate.month);
          if (monthsOld < 0 || monthsOld > 6) {
            for (final c in fields.values) { c.dispose(); }
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('This purchase invoice or import declaration is outside the current period and six succeeding tax-period claim window under Rule 26(1).'))));
            return;
          }
        }
      }
      if (key == 'C' && !['services','goods'].contains((row['saleType'] ?? '').toLowerCase())) {
        for (final c in fields.values) { c.dispose(); }
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('For Annex-C, identify each row as Services or Goods. Split mixed invoices into separate rows.'))));
        return;
      }
      if (key == 'E') {
        final instalment = int.tryParse(row['instalmentNo'] ?? '');
        if (double.tryParse(row['adjustableTax'] ?? '') == null || instalment == null || instalment < 1 || instalment > 12 ||
            (double.tryParse(row['previousCreditClaimed'] ?? '') ?? -1) < 0) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('For Annex-E, enter adjustable tax, an instalment number from 1 to 12, and a non-negative amount already claimed.'))));
          for (final c in fields.values) { c.dispose(); }
          return;
        }
      }
      setState(() {
        _annexureRows[key]!.add(row);
        if (key == 'C') {
          _outputTax.text = _annexureRows['C']!.fold<double>(
            0,
            (total, item) => total + (double.tryParse(item['tax'] ?? '') ?? 0),
          ).toStringAsFixed(2);
        }
      });
    }
    for (final c in fields.values) { c.dispose(); }
  }

  Map<String, dynamic> _makeResult(String status) {
    final values = _calculate();
    return {
      'form': 'BSTS-03',
      'period': _period.text.trim(),
      'status': status,
      'filingMode': _filingMode,
      'step': _step,
      'registry': {
        'name':_name.text.trim(),'registration':_registration.text.trim(),
        'taxOffice':_taxOffice.text.trim(),'returnType':_returnType,
        'submissionDate':_submissionDate.text.trim(),'taxpayerType':_taxpayerType,
        'residency':_residency,'country':_country.text.trim(),
        'principalService':(_cpcService['description'] ?? '').isNotEmpty ? _cpcService['description'] : (_selectedTaxTemplate?.title ?? ''),
        'serviceCategory':(_cpcService['category'] ?? '').isNotEmpty ? _cpcService['category'] : (_selectedTaxTemplate == null ? '' : 'BRA reduced-rate template'),
        'serviceSubcategory':(_cpcService['subcategory'] ?? '').isNotEmpty ? _cpcService['subcategory'] : (_selectedTaxTemplate?.tariffHeading ?? ''),
        'serviceCode':_cpcService['code'] ?? '',
        'cpcVersion':_cpcService['cpcVersion'] ?? 'UN CPC Version 1.1',
        'taxTemplateId':_selectedTaxTemplate?.id,
        'taxTreatment':_taxTreatment,
        'section16DConfirmed':_section16DConfirmed,
        'otherServiceValue':double.tryParse(_otherServiceValue.text.trim()) ?? 0,
        'taxTemplateTitle':_selectedTaxTemplate?.title,
        'braTariffHeading':_selectedTaxTemplate?.tariffHeading,
        'taxFormula':_selectedTaxTemplate?.formulaLabel,
        'grossServiceReceipts':_selectedTaxTemplate == null ? null : (double.tryParse(_grossServiceReceipts.text.trim()) ?? 0),
        'templateUnits':_selectedTaxTemplate == null ? null : (double.tryParse(_templateUnits.text.trim()) ?? 0),
        'templateUnitLabel':_selectedTaxTemplate?.unitLabel,
        'templateTaxAmount':_selectedTaxTemplate == null ? null : _templateTax,
        'templateEligibilityConfirmed':_selectedTaxTemplate == null ? null : _eligibilityConfirmed,
        'taxLegalBasis':_selectedTaxTemplate?.legalBasis,
        'taxTemplateConditions':_selectedTaxTemplate?.conditions,
        'placeOfBusiness':_place.text.trim(),
        'officeAddress':_officeAddress.text.trim(),'cnic':_cnic.text.trim(),
        'dateOfBirth':_dob.text.trim(),'incorporation':_incorporation.text.trim(),
      },
      'lines': {for (final e in values.entries) '${e.key}':e.value},
      'refundBankAccount':_bankAccount.text.trim(),
      'declaration': {'authorizedPerson':_declarant.text.trim(),'cnic':_declarantCnic.text.trim(),'date':_submissionDate.text.trim()},
      'annexures':_annexureRows,
    };
  }

  Future<bool> _persistDraftStep() async {
    if (_busy) return false;
    if (!RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$').hasMatch(_period.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter the tax period as YYYY-MM before saving this draft.'))));
      return false;
    }
    setState(() => _busy = true);
    try {
      final result = _makeResult('Draft');
      final lines = result['lines'] as Map<String, dynamic>;
      final values = _calculate();
      final id = await TaxDatabase.instance.saveReturnDraft({
        'taxpayer_id': widget.user['id'] as int,
        'period': _period.text.trim(),
        'sales': ((lines['9'] as num) + (lines['10'] as num)).toDouble(),
        'purchases': ((lines['1'] as num) + (lines['2'] as num) + (lines['3'] as num)).toDouble(),
        'output_tax': values[11], 'input_tax': values[5], 'payable': values[29],
        'status': 'Draft', 'created_at': DateTime.now().toIso8601String(),
        'form_data': jsonEncode(result),
      }, draftId: _draftId);
      _draftId = id;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppStrings.t('Draft saved after step')} ${_step}. ${AppStrings.t('You can continue or leave and resume later.')}')));
      return true;
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Draft could not be saved:') + ' $error')));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(String status) async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final hasCpcService = (_cpcService['code'] ?? '').isNotEmpty;
    if (_name.text.trim().isEmpty || _registration.text.trim().isEmpty ||
        (!hasCpcService && _selectedTaxTemplate == null)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Registered person name and BNTN/NTN/FTN are required. Select a CPC service or an eligible 1 Click Filing template.'))));
      return;
    }
    if (_filingMode == 'one_click' && _selectedTaxTemplate == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Select a template to use 1 Click Filing.'))));
      return;
    }
    if (_taxTreatment == 'reduced_elected_standard' && !_section16DConfirmed) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Confirm the section 16D permission or company advance-intimation condition before claiming input tax.'))));
      return;
    }
    if (_taxTreatment == 'mixed' && (double.tryParse(_otherServiceValue.text.trim()) == null || double.parse(_otherServiceValue.text.trim()) < 0)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter the value of the other service categories for Rule 26 apportionment.'))));
      return;
    }
    if (_selectedTaxTemplate != null && _selectedTaxTemplate!.requiresConfirmation && !_eligibilityConfirmed) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Confirm that you meet this reduced-rate template condition before saving.'))));
      return;
    }
    if (_selectedTaxTemplate != null && (double.tryParse(_grossServiceReceipts.text.trim()) == null || double.parse(_grossServiceReceipts.text.trim()) < 0)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter valid non-negative gross service receipts.'))));
      return;
    }
    if (!RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$').hasMatch(_period.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Tax period must use YYYY-MM format.'))));
      return;
    }
    final values = _calculate();
    if (values[5]! < 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Input tax for the month cannot be negative; review lines 1–4.'))));
      return;
    }
    setState(() => _busy = true);
    final result = _makeResult(status);
    if (_draftId != null) result['draftId'] = _draftId;
    if (mounted) Navigator.pop(context, result);
  }

  Widget _registryValue(String label, String value) => Card(
    child: ListTile(
      dense: true,
      title: Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      subtitle: Text(value.trim().isEmpty ? AppStrings.t('Not recorded in taxpayer register') : AppStrings.t(value), style: const TextStyle(fontWeight: FontWeight.w700)),
      trailing: const Icon(Icons.lock_outline, size: 17),
    ),
  );

  Widget _registryStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(AppStrings.t('These particulars are loaded from your taxpayer register and cannot be edited in a return. To correct them, submit the Particular Update Form from your profile.')),
    _registryValue('Registered person', _name.text),
    _registryValue('BNTN / NTN / FTN', _registration.text),
    _registryValue('Taxpayer type', _taxpayerType),
    _registryValue('Residency / status', _residency),
    _registryValue('Country', _country.text),
    _registryValue('CNIC / Passport', _cnic.text),
    _registryValue('Date of birth', _dob.text),
    _registryValue('Incorporation number', _incorporation.text),
    _registryValue('Principal service', _cpcService['description'] ?? ''),
    _registryValue('CPC category / subcategory', '${_cpcService['category'] ?? ''} / ${_cpcService['subcategory'] ?? ''}'),
    _registryValue('CPC service code', _cpcService['code'] ?? ''),
    _registryValue('Place of business', _place.text),
    _registryValue('Registered address', _officeAddress.text),
    _registryValue('Tax office', _taxOffice.text),
    _registryValue('Registered bank account', _bankAccount.text),
    SizedBox(height: 10),
    DropdownButtonFormField<String>(value: _returnType, decoration: InputDecoration(labelText: AppStrings.t('Return type')), items: [DropdownMenuItem(value:'Normal',child:Text(AppStrings.t('Normal'))),DropdownMenuItem(value:'Amended',child:Text(AppStrings.t('Amended')))], onChanged:(v)=>setState(()=>_returnType=v??'Normal')),
    TextFormField(
      controller: _period,
      decoration: InputDecoration(labelText: AppStrings.t('Tax period (YYYY-MM)')),
      validator: (value) {
        final period = value?.trim() ?? '';
        final parts = period.split('-');
        if (parts.length != 2 || parts[0].length != 4) {
          return AppStrings.t('Enter a valid tax period in YYYY-MM format');
        }
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        return year != null && month != null && month >= 1 && month <= 12
            ? null
            : AppStrings.t('Enter a valid tax period in YYYY-MM format');
      },
    ),
  ]);

  Widget _purchaseStep() {
    if (_filingMode == 'one_click') {
      final templates = braTaxTemplates;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(AppStrings.t('Choose the predefined service treatment that applies to this taxpayer. This mode is exclusively template-based; it does not show Easy or Manual filing questions.')),
        SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedTaxTemplateId ?? '',
          isExpanded: true,
          decoration: InputDecoration(labelText: AppStrings.t('1 Click Filing template')),
          items: [DropdownMenuItem(value: '', child: Text(AppStrings.t('Select a service / taxpayer template'))), for (final t in templates) DropdownMenuItem(value: t.id, child: Text(AppStrings.t(t.title)))],
          onChanged: (v) => setState(() { _selectedTaxTemplateId = v == null || v.isEmpty ? null : v; _eligibilityConfirmed = false; }),
        ),
        if (_selectedTaxTemplate case final t?) ...[
          SizedBox(height: 12),
          Text('${AppStrings.t('Tariff heading:')} ${AppStrings.t(t.tariffHeading)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(AppStrings.t(t.formulaLabel)),
          Text(AppStrings.t(t.conditions)),
          Text('${AppStrings.t('Legal basis:')} ${AppStrings.t(t.legalBasis)}', style: const TextStyle(fontSize: 12)),
          if (t.formula == BraTaxFormula.fixedPerUnit || t.formula == BraTaxFormula.fixedPerUnitOrPercentage)
            TextFormField(controller: _templateUnits, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: '${AppStrings.t('Number of')} ${AppStrings.t(t.unitLabel)}'), validator: (value) { final units = double.tryParse(value ?? ''); return units == null || units < 0 ? AppStrings.t('Enter a valid non-negative quantity') : null; }, onChanged: (_) => setState(() {})),
          TextFormField(controller: _grossServiceReceipts, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: AppStrings.t('Gross service receipts for this month'), prefixText: 'Rs. '), onChanged: (v) { _amounts[9]!.text = v; setState(() {}); }),
          if (t.requiresConfirmation) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _eligibilityConfirmed, onChanged: (v) => setState(() => _eligibilityConfirmed = v ?? false), title: Text(AppStrings.t('I confirm that this service meets the stated legal conditions'))),
          Card(child: ListTile(title: Text(AppStrings.t('Calculated output tax • BSTS-03 line 11')), trailing: Text(_fmt(_templateTax), style: const TextStyle(fontWeight: FontWeight.bold)))),
        ],
        Divider(height: 28),
        Card(child: ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(AppStrings.t('No input-tax adjustment under this reduced/fixed-rate template')),
          subtitle: Text(AppStrings.t('The selected statutory template expressly disallows input-tax credit or adjustment. Do not enter purchase tax as an adjustment or carry it forward under this template.')),
        )),
      ]);
    }
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy ? 'Answer each question in plain language. The app maps your answers to the BSTS-03 numbered lines.' : 'Enter the corresponding amounts directly against the BSTS-03 line numbers.')),
      SizedBox(height: 12),
            if (easy) ...[
        DropdownButtonFormField<String>(
          value: _taxTreatment,
          isExpanded: true,
          decoration: InputDecoration(labelText: AppStrings.t('Which tax treatment applies to your services?')),
          items: [
            DropdownMenuItem(value: 'standard', child: Text(AppStrings.t('Standard / general rate taxable services'))),
            DropdownMenuItem(value: 'reduced', child: Text(AppStrings.t('Reduced, specific or fixed rate services'))),
            DropdownMenuItem(value: 'reduced_elected_standard', child: Text(AppStrings.t('Reduced-rate service with section 16D standard-rate election'))),
            DropdownMenuItem(value: 'exempt', child: Text(AppStrings.t('Exempt or non-taxable services'))),
            DropdownMenuItem(value: 'mixed', child: Text(AppStrings.t('Mixed: standard taxable plus exempt / reduced / outside-Balochistan services'))),
          ],
          onChanged: (value) => setState(() { _taxTreatment = value ?? 'standard'; _section16DConfirmed = false; }),
        ),
        if (_taxTreatment == 'reduced_elected_standard')
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _section16DConfirmed,
            onChanged: (value) => setState(() => _section16DConfirmed = value ?? false),
            title: Text(AppStrings.t('I have BRA permission for the standard-rate option, or (if the registered person is a company) gave the required one-month advance intimation, and this tax period is within its effective period.')),
          ),
        if (_taxTreatment == 'mixed')
          TextFormField(
            controller: _otherServiceValue,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: AppStrings.t('Value of exempt, non-taxable, reduced/specific-rate and outside-Balochistan services'),
              prefixText: 'Rs. ',
              helperText: AppStrings.t('Rule 26(4) apportions shared input tax by taxable-service value divided by total relevant service value. Exported services in line 10 are included in the non-Balochistan side of this calculation.'),
            ),
            validator: (value) { final amount = double.tryParse(value ?? ''); return amount == null || amount < 0 ? AppStrings.t('Enter a non-negative amount') : null; },
            onChanged: (_) => setState(() {}),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(AppStrings.t('Input-tax credit is generally unavailable for reduced, specific, fixed-rate and exempt services. A reduced-rate service may use input adjustment only where the standard-rate option under section 16D is valid and effective. Shared inputs must be apportioned under Rule 26(4).'), style: const TextStyle(fontSize: 12, color: Colors.black54)),
        ),
      ],
      if (easy) ...[
        Text(AppStrings.t('Did you buy any goods or services this month that you used to provide your own services? Add each purchase in Annexure A so its supplier, invoice and tax details can be recorded.')),
        SizedBox(height: 8),
        Text(AppStrings.t('If you did not claim an eligible invoice in its original tax period, Rule 26(1) allows it to be claimed in any of the next six tax periods, subject to all other conditions. Do not claim an invoice outside that period without BRA guidance.'), style: const TextStyle(fontSize: 12, color: Colors.black54)),
        SizedBox(height: 8),
        _questionAmountField(1, 'For purchases made in Pakistan: how much sales tax is shown on the supplier invoices? Enter the tax amount, not the purchase price.'),
        _questionAmountField(2, 'For imports: how much tax did you pay at import?'),
        if (_annexureRows['E']!.isEmpty) _questionAmountField(3, 'Enter this month’s creditable input-tax instalment only for qualifying capital goods, plant, machinery and fixed assets under PCT Chapters 84 and 85 (Annex-E). Section 16C spreads eligible tax over 12 equal monthly instalments.') else _computedLine(3, _calculate()),
        _questionAmountField(4, 'How much input tax is directly not claimable? Include personal/non-business use, exempt or reduced/fixed-rate activity inputs, blocked items, invalid invoices, unregistered or inactive suppliers, and tax not deposited where required. For shared inputs in mixed activities, do not enter the apportionment share here; the app applies the Rule 26(4) ratio separately.'),
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(AppStrings.t('Input-tax evidence check: claim only tax supported by a valid invoice or import document in your registered name/NTN, used for taxable services, from a registered active supplier, and declared by the supplier in their return. Utility bills should be in the registered person's name or supported by acceptable evidence of business consumption. For aggregate payments exceeding Rs. 50,000 to the same person in a tax period (including sales tax but excluding utilities), use the required crossed banking instrument from the registered business bank account; verifiable online transfers and credit-card payments qualify. Credit purchases must be paid within 180 days. Do not claim further/extra tax or tax above the statutory admissible rate.'), style: const TextStyle(fontSize: 12, color: Colors.black54))),
      ] else ...[for (final n in [1,2,3,4]) _amountField(n)],
      _computedLine(5, _calculate()),
      if (easy) Card(child: ListTile(
        leading: const Icon(Icons.account_balance_wallet_outlined),
        title: Text(AppStrings.t('BRA-confirmed credit carried forward')),
        subtitle: Text(AppStrings.t('The prescribed BSTS-03 form says this amount is determined by the department where applicable. It is not automatically copied from an offline return.')),
        trailing: Text(_fmt(_v(6)), style: const TextStyle(fontWeight: FontWeight.bold)),
      )),
      if (easy) ...[
        _questionAmountField(6, 'Enter the input-tax credit carried forward from earlier tax periods only if BRA has determined or confirmed this amount in your official portal/assessment record. Do not calculate or carry forward an unverified balance yourself.'),
        _questionAmountField(7, 'How much BRA sales tax was withheld from payments to you by customers? Enter only tax supported by withholding evidence.'),
      ] else ...[for (final n in [6,7]) _amountField(n)],
      _computedLine(8, _calculate()),
    ]);
  }

  Widget _salesStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy
        ? 'Tell us what services you provided this month. The app works out the tax on those services and subtracts eligible tax credit from your business purchases.'
        : 'Enter taxable service values and output tax against the return lines.')),
      SizedBox(height: 12),
      if (_filingMode == 'one_click') ...[
        _computedLine(9, _calculate()),
        _amountField(10),
        _computedLine(11, _calculate()),
        _computedLine(12, _calculate()),
        _amountField(15),
        _amountField(16),
      ] else ...[
        if (easy) _questionAmountField(9, 'What is the value of services you provided in Balochistan?') else _amountField(9),
        if (easy) _questionAmountField(10, 'What is the value of services exported, if any?') else _amountField(10),
        _outputTaxQuestion(),
        _computedLine(11, _calculate()),
        _computedLine(12, _calculate()),
        if (easy) Card(child: ListTile(leading: const Icon(Icons.info_outline), title: Text(AppStrings.t('90% input-tax adjustment ceiling')), subtitle: Text(AppStrings.t('The adjusted input tax cannot exceed 90% of this month’s output tax under section 16CC. Any unused eligible input credit is shown separately as carried forward.')))),
      ],
      _computedLine(13, _calculate()),
      if (_filingMode != 'one_click') ...[
        if (_annexureRows['E']!.isNotEmpty) _computedLine(14, _calculate()) else if (easy) _questionAmountField(14, 'Is there any capital-goods credit balance?') else _amountField(14),
        if (easy) _questionAmountField(15, 'How much tax did you collect as a withholding agent?') else _amountField(15),
        if (easy) _questionAmountField(16, 'Is any reverse-charge tax payable?') else _amountField(16),
      ],
      _computedLine(17, _calculate()),
    ]);
  }

  Widget _annexureStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(AppStrings.t('Add supporting transaction details to the relevant annexure. Each annexure can be expanded independently.')),
    for (final entry in _annexures.entries)
      Card(child: ExpansionTile(
        title: Text(AppStrings.t(entry.value)),
        subtitle: Text('${_annexureRows[entry.key]!.length} ${AppStrings.t('entries recorded')}'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Text(AppStrings.t('This prototype stores common transaction particulars; verify the annexure-specific columns against the official BRA form.')),
          for (final row in _annexureRows[entry.key]!)
            ListTile(title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!), subtitle: Text(entry.key == 'E'
              ? '${row['documentNumber']} • ${row['documentDate']} • ${AppStrings.t('Adjustable tax')} ${row['adjustableTax']} • ${AppStrings.t('Monthly instalment')} Rs. ${((double.tryParse(row['adjustableTax'] ?? '') ?? 0) / 12).toStringAsFixed(2)} • ${AppStrings.t('Balance after this instalment')} Rs. ${((double.tryParse(row['adjustableTax'] ?? '') ?? 0) - (double.tryParse(row['previousCreditClaimed'] ?? '') ?? 0) - ((double.tryParse(row['adjustableTax'] ?? '') ?? 0) / 12)).clamp(0, double.infinity).toStringAsFixed(2)}'
              : '${row['documentNumber']} • ${row['documentDate']} • ${AppStrings.t('Value')} ${row['value']} • ${AppStrings.t('Tax')} ${row['tax']}'), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _annexureRows[entry.key]!.remove(row)))),
          OutlinedButton.icon(onPressed: () => _addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: Text(AppStrings.t('Add annexure entry'))),
        ],
      )),
  ]);

  Widget _adjustmentStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_filingMode == 'one_click') Text(AppStrings.t('Review adjustments and final amount after applying the selected service template.')),
      if (easy) ...[
        _questionAmountField(23, 'Are there penalties or fines to include?'),
        _questionAmountField(24, 'Is additional tax or default surcharge due?'),
        _questionAmountField(25, 'Do you have tax arrears from an earlier period?'),
        _questionAmountField(27, 'Have you already paid any tax for this return period?'),
        _questionAmountField(28, 'Has any penalty or additional tax been waived?'),
      ] else ...[
        for (final n in [23,24,25,27,28]) _amountField(n),
      ],
      if (_filingMode != 'one_click') ...[
        if (easy) _questionAmountField(18, 'If Annex-E shows no remaining capital-goods input credit (line 14 is zero), enter the capital/fixed-asset refund amount you are claiming. The app will not allow a claim above the available credit balance.') else _amountField(18),
      ],
      _computedLine(22, _calculate()),
      _computedLine(18, _calculate()),
      _computedLine(19, _calculate()),
      _computedLine(20, _calculate()),
      _computedLine(21, _calculate()),
      _computedLine(26, _calculate()),
      _computedLine(29, _calculate()),
      if (_period.text.trim().endsWith('-06')) Text(AppStrings.t('The prescribed BSTS-03 form places the closing credit in the end-of-year refund claim line. This is a claim entry subject to BRA determination and verification; it is not confirmation that a refund has been approved.'), style: const TextStyle(fontSize: 12, color: Colors.black54)),
      _text('Bank account for refund (if applicable)', _bankAccount),
      Divider(height: 28),
      _text('Authorized person name', _declarant),
      _text('Authorized person CNIC', _declarantCnic),
      Text(AppStrings.t('Input tax not claimed in its original period may, subject to rule 26 and the Act, be claimed in any of the six succeeding tax periods. The prior-period credit in line 6 must be the amount determined by BRA where applicable. June closing credit is reported in line 20 as an end-of-year refund claim and line 21 becomes zero, as prescribed in BSTS-03; neither entry by itself means BRA has sanctioned payment.'), style: const TextStyle(fontSize: 12, color: Colors.black54)),
      Text(AppStrings.t('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete. This offline prototype does not submit the return to BRA.')),
    ]);
  }

  Widget _stepCard(String title, String subtitle, Widget content) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      SizedBox(height: 5),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      Divider(height: 24),
      content,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final titles = ['Choose filing mode', 'Taxpayer details', 'Purchases and input tax', 'Services and output tax', 'Annexures', 'Adjustments and declaration'];
    final progress = _step == 0 ? 0.0 : _step / 5;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t('BSTS-03 • Return filing')), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: Form(key: _formKey, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('${AppStrings.t('Step')} ${_step + 1} / 6', style: const TextStyle(fontWeight: FontWeight.w700))), Text(AppStrings.t(titles[_step]), style: const TextStyle(fontSize: 12, color: Colors.black54))]),
          SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(8)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
          if (_step == 0) _stepCard('Select how you want to file', 'Choose one mode. The three filing paths remain separate.', Column(children: [
            for (final mode in [
              ('easy','Easy Filing','Question-and-answer guidance with plain-language prompts.',Icons.chat_bubble_outline),
              ('one_click','1 Click Filing','Choose a predefined tax template and enter only its required figures.',Icons.flash_on_outlined),
              ('manual','Manual Filing','Enter the BSTS-03 numbered lines and supporting information yourself.',Icons.edit_note),
            ])
              Card(child: RadioListTile<String>(value: mode.$1, groupValue: _filingMode, onChanged: (v) => setState(() => _filingMode = v ?? ''), title: Text(AppStrings.t(mode.$2), style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(AppStrings.t(mode.$3)), secondary: Icon(mode.$4))),
          ])),
          if (_step == 1) _stepCard('Taxpayer registry', 'Confirm the identity and service details for this return.', _registryStep()),
          if (_step == 2) _stepCard(_filingMode == 'one_click' ? 'Select tax template' : 'Purchases and input tax', _filingMode == 'easy' ? 'Answer the questions below; totals are calculated for you.' : _filingMode == 'one_click' ? 'This is the dedicated template filing path.' : 'Enter values against the relevant BSTS-03 lines.', _purchaseStep()),
          if (_step == 3) _stepCard('Services and output tax', 'Review the service value and output tax calculation.', _salesStep()),
          if (_step == 4) _stepCard('Annexures A–E', 'Add purchase, import, sales, export and capital-goods details.', _annexureStep()),
          if (_step == 5) _stepCard('Final review', 'Review calculated totals and complete the declaration.', _adjustmentStep()),
        ])),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 12), child: Row(children: [
          if (_step > 0) Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => setState(() => _step--), icon: const Icon(Icons.arrow_back), label: Text(AppStrings.t('Back')))),
          if (_step > 0) SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () async { await _persistDraftStep(); }, icon: const Icon(Icons.save_outlined), label: Text(AppStrings.t('Save draft')))),
          SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: _busy ? null : _step == 0
              ? (_filingMode.isEmpty ? null : () => setState(() => _step = 1))
              : _step == 5 ? () => _save('Submitted')
              : () async { if (!_formKey.currentState!.validate()) return; final saved = await _persistDraftStep(); if (saved && mounted) setState(() => _step++); },
            icon: Icon(_step == 5 ? Icons.check_circle_outline : Icons.arrow_forward),
            label: Text(AppStrings.t(_step == 5 ? 'Review & finish' : _step == 0 ? 'Start filing' : 'Next step')),
          )),
        ]))),
      ])),
    );
  }

}
).hasMatch(v?.trim() ?? '')
          ? null
          : 'Enter a valid tax period in YYYY-MM format',
    ),
  ]);

  Widget _purchaseStep() {
    if (_filingMode == 'one_click') {
      final templates = braTaxTemplates;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(AppStrings.t('Choose the predefined service treatment that applies to this taxpayer. This mode is exclusively template-based; it does not show Easy or Manual filing questions.')),
        SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedTaxTemplateId ?? '',
          isExpanded: true,
          decoration: InputDecoration(labelText: AppStrings.t('1 Click Filing template')),
          items: [DropdownMenuItem(value: '', child: Text(AppStrings.t('Select a service / taxpayer template'))), for (final t in templates) DropdownMenuItem(value: t.id, child: Text(t.title))],
          onChanged: (v) => setState(() { _selectedTaxTemplateId = v == null || v.isEmpty ? null : v; _eligibilityConfirmed = false; }),
        ),
        if (_selectedTaxTemplate case final t?) ...[
          SizedBox(height: 12),
          Text('${AppStrings.t('Tariff heading:')} ${AppStrings.t(t.tariffHeading)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(t.formulaLabel),
          Text(t.conditions),
          Text('${AppStrings.t('Legal basis:')} ${AppStrings.t(t.legalBasis)}', style: const TextStyle(fontSize: 12)),
          if (t.formula == BraTaxFormula.fixedPerUnit || t.formula == BraTaxFormula.fixedPerUnitOrPercentage)
            TextFormField(controller: _templateUnits, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: '${AppStrings.t('Number of')} ${AppStrings.t(t.unitLabel)}'), validator: (value) { final units = double.tryParse(value ?? ''); return units == null || units < 0 ? 'Enter a valid non-negative quantity' : null; }, onChanged: (_) => setState(() {})),
          TextFormField(controller: _grossServiceReceipts, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: AppStrings.t('Gross service receipts for this month'), prefixText: 'Rs. '), onChanged: (v) { _amounts[9]!.text = v; setState(() {}); }),
          if (t.requiresConfirmation) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _eligibilityConfirmed, onChanged: (v) => setState(() => _eligibilityConfirmed = v ?? false), title: Text(AppStrings.t('I confirm that this service meets the stated legal conditions'))),
          Card(child: ListTile(title: Text(AppStrings.t('Calculated output tax • BSTS-03 line 11')), trailing: Text(_fmt(_templateTax), style: const TextStyle(fontWeight: FontWeight.bold)))),
        ],
        Divider(height: 28),
        Text(AppStrings.t('Additional input tax figures'), style: TextStyle(fontWeight: FontWeight.w700)),
        Text(AppStrings.t('The selected template calculates the service tax only. Enter any separately claimable input-tax figures that apply.'), style: TextStyle(fontSize: 12, color: Colors.black54)),
        for (final n in [1,2,3,4,6,7]) _amountField(n),
        _computedLine(5, _calculate()),
        _computedLine(8, _calculate()),
      ]);
    }
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy ? 'Answer each question in plain language. The app maps your answers to the BSTS-03 numbered lines.' : 'Enter the corresponding amounts directly against the BSTS-03 line numbers.')),
      SizedBox(height: 12),
      if (easy) ...[
        _questionAmountField(1, 'What is the input tax on domestic purchases this month?'),
        _questionAmountField(2, 'What is the input tax on imports this month?'),
        _questionAmountField(3, 'What is the input tax on capital goods?'),
        _questionAmountField(4, 'How much input tax is not claimable?'),
      ] else ...[for (final n in [1,2,3,4]) _amountField(n)],
      _computedLine(5, _calculate()),
      if (easy) ...[
        _questionAmountField(6, 'Is there input-tax credit brought forward?'),
        _questionAmountField(7, 'How much tax was withheld by customers?'),
      ] else ...[for (final n in [6,7]) _amountField(n)],
      _computedLine(8, _calculate()),
    ]);
  }

  Widget _salesStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy ? 'Tell us about services supplied and output tax.' : 'Enter taxable service values and output tax against the return lines.')),
      SizedBox(height: 12),
      if (_filingMode == 'one_click') ...[
        _computedLine(9, _calculate()),
        _amountField(10),
        _computedLine(11, _calculate()),
        _computedLine(12, _calculate()),
        _amountField(15),
        _amountField(16),
      ] else ...[
        if (easy) _questionAmountField(9, 'What is the value of services you provided in Balochistan?') else _amountField(9),
        if (easy) _questionAmountField(10, 'What is the value of services exported, if any?') else _amountField(10),
        _outputTaxQuestion(),
        _computedLine(11, _calculate()),
        if (easy) _questionAmountField(12, 'What other admissible input tax can you claim?') else _amountField(12),
      ],
      _computedLine(13, _calculate()),
      if (_filingMode != 'one_click') ...[
        if (easy) _questionAmountField(14, 'Is there any capital-goods credit balance?') else _amountField(14),
        if (easy) _questionAmountField(15, 'How much tax did you collect as a withholding agent?') else _amountField(15),
        if (easy) _questionAmountField(16, 'Is any reverse-charge tax payable?') else _amountField(16),
      ],
      _computedLine(17, _calculate()),
    ]);
  }

  Widget _annexureStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(AppStrings.t('Add supporting transaction details to the relevant annexure. Each annexure can be expanded independently.')),
    for (final entry in _annexures.entries)
      Card(child: ExpansionTile(
        title: Text(entry.value),
        subtitle: Text('${_annexureRows[entry.key]!.length} ${AppStrings.t('entries recorded')}'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Text(AppStrings.t('This prototype stores common transaction particulars; verify the annexure-specific columns against the official BRA form.')),
          for (final row in _annexureRows[entry.key]!)
            ListTile(title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!), subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • ${AppStrings.t('Value')} ${row['value']} • ${AppStrings.t('Tax')} ${row['tax']}'), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _annexureRows[entry.key]!.remove(row)))),
          OutlinedButton.icon(onPressed: () => _addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: Text(AppStrings.t('Add annexure entry'))),
        ],
      )),
  ]);

  Widget _adjustmentStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_filingMode == 'one_click') Text(AppStrings.t('Review adjustments and final amount after applying the selected service template.')),
      if (easy) ...[
        _questionAmountField(23, 'Are there penalties or fines to include?'),
        _questionAmountField(24, 'Is additional tax or default surcharge due?'),
        _questionAmountField(25, 'Do you have tax arrears from an earlier period?'),
        _questionAmountField(27, 'Have you already paid any tax for this return period?'),
        _questionAmountField(28, 'Has any penalty or additional tax been waived?'),
      ] else ...[
        for (final n in [23,24,25,27,28]) _amountField(n),
      ],
      _computedLine(22, _calculate()),
      _computedLine(26, _calculate()),
      _computedLine(29, _calculate()),
      _registryValue('Registered bank account for refund', _bankAccount.text),
      Divider(height: 28),
      _registryValue('Registered authorised person', _declarant.text),
      _registryValue('Authorised person CNIC', _declarantCnic.text),
      Text(AppStrings.t('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete. This offline prototype does not submit the return to BRA.')),
    ]);
  }

  Widget _stepCard(String title, String subtitle, Widget content) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      SizedBox(height: 5),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      Divider(height: 24),
      content,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final titles = ['Choose filing mode', 'Taxpayer details', 'Purchases and input tax', 'Services and output tax', 'Annexures', 'Adjustments and declaration'];
    final progress = _step == 0 ? 0.0 : _step / 5;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t('BSTS-03 • Return filing')), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: Form(key: _formKey, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('${AppStrings.t('Step')} ${_step + 1} ${AppStrings.t('of')} 6', style: const TextStyle(fontWeight: FontWeight.w700))), Text(AppStrings.t(titles[_step]), style: const TextStyle(fontSize: 12, color: Colors.black54))]),
          SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(8)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
          if (_step == 0) _stepCard('Select how you want to file', 'Choose one mode. The three filing paths remain separate.', Column(children: [
            for (final mode in [
              ('easy','Easy Filing','Question-and-answer guidance with plain-language prompts.',Icons.chat_bubble_outline),
              ('one_click','1 Click Filing','Choose a predefined tax template and enter only its required figures.',Icons.flash_on_outlined),
              ('manual','Manual Filing','Enter the BSTS-03 numbered lines and supporting information yourself.',Icons.edit_note),
            ])
              Card(child: RadioListTile<String>(value: mode.$1, groupValue: _filingMode, onChanged: (v) => setState(() => _filingMode = v ?? ''), title: Text(AppStrings.t(mode.$2), style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(AppStrings.t(mode.$3)), secondary: Icon(mode.$4))),
          ])),
          if (_step == 1) _stepCard('Taxpayer registry', 'Confirm the identity and service details for this return.', _registryStep()),
          if (_step == 2) _stepCard(_filingMode == 'one_click' ? 'Select tax template' : 'Purchases and input tax', _filingMode == 'easy' ? 'Answer the questions below; totals are calculated for you.' : _filingMode == 'one_click' ? 'This is the dedicated template filing path.' : 'Enter values against the relevant BSTS-03 lines.', _purchaseStep()),
          if (_step == 3) _stepCard('Services and output tax', 'Review the service value and output tax calculation.', _salesStep()),
          if (_step == 4) _stepCard('Annexures A–E', 'Add purchase, import, sales, export and capital-goods details.', _annexureStep()),
          if (_step == 5) _stepCard('Final review', 'Review calculated totals and complete the declaration.', _adjustmentStep()),
        ])),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 12), child: Row(children: [
          if (_step > 0) Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => setState(() => _step--), icon: const Icon(Icons.arrow_back), label: Text(AppStrings.t('Back')))),
          if (_step > 0) SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () async { await _persistDraftStep(); }, icon: const Icon(Icons.save_outlined), label: Text(AppStrings.t('Save draft')))),
          SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: _busy ? null : _step == 0
              ? (_filingMode.isEmpty ? null : () => setState(() => _step = 1))
              : _step == 5 ? () => _save('Submitted')
              : () async { if (!_formKey.currentState!.validate()) return; final saved = await _persistDraftStep(); if (saved && mounted) setState(() => _step++); },
            icon: Icon(_step == 5 ? Icons.check_circle_outline : Icons.arrow_forward),
            label: Text(AppStrings.t(_step == 5 ? 'Review & finish' : _step == 0 ? 'Start filing' : 'Next step')),
          )),
        ]))),
      ])),
    );
  }

}
).hasMatch(v?.trim() ?? '') ? null : 'Use YYYY-MM'),
    _registryValue('Submission date (system generated)', _submissionDate.text),
    SizedBox(height: 8),
    Text(AppStrings.t('Need to change a registered particular? Use Profile → Particular Update Form.')),
  ]);

  Widget _purchaseStep() {
    if (_filingMode == 'one_click') {
      final templates = braTaxTemplates;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(AppStrings.t('Choose the predefined service treatment that applies to this taxpayer. This mode is exclusively template-based; it does not show Easy or Manual filing questions.')),
        SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedTaxTemplateId ?? '',
          isExpanded: true,
          decoration: InputDecoration(labelText: AppStrings.t('1 Click Filing template')),
          items: [DropdownMenuItem(value: '', child: Text(AppStrings.t('Select a service / taxpayer template'))), for (final t in templates) DropdownMenuItem(value: t.id, child: Text(t.title))],
          onChanged: (v) => setState(() { _selectedTaxTemplateId = v == null || v.isEmpty ? null : v; _eligibilityConfirmed = false; }),
        ),
        if (_selectedTaxTemplate case final t?) ...[
          SizedBox(height: 12),
          Text('${AppStrings.t('Tariff heading:')} ${AppStrings.t(t.tariffHeading)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(t.formulaLabel),
          Text(t.conditions),
          Text('${AppStrings.t('Legal basis:')} ${AppStrings.t(t.legalBasis)}', style: const TextStyle(fontSize: 12)),
          if (t.formula == BraTaxFormula.fixedPerUnit || t.formula == BraTaxFormula.fixedPerUnitOrPercentage)
            TextFormField(controller: _templateUnits, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: '${AppStrings.t('Number of')} ${AppStrings.t(t.unitLabel)}'), validator: (value) { final units = double.tryParse(value ?? ''); return units == null || units < 0 ? 'Enter a valid non-negative quantity' : null; }, onChanged: (_) => setState(() {})),
          TextFormField(controller: _grossServiceReceipts, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: AppStrings.t('Gross service receipts for this month'), prefixText: 'Rs. '), onChanged: (v) { _amounts[9]!.text = v; setState(() {}); }),
          if (t.requiresConfirmation) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _eligibilityConfirmed, onChanged: (v) => setState(() => _eligibilityConfirmed = v ?? false), title: Text(AppStrings.t('I confirm that this service meets the stated legal conditions'))),
          Card(child: ListTile(title: Text(AppStrings.t('Calculated output tax • BSTS-03 line 11')), trailing: Text(_fmt(_templateTax), style: const TextStyle(fontWeight: FontWeight.bold)))),
        ],
        Divider(height: 28),
        Text(AppStrings.t('Additional input tax figures'), style: TextStyle(fontWeight: FontWeight.w700)),
        Text(AppStrings.t('The selected template calculates the service tax only. Enter any separately claimable input-tax figures that apply.'), style: TextStyle(fontSize: 12, color: Colors.black54)),
        for (final n in [1,2,3,4,6,7]) _amountField(n),
        _computedLine(5, _calculate()),
        _computedLine(8, _calculate()),
      ]);
    }
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy ? 'Answer each question in plain language. The app maps your answers to the BSTS-03 numbered lines.' : 'Enter the corresponding amounts directly against the BSTS-03 line numbers.')),
      SizedBox(height: 12),
      if (easy) ...[
        _questionAmountField(1, 'What is the input tax on domestic purchases this month?'),
        _questionAmountField(2, 'What is the input tax on imports this month?'),
        _questionAmountField(3, 'What is the input tax on capital goods?'),
        _questionAmountField(4, 'How much input tax is not claimable?'),
      ] else ...[for (final n in [1,2,3,4]) _amountField(n)],
      _computedLine(5, _calculate()),
      if (easy) ...[
        _questionAmountField(6, 'Is there input-tax credit brought forward?'),
        _questionAmountField(7, 'How much tax was withheld by customers?'),
      ] else ...[for (final n in [6,7]) _amountField(n)],
      _computedLine(8, _calculate()),
    ]);
  }

  Widget _salesStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(AppStrings.t(easy ? 'Tell us about services supplied and output tax.' : 'Enter taxable service values and output tax against the return lines.')),
      SizedBox(height: 12),
      if (_filingMode == 'one_click') ...[
        _computedLine(9, _calculate()),
        _amountField(10),
        _computedLine(11, _calculate()),
        _amountField(12),
        _amountField(14),
        _amountField(15),
        _amountField(16),
        _amountField(18),
      ] else ...[
        if (easy) _questionAmountField(9, 'What is the value of services you provided in Balochistan?') else _amountField(9),
        if (easy) _questionAmountField(10, 'What is the value of services exported, if any?') else _amountField(10),
        _outputTaxQuestion(),
        _computedLine(11, _calculate()),
        if (easy) _questionAmountField(12, 'What other admissible input tax can you claim?') else _amountField(12),
      ],
      _computedLine(13, _calculate()),
      if (_filingMode != 'one_click') ...[
        if (easy) _questionAmountField(14, 'Is there any capital-goods credit balance?') else _amountField(14),
        if (easy) _questionAmountField(15, 'How much tax did you collect as a withholding agent?') else _amountField(15),
        if (easy) _questionAmountField(16, 'Is any reverse-charge tax payable?') else _amountField(16),
      ],
      _computedLine(17, _calculate()),
    ]);
  }

  Widget _annexureStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(AppStrings.t('Add supporting transaction details to the relevant annexure. Each annexure can be expanded independently.')),
    for (final entry in _annexures.entries)
      Card(child: ExpansionTile(
        title: Text(entry.value),
        subtitle: Text('${_annexureRows[entry.key]!.length} ${AppStrings.t('entries recorded')}'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Text(AppStrings.t('This prototype stores common transaction particulars; verify the annexure-specific columns against the official BRA form.')),
          for (final row in _annexureRows[entry.key]!)
            ListTile(title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!), subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • ${AppStrings.t('Value')} ${row['value']} • ${AppStrings.t('Tax')} ${row['tax']}'), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _annexureRows[entry.key]!.remove(row)))),
          OutlinedButton.icon(onPressed: () => _addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: Text(AppStrings.t('Add annexure entry'))),
        ],
      )),
  ]);

  Widget _adjustmentStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_filingMode == 'one_click') Text(AppStrings.t('Review adjustments and final amount after applying the selected service template.')),
      if (easy) ...[
        _questionAmountField(23, 'Are there penalties or fines to include?'),
        _questionAmountField(24, 'Is additional tax or default surcharge due?'),
        _questionAmountField(25, 'Do you have tax arrears from an earlier period?'),
        _questionAmountField(27, 'Have you already paid any tax for this return period?'),
        _questionAmountField(28, 'Has any penalty or additional tax been waived?'),
      ] else ...[
        for (final n in [23,24,25,27,28]) _amountField(n),
      ],
      _computedLine(22, _calculate()),
      _computedLine(26, _calculate()),
      _computedLine(29, _calculate()),
      _text('Bank account for refund (if applicable)', _bankAccount),
      Divider(height: 28),
      _text('Authorized person name', _declarant),
      _text('Authorized person CNIC', _declarantCnic),
      Text(AppStrings.t('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete. This offline prototype does not submit the return to BRA.')),
    ]);
  }

  Widget _stepCard(String title, String subtitle, Widget content) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      SizedBox(height: 5),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      Divider(height: 24),
      content,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final titles = ['Choose filing mode', 'Taxpayer details', 'Purchases and input tax', 'Services and output tax', 'Annexures', 'Adjustments and declaration'];
    final progress = _step == 0 ? 0.0 : _step / 5;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.t('BSTS-03 • Return filing')), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: Form(key: _formKey, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('${AppStrings.t('Step')} ${_step + 1} ${AppStrings.t('of')} 6', style: const TextStyle(fontWeight: FontWeight.w700))), Text(AppStrings.t(titles[_step]), style: const TextStyle(fontSize: 12, color: Colors.black54))]),
          SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(8)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
          if (_step == 0) _stepCard('Select how you want to file', 'Choose one mode. The three filing paths remain separate.', Column(children: [
            for (final mode in [
              ('easy','Easy Filing','Question-and-answer guidance with plain-language prompts.',Icons.chat_bubble_outline),
              ('one_click','1 Click Filing','Choose a predefined tax template and enter only its required figures.',Icons.flash_on_outlined),
              ('manual','Manual Filing','Enter the BSTS-03 numbered lines and supporting information yourself.',Icons.edit_note),
            ])
              Card(child: RadioListTile<String>(value: mode.$1, groupValue: _filingMode, onChanged: (v) => setState(() => _filingMode = v ?? ''), title: Text(AppStrings.t(mode.$2), style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(AppStrings.t(mode.$3)), secondary: Icon(mode.$4))),
          ])),
          if (_step == 1) _stepCard('Taxpayer registry', 'Confirm the identity and service details for this return.', _registryStep()),
          if (_step == 2) _stepCard(_filingMode == 'one_click' ? 'Select tax template' : 'Purchases and input tax', _filingMode == 'easy' ? 'Answer the questions below; totals are calculated for you.' : _filingMode == 'one_click' ? 'This is the dedicated template filing path.' : 'Enter values against the relevant BSTS-03 lines.', _purchaseStep()),
          if (_step == 3) _stepCard('Services and output tax', 'Review the service value and output tax calculation.', _salesStep()),
          if (_step == 4) _stepCard('Annexures A–E', 'Add purchase, import, sales, export and capital-goods details.', _annexureStep()),
          if (_step == 5) _stepCard('Final review', 'Review calculated totals and complete the declaration.', _adjustmentStep()),
        ])),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 12), child: Row(children: [
          if (_step > 0) Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => setState(() => _step--), icon: const Icon(Icons.arrow_back), label: Text(AppStrings.t('Back')))),
          if (_step > 0) SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () async { await _persistDraftStep(); }, icon: const Icon(Icons.save_outlined), label: Text(AppStrings.t('Save draft')))),
          SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: _busy ? null : _step == 0
              ? (_filingMode.isEmpty ? null : () => setState(() => _step = 1))
              : _step == 5 ? () => _save('Submitted')
              : () async { if (!_formKey.currentState!.validate()) return; final saved = await _persistDraftStep(); if (saved && mounted) setState(() => _step++); },
            icon: Icon(_step == 5 ? Icons.check_circle_outline : Icons.arrow_forward),
            label: Text(AppStrings.t(_step == 5 ? 'Review & finish' : _step == 0 ? 'Start filing' : 'Next step')),
          )),
        ]))),
      ])),
    );
  }

}
