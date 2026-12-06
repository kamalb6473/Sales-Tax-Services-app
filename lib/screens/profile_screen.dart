import 'dart:convert';
import 'package:flutter/material.dart';
import '../app_strings.dart';
import '../services/tax_database.dart';
import 'particular_update_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.user, required this.onSignOut, required this.onChanged});
  final Map<String, dynamic> user;
  final VoidCallback onSignOut;
  final ValueChanged<Map<String, dynamic>> onChanged;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _record;
  bool _loading = true;

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    final record = await TaxDatabase.instance.taxpayerById(widget.user['id'] as int);
    if (!mounted) return;
    setState(() { _record = record; _loading = false; });
    if (record != null) widget.onChanged(record);
  }

  Map<String, dynamic> get _registration {
    try { return jsonDecode((_record ?? widget.user)['registration_data'] as String? ?? '{}') as Map<String, dynamic>; }
    catch (_) { return {}; }
  }

  Widget detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Text(label, style: const TextStyle(color: Colors.black54))),
      Expanded(child: Text(value.isEmpty ? '—' : value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
    ]),
  );

  String _address() {
    final value = _registration['address'];
    if (value is Map) { if (value['line'] != null) return value['line'].toString(); return [value['officeNo'], value['street'], value['block'], value['area'], value['city'], value['district'], value['province']]
      .where((v) => v != null && v.toString().trim().isNotEmpty).join(', '); }
    return (_record ?? widget.user)['address']?.toString() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final record = _record ?? widget.user;
    if (_loading) return const Center(child: CircularProgressIndicator());
    final banks = _registration['bankAccounts'] as List? ?? [];
    return RefreshIndicator(onRefresh: _refresh, child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(children: [
          const CircleAvatar(radius: 34, child: Icon(Icons.person, size: 36)),
          const SizedBox(height: 12),
          Text(record['name']?.toString() ?? '', style: Theme.of(context).textTheme.titleLarge),
          Text(record['email']?.toString() ?? ''),
          const Divider(height: 28),
          detail('NTN / Registration number', record['ntn']?.toString() ?? ''),
          detail('Registered business name', record['business_name']?.toString() ?? ''),
          detail('Phone', record['phone']?.toString() ?? ''),
          detail('Registered address', _address()),
          detail('Taxpayer type', _registration['taxpayerType']?.toString() ?? ''),
          detail('Residency', _registration['residency']?.toString() ?? ''),
          detail('Principal service', _registration['principalService']?.toString() ?? ''),
          detail('CPC service code', _registration['serviceCode']?.toString() ?? ''),
          if (banks.isNotEmpty) detail('Bank account', banks.first['account']?.toString() ?? ''),
          detail('Taxpayer status', record['status']?.toString() ?? ''),
        ]))),
        const SizedBox(height: 10),
        Card(child: ListTile(
          leading: const Icon(Icons.lock_outline),
          title: const Text('Official particulars are read-only'),
          subtitle: const Text('You cannot edit registered name, NTN, business, address, contact or service particulars directly. Use the Particular Update Form to request a correction.'),
        )),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => ParticularUpdateScreen(user: record)));
            await _refresh();
          },
          icon: const Icon(Icons.assignment_outlined),
          label: const Text('Particular Update Form'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: widget.onSignOut, icon: const Icon(Icons.logout), label: const Text('Sign out')),
        const SizedBox(height: 8),
        const Text('This app currently reads the taxpayer record from its device-local register. It is not connected to BRA/eBRA, so these particulars are not live authority records until an authorised BRA integration is configured.',
          style: TextStyle(fontSize: 12, color: Colors.black54)),
      ],
    ));
  }
}
