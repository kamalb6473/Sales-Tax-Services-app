import 'dart:convert';
import 'package:flutter/material.dart';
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
            Text('Return reference RET-${item['id']} • ${item['status']}'),
            const Divider(),
            _detail('Registered person', data['registry']?['name']?.toString() ?? widget.user['name'].toString()),
            _detail('BNTN / NTN / FTN', data['registry']?['registration']?.toString() ?? widget.user['ntn'].toString()),
            _detail('Principal service', data['registry']?['principalService']?.toString() ?? '—'),
            _detail('CPC category', '${data['registry']?['serviceCategory'] ?? ''} / ${data['registry']?['serviceSubcategory'] ?? ''}'),
            _detail('CPC code', data['registry']?['serviceCode']?.toString() ?? '—'),
            _detail('Tax office', data['registry']?['taxOffice']?.toString() ?? '—'),
            const SizedBox(height: 8),
            const Text('Main return computation', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final n in [5, 8, 11, 12, 13, 17, 19, 20, 21, 22, 26, 29])
              _detail('Line $n • ${_labels[n]}', _money(data['lines']?['$n'] ?? 0)),
            const SizedBox(height: 8),
            const Text('Annexures', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final a in _annexures.entries)
              _detail(a.value, '${(data['annexures']?[a.key] as List? ?? []).length} entries'),
            if (item['status'] == 'Draft')
              FilledButton.icon(onPressed: () {
                Navigator.pop(sheetContext);
                resumeDraft(item, data);
              }, icon: const Icon(Icons.edit_note), label: const Text('Continue saved draft')),
            FilledButton.icon(
              onPressed: () => TaxDocuments.shareReturn(item, widget.user),
              icon: const Icon(Icons.picture_as_pdf), label: const Text('Export PDF'),
            ),
          ],
        )),
      )),
    );
  }

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Text(label, style: const TextStyle(color: Colors.grey))),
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
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved return updated.')));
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
          const SnackBar(content: Text('A return already exists for this tax period. Open the saved draft or choose another tax period.')),
        );
        return;
      }
      await TaxDatabase.instance.saveReturn(record);
    }
    await load();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['status'] == 'Draft' ? 'BSTS-03 draft saved locally.' : 'BSTS-03 return saved locally as submitted.')),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton.extended(
      onPressed: create, icon: const Icon(Icons.add), label: const Text('New BSTS-03 return'),
    ),
    body: loading ? const Center(child: CircularProgressIndicator())
      : items.isEmpty ? const Center(child: Text('No returns yet. Tap New BSTS-03 return to begin.'))
      : ListView(padding: const EdgeInsets.all(12), children: items.map((item) => Card(
        child: ListTile(
          leading: const Icon(Icons.receipt_long),
          title: Text('BSTS-03 • ${item['period']}'),
          subtitle: Text('Balance payable / refundable: Rs. ${(item['payable'] as num).toStringAsFixed(2)} • ${item['status']}'),
          trailing: PopupMenuButton<String>(
            onSelected: (action) { if (action == 'pdf') TaxDocuments.shareReturn(item, widget.user); else showDetails(item); },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'details', child: Text('View return')),
              PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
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
  12:'Admissible input for the month', 13:'Available balance (credit/debit)',
  14:'Capital goods credit balance', 15:'Tax withheld as withholding agent',
  16:'Reverse charge tax', 17:'Sales tax payable', 18:'Capital/fixed assets refund claim',
  19:'Credit to be carried forward', 20:'End-of-year refund claim',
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

  static const Set<int> _editable = {1,2,3,4,6,7,9,10,12,14,15,16,18,23,24,25,27,28};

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
    for (final c in [_period,_name,_registration,_taxOffice,_place,_officeAddress,_cnic,_dob,_incorporation,_country,_declarant,_declarantCnic,_bankAccount,_submissionDate,_grossServiceReceipts,_templateUnits,_outputTax,..._amounts.values]) { c.dispose(); }
    super.dispose();
  }

  double _v(int n) => double.tryParse(_amounts[n]?.text.trim() ?? '') ?? 0;
  Map<int, double> _calculate() {
    final v = <int, double>{for (final n in _editable) n: _v(n)};
    v[5] = v[1]! + v[2]! + v[3]! - v[4]!;
    v[8] = v[5]! + v[6]! + v[7]!;
    final template = _selectedTaxTemplate;
    final annexureOutputTax = _annexureRows['C']!.fold<double>(
      0,
      (total, row) => total + (double.tryParse(row['tax'] ?? '') ?? 0),
    );
    v[11] = template != null
        ? _templateTax
        : (_annexureRows['C']!.isNotEmpty
            ? annexureOutputTax
            : (double.tryParse(_outputTax.text.trim()) ?? 0));
    v[13] = v[11]! - (v[7]! + v[12]!);
    v[17] = (v[13]! > 0 ? v[13]! : 0) + v[15]! + v[16]!;
    v[19] = v[13]! < 0 && (v[13]! + v[18]!) < 0 ? -(v[13]! + v[18]!) : 0;
    final isJune = _period.text.trim().endsWith('-06');
    v[20] = isJune && v[19]! > 0 ? v[19]! : 0;
    v[21] = isJune ? 0 : v[19]!;
    v[22] = v[23]! + v[24]! + v[25]!;
    v[26] = v[17]! + v[22]!;
    v[29] = v[26]! - v[27]! - v[28]!;
    return v;
  }

  String _fmt(double value) => 'Rs. ${value.toStringAsFixed(2)}';

  Widget _text(String label, TextEditingController controller, {String? hint}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(controller: controller, decoration: InputDecoration(labelText: label, hintText: hint)),
  );

  Widget _amountField(int n) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextFormField(
      controller: _amounts[n], keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: '$n • ${_labels[n]}', prefixText: 'Rs. '),
      validator: (value) { final x = double.tryParse(value ?? ''); return x == null || x < 0 ? 'Enter a non-negative amount' : null; },
      onChanged: (_) => setState(() {}),
    ),
  );

  Widget _questionAmountField(int n, String question) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(question, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _amounts[n],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Amount for line $n', prefixText: 'Rs. '),
          validator: (value) {
            final amount = double.tryParse(value ?? '');
            return amount == null || amount < 0 ? 'Enter a non-negative amount' : null;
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
      (total, row) => total + (double.tryParse(row['tax'] ?? '') ?? 0),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('What is the total output tax on your taxable service invoices?',
            style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextFormField(
            controller: _outputTax,
            readOnly: hasAnnexureC,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Output tax for line 11',
              prefixText: 'Rs. ',
              helperText: hasAnnexureC ? 'Calculated from the tax amounts recorded in Annexure C.' : 'Enter the total from your sales records if Annexure C is not itemized here.',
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
              child: Text('Annexure C total: Rs. ${annexureTax.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 12, color: Colors.black54)),
            ),
        ],
      ),
    );
  }

  Widget _computedLine(int n, Map<int, double> values) => Card(
    child: ListTile(
      dense: true,
      title: Text('$n • ${_labels[n]}'),
      trailing: Text(_fmt(values[n] ?? 0), style: const TextStyle(fontWeight: FontWeight.bold)),
    ),
  );

  Future<void> _addAnnexureRow(String key) async {
    final fields = <String, TextEditingController>{
      'party':TextEditingController(),'identifier':TextEditingController(),'district':TextEditingController(),'documentType':TextEditingController(),'documentNumber':TextEditingController(),
      'documentDate':TextEditingController(),'category':TextEditingController(),'rate':TextEditingController(),'value':TextEditingController(),'tax':TextEditingController(),'withheld':TextEditingController(),'notes':TextEditingController(),
    };
    final labels = <String, String>{
      'party':'Supplier / buyer / importer name','identifier':'NTN or CNIC',
      'district':'District','documentType':'Invoice / GD / document type',
      'documentNumber':'Invoice / GD number','documentDate':'Document date (YYYY-MM-DD)',
      'category':'CPC code (optional; use picker below for services)','rate':'Tax rate (%)',
      'value':'Value excluding sales tax (PKR)','tax':'Sales tax involved (PKR)',
      'withheld':'Tax withheld (PKR)','notes':'Other particulars / notes',
    };
    Map<String, String> annexureCpc = {};
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Add ${_annexures[key]} entry'),
      content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final entry in fields.entries) Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextField(
              controller: entry.value,
              onChanged: entry.key == 'category' ? (_) => annexureCpc = {} : null,
              keyboardType: ['rate','value','tax','withheld'].contains(entry.key) ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
              decoration: InputDecoration(labelText: labels[entry.key]),
            ),
          ),
          const SizedBox(height: 8),
          const Text('Goods and services are classified under CPC. This service picker suggests service codes; use the official CPC catalogue for goods codes.'),
          CpcServicePicker(onChanged: (selection) {
            annexureCpc = selection;
            fields['category']!.text = selection['code'] ?? '';
          }),
        ],
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add entry')),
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
      final numberKeys = ['rate','value','tax','withheld'];
      for (final k in numberKeys) {
        if (row[k]!.isNotEmpty && (double.tryParse(row[k]!) == null || double.parse(row[k]!) < 0)) {
          for (final c in fields.values) { c.dispose(); }
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Annexure amounts must be valid non-negative numbers.')));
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter the tax period as YYYY-MM before saving this draft.')));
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Draft saved after step ${_step}. You can continue or leave and resume later.')));
      return true;
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Draft could not be saved: $error')));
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registered person name and BNTN/NTN/FTN are required. Select a CPC service or an eligible 1 Click Filing template.')));
      return;
    }
    if (_filingMode == 'one_click' && _selectedTaxTemplate == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select a template to use 1 Click Filing.')));
      return;
    }
    if (_selectedTaxTemplate != null && _selectedTaxTemplate!.requiresConfirmation && !_eligibilityConfirmed) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Confirm that you meet this reduced-rate template condition before saving.')));
      return;
    }
    if (_selectedTaxTemplate != null && (double.tryParse(_grossServiceReceipts.text.trim()) == null || double.parse(_grossServiceReceipts.text.trim()) < 0)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter valid non-negative gross service receipts.')));
      return;
    }
    if (!RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$').hasMatch(_period.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tax period must use YYYY-MM format.')));
      return;
    }
    final values = _calculate();
    if (values[5]! < 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Input tax for the month cannot be negative; review lines 1–4.')));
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
      subtitle: Text(value.trim().isEmpty ? 'Not recorded in taxpayer register' : value, style: const TextStyle(fontWeight: FontWeight.w700)),
      trailing: const Icon(Icons.lock_outline, size: 17),
    ),
  );

  Widget _registryStep() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Text('These particulars are loaded from your taxpayer register and cannot be edited in a return. To correct them, submit the Particular Update Form from your profile.'),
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
    const SizedBox(height: 10),
    DropdownButtonFormField<String>(value: _returnType, decoration: const InputDecoration(labelText: 'Return type'), items: const [DropdownMenuItem(value:'Normal',child:Text('Normal')),DropdownMenuItem(value:'Amended',child:Text('Amended'))], onChanged:(v)=>setState(()=>_returnType=v??'Normal')),
    TextFormField(
      controller: _period,
      decoration: const InputDecoration(labelText: 'Tax period (YYYY-MM)'),
      validator: (v) => RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])
    if (_filingMode == 'one_click') {
      final templates = braTaxTemplates;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Choose the predefined service treatment that applies to this taxpayer. This mode is exclusively template-based; it does not show Easy or Manual filing questions.'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedTaxTemplateId ?? '',
          isExpanded: true,
          decoration: const InputDecoration(labelText: '1 Click Filing template'),
          items: [const DropdownMenuItem(value: '', child: Text('Select a service / taxpayer template')), for (final t in templates) DropdownMenuItem(value: t.id, child: Text(t.title))],
          onChanged: (v) => setState(() { _selectedTaxTemplateId = v == null || v.isEmpty ? null : v; _eligibilityConfirmed = false; }),
        ),
        if (_selectedTaxTemplate case final t?) ...[
          const SizedBox(height: 12),
          Text('Tariff heading: ${t.tariffHeading}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(t.formulaLabel),
          Text(t.conditions),
          Text('Legal basis: ${t.legalBasis}', style: const TextStyle(fontSize: 12)),
          if (t.formula == BraTaxFormula.fixedPerUnit || t.formula == BraTaxFormula.fixedPerUnitOrPercentage)
            TextFormField(controller: _templateUnits, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Number of ${t.unitLabel}s'), validator: (value) { final units = double.tryParse(value ?? ''); return units == null || units < 0 ? 'Enter a valid non-negative quantity' : null; }, onChanged: (_) => setState(() {})),
          TextFormField(controller: _grossServiceReceipts, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Gross service receipts for this month', prefixText: 'Rs. '), onChanged: (v) { _amounts[9]!.text = v; setState(() {}); }),
          if (t.requiresConfirmation) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _eligibilityConfirmed, onChanged: (v) => setState(() => _eligibilityConfirmed = v ?? false), title: const Text('I confirm that this service meets the stated legal conditions')),
          Card(child: ListTile(title: const Text('Calculated output tax • BSTS-03 line 11'), trailing: Text(_fmt(_templateTax), style: const TextStyle(fontWeight: FontWeight.bold)))),
        ],
        const Divider(height: 28),
        const Text('Additional input tax figures', style: TextStyle(fontWeight: FontWeight.w700)),
        const Text('The selected template calculates the service tax only. Enter any separately claimable input-tax figures that apply.', style: TextStyle(fontSize: 12, color: Colors.black54)),
        for (final n in [1,2,3,4,6,7]) _amountField(n),
        _computedLine(5, _calculate()),
        _computedLine(8, _calculate()),
      ]);
    }
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(easy ? 'Answer each question in plain language. The app maps your answers to the BSTS-03 numbered lines.' : 'Enter the corresponding amounts directly against the BSTS-03 line numbers.'),
      const SizedBox(height: 12),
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
      Text(easy ? 'Tell us about services supplied and output tax.' : 'Enter taxable service values and output tax against the return lines.'),
      const SizedBox(height: 12),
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
    const Text('Add supporting transaction details to the relevant annexure. Each annexure can be expanded independently.'),
    for (final entry in _annexures.entries)
      Card(child: ExpansionTile(
        title: Text(entry.value),
        subtitle: Text('${_annexureRows[entry.key]!.length} entries recorded'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          const Text('This prototype stores common transaction particulars; verify the annexure-specific columns against the official BRA form.'),
          for (final row in _annexureRows[entry.key]!)
            ListTile(title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!), subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • Value ${row['value']} • Tax ${row['tax']}'), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _annexureRows[entry.key]!.remove(row)))),
          OutlinedButton.icon(onPressed: () => _addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: const Text('Add annexure entry')),
        ],
      )),
  ]);

  Widget _adjustmentStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_filingMode == 'one_click') const Text('Review adjustments and final amount after applying the selected service template.'),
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
      const Divider(height: 28),
      _registryValue('Registered authorised person', _declarant.text),
      _registryValue('Authorised person CNIC', _declarantCnic.text),
      const Text('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete. This offline prototype does not submit the return to BRA.'),
    ]);
  }

  Widget _stepCard(String title, String subtitle, Widget content) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      const Divider(height: 24),
      content,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final titles = ['Choose filing mode', 'Taxpayer details', 'Purchases and input tax', 'Services and output tax', 'Annexures', 'Adjustments and declaration'];
    final progress = _step == 0 ? 0.0 : _step / 5;
    return Scaffold(
      appBar: AppBar(title: const Text('BSTS-03 • Return filing'), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: Form(key: _formKey, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('Step ${_step + 1} of 6', style: const TextStyle(fontWeight: FontWeight.w700))), Text(titles[_step], style: const TextStyle(fontSize: 12, color: Colors.black54))]),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(8)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
          if (_step == 0) _stepCard('Select how you want to file', 'Choose one mode. The three filing paths remain separate.', Column(children: [
            for (final mode in [
              ('easy','Easy Filing','Question-and-answer guidance with plain-language prompts.',Icons.chat_bubble_outline),
              ('one_click','1 Click Filing','Choose a predefined tax template and enter only its required figures.',Icons.flash_on_outlined),
              ('manual','Manual Filing','Enter the BSTS-03 numbered lines and supporting information yourself.',Icons.edit_note),
            ])
              Card(child: RadioListTile<String>(value: mode.$1, groupValue: _filingMode, onChanged: (v) => setState(() => _filingMode = v ?? ''), title: Text(mode.$2, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(mode.$3), secondary: Icon(mode.$4))),
          ])),
          if (_step == 1) _stepCard('Taxpayer registry', 'Confirm the identity and service details for this return.', _registryStep()),
          if (_step == 2) _stepCard(_filingMode == 'one_click' ? 'Select tax template' : 'Purchases and input tax', _filingMode == 'easy' ? 'Answer the questions below; totals are calculated for you.' : _filingMode == 'one_click' ? 'This is the dedicated template filing path.' : 'Enter values against the relevant BSTS-03 lines.', _purchaseStep()),
          if (_step == 3) _stepCard('Services and output tax', 'Review the service value and output tax calculation.', _salesStep()),
          if (_step == 4) _stepCard('Annexures A–E', 'Add purchase, import, sales, export and capital-goods details.', _annexureStep()),
          if (_step == 5) _stepCard('Final review', 'Review calculated totals and complete the declaration.', _adjustmentStep()),
        ])),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 12), child: Row(children: [
          if (_step > 0) Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => setState(() => _step--), icon: const Icon(Icons.arrow_back), label: const Text('Back'))),
          if (_step > 0) const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () async { await _persistDraftStep(); }, icon: const Icon(Icons.save_outlined), label: const Text('Save draft'))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: _busy ? null : _step == 0
              ? (_filingMode.isEmpty ? null : () => setState(() => _step = 1))
              : _step == 5 ? () => _save('Submitted')
              : () async { if (!_formKey.currentState!.validate()) return; final saved = await _persistDraftStep(); if (saved && mounted) setState(() => _step++); },
            icon: Icon(_step == 5 ? Icons.check_circle_outline : Icons.arrow_forward),
            label: Text(_step == 5 ? 'Review & finish' : _step == 0 ? 'Start filing' : 'Next step'),
          )),
        ]))),
      ])),
    );
  }

}
).hasMatch(v?.trim() ?? '') ? null : 'Use YYYY-MM'),
    _registryValue('Submission date (system generated)', _submissionDate.text),
    const SizedBox(height: 8),
    const Text('Need to change a registered particular? Use Profile → Particular Update Form.'),
  ]);

  Widget _purchaseStep() {
    if (_filingMode == 'one_click') {
      final templates = braTaxTemplates;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Choose the predefined service treatment that applies to this taxpayer. This mode is exclusively template-based; it does not show Easy or Manual filing questions.'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedTaxTemplateId ?? '',
          isExpanded: true,
          decoration: const InputDecoration(labelText: '1 Click Filing template'),
          items: [const DropdownMenuItem(value: '', child: Text('Select a service / taxpayer template')), for (final t in templates) DropdownMenuItem(value: t.id, child: Text(t.title))],
          onChanged: (v) => setState(() { _selectedTaxTemplateId = v == null || v.isEmpty ? null : v; _eligibilityConfirmed = false; }),
        ),
        if (_selectedTaxTemplate case final t?) ...[
          const SizedBox(height: 12),
          Text('Tariff heading: ${t.tariffHeading}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(t.formulaLabel),
          Text(t.conditions),
          Text('Legal basis: ${t.legalBasis}', style: const TextStyle(fontSize: 12)),
          if (t.formula == BraTaxFormula.fixedPerUnit || t.formula == BraTaxFormula.fixedPerUnitOrPercentage)
            TextFormField(controller: _templateUnits, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Number of ${t.unitLabel}s'), validator: (value) { final units = double.tryParse(value ?? ''); return units == null || units < 0 ? 'Enter a valid non-negative quantity' : null; }, onChanged: (_) => setState(() {})),
          TextFormField(controller: _grossServiceReceipts, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Gross service receipts for this month', prefixText: 'Rs. '), onChanged: (v) { _amounts[9]!.text = v; setState(() {}); }),
          if (t.requiresConfirmation) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _eligibilityConfirmed, onChanged: (v) => setState(() => _eligibilityConfirmed = v ?? false), title: const Text('I confirm that this service meets the stated legal conditions')),
          Card(child: ListTile(title: const Text('Calculated output tax • BSTS-03 line 11'), trailing: Text(_fmt(_templateTax), style: const TextStyle(fontWeight: FontWeight.bold)))),
        ],
        const Divider(height: 28),
        const Text('Additional input tax figures', style: TextStyle(fontWeight: FontWeight.w700)),
        const Text('The selected template calculates the service tax only. Enter any separately claimable input-tax figures that apply.', style: TextStyle(fontSize: 12, color: Colors.black54)),
        for (final n in [1,2,3,4,6,7]) _amountField(n),
        _computedLine(5, _calculate()),
        _computedLine(8, _calculate()),
      ]);
    }
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(easy ? 'Answer each question in plain language. The app maps your answers to the BSTS-03 numbered lines.' : 'Enter the corresponding amounts directly against the BSTS-03 line numbers.'),
      const SizedBox(height: 12),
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
      Text(easy ? 'Tell us about services supplied and output tax.' : 'Enter taxable service values and output tax against the return lines.'),
      const SizedBox(height: 12),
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
    const Text('Add supporting transaction details to the relevant annexure. Each annexure can be expanded independently.'),
    for (final entry in _annexures.entries)
      Card(child: ExpansionTile(
        title: Text(entry.value),
        subtitle: Text('${_annexureRows[entry.key]!.length} entries recorded'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          const Text('This prototype stores common transaction particulars; verify the annexure-specific columns against the official BRA form.'),
          for (final row in _annexureRows[entry.key]!)
            ListTile(title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!), subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • Value ${row['value']} • Tax ${row['tax']}'), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _annexureRows[entry.key]!.remove(row)))),
          OutlinedButton.icon(onPressed: () => _addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: const Text('Add annexure entry')),
        ],
      )),
  ]);

  Widget _adjustmentStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_filingMode == 'one_click') const Text('Review adjustments and final amount after applying the selected service template.'),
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
      const Divider(height: 28),
      _text('Authorized person name', _declarant),
      _text('Authorized person CNIC', _declarantCnic),
      const Text('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete. This offline prototype does not submit the return to BRA.'),
    ]);
  }

  Widget _stepCard(String title, String subtitle, Widget content) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      const Divider(height: 24),
      content,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final titles = ['Choose filing mode', 'Taxpayer details', 'Purchases and input tax', 'Services and output tax', 'Annexures', 'Adjustments and declaration'];
    final progress = _step == 0 ? 0.0 : _step / 5;
    return Scaffold(
      appBar: AppBar(title: const Text('BSTS-03 • Return filing'), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: Form(key: _formKey, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('Step ${_step + 1} of 6', style: const TextStyle(fontWeight: FontWeight.w700))), Text(titles[_step], style: const TextStyle(fontSize: 12, color: Colors.black54))]),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(8)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
          if (_step == 0) _stepCard('Select how you want to file', 'Choose one mode. The three filing paths remain separate.', Column(children: [
            for (final mode in [
              ('easy','Easy Filing','Question-and-answer guidance with plain-language prompts.',Icons.chat_bubble_outline),
              ('one_click','1 Click Filing','Choose a predefined tax template and enter only its required figures.',Icons.flash_on_outlined),
              ('manual','Manual Filing','Enter the BSTS-03 numbered lines and supporting information yourself.',Icons.edit_note),
            ])
              Card(child: RadioListTile<String>(value: mode.$1, groupValue: _filingMode, onChanged: (v) => setState(() => _filingMode = v ?? ''), title: Text(mode.$2, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(mode.$3), secondary: Icon(mode.$4))),
          ])),
          if (_step == 1) _stepCard('Taxpayer registry', 'Confirm the identity and service details for this return.', _registryStep()),
          if (_step == 2) _stepCard(_filingMode == 'one_click' ? 'Select tax template' : 'Purchases and input tax', _filingMode == 'easy' ? 'Answer the questions below; totals are calculated for you.' : _filingMode == 'one_click' ? 'This is the dedicated template filing path.' : 'Enter values against the relevant BSTS-03 lines.', _purchaseStep()),
          if (_step == 3) _stepCard('Services and output tax', 'Review the service value and output tax calculation.', _salesStep()),
          if (_step == 4) _stepCard('Annexures A–E', 'Add purchase, import, sales, export and capital-goods details.', _annexureStep()),
          if (_step == 5) _stepCard('Final review', 'Review calculated totals and complete the declaration.', _adjustmentStep()),
        ])),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 12), child: Row(children: [
          if (_step > 0) Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => setState(() => _step--), icon: const Icon(Icons.arrow_back), label: const Text('Back'))),
          if (_step > 0) const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () async { await _persistDraftStep(); }, icon: const Icon(Icons.save_outlined), label: const Text('Save draft'))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: _busy ? null : _step == 0
              ? (_filingMode.isEmpty ? null : () => setState(() => _step = 1))
              : _step == 5 ? () => _save('Submitted')
              : () async { if (!_formKey.currentState!.validate()) return; final saved = await _persistDraftStep(); if (saved && mounted) setState(() => _step++); },
            icon: Icon(_step == 5 ? Icons.check_circle_outline : Icons.arrow_forward),
            label: Text(_step == 5 ? 'Review & finish' : _step == 0 ? 'Start filing' : 'Next step'),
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
        const Text('Choose the predefined service treatment that applies to this taxpayer. This mode is exclusively template-based; it does not show Easy or Manual filing questions.'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedTaxTemplateId ?? '',
          isExpanded: true,
          decoration: const InputDecoration(labelText: '1 Click Filing template'),
          items: [const DropdownMenuItem(value: '', child: Text('Select a service / taxpayer template')), for (final t in templates) DropdownMenuItem(value: t.id, child: Text(t.title))],
          onChanged: (v) => setState(() { _selectedTaxTemplateId = v == null || v.isEmpty ? null : v; _eligibilityConfirmed = false; }),
        ),
        if (_selectedTaxTemplate case final t?) ...[
          const SizedBox(height: 12),
          Text('Tariff heading: ${t.tariffHeading}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(t.formulaLabel),
          Text(t.conditions),
          Text('Legal basis: ${t.legalBasis}', style: const TextStyle(fontSize: 12)),
          if (t.formula == BraTaxFormula.fixedPerUnit || t.formula == BraTaxFormula.fixedPerUnitOrPercentage)
            TextFormField(controller: _templateUnits, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Number of ${t.unitLabel}s'), validator: (value) { final units = double.tryParse(value ?? ''); return units == null || units < 0 ? 'Enter a valid non-negative quantity' : null; }, onChanged: (_) => setState(() {})),
          TextFormField(controller: _grossServiceReceipts, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Gross service receipts for this month', prefixText: 'Rs. '), onChanged: (v) { _amounts[9]!.text = v; setState(() {}); }),
          if (t.requiresConfirmation) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _eligibilityConfirmed, onChanged: (v) => setState(() => _eligibilityConfirmed = v ?? false), title: const Text('I confirm that this service meets the stated legal conditions')),
          Card(child: ListTile(title: const Text('Calculated output tax • BSTS-03 line 11'), trailing: Text(_fmt(_templateTax), style: const TextStyle(fontWeight: FontWeight.bold)))),
        ],
        const Divider(height: 28),
        const Text('Additional input tax figures', style: TextStyle(fontWeight: FontWeight.w700)),
        const Text('The selected template calculates the service tax only. Enter any separately claimable input-tax figures that apply.', style: TextStyle(fontSize: 12, color: Colors.black54)),
        for (final n in [1,2,3,4,6,7]) _amountField(n),
        _computedLine(5, _calculate()),
        _computedLine(8, _calculate()),
      ]);
    }
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(easy ? 'Answer each question in plain language. The app maps your answers to the BSTS-03 numbered lines.' : 'Enter the corresponding amounts directly against the BSTS-03 line numbers.'),
      const SizedBox(height: 12),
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
      Text(easy ? 'Tell us about services supplied and output tax.' : 'Enter taxable service values and output tax against the return lines.'),
      const SizedBox(height: 12),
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
    const Text('Add supporting transaction details to the relevant annexure. Each annexure can be expanded independently.'),
    for (final entry in _annexures.entries)
      Card(child: ExpansionTile(
        title: Text(entry.value),
        subtitle: Text('${_annexureRows[entry.key]!.length} entries recorded'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          const Text('This prototype stores common transaction particulars; verify the annexure-specific columns against the official BRA form.'),
          for (final row in _annexureRows[entry.key]!)
            ListTile(title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!), subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • Value ${row['value']} • Tax ${row['tax']}'), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _annexureRows[entry.key]!.remove(row)))),
          OutlinedButton.icon(onPressed: () => _addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: const Text('Add annexure entry')),
        ],
      )),
  ]);

  Widget _adjustmentStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_filingMode == 'one_click') const Text('Review adjustments and final amount after applying the selected service template.'),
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
      const Divider(height: 28),
      _registryValue('Registered authorised person', _declarant.text),
      _registryValue('Authorised person CNIC', _declarantCnic.text),
      const Text('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete. This offline prototype does not submit the return to BRA.'),
    ]);
  }

  Widget _stepCard(String title, String subtitle, Widget content) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      const Divider(height: 24),
      content,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final titles = ['Choose filing mode', 'Taxpayer details', 'Purchases and input tax', 'Services and output tax', 'Annexures', 'Adjustments and declaration'];
    final progress = _step == 0 ? 0.0 : _step / 5;
    return Scaffold(
      appBar: AppBar(title: const Text('BSTS-03 • Return filing'), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: Form(key: _formKey, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('Step ${_step + 1} of 6', style: const TextStyle(fontWeight: FontWeight.w700))), Text(titles[_step], style: const TextStyle(fontSize: 12, color: Colors.black54))]),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(8)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
          if (_step == 0) _stepCard('Select how you want to file', 'Choose one mode. The three filing paths remain separate.', Column(children: [
            for (final mode in [
              ('easy','Easy Filing','Question-and-answer guidance with plain-language prompts.',Icons.chat_bubble_outline),
              ('one_click','1 Click Filing','Choose a predefined tax template and enter only its required figures.',Icons.flash_on_outlined),
              ('manual','Manual Filing','Enter the BSTS-03 numbered lines and supporting information yourself.',Icons.edit_note),
            ])
              Card(child: RadioListTile<String>(value: mode.$1, groupValue: _filingMode, onChanged: (v) => setState(() => _filingMode = v ?? ''), title: Text(mode.$2, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(mode.$3), secondary: Icon(mode.$4))),
          ])),
          if (_step == 1) _stepCard('Taxpayer registry', 'Confirm the identity and service details for this return.', _registryStep()),
          if (_step == 2) _stepCard(_filingMode == 'one_click' ? 'Select tax template' : 'Purchases and input tax', _filingMode == 'easy' ? 'Answer the questions below; totals are calculated for you.' : _filingMode == 'one_click' ? 'This is the dedicated template filing path.' : 'Enter values against the relevant BSTS-03 lines.', _purchaseStep()),
          if (_step == 3) _stepCard('Services and output tax', 'Review the service value and output tax calculation.', _salesStep()),
          if (_step == 4) _stepCard('Annexures A–E', 'Add purchase, import, sales, export and capital-goods details.', _annexureStep()),
          if (_step == 5) _stepCard('Final review', 'Review calculated totals and complete the declaration.', _adjustmentStep()),
        ])),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 12), child: Row(children: [
          if (_step > 0) Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => setState(() => _step--), icon: const Icon(Icons.arrow_back), label: const Text('Back'))),
          if (_step > 0) const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () async { await _persistDraftStep(); }, icon: const Icon(Icons.save_outlined), label: const Text('Save draft'))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: _busy ? null : _step == 0
              ? (_filingMode.isEmpty ? null : () => setState(() => _step = 1))
              : _step == 5 ? () => _save('Submitted')
              : () async { if (!_formKey.currentState!.validate()) return; final saved = await _persistDraftStep(); if (saved && mounted) setState(() => _step++); },
            icon: Icon(_step == 5 ? Icons.check_circle_outline : Icons.arrow_forward),
            label: Text(_step == 5 ? 'Review & finish' : _step == 0 ? 'Start filing' : 'Next step'),
          )),
        ]))),
      ])),
    );
  }

}
).hasMatch(v?.trim() ?? '') ? null : 'Use YYYY-MM'),
    _registryValue('Submission date (system generated)', _submissionDate.text),
    const SizedBox(height: 8),
    const Text('Need to change a registered particular? Use Profile → Particular Update Form.'),
  ]);

  Widget _purchaseStep() {
    if (_filingMode == 'one_click') {
      final templates = braTaxTemplates;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Choose the predefined service treatment that applies to this taxpayer. This mode is exclusively template-based; it does not show Easy or Manual filing questions.'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedTaxTemplateId ?? '',
          isExpanded: true,
          decoration: const InputDecoration(labelText: '1 Click Filing template'),
          items: [const DropdownMenuItem(value: '', child: Text('Select a service / taxpayer template')), for (final t in templates) DropdownMenuItem(value: t.id, child: Text(t.title))],
          onChanged: (v) => setState(() { _selectedTaxTemplateId = v == null || v.isEmpty ? null : v; _eligibilityConfirmed = false; }),
        ),
        if (_selectedTaxTemplate case final t?) ...[
          const SizedBox(height: 12),
          Text('Tariff heading: ${t.tariffHeading}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(t.formulaLabel),
          Text(t.conditions),
          Text('Legal basis: ${t.legalBasis}', style: const TextStyle(fontSize: 12)),
          if (t.formula == BraTaxFormula.fixedPerUnit || t.formula == BraTaxFormula.fixedPerUnitOrPercentage)
            TextFormField(controller: _templateUnits, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Number of ${t.unitLabel}s'), validator: (value) { final units = double.tryParse(value ?? ''); return units == null || units < 0 ? 'Enter a valid non-negative quantity' : null; }, onChanged: (_) => setState(() {})),
          TextFormField(controller: _grossServiceReceipts, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Gross service receipts for this month', prefixText: 'Rs. '), onChanged: (v) { _amounts[9]!.text = v; setState(() {}); }),
          if (t.requiresConfirmation) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _eligibilityConfirmed, onChanged: (v) => setState(() => _eligibilityConfirmed = v ?? false), title: const Text('I confirm that this service meets the stated legal conditions')),
          Card(child: ListTile(title: const Text('Calculated output tax • BSTS-03 line 11'), trailing: Text(_fmt(_templateTax), style: const TextStyle(fontWeight: FontWeight.bold)))),
        ],
        const Divider(height: 28),
        const Text('Additional input tax figures', style: TextStyle(fontWeight: FontWeight.w700)),
        const Text('The selected template calculates the service tax only. Enter any separately claimable input-tax figures that apply.', style: TextStyle(fontSize: 12, color: Colors.black54)),
        for (final n in [1,2,3,4,6,7]) _amountField(n),
        _computedLine(5, _calculate()),
        _computedLine(8, _calculate()),
      ]);
    }
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(easy ? 'Answer each question in plain language. The app maps your answers to the BSTS-03 numbered lines.' : 'Enter the corresponding amounts directly against the BSTS-03 line numbers.'),
      const SizedBox(height: 12),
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
      Text(easy ? 'Tell us about services supplied and output tax.' : 'Enter taxable service values and output tax against the return lines.'),
      const SizedBox(height: 12),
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
    const Text('Add supporting transaction details to the relevant annexure. Each annexure can be expanded independently.'),
    for (final entry in _annexures.entries)
      Card(child: ExpansionTile(
        title: Text(entry.value),
        subtitle: Text('${_annexureRows[entry.key]!.length} entries recorded'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          const Text('This prototype stores common transaction particulars; verify the annexure-specific columns against the official BRA form.'),
          for (final row in _annexureRows[entry.key]!)
            ListTile(title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!), subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • Value ${row['value']} • Tax ${row['tax']}'), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _annexureRows[entry.key]!.remove(row)))),
          OutlinedButton.icon(onPressed: () => _addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: const Text('Add annexure entry')),
        ],
      )),
  ]);

  Widget _adjustmentStep() {
    final easy = _filingMode == 'easy';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_filingMode == 'one_click') const Text('Review adjustments and final amount after applying the selected service template.'),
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
      const Divider(height: 28),
      _text('Authorized person name', _declarant),
      _text('Authorized person CNIC', _declarantCnic),
      const Text('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete. This offline prototype does not submit the return to BRA.'),
    ]);
  }

  Widget _stepCard(String title, String subtitle, Widget content) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      const Divider(height: 24),
      content,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final titles = ['Choose filing mode', 'Taxpayer details', 'Purchases and input tax', 'Services and output tax', 'Annexures', 'Adjustments and declaration'];
    final progress = _step == 0 ? 0.0 : _step / 5;
    return Scaffold(
      appBar: AppBar(title: const Text('BSTS-03 • Return filing'), leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
      body: Form(key: _formKey, child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('Step ${_step + 1} of 6', style: const TextStyle(fontWeight: FontWeight.w700))), Text(titles[_step], style: const TextStyle(fontSize: 12, color: Colors.black54))]),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(8)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
          if (_step == 0) _stepCard('Select how you want to file', 'Choose one mode. The three filing paths remain separate.', Column(children: [
            for (final mode in [
              ('easy','Easy Filing','Question-and-answer guidance with plain-language prompts.',Icons.chat_bubble_outline),
              ('one_click','1 Click Filing','Choose a predefined tax template and enter only its required figures.',Icons.flash_on_outlined),
              ('manual','Manual Filing','Enter the BSTS-03 numbered lines and supporting information yourself.',Icons.edit_note),
            ])
              Card(child: RadioListTile<String>(value: mode.$1, groupValue: _filingMode, onChanged: (v) => setState(() => _filingMode = v ?? ''), title: Text(mode.$2, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(mode.$3), secondary: Icon(mode.$4))),
          ])),
          if (_step == 1) _stepCard('Taxpayer registry', 'Confirm the identity and service details for this return.', _registryStep()),
          if (_step == 2) _stepCard(_filingMode == 'one_click' ? 'Select tax template' : 'Purchases and input tax', _filingMode == 'easy' ? 'Answer the questions below; totals are calculated for you.' : _filingMode == 'one_click' ? 'This is the dedicated template filing path.' : 'Enter values against the relevant BSTS-03 lines.', _purchaseStep()),
          if (_step == 3) _stepCard('Services and output tax', 'Review the service value and output tax calculation.', _salesStep()),
          if (_step == 4) _stepCard('Annexures A–E', 'Add purchase, import, sales, export and capital-goods details.', _annexureStep()),
          if (_step == 5) _stepCard('Final review', 'Review calculated totals and complete the declaration.', _adjustmentStep()),
        ])),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 12), child: Row(children: [
          if (_step > 0) Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => setState(() => _step--), icon: const Icon(Icons.arrow_back), label: const Text('Back'))),
          if (_step > 0) const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () async { await _persistDraftStep(); }, icon: const Icon(Icons.save_outlined), label: const Text('Save draft'))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: _busy ? null : _step == 0
              ? (_filingMode.isEmpty ? null : () => setState(() => _step = 1))
              : _step == 5 ? () => _save('Submitted')
              : () async { if (!_formKey.currentState!.validate()) return; final saved = await _persistDraftStep(); if (saved && mounted) setState(() => _step++); },
            icon: Icon(_step == 5 ? Icons.check_circle_outline : Icons.arrow_forward),
            label: Text(_step == 5 ? 'Review & finish' : _step == 0 ? 'Start filing' : 'Next step'),
          )),
        ]))),
      ])),
    );
  }

}
