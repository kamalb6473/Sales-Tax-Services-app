import 'dart:convert';
import 'package:flutter/material.dart';
import '../app_strings.dart';
import '../services/tax_database.dart';

class ParticularUpdateScreen extends StatefulWidget {
  const ParticularUpdateScreen({super.key, required this.user});
  final Map<String, dynamic> user;

  @override
  State<ParticularUpdateScreen> createState() => _ParticularUpdateScreenState();
}

class _ParticularUpdateScreenState extends State<ParticularUpdateScreen> {
  final _reason = TextEditingController();
  final Map<String, TextEditingController> _requested = {
    'registeredName': TextEditingController(),
    'tradeName': TextEditingController(),
    'registrationNumber': TextEditingController(),
    'phone': TextEditingController(),
    'address': TextEditingController(),
    'principalService': TextEditingController(),
    'serviceCode': TextEditingController(),
    'bankAccount': TextEditingController(),
    'bankTitle': TextEditingController(),
    'bankName': TextEditingController(),
  };
  List<Map<String, dynamic>> _applications = [];
  bool _loading = true;
  bool _saving = false;

  static const _labels = <String, String>{
    'registeredName': 'Registered person name',
    'tradeName': 'Business / trade name',
    'registrationNumber': 'NTN / CNIC / incorporation number',
    'phone': 'Contact phone',
    'address': 'Registered business address',
    'principalService': 'Principal taxable service',
    'serviceCode': 'CPC service code',
    'bankAccount': 'Bank account number',
    'bankTitle': 'Bank account title',
    'bankName': 'Bank name',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await TaxDatabase.instance.particularUpdateApplications(widget.user['id'] as int);
    if (mounted) setState(() { _applications = rows; _loading = false; });
  }

  @override
  void dispose() {
    _reason.dispose();
    for (final controller in _requested.values) { controller.dispose(); }
    super.dispose();
  }

  String _current(String key) {
    Map<String, dynamic> registration = {};
    try { registration = jsonDecode(widget.user['registration_data'] as String? ?? '{}') as Map<String, dynamic>; } catch (_) {}
    final address = registration['address'];
    switch (key) {
      case 'registeredName': return registration['registeredName']?.toString() ?? widget.user['name']?.toString() ?? '—';
      case 'tradeName': return registration['tradeName']?.toString() ?? widget.user['business_name']?.toString() ?? '—';
      case 'registrationNumber': return widget.user['ntn']?.toString() ?? '—';
      case 'phone': return (registration['contact']?['phone'] ?? widget.user['phone'] ?? '—').toString();
      case 'address':
        if (address is Map) { if (address['line'] != null) return address['line'].toString(); return [address['officeNo'], address['street'], address['block'], address['area'], address['city'], address['district'], address['province']].where((v) => v != null && v.toString().trim().isNotEmpty).join(', '); }
        return widget.user['address']?.toString() ?? '—';
      case 'principalService': return registration['principalService']?.toString() ?? '—';
      case 'serviceCode': return registration['serviceCode']?.toString() ?? '—';
      case 'bankAccount': return ((registration['bankAccounts'] as List?)?.isNotEmpty == true) ? ((registration['bankAccounts'] as List).first['account']?.toString() ?? '—') : '—';
      case 'bankTitle': return ((registration['bankAccounts'] as List?)?.isNotEmpty == true) ? ((registration['bankAccounts'] as List).first['title']?.toString() ?? '—') : '—';
      case 'bankName': return ((registration['bankAccounts'] as List?)?.isNotEmpty == true) ? ((registration['bankAccounts'] as List).first['bank']?.toString() ?? '—') : '—';
      default: return '—';
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    final changes = <String, String>{
      for (final entry in _requested.entries)
        if (entry.value.text.trim().isNotEmpty && entry.value.text.trim() != _current(entry.key))
          _labels[entry.key]!: entry.value.text.trim(),
    };
    if (changes.isEmpty || _reason.text.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter at least one changed particular and a reason of at least 10 characters.'))));
      return;
    }
    setState(() => _saving = true);
    try {
      await TaxDatabase.instance.submitParticularUpdate(
        taxpayerId: widget.user['id'] as int,
        requestedParticulars: changes,
        reason: _reason.text,
      );
      for (final controller in _requested.values) { controller.clear(); }
      _reason.clear();
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Particular Update Form submitted. Your registered details remain unchanged until staff review and approval.'))));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Could not submit update request:') + ' $error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String key) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_labels[key]!, style: const TextStyle(fontWeight: FontWeight.w700)),
      SizedBox(height: 4),
      Text('${AppStrings.t('Current:')} ${_current(key)}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
      SizedBox(height: 6),
      TextFormField(controller: _requested[key], decoration: InputDecoration(labelText: '${AppStrings.t('Requested new value for')} ${AppStrings.t(_labels[key] ?? '')}')),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppStrings.t('Particular Update Form'))),
    body: _loading ? Center(child: CircularProgressIndicator()) : ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(Icons.verified_user_outlined), SizedBox(width: 8), Expanded(child: Text(AppStrings.t('Registered particulars are read-only'), style: TextStyle(fontWeight: FontWeight.w800)))]),
          SizedBox(height: 8),
          Text(AppStrings.t('Your return and profile use the particulars held in the taxpayer register. You cannot change them directly. Submit this form with the corrected information and supporting reason. The register is updated only after an authorised staff decision.')),
          SizedBox(height: 8),
          Text('${AppStrings.t('Taxpayer reference:')} ${widget.user['ntn'] ?? '—'}'),
        ]))),
        SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(AppStrings.t('Requested changes'), style: Theme.of(context).textTheme.titleLarge),
          SizedBox(height: 12),
          for (final key in _requested.keys) _field(key),
          TextField(controller: _reason, maxLines: 4, decoration: InputDecoration(labelText: AppStrings.t('Reason for amendment'), hintText: AppStrings.t('Explain why the registered particular needs correction or change.'))),
          SizedBox(height: 14),
          FilledButton.icon(onPressed: _saving ? null : _submit, icon: const Icon(Icons.send), label: Text(AppStrings.t(_saving ? 'Submitting…' : 'Submit Particular Update Form'))),
        ]))),
        SizedBox(height: 18),
        Text(AppStrings.t('Previous applications'), style: Theme.of(context).textTheme.titleLarge),
        if (_applications.isEmpty) Padding(padding: EdgeInsets.all(12), child: Text(AppStrings.t('No particular update applications submitted.'))),
        for (final item in _applications)
          Card(child: ExpansionTile(
            title: Text(item['application_number'].toString()),
            subtitle: Text('${AppStrings.t(item['status'].toString())} • ${item['created_at']}'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text('${AppStrings.t('Reason:')} ${item['reason']}'),
              SizedBox(height: 6),
              Text('${AppStrings.t('Requested particulars:')} ${item['requested_particulars']}'),
              SizedBox(height: 6),
              Text(AppStrings.t('This local prototype stores the request for staff review; it does not submit it to BRA.')),
            ],
          )),
      ],
    ),
  );
}
