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
              FilledButton(onPressed: () async {
                await TaxDatabase.instance.updateReturnStatus(item['id'] as int, 'Submitted');
                if (mounted) { Navigator.pop(sheetContext); await load(); }
              }, child: const Text('Submit this draft')),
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

  Future<void> create() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context, MaterialPageRoute(builder: (_) => Bsts03FormPage(user: widget.user)),
    );
    if (result == null) return;
    final taxpayerId = widget.user['id'] as int;
    final period = result['period'] as String;
    if (await TaxDatabase.instance.returnPeriodExists(taxpayerId, period)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A return already exists for this tax period.')),
      );
      return;
    }
    final lines = result['lines'] as Map<String, dynamic>;
    final sales = ((lines['9'] as num) + (lines['10'] as num)).toDouble();
    final purchases = ((lines['1'] as num) + (lines['2'] as num) + (lines['3'] as num)).toDouble();
    await TaxDatabase.instance.saveReturn({
      'taxpayer_id': taxpayerId, 'period': period, 'sales': sales,
      'purchases': purchases, 'output_tax': lines['11'],
      'input_tax': lines['5'], 'payable': lines['29'],
      'status': result['status'], 'created_at': DateTime.now().toIso8601String(),
      'form_data': jsonEncode(result),
    });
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
  const Bsts03FormPage({super.key, required this.user});
  final Map<String, dynamic> user;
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
  bool _easyMode = true;
  bool _useTaxTemplate = false;
  bool _eligibilityConfirmed = false;
  String? _selectedTaxTemplateId;
  late final TextEditingController _grossServiceReceipts;
  late final TextEditingController _templateUnits;

  // A template is opt-in and never changes the ordinary guided/manual return path.
  BraTaxTemplate? get _selectedTaxTemplate => _easyMode && _useTaxTemplate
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
    try {
      final registration = jsonDecode(widget.user['registration_data'] as String? ?? '{}') as Map;
      _cpcService = {
        'category': registration['serviceCategory']?.toString() ?? '',
        'subcategory': registration['serviceSubcategory']?.toString() ?? '',
        'code': registration['serviceCode']?.toString() ?? '',
        'description': registration['principalService']?.toString() ?? '',
        'cpcVersion': registration['cpcVersion']?.toString() ?? 'UN CPC Version 1.1',
      };
    } catch (_) {}
    _place = TextEditingController();
    _officeAddress = TextEditingController(text: widget.user['address']?.toString() ?? '');
    _cnic = TextEditingController();
    _dob = TextEditingController();
    _incorporation = TextEditingController();
    _country = TextEditingController();
    _declarant = TextEditingController();
    _declarantCnic = TextEditingController();
    _bankAccount = TextEditingController();
    _submissionDate = TextEditingController(text: DateTime.now().toIso8601String().split('T').first);
    _grossServiceReceipts = TextEditingController(text: '0');
    _templateUnits = TextEditingController(text: '1');
    for (final n in _editable) { _amounts[n] = TextEditingController(text: '0'); }
  }

  @override
  void dispose() {
    for (final c in [_period,_name,_registration,_taxOffice,_place,_officeAddress,_cnic,_dob,_incorporation,_country,_declarant,_declarantCnic,_bankAccount,_submissionDate,_grossServiceReceipts,_templateUnits,..._amounts.values]) { c.dispose(); }
    super.dispose();
  }

  double _v(int n) => double.tryParse(_amounts[n]?.text.trim() ?? '') ?? 0;
  Map<int, double> _calculate() {
    final v = <int, double>{for (final n in _editable) n: _v(n)};
    v[5] = v[1]! + v[2]! + v[3]! - v[4]!;
    v[8] = v[5]! + v[6]! + v[7]!;
    final template = _selectedTaxTemplate;
    v[11] = _easyMode && template != null ? _templateTax : v[9]! + v[10]!;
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

  Widget _computedLine(int n, Map<int, double> values) => Card(
    child: ListTile(
      dense: true,
      title: Text('$n • ${_labels[n]}'),
      trailing: Text(_fmt(values[n] ?? 0), style: const TextStyle(fontWeight: FontWeight.bold)),
    ),
  );

  Future<void> _addAnnexureRow(String key) async {
    final fields = <String, TextEditingController>{
      'party':'','identifier':'','district':'','documentType':'','documentNumber':'',
      'documentDate':'','category':'','rate':'','value':'','tax':'','withheld':'','notes':'',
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
      setState(() => _annexureRows[key]!.add(row));
    }
    for (final c in fields.values) { c.dispose(); }
  }

  Future<void> _save(String status) async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final hasCpcService = (_cpcService['code'] ?? '').isNotEmpty;
    if (_name.text.trim().isEmpty || _registration.text.trim().isEmpty ||
        (!hasCpcService && (!_easyMode || _selectedTaxTemplate == null))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registered person name and BNTN/NTN/FTN are required. Select a CPC service or an Easy mode BRA tax template.')));
      return;
    }
    if (_easyMode && _selectedTaxTemplate != null && _selectedTaxTemplate!.requiresConfirmation && !_eligibilityConfirmed) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Confirm that you meet this reduced-rate template condition before saving.')));
      return;
    }
    if (_easyMode && _selectedTaxTemplate != null && (double.tryParse(_grossServiceReceipts.text.trim()) == null || double.parse(_grossServiceReceipts.text.trim()) < 0)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter valid non-negative gross service receipts.')));
      return;
    }
    if (!RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])
      return;
    }
    final values = _calculate();
    if (values[5]! < 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Input tax for the month cannot be negative; review lines 1–4.')));
      return;
    }
    setState(() => _busy = true);
    final result = <String, dynamic>{
      'form': 'BSTS-03',
      'period': _period.text.trim(),
      'status': status,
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
    if (mounted) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final values = _calculate();
    return Scaffold(
      appBar: AppBar(title: const Text('BRA • BSTS-03 Return')),
      body: Form(key: _formKey, child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(color: Theme.of(context).colorScheme.secondaryContainer, child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Official BRA BSTS-03 structure reproduced for offline data entry. This prototype is not connected to BRA and cannot submit an official return.'),
          )),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Easy mode • guided return'),
                  subtitle: const Text('Continue with the ordinary return questions and answers. Tax templates are optional shortcuts.'),
                  value: _easyMode,
                  onChanged: (value) => setState(() {
                    _easyMode = value;
                    _eligibilityConfirmed = false;
                  }),
                ),
                if (_easyMode) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Use a predefined BRA tax template (optional)'),
                    subtitle: const Text('Leave this off to complete the ordinary Easy Mode return without a preset.'),
                    value: _useTaxTemplate,
                    onChanged: (value) => setState(() {
                      _useTaxTemplate = value;
                      _eligibilityConfirmed = false;
                    }),
                  ),
                  if (_useTaxTemplate) ...[
                  DropdownButtonFormField<String>(
                    value: _selectedTaxTemplateId ?? '',
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Predefined BRA tax template'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Select service / taxpayer template')),
                      for (final template in braTaxTemplates)
                        DropdownMenuItem(value: template.id, child: Text(template.title)),
                    ],
                    onChanged: (value) => setState(() {
                      _selectedTaxTemplateId = value == null || value.isEmpty ? null : value;
                      _eligibilityConfirmed = false;
                      final gross = double.tryParse(_grossServiceReceipts.text.trim()) ?? 0;
                      _amounts[9]!.text = gross.toStringAsFixed(2);
                    }),
                  ),
                  if (_selectedTaxTemplate case final template?) ...[
                    const SizedBox(height: 10),
                    Text('BRA tariff heading: ${template.tariffHeading}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(template.formulaLabel),
                    Text(template.conditions),
                    Text('Legal basis: ${template.legalBasis}', style: const TextStyle(fontSize: 12)),
                    if (template.formula == BraTaxFormula.fixedPerUnit || template.formula == BraTaxFormula.fixedPerUnitOrPercentage)
                      TextFormField(
                        controller: _templateUnits,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: 'Number of ${template.unitLabel}s'),
                        onChanged: (_) => setState(() {}),
                        validator: (value) {
                          final count = double.tryParse(value ?? '');
                          return count == null || count < 0 ? 'Enter a valid non-negative quantity' : null;
                        },
                      ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _grossServiceReceipts,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Gross service receipts for this month', prefixText: 'Rs. '),
                      onChanged: (value) {
                        _amounts[9]!.text = value;
                        setState(() {});
                      },
                      validator: (value) {
                        final amount = double.tryParse(value ?? '');
                        return amount == null || amount < 0 ? 'Enter a valid non-negative amount' : null;
                      },
                    ),
                    if (template.requiresConfirmation)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _eligibilityConfirmed,
                        onChanged: (value) => setState(() => _eligibilityConfirmed = value ?? false),
                        title: const Text('I confirm that my service meets the special legal conditions above'),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                    Card(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      child: ListTile(
                        title: const Text('Calculated output tax • Line 11'),
                        subtitle: Text(template.formulaLabel),
                        trailing: Text('Rs. ${_templateTax.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const Text('This is a suggested calculation. Verify your tariff classification, eligibility and current BRA notifications before filing.', style: TextStyle(fontSize: 12)),
                  ],
                  ],
                ],
              ]),
            ),
          ),
          ExpansionTile(
            initiallyExpanded: true, title: const Text('Registered person / Registry'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              _text('BNTN / NTN / FTN', _registration),
              _text('Name of registered person', _name),
              DropdownButtonFormField<String>(value: _returnType, decoration: const InputDecoration(labelText: 'Return type'), items: const [DropdownMenuItem(value:'Normal',child:Text('Normal')),DropdownMenuItem(value:'Amended',child:Text('Amended'))], onChanged:(v)=>setState(()=>_returnType=v??'Normal')),
              _text('Tax period (YYYY-MM)', _period),
              _text('Tax office', _taxOffice),
              _text('Submission date', _submissionDate),
              DropdownButtonFormField<String>(value: _taxpayerType, decoration: const InputDecoration(labelText: 'Taxpayer type'), items: const [DropdownMenuItem(value:'Individual',child:Text('Individual')),DropdownMenuItem(value:'AOP',child:Text('AOP')),DropdownMenuItem(value:'Company',child:Text('Company'))], onChanged:(v)=>setState(()=>_taxpayerType=v??'Individual')),
              DropdownButtonFormField<String>(value: _residency, decoration: const InputDecoration(labelText: 'Status'), items: const [DropdownMenuItem(value:'Resident',child:Text('Resident')),DropdownMenuItem(value:'Non-Resident',child:Text('Non-Resident'))], onChanged:(v)=>setState(()=>_residency=v??'Resident')),
              _text('Country (non-resident)', _country),
              _text('CNIC / Passport number', _cnic),
              _text('Date of birth (resident individual)', _dob),
              _text('Registration / incorporation number', _incorporation),
              CpcServicePicker(
                initialValue: _cpcService,
                onChanged: (selection) => setState(() => _cpcService = selection),
              ),
              _text('Place of business', _place),
              _text('Office address', _officeAddress),
            ],
          ),
          ExpansionTile(
            initiallyExpanded: true, title: const Text('Main return • Sales Tax Credit'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              for (final n in [1,2,3,4]) _amountField(n),
              _computedLine(5, values),
              for (final n in [6,7]) _amountField(n),
              _computedLine(8, values),
            ],
          ),
          ExpansionTile(
            title: const Text('Main return • Sales Tax Debit and payable/refundable'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              if (!_easyMode || _selectedTaxTemplate == null) _amountField(9),
              _amountField(10),
              _computedLine(11, values),
              _amountField(12),
              _computedLine(13, values),
              _amountField(14), _amountField(15), _amountField(16),
              _computedLine(17, values),
              _amountField(18),
              _computedLine(19, values), _computedLine(20, values), _computedLine(21, values),
              _computedLine(22, values),
              for (final n in [23,24,25]) _amountField(n),
              _computedLine(26, values),
              for (final n in [27,28]) _amountField(n),
              _computedLine(29, values),
              _text('30 • Bank account for refund (if applicable)', _bankAccount),
            ],
          ),
          for (final entry in _annexures.entries)
            ExpansionTile(
              title: Text(entry.value),
              subtitle: Text('${_annexureRows[entry.key]!.length} entries recorded'),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              children: [
                const Text('Enter invoice / GD particulars. The official BRA form uses annexure-specific columns; this prototype retains the common transaction details for local demonstration.'),
                for (final row in _annexureRows[entry.key]!)
                  Card(child: ListTile(
                    title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!),
                    subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • Value ${row['value']} • Tax ${row['tax']}'),
                    trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed:()=>setState(()=>_annexureRows[entry.key]!.remove(row))),
                  )),
                OutlinedButton.icon(onPressed:()=>_addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: const Text('Add annexure entry')),
              ],
            ),
          ExpansionTile(
            title: const Text('Declaration and electronic signature'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              _text('Authorized person name', _declarant),
              _text('Authorized person CNIC', _declarantCnic),
              const Text('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete under applicable law. Electronic submission in this prototype is simulated only.'),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: _busy ? null : () => _save('Submitted'), icon: const Icon(Icons.send), label: const Text('Save as submitted (offline demo)')),
          OutlinedButton(onPressed: _busy ? null : () => _save('Draft'), child: const Text('Save draft')),
          const SizedBox(height: 24),
        ],
      )),
    );
  }
}
).hasMatch(_period.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tax period must use YYYY-MM format.')));
      return;
    }
    final values = _calculate();
    if (values[5]! < 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Input tax for the month cannot be negative; review lines 1–4.')));
      return;
    }
    setState(() => _busy = true);
    final result = <String, dynamic>{
      'form': 'BSTS-03',
      'period': _period.text.trim(),
      'status': status,
      'registry': {
        'name':_name.text.trim(),'registration':_registration.text.trim(),
        'taxOffice':_taxOffice.text.trim(),'returnType':_returnType,
        'submissionDate':_submissionDate.text.trim(),'taxpayerType':_taxpayerType,
        'residency':_residency,'country':_country.text.trim(),
        'principalService':_cpcService['description'] ?? '',
        'serviceCategory':_cpcService['category'] ?? '',
        'serviceSubcategory':_cpcService['subcategory'] ?? '',
        'serviceCode':_cpcService['code'] ?? '',
        'cpcVersion':_cpcService['cpcVersion'] ?? 'UN CPC Version 1.1','placeOfBusiness':_place.text.trim(),
        'officeAddress':_officeAddress.text.trim(),'cnic':_cnic.text.trim(),
        'dateOfBirth':_dob.text.trim(),'incorporation':_incorporation.text.trim(),
      },
      'lines': {for (final e in values.entries) '${e.key}':e.value},
      'refundBankAccount':_bankAccount.text.trim(),
      'declaration': {'authorizedPerson':_declarant.text.trim(),'cnic':_declarantCnic.text.trim(),'date':_submissionDate.text.trim()},
      'annexures':_annexureRows,
    };
    if (mounted) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final values = _calculate();
    return Scaffold(
      appBar: AppBar(title: const Text('BRA • BSTS-03 Return')),
      body: Form(key: _formKey, child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(color: Theme.of(context).colorScheme.secondaryContainer, child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Official BRA BSTS-03 structure reproduced for offline data entry. This prototype is not connected to BRA and cannot submit an official return.'),
          )),
          ExpansionTile(
            initiallyExpanded: true, title: const Text('Registered person / Registry'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              _text('BNTN / NTN / FTN', _registration),
              _text('Name of registered person', _name),
              DropdownButtonFormField<String>(value: _returnType, decoration: const InputDecoration(labelText: 'Return type'), items: const [DropdownMenuItem(value:'Normal',child:Text('Normal')),DropdownMenuItem(value:'Amended',child:Text('Amended'))], onChanged:(v)=>setState(()=>_returnType=v??'Normal')),
              _text('Tax period (YYYY-MM)', _period),
              _text('Tax office', _taxOffice),
              _text('Submission date', _submissionDate),
              DropdownButtonFormField<String>(value: _taxpayerType, decoration: const InputDecoration(labelText: 'Taxpayer type'), items: const [DropdownMenuItem(value:'Individual',child:Text('Individual')),DropdownMenuItem(value:'AOP',child:Text('AOP')),DropdownMenuItem(value:'Company',child:Text('Company'))], onChanged:(v)=>setState(()=>_taxpayerType=v??'Individual')),
              DropdownButtonFormField<String>(value: _residency, decoration: const InputDecoration(labelText: 'Status'), items: const [DropdownMenuItem(value:'Resident',child:Text('Resident')),DropdownMenuItem(value:'Non-Resident',child:Text('Non-Resident'))], onChanged:(v)=>setState(()=>_residency=v??'Resident')),
              _text('Country (non-resident)', _country),
              _text('CNIC / Passport number', _cnic),
              _text('Date of birth (resident individual)', _dob),
              _text('Registration / incorporation number', _incorporation),
              CpcServicePicker(
                initialValue: _cpcService,
                onChanged: (selection) => setState(() => _cpcService = selection),
              ),
              _text('Place of business', _place),
              _text('Office address', _officeAddress),
            ],
          ),
          ExpansionTile(
            initiallyExpanded: true, title: const Text('Main return • Sales Tax Credit'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              for (final n in [1,2,3,4]) _amountField(n),
              _computedLine(5, values),
              for (final n in [6,7]) _amountField(n),
              _computedLine(8, values),
            ],
          ),
          ExpansionTile(
            title: const Text('Main return • Sales Tax Debit and payable/refundable'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              for (final n in [9,10]) _amountField(n),
              _computedLine(11, values),
              _amountField(12),
              _computedLine(13, values),
              _amountField(14), _amountField(15), _amountField(16),
              _computedLine(17, values),
              _amountField(18),
              _computedLine(19, values), _computedLine(20, values), _computedLine(21, values),
              _computedLine(22, values),
              for (final n in [23,24,25]) _amountField(n),
              _computedLine(26, values),
              for (final n in [27,28]) _amountField(n),
              _computedLine(29, values),
              _text('30 • Bank account for refund (if applicable)', _bankAccount),
            ],
          ),
          for (final entry in _annexures.entries)
            ExpansionTile(
              title: Text(entry.value),
              subtitle: Text('${_annexureRows[entry.key]!.length} entries recorded'),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              children: [
                const Text('Enter invoice / GD particulars. The official BRA form uses annexure-specific columns; this prototype retains the common transaction details for local demonstration.'),
                for (final row in _annexureRows[entry.key]!)
                  Card(child: ListTile(
                    title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!),
                    subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • Value ${row['value']} • Tax ${row['tax']}'),
                    trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed:()=>setState(()=>_annexureRows[entry.key]!.remove(row))),
                  )),
                OutlinedButton.icon(onPressed:()=>_addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: const Text('Add annexure entry')),
              ],
            ),
          ExpansionTile(
            title: const Text('Declaration and electronic signature'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              _text('Authorized person name', _declarant),
              _text('Authorized person CNIC', _declarantCnic),
              const Text('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete under applicable law. Electronic submission in this prototype is simulated only.'),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: _busy ? null : () => _save('Submitted'), icon: const Icon(Icons.send), label: const Text('Save as submitted (offline demo)')),
          OutlinedButton(onPressed: _busy ? null : () => _save('Draft'), child: const Text('Save draft')),
          const SizedBox(height: 24),
        ],
      )),
    );
  }
}
).hasMatch(_period.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tax period must use YYYY-MM format.')));
      return;
    }
    final values = _calculate();
    if (values[5]! < 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Input tax for the month cannot be negative; review lines 1–4.')));
      return;
    }
    setState(() => _busy = true);
    final result = <String, dynamic>{
      'form': 'BSTS-03',
      'period': _period.text.trim(),
      'status': status,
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
    if (mounted) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final values = _calculate();
    return Scaffold(
      appBar: AppBar(title: const Text('BRA • BSTS-03 Return')),
      body: Form(key: _formKey, child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(color: Theme.of(context).colorScheme.secondaryContainer, child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Official BRA BSTS-03 structure reproduced for offline data entry. This prototype is not connected to BRA and cannot submit an official return.'),
          )),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Easy mode • guided return'),
                  subtitle: const Text('Continue with the ordinary return questions and answers. Tax templates are optional shortcuts.'),
                  value: _easyMode,
                  onChanged: (value) => setState(() {
                    _easyMode = value;
                    _eligibilityConfirmed = false;
                  }),
                ),
                if (_easyMode) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Use a predefined BRA tax template (optional)'),
                    subtitle: const Text('Leave this off to complete the ordinary Easy Mode return without a preset.'),
                    value: _useTaxTemplate,
                    onChanged: (value) => setState(() {
                      _useTaxTemplate = value;
                      _eligibilityConfirmed = false;
                    }),
                  ),
                  if (_useTaxTemplate) ...[
                  DropdownButtonFormField<String>(
                    value: _selectedTaxTemplateId ?? '',
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Predefined BRA tax template'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Select service / taxpayer template')),
                      for (final template in braTaxTemplates)
                        DropdownMenuItem(value: template.id, child: Text(template.title)),
                    ],
                    onChanged: (value) => setState(() {
                      _selectedTaxTemplateId = value == null || value.isEmpty ? null : value;
                      _eligibilityConfirmed = false;
                      final gross = double.tryParse(_grossServiceReceipts.text.trim()) ?? 0;
                      _amounts[9]!.text = gross.toStringAsFixed(2);
                    }),
                  ),
                  if (_selectedTaxTemplate case final template?) ...[
                    const SizedBox(height: 10),
                    Text('BRA tariff heading: ${template.tariffHeading}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(template.formulaLabel),
                    Text(template.conditions),
                    Text('Legal basis: ${template.legalBasis}', style: const TextStyle(fontSize: 12)),
                    if (template.formula == BraTaxFormula.fixedPerUnit || template.formula == BraTaxFormula.fixedPerUnitOrPercentage)
                      TextFormField(
                        controller: _templateUnits,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: 'Number of ${template.unitLabel}s'),
                        onChanged: (_) => setState(() {}),
                        validator: (value) {
                          final count = double.tryParse(value ?? '');
                          return count == null || count < 0 ? 'Enter a valid non-negative quantity' : null;
                        },
                      ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _grossServiceReceipts,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Gross service receipts for this month', prefixText: 'Rs. '),
                      onChanged: (value) {
                        _amounts[9]!.text = value;
                        setState(() {});
                      },
                      validator: (value) {
                        final amount = double.tryParse(value ?? '');
                        return amount == null || amount < 0 ? 'Enter a valid non-negative amount' : null;
                      },
                    ),
                    if (template.requiresConfirmation)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _eligibilityConfirmed,
                        onChanged: (value) => setState(() => _eligibilityConfirmed = value ?? false),
                        title: const Text('I confirm that my service meets the special legal conditions above'),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                    Card(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      child: ListTile(
                        title: const Text('Calculated output tax • Line 11'),
                        subtitle: Text(template.formulaLabel),
                        trailing: Text('Rs. ${_templateTax.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const Text('This is a suggested calculation. Verify your tariff classification, eligibility and current BRA notifications before filing.', style: TextStyle(fontSize: 12)),
                  ],
                  ],
                ],
              ]),
            ),
          ),
          ExpansionTile(
            initiallyExpanded: true, title: const Text('Registered person / Registry'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              _text('BNTN / NTN / FTN', _registration),
              _text('Name of registered person', _name),
              DropdownButtonFormField<String>(value: _returnType, decoration: const InputDecoration(labelText: 'Return type'), items: const [DropdownMenuItem(value:'Normal',child:Text('Normal')),DropdownMenuItem(value:'Amended',child:Text('Amended'))], onChanged:(v)=>setState(()=>_returnType=v??'Normal')),
              _text('Tax period (YYYY-MM)', _period),
              _text('Tax office', _taxOffice),
              _text('Submission date', _submissionDate),
              DropdownButtonFormField<String>(value: _taxpayerType, decoration: const InputDecoration(labelText: 'Taxpayer type'), items: const [DropdownMenuItem(value:'Individual',child:Text('Individual')),DropdownMenuItem(value:'AOP',child:Text('AOP')),DropdownMenuItem(value:'Company',child:Text('Company'))], onChanged:(v)=>setState(()=>_taxpayerType=v??'Individual')),
              DropdownButtonFormField<String>(value: _residency, decoration: const InputDecoration(labelText: 'Status'), items: const [DropdownMenuItem(value:'Resident',child:Text('Resident')),DropdownMenuItem(value:'Non-Resident',child:Text('Non-Resident'))], onChanged:(v)=>setState(()=>_residency=v??'Resident')),
              _text('Country (non-resident)', _country),
              _text('CNIC / Passport number', _cnic),
              _text('Date of birth (resident individual)', _dob),
              _text('Registration / incorporation number', _incorporation),
              CpcServicePicker(
                initialValue: _cpcService,
                onChanged: (selection) => setState(() => _cpcService = selection),
              ),
              _text('Place of business', _place),
              _text('Office address', _officeAddress),
            ],
          ),
          ExpansionTile(
            initiallyExpanded: true, title: const Text('Main return • Sales Tax Credit'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              for (final n in [1,2,3,4]) _amountField(n),
              _computedLine(5, values),
              for (final n in [6,7]) _amountField(n),
              _computedLine(8, values),
            ],
          ),
          ExpansionTile(
            title: const Text('Main return • Sales Tax Debit and payable/refundable'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              if (!_easyMode || _selectedTaxTemplate == null) _amountField(9),
              _amountField(10),
              _computedLine(11, values),
              _amountField(12),
              _computedLine(13, values),
              _amountField(14), _amountField(15), _amountField(16),
              _computedLine(17, values),
              _amountField(18),
              _computedLine(19, values), _computedLine(20, values), _computedLine(21, values),
              _computedLine(22, values),
              for (final n in [23,24,25]) _amountField(n),
              _computedLine(26, values),
              for (final n in [27,28]) _amountField(n),
              _computedLine(29, values),
              _text('30 • Bank account for refund (if applicable)', _bankAccount),
            ],
          ),
          for (final entry in _annexures.entries)
            ExpansionTile(
              title: Text(entry.value),
              subtitle: Text('${_annexureRows[entry.key]!.length} entries recorded'),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              children: [
                const Text('Enter invoice / GD particulars. The official BRA form uses annexure-specific columns; this prototype retains the common transaction details for local demonstration.'),
                for (final row in _annexureRows[entry.key]!)
                  Card(child: ListTile(
                    title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!),
                    subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • Value ${row['value']} • Tax ${row['tax']}'),
                    trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed:()=>setState(()=>_annexureRows[entry.key]!.remove(row))),
                  )),
                OutlinedButton.icon(onPressed:()=>_addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: const Text('Add annexure entry')),
              ],
            ),
          ExpansionTile(
            title: const Text('Declaration and electronic signature'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              _text('Authorized person name', _declarant),
              _text('Authorized person CNIC', _declarantCnic),
              const Text('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete under applicable law. Electronic submission in this prototype is simulated only.'),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: _busy ? null : () => _save('Submitted'), icon: const Icon(Icons.send), label: const Text('Save as submitted (offline demo)')),
          OutlinedButton(onPressed: _busy ? null : () => _save('Draft'), child: const Text('Save draft')),
          const SizedBox(height: 24),
        ],
      )),
    );
  }
}
).hasMatch(_period.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tax period must use YYYY-MM format.')));
      return;
    }
    final values = _calculate();
    if (values[5]! < 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Input tax for the month cannot be negative; review lines 1–4.')));
      return;
    }
    setState(() => _busy = true);
    final result = <String, dynamic>{
      'form': 'BSTS-03',
      'period': _period.text.trim(),
      'status': status,
      'registry': {
        'name':_name.text.trim(),'registration':_registration.text.trim(),
        'taxOffice':_taxOffice.text.trim(),'returnType':_returnType,
        'submissionDate':_submissionDate.text.trim(),'taxpayerType':_taxpayerType,
        'residency':_residency,'country':_country.text.trim(),
        'principalService':_cpcService['description'] ?? '',
        'serviceCategory':_cpcService['category'] ?? '',
        'serviceSubcategory':_cpcService['subcategory'] ?? '',
        'serviceCode':_cpcService['code'] ?? '',
        'cpcVersion':_cpcService['cpcVersion'] ?? 'UN CPC Version 1.1','placeOfBusiness':_place.text.trim(),
        'officeAddress':_officeAddress.text.trim(),'cnic':_cnic.text.trim(),
        'dateOfBirth':_dob.text.trim(),'incorporation':_incorporation.text.trim(),
      },
      'lines': {for (final e in values.entries) '${e.key}':e.value},
      'refundBankAccount':_bankAccount.text.trim(),
      'declaration': {'authorizedPerson':_declarant.text.trim(),'cnic':_declarantCnic.text.trim(),'date':_submissionDate.text.trim()},
      'annexures':_annexureRows,
    };
    if (mounted) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final values = _calculate();
    return Scaffold(
      appBar: AppBar(title: const Text('BRA • BSTS-03 Return')),
      body: Form(key: _formKey, child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(color: Theme.of(context).colorScheme.secondaryContainer, child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Official BRA BSTS-03 structure reproduced for offline data entry. This prototype is not connected to BRA and cannot submit an official return.'),
          )),
          ExpansionTile(
            initiallyExpanded: true, title: const Text('Registered person / Registry'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              _text('BNTN / NTN / FTN', _registration),
              _text('Name of registered person', _name),
              DropdownButtonFormField<String>(value: _returnType, decoration: const InputDecoration(labelText: 'Return type'), items: const [DropdownMenuItem(value:'Normal',child:Text('Normal')),DropdownMenuItem(value:'Amended',child:Text('Amended'))], onChanged:(v)=>setState(()=>_returnType=v??'Normal')),
              _text('Tax period (YYYY-MM)', _period),
              _text('Tax office', _taxOffice),
              _text('Submission date', _submissionDate),
              DropdownButtonFormField<String>(value: _taxpayerType, decoration: const InputDecoration(labelText: 'Taxpayer type'), items: const [DropdownMenuItem(value:'Individual',child:Text('Individual')),DropdownMenuItem(value:'AOP',child:Text('AOP')),DropdownMenuItem(value:'Company',child:Text('Company'))], onChanged:(v)=>setState(()=>_taxpayerType=v??'Individual')),
              DropdownButtonFormField<String>(value: _residency, decoration: const InputDecoration(labelText: 'Status'), items: const [DropdownMenuItem(value:'Resident',child:Text('Resident')),DropdownMenuItem(value:'Non-Resident',child:Text('Non-Resident'))], onChanged:(v)=>setState(()=>_residency=v??'Resident')),
              _text('Country (non-resident)', _country),
              _text('CNIC / Passport number', _cnic),
              _text('Date of birth (resident individual)', _dob),
              _text('Registration / incorporation number', _incorporation),
              CpcServicePicker(
                initialValue: _cpcService,
                onChanged: (selection) => setState(() => _cpcService = selection),
              ),
              _text('Place of business', _place),
              _text('Office address', _officeAddress),
            ],
          ),
          ExpansionTile(
            initiallyExpanded: true, title: const Text('Main return • Sales Tax Credit'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              for (final n in [1,2,3,4]) _amountField(n),
              _computedLine(5, values),
              for (final n in [6,7]) _amountField(n),
              _computedLine(8, values),
            ],
          ),
          ExpansionTile(
            title: const Text('Main return • Sales Tax Debit and payable/refundable'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              for (final n in [9,10]) _amountField(n),
              _computedLine(11, values),
              _amountField(12),
              _computedLine(13, values),
              _amountField(14), _amountField(15), _amountField(16),
              _computedLine(17, values),
              _amountField(18),
              _computedLine(19, values), _computedLine(20, values), _computedLine(21, values),
              _computedLine(22, values),
              for (final n in [23,24,25]) _amountField(n),
              _computedLine(26, values),
              for (final n in [27,28]) _amountField(n),
              _computedLine(29, values),
              _text('30 • Bank account for refund (if applicable)', _bankAccount),
            ],
          ),
          for (final entry in _annexures.entries)
            ExpansionTile(
              title: Text(entry.value),
              subtitle: Text('${_annexureRows[entry.key]!.length} entries recorded'),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              children: [
                const Text('Enter invoice / GD particulars. The official BRA form uses annexure-specific columns; this prototype retains the common transaction details for local demonstration.'),
                for (final row in _annexureRows[entry.key]!)
                  Card(child: ListTile(
                    title: Text(row['party']!.isEmpty ? 'Unnamed transaction' : row['party']!),
                    subtitle: Text('${row['documentNumber']} • ${row['documentDate']} • Value ${row['value']} • Tax ${row['tax']}'),
                    trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed:()=>setState(()=>_annexureRows[entry.key]!.remove(row))),
                  )),
                OutlinedButton.icon(onPressed:()=>_addAnnexureRow(entry.key), icon: const Icon(Icons.add), label: const Text('Add annexure entry')),
              ],
            ),
          ExpansionTile(
            title: const Text('Declaration and electronic signature'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              _text('Authorized person name', _declarant),
              _text('Authorized person CNIC', _declarantCnic),
              const Text('I declare that, to the best of my knowledge and belief, the information in this return is correct and complete under applicable law. Electronic submission in this prototype is simulated only.'),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: _busy ? null : () => _save('Submitted'), icon: const Icon(Icons.send), label: const Text('Save as submitted (offline demo)')),
          OutlinedButton(onPressed: _busy ? null : () => _save('Draft'), child: const Text('Save draft')),
          const SizedBox(height: 24),
        ],
      )),
    );
  }
}
