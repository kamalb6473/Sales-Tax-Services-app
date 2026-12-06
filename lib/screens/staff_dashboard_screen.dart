import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_saver/file_saver.dart';
import '../services/annual_return_export_service.dart';
import '../app_strings.dart';
import '../services/tax_database.dart';
import '../widgets/bra_brand.dart';
import '../widgets/cpc_service_picker.dart';

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key, required this.user, required this.onSignOut, required this.onToggleLanguage});
  final Map<String, dynamic> user;
  final VoidCallback onSignOut;
  final VoidCallback onToggleLanguage;
  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  int section = 0;
  bool loading = true;
  String query = '';
  int selectedYear = DateTime.now().year;
  List<Map<String, dynamic>> taxpayers = [];
  List<Map<String, dynamic>> returns = [];
  List<Map<String, dynamic>> payments = [];
  List<Map<String, dynamic>> notices = [];
  List<Map<String, dynamic>> users = [];
  List<Map<String, dynamic>> updateRequests = [];
  List<Map<String, dynamic>> cpcRates = [];
  List<Map<String, dynamic>> _cachedChallans = [];
  Map<String, int> counts = {};

  bool get isAdmin => widget.user['role'] == 'admin';
  static const labels = ['Overview', 'Return mega register', 'All returns', 'Issue notices', 'Payments', 'Search payments', 'Users', 'Taxpayers', 'Revenue monitoring', 'Particular Update Requests', 'CPC tax rates'];

  @override
  void initState() {
    super.initState();
    refresh();
    if (widget.user['must_change_password'] == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _requirePasswordChange();
      });
    }
  }

  Future<void> _requirePasswordChange() async {
    final controller = TextEditingController();
    final confirm = TextEditingController();
    final key = GlobalKey<FormState>();
    final changed = await showDialog<bool>(
      context: context, barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(AppStrings.t('Set a new staff password')),
          content: Form(key: key, child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(AppStrings.t('Change the temporary password before continuing. Use at least 10 characters.')),
            SizedBox(height: 12),
            TextFormField(controller: controller, obscureText: true, decoration: InputDecoration(labelText: AppStrings.t('New password')), validator: (v) => v == null || v.length < 10 ? 'Use at least 10 characters' : null),
            TextFormField(controller: confirm, obscureText: true, decoration: InputDecoration(labelText: AppStrings.t('Confirm password')), validator: (v) => v != controller.text ? 'Passwords do not match' : null),
          ])),
          actions: [FilledButton(onPressed: () async {
            if (!key.currentState!.validate()) return;
            await TaxDatabase.instance.updateStaffPassword(widget.user['id'] as int, controller.text);
            if (dialogContext.mounted) Navigator.pop(dialogContext, true);
          }, child: Text(AppStrings.t('Save password')))],
        ),
      ),
    );
    controller.dispose();
    confirm.dispose();
    if (changed != true && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _requirePasswordChange(); });
    }
  }

  Future<void> refresh() async {
    if (mounted) setState(() => loading = true);
    try {
      final db = await TaxDatabase.instance.database;
      final result = await Future.wait([
        db.query('taxpayers', orderBy: 'name COLLATE NOCASE'),
        db.query('returns', orderBy: 'period DESC, id DESC'),
        db.query('payments', orderBy: 'paid_at DESC'),
        db.query('notices', orderBy: 'issued_at DESC'),
        db.query('staff_users', orderBy: 'created_at DESC'),
        TaxDatabase.instance.staffCounts(),
      ]);
      final requests = await TaxDatabase.instance.allParticularUpdateApplications();
      final rates = await TaxDatabase.instance.allCpcTaxRates();
      final allChallans = await db.query('challans');
      if (!mounted) return;
      setState(() {
        taxpayers = (result[0] as List).cast<Map<String, dynamic>>();
        returns = (result[1] as List).cast<Map<String, dynamic>>();
        payments = (result[2] as List).cast<Map<String, dynamic>>();
        notices = (result[3] as List).cast<Map<String, dynamic>>();
        users = (result[4] as List).cast<Map<String, dynamic>>();
        counts = result[5] as Map<String, int>;
        updateRequests = requests;
        cpcRates = rates;
        _cachedChallans = allChallans;
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Could not load staff workspace:') + ' $error')));
    }
  }

  List<String> get periods => List.generate(12, (i) => '${selectedYear}-${(i + 1).toString().padLeft(2, '0')}');
  String money(Object? value) => 'Rs. ${((value as num?) ?? 0).toStringAsFixed(2)}';
  String taxpayerName(Object? id) {
    Map<String, dynamic>? row;
    for (final taxpayer in taxpayers) { if (taxpayer['id'] == id) { row = taxpayer; break; } }
    if (row == null) return 'Unknown taxpayer';
    return row['business_name']?.toString().isNotEmpty == true ? row['business_name'].toString() : row['name']?.toString() ?? 'Unknown taxpayer';
  }

  Color statusColor(String value) => switch (value) {
    'paid' => const Color(0xFF16834A),
    'nil_filed' => const Color(0xFFB7791F),
    'filed_unpaid' => const Color(0xFF2463A6),
    _ => const Color(0xFF9AA6A0),
  };
  IconData statusIcon(String value) => switch (value) {
    'paid' => Icons.payments_rounded,
    'nil_filed' => Icons.do_not_disturb_on_rounded,
    'filed_unpaid' => Icons.receipt_long_rounded,
    _ => Icons.remove_circle_outline_rounded,
  };
  String statusText(String value) => switch (value) {
    'paid' => 'Paid locally',
    'nil_filed' => 'Nil filed',
    'filed_unpaid' => 'Filed, unpaid',
    _ => 'Not filed',
  };

  Future<void> addStaff() async {
    final name = TextEditingController(), email = TextEditingController(), password = TextEditingController();
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(AppStrings.t('Create staff account')),
      content: Form(key: key, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: name, decoration: InputDecoration(labelText: AppStrings.t('Staff name')), validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
        TextFormField(controller: email, decoration: InputDecoration(labelText: AppStrings.t('Email')), validator: (v) => v == null || !v.contains('@') ? 'Enter valid email' : null),
        TextFormField(controller: password, obscureText: true, decoration: InputDecoration(labelText: AppStrings.t('Temporary password (8+ characters)')), validator: (v) => v == null || v.length < 8 ? 'Use at least 8 characters' : null),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(AppStrings.t('Cancel'))), FilledButton(onPressed: () { if (key.currentState!.validate()) Navigator.pop(ctx, true); }, child: Text(AppStrings.t('Create')))],
    ));
    if (ok == true) {
      try {
        await TaxDatabase.instance.createStaff(name: name.text, email: email.text, password: password.text);
        await refresh();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Staff account created locally.'))));
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Could not create staff:') + ' $error')));
      }
    }
    name.dispose(); email.dispose(); password.dispose();
  }

  Future<void> issueNotice() async {
    if (taxpayers.isEmpty) return;
    int? taxpayerId = taxpayers.first['id'] as int;
    final title = TextEditingController();
    final body = TextEditingController();
    DateTime due = DateTime.now().add(const Duration(days: 15));
    final key = GlobalKey<FormState>();
    final saved = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
      title: Text(AppStrings.t('Issue taxpayer notice')),
      content: SizedBox(width: 520, child: Form(key: key, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<int>(value: taxpayerId, isExpanded: true, decoration: InputDecoration(labelText: AppStrings.t('Taxpayer')), items: taxpayers.map((t) => DropdownMenuItem(value: t['id'] as int, child: Text('${t['business_name']} • ${t['ntn']}', overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => setDialog(() => taxpayerId = v)),
        TextFormField(controller: title, decoration: InputDecoration(labelText: AppStrings.t('Notice subject')), validator: (v) => v == null || v.trim().isEmpty ? 'Enter a subject' : null),
        TextFormField(controller: body, minLines: 3, maxLines: 6, decoration: InputDecoration(labelText: AppStrings.t('Notice details')), validator: (v) => v == null || v.trim().isEmpty ? 'Enter notice details' : null),
        ListTile(contentPadding: EdgeInsets.zero, title: Text(AppStrings.t('Response due date')), subtitle: Text(due.toIso8601String().split('T').first), trailing: const Icon(Icons.calendar_month), onTap: () async { final picked = await showDatePicker(context: ctx, initialDate: due, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 730))); if (picked != null) setDialog(() => due = picked); }),
        Text(AppStrings.t('This creates a notice in this device’s local database; it is not served through an official BRA channel.'), style: TextStyle(fontSize: 12, color: Colors.black54)),
      ])))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(AppStrings.t('Cancel'))), FilledButton(onPressed: () { if (key.currentState!.validate()) Navigator.pop(ctx, true); }, child: Text(AppStrings.t('Issue notice')))],
    )));
    if (saved == true && taxpayerId != null) {
      final db = await TaxDatabase.instance.database;
      await db.insert('notices', {'taxpayer_id': taxpayerId, 'title': title.text.trim(), 'body': body.text.trim(), 'issued_at': DateTime.now().toIso8601String(), 'due_date': due.toIso8601String(), 'status': 'Unread'});
      await refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Notice saved to the local taxpayer record.'))));
    }
    title.dispose(); body.dispose();
  }

  Widget metric(String label, String value, IconData icon, Color color) => Card(child: Padding(
    padding: const EdgeInsets.all(14), child: Row(children: [
      Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color)),
      SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)), Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54))])),
    ]),
  ));

  Widget _methodCount(String label, int value, IconData icon) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 18, color: const Color(0xFF315D7D)),
    SizedBox(width: 5),
    Text(AppStrings.t(label)),
    SizedBox(width: 4),
    Text(value.toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
  ]);

  Widget overview() => ListView(padding: const EdgeInsets.all(16), children: [
    const BraBrand(compact: true),
    SizedBox(height: 10),
    Text('${AppStrings.t('Welcome')}, ${widget.user['name']}', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
    Text(AppStrings.t(isAdmin ? 'Administrator workspace' : 'Staff workspace'), style: const TextStyle(color: Colors.black54)),
    SizedBox(height: 14),
    GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, childAspectRatio: 2.1, crossAxisSpacing: 8, mainAxisSpacing: 8, children: [
      metric('Registered taxpayers', '${counts['taxpayers'] ?? 0}', Icons.groups_outlined, const Color(0xFF315D7D)),
      metric('Returns filed', '${counts['filed'] ?? 0}', Icons.receipt_long_outlined, const Color(0xFF176B87)),
      metric('Nil returns', '${counts['nil'] ?? 0}', Icons.do_not_disturb_on_outlined, const Color(0xFFB7791F)),
      metric('Payments recorded', '${counts['paid'] ?? 0}', Icons.payments_outlined, const Color(0xFF16834A)),
    ]),
    SizedBox(height: 12),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(AppStrings.t('Return filing methods (submitted returns)'), style: const TextStyle(fontWeight: FontWeight.w800)),
      SizedBox(height: 8),
      Wrap(spacing: 14, runSpacing: 8, children: [
        _methodCount('Easy', counts['method_easy'] ?? 0, Icons.chat_bubble_outline),
        _methodCount('Manual', counts['method_manual'] ?? 0, Icons.edit_note),
        _methodCount('Template / 1 Click', counts['method_template'] ?? 0, Icons.flash_on_outlined),
      ]),
      SizedBox(height: 4),
      Text(AppStrings.t('All methods create the same BSTS-03 return record and have equal filing status. Method counts are for internal organization only.'), style: const TextStyle(fontSize: 12, color: Colors.black54)),
    ]))),
    SizedBox(height: 12),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(AppStrings.t('Quick actions'), style: TextStyle(fontWeight: FontWeight.w800)),
      SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: () => setState(() => section = 1), icon: const Icon(Icons.table_chart_outlined), label: Text(AppStrings.t('Mega register'))),
        OutlinedButton.icon(onPressed: () => setState(() => section = 2), icon: const Icon(Icons.receipt_long_outlined), label: Text(AppStrings.t('View returns'))),
        FilledButton.icon(onPressed: issueNotice, icon: const Icon(Icons.mark_email_unread_outlined), label: Text(AppStrings.t('Issue notice'))),
        OutlinedButton.icon(onPressed: () => setState(() => section = 4), icon: const Icon(Icons.payments_outlined), label: Text(AppStrings.t('Payments'))),
      ]),
    ]))),
    SizedBox(height: 12),
    Text(AppStrings.t('All figures are drawn from this device’s offline database. They are not live BRA or bank records.'), style: TextStyle(fontSize: 12, color: Colors.black54)),
  ]);

  Widget megaRegister() {
    final rows = taxpayers.where((t) {
      final q = query.toLowerCase();
      return q.isEmpty || ['name', 'business_name', 'ntn', 'email'].any((k) => (t[k]?.toString().toLowerCase() ?? '').contains(q));
    }).toList();
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: TaxDatabase.instance.staffRegister(periods),
      builder: (context, snapshot) {
        final register = snapshot.data ?? [];
        final visible = register.where((t) => rows.any((x) => x['id'] == t['id'])).toList();
        return ListView(padding: const EdgeInsets.all(14), children: [
          Text(AppStrings.t('Taxpayer filing mega register'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text(AppStrings.t('Select any year to review monthly filing status, including previous years.')),
          SizedBox(height: 10),
          Row(children: [
            Text(AppStrings.t('Tax year'), style: TextStyle(fontWeight: FontWeight.w700)),
            SizedBox(width: 12),
            DropdownButton<int>(value: selectedYear, items: [for (int y = DateTime.now().year; y >= 2018; y--) DropdownMenuItem(value: y, child: Text(y.toString()))], onChanged: (v) => setState(() => selectedYear = v ?? selectedYear)),
          ]),
          TextField(decoration: InputDecoration(prefixIcon: Icon(Icons.search), hintText: AppStrings.t('Search taxpayer, business, NTN or email')), onChanged: (v) => setState(() => query = v)),
          SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 6, children: [
            _legend('Not filed', 'not_filed'), _legend('Nil filed', 'nil_filed'), _legend('Filed, unpaid', 'filed_unpaid'), _legend('Paid locally', 'paid'),
          ]),
          SizedBox(height: 8),
          if (snapshot.connectionState == ConnectionState.waiting) const LinearProgressIndicator(),
          if (visible.isEmpty && snapshot.connectionState == ConnectionState.done) Padding(padding: EdgeInsets.all(20), child: Text(AppStrings.t('No taxpayers match this filter.'))),
          if (visible.isNotEmpty) Card(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
            headingRowHeight: 48, dataRowMinHeight: 54, dataRowMaxHeight: 62,
            columns: [DataColumn(label: Text(AppStrings.t('Taxpayer'))), for (int month = 1; month <= 12; month++) DataColumn(label: Text(AppStrings.t(['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][month-1])))],
            rows: [for (final t in visible) DataRow(cells: [
              DataCell(SizedBox(width: 180, child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((t['business_name']?.toString().isNotEmpty == true ? t['business_name'] : t['name']).toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${t['name']} • ${t['ntn']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Colors.black54)),
              ]))),
              for (final period in periods) DataCell(Tooltip(message: '$period • ${AppStrings.t(statusText((t['months'] as Map<String, String>)[period] ?? 'not_filed'))}', child: Icon(statusIcon((t['months'] as Map<String, String>)[period] ?? 'not_filed'), color: statusColor((t['months'] as Map<String, String>)[period] ?? 'not_filed'), size: 19))),
            ])],
          ))),
          SizedBox(height: 10),
          Text(AppStrings.t('“Paid locally” means a local payment record exists. It is not bank or BRA confirmation.'), style: TextStyle(fontSize: 11, color: Colors.black54)),
        ]);
      },
    );
  }

  Widget _legend(String label, String status) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(statusIcon(status), color: statusColor(status), size: 16), SizedBox(width: 4), Text(AppStrings.t(label), style: const TextStyle(fontSize: 11))]);

  void showReturnDetails(Map<String, dynamic> record) {
    Map<String, dynamic> data = {};
    try { data = jsonDecode(record['form_data'] as String? ?? '{}') as Map<String, dynamic>; } catch (_) {}
    final lines = Map<String, dynamic>.from(data['lines'] as Map? ?? {});
    final annexures = Map<String, dynamic>.from(data['annexures'] as Map? ?? {});
    showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text('BSTS-03 • ${record['period']}'),
      content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(taxpayerName(record['taxpayer_id']), style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('${AppStrings.t('Status:')} ${AppStrings.t(record['status'].toString())} • ${AppStrings.t('Filing mode:')} ${AppStrings.t((data['filingMode'] ?? 'Legacy').toString())}'),
          Divider(),
          for (final n in [5,8,11,13,17,22,26,29])
            Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
              Expanded(child: Text('${AppStrings.t('Line')} $n')),
              Text(money(lines['$n']), style: const TextStyle(fontWeight: FontWeight.w700)),
            ])),
          Divider(),
          Text('${AppStrings.t('Annexure A–E entries:')} ${(data['annexures'] as Map? ?? {}).values.fold<int>(0, (sum, rows) => sum + ((rows as List?)?.length ?? 0))}'),
          for (final code in ['A', 'B', 'C', 'D', 'E']) ...[
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Annexure $code'),
              subtitle: Text('${(annexures[code] as List? ?? []).length} ${AppStrings.t('entries')}'),
              children: [
                if ((annexures[code] as List? ?? []).isEmpty)
                  ListTile(title: Text(AppStrings.t('No entries recorded in this annexure.'))),
                for (final entry in (annexures[code] as List? ?? []).whereType<Map>())
                  Card(child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final field in entry.entries)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text('${field.key}: ${field.value is Map || field.value is List ? jsonEncode(field.value) : field.value}'),
                        ),
                    ]),
                  )),
              ],
            ),
          ],
        ],
      ))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(AppStrings.t('Close')))],
    ));
  }

  Widget returnsPage() {
    final filtered = returns.where((r) => (query.isEmpty || taxpayerName(r['taxpayer_id']).toLowerCase().contains(query.toLowerCase()) || r['period'].toString().contains(query) || r['status'].toString().toLowerCase().contains(query.toLowerCase()))).toList();
    return ListView(padding: const EdgeInsets.all(14), children: [
      Text(AppStrings.t('All returns'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      Text('${filtered.length} ${AppStrings.t('matching local return records')}'),
      TextField(decoration: InputDecoration(prefixIcon: Icon(Icons.search), hintText: AppStrings.t('Search taxpayer, tax period or status')), onChanged: (v) => setState(() => query = v)),
      SizedBox(height: 8),
      for (final r in filtered) Card(child: ListTile(
        leading: const Icon(Icons.receipt_long_outlined),
        title: Text('${taxpayerName(r['taxpayer_id'])} • ${r['period']}'),
        subtitle: Text('${AppStrings.t('Status:')} ${AppStrings.t(r['status'].toString())} • ${AppStrings.t('Payable:')} ${money(r['payable'])}'),
        trailing: Text('#${r['id']}'),
        onTap: () => showReturnDetails(r),
      )),
    ]);
  }

  Widget paymentsPage({bool searchOnly = false}) {
    final filtered = payments.where((p) {
      final text = '${taxpayerName(p['taxpayer_id'])} ${p['reference']} ${AppStrings.t(p['method'].toString())} ${p['amount']} ${p['paid_at']}';
      return !searchOnly || query.isEmpty || text.toLowerCase().contains(query.toLowerCase());
    }).toList();
    return ListView(padding: const EdgeInsets.all(14), children: [
      Text(AppStrings.t(searchOnly ? 'Search payments' : 'Payments register'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      Text('${filtered.length} ${AppStrings.t('local payment records')}'),
      TextField(decoration: InputDecoration(prefixIcon: Icon(Icons.search), hintText: AppStrings.t('Search taxpayer, payment reference, method, amount or date')), onChanged: (v) => setState(() => query = v)),
      SizedBox(height: 8),
      if (filtered.isEmpty) Padding(padding: EdgeInsets.all(20), child: Text(AppStrings.t('No matching payment records.'))),
      for (final p in filtered) Card(child: ListTile(
        leading: const Icon(Icons.payments_outlined, color: Color(0xFF16834A)),
        title: Text('${taxpayerName(p['taxpayer_id'])} • ${money(p['amount'])}'),
        subtitle: Text('${p['reference']} • ${AppStrings.t(p['method'].toString())} • ${p['paid_at']}'),
        trailing: Chip(label: Text(AppStrings.t('Local'))),
      )),
      Padding(padding: EdgeInsets.only(top: 8), child: Text(AppStrings.t('These records are locally simulated and do not confirm receipt by a bank or BRA.'), style: TextStyle(fontSize: 12, color: Colors.black54))),
    ]);
  }

  Widget noticesPage() => ListView(padding: const EdgeInsets.all(14), children: [
    Row(children: [Expanded(child: Text(AppStrings.t('Taxpayer notices'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))), FilledButton.icon(onPressed: issueNotice, icon: const Icon(Icons.add), label: Text(AppStrings.t('Issue notice')))]),
    Text(AppStrings.t('Notices created in this local prototype.')),
    for (final n in notices) Card(child: ListTile(
      leading: const Icon(Icons.mark_email_unread_outlined),
      title: Text(n['title'].toString()),
      subtitle: Text('${taxpayerName(n['taxpayer_id'])} • ${AppStrings.t('Due')} ${n['due_date']}\n${n['body']}'),
      isThreeLine: true,
      trailing: Text(AppStrings.t(n['status'].toString())),
    )),
  ]);

  String _annualMonthStatus(List<Map<String, dynamic>> monthRecords) {
    final submitted = monthRecords.where((r) => r['status'] == 'Submitted').toList();
    if (submitted.isNotEmpty) {
      bool isNil(Map<String, dynamic> r) {
        bool zero(Object? v) => ((v as num?)?.toDouble() ?? 0) == 0;
        if (!zero(r['sales']) || !zero(r['purchases']) || !zero(r['output_tax']) ||
            !zero(r['input_tax']) || !zero(r['payable'])) return false;
        try {
          final form = jsonDecode(r['form_data'] as String? ?? '{}') as Map;
          final annexures = form['annexures'];
          if (annexures is Map && annexures.values.any((v) => v is List && v.isNotEmpty)) return false;
        } catch (_) {}
        return true;
      }
      final nil = submitted.every(isNil);
      final paid = submitted.any((r) => _cachedChallans.any((c) =>
        c['return_id'] == r['id'] && (c['status'] == 'Paid' ||
          payments.any((p) => p['challan_id'] == c['id']))));
      return nil ? 'Nil return filed' : paid ? 'Filed and payment recorded' : 'Return filed';
    }
    return monthRecords.any((r) => r['status'] == 'Draft')
        ? 'Draft only - not filed' : 'Not filed - no return record';
  }

  Future<void> _exportTaxpayerYear(Map<String, dynamic> taxpayer, int year, {
    required bool excel, int startMonth = 1, int endMonth = 12,
  }) async {
    try {
      final records = returns.where((r) {
        final period = r['period'].toString();
        final month = int.tryParse(period.split('-').last) ?? 0;
        return r['taxpayer_id'] == taxpayer['id'] &&
          period.startsWith('$year-') && month >= startMonth && month <= endMonth;
      }).toList()..sort((a, b) => a['period'].toString().compareTo(b['period'].toString()));
      final bytes = excel
          ? await AnnualReturnExportService.buildExcel(taxpayer: taxpayer, year: year, records: records, startMonth: startMonth, endMonth: endMonth)
          : await AnnualReturnExportService.buildPdf(taxpayer: taxpayer, year: year, records: records, startMonth: startMonth, endMonth: endMonth);
      final ntn = (taxpayer['ntn'] ?? taxpayer['id']).toString().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final range = startMonth == 1 && endMonth == 12 ? 'Annual' : 'M${startMonth.toString().padLeft(2, '0')}-M${endMonth.toString().padLeft(2, '0')}';
      await FileSaver.instance.saveAs(
        name: 'BRA_ePortal_${ntn}_${year}_${range}_Returns',
        bytes: bytes,
        fileExtension: excel ? 'xlsx' : 'pdf',
        mimeType: excel ? MimeType.microsoftExcel : MimeType.pdf,
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.t('Return archive saved successfully.'))),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.t('Could not export returns:') + ' $error')),
      );
    }
  }

  void openTaxpayerProfile(Map<String, dynamic> taxpayer) {
    var year = selectedYear;
    var startMonth = 1;
    var endMonth = 12;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialog) {
        final yearRecords = returns.where((r) =>
          r['taxpayer_id'] == taxpayer['id'] &&
          r['period'].toString().startsWith('$year-')).toList()
          ..sort((a, b) => a['period'].toString().compareTo(b['period'].toString()));
        final monthRows = List.generate(12, (i) {
          final period = '$year-${(i + 1).toString().padLeft(2, '0')}';
          final matching = yearRecords.where((r) => r['period'] == period).toList();
          return {'period': period, 'records': matching, 'status': _annualMonthStatus(matching)};
        });
        final viewport = MediaQuery.sizeOf(dialogContext);
        return AlertDialog(
          title: Text(taxpayer['business_name']?.toString().isNotEmpty == true
              ? taxpayer['business_name'].toString() : taxpayer['name'].toString()),
          content: SizedBox(
            width: (viewport.width - 64).clamp(240.0, 720.0).toDouble(),
            height: (viewport.height - 240).clamp(200.0, 560.0).toDouble(),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('NTN: ${taxpayer['ntn']} • ${taxpayer['email']}'),
              Text('${taxpayer['phone']} • ${taxpayer['address']}'),
              Row(children: [
                Text(AppStrings.t('Tax year')),
                const SizedBox(width: 10),
                DropdownButton<int>(
                  value: year,
                  items: [for (int y = DateTime.now().year; y >= 2018; y--)
                    DropdownMenuItem(value: y, child: Text(y.toString()))],
                  onChanged: (value) => setDialog(() => year = value ?? year),
                ),
                const Spacer(),
                IconButton(
                  tooltip: AppStrings.t('Download PDF'),
                  onPressed: () => _exportTaxpayerYear(taxpayer, year, excel: false, startMonth: startMonth, endMonth: endMonth),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                ),
                IconButton(
                  tooltip: AppStrings.t('Download Excel'),
                  onPressed: () => _exportTaxpayerYear(taxpayer, year, excel: true, startMonth: startMonth, endMonth: endMonth),
                  icon: const Icon(Icons.table_view_outlined),
                ),
              ]),
              Row(children: [
                Expanded(child: DropdownButtonFormField<int>(
                  value: startMonth, decoration: InputDecoration(labelText: AppStrings.t('From month')),
                  items: [for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(AppStrings.t(['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][m-1])))],
                  onChanged: (v) => setDialog(() { startMonth = v ?? startMonth; if (startMonth > endMonth) endMonth = startMonth; }),
                )),
                const SizedBox(width: 10),
                Expanded(child: DropdownButtonFormField<int>(
                  value: endMonth, decoration: InputDecoration(labelText: AppStrings.t('To month')),
                  items: [for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(AppStrings.t(['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][m-1])))],
                  onChanged: (v) => setDialog(() { endMonth = v ?? endMonth; if (endMonth < startMonth) startMonth = endMonth; }),
                )),
              ]),
              Text(AppStrings.t('The annual archive includes all 12 months and Annexures A to E. Missing months, draft-only months and submitted nil returns are identified separately.'),
                style: Theme.of(context).textTheme.bodySmall),
              const Divider(),
              Expanded(child: ListView.builder(
                itemCount: monthRows.length,
                itemBuilder: (context, index) {
                  final row = monthRows[index];
                  final matching = row['records'] as List<Map<String, dynamic>>;
                  final status = row['status'] as String;
                  return Card(child: ExpansionTile(
                    leading: Icon(
                      status == 'Nil return filed' ? Icons.do_not_disturb_on_outlined :
                      status == 'Not filed - no return record' ? Icons.error_outline :
                      status == 'Draft only - not filed' ? Icons.edit_note : Icons.receipt_long_outlined,
                      color: status == 'Nil return filed' ? Colors.orange :
                        status == 'Not filed - no return record' ? Colors.red : Theme.of(context).colorScheme.primary,
                    ),
                    title: Text(row['period'] as String),
                    subtitle: Text(AppStrings.t(status)),
                    children: [
                      if (matching.isEmpty) ListTile(title: Text(AppStrings.t(status))),
                      for (final record in matching)
                        ListTile(
                          title: Text('Return #${record['id']} • ${AppStrings.t(record['status'].toString())}'),
                          subtitle: Text('Sales ${money(record['sales'])} • Payable ${money(record['payable'])}'),
                          trailing: const Icon(Icons.open_in_new),
                          onTap: () => showReturnDetails(record),
                        ),
                    ],
                  ));
                },
              )),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(AppStrings.t('Close'))),
            FilledButton.icon(onPressed: () => _exportTaxpayerYear(taxpayer, year, excel: false),
              icon: const Icon(Icons.download), label: Text(AppStrings.t('Download annual PDF'))),
            FilledButton.tonalIcon(onPressed: () => _exportTaxpayerYear(taxpayer, year, excel: true),
              icon: const Icon(Icons.table_view), label: Text(AppStrings.t('Download annual Excel'))),
          ],
        );
      }),
    );
  }

  Widget taxpayersPage() {
    final filtered = taxpayers.where((t) {
      final q = query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return ['ntn', 'name', 'business_name', 'email', 'phone']
          .any((key) => (t[key]?.toString().toLowerCase() ?? '').contains(q));
    }).toList();
    return ListView(padding: const EdgeInsets.all(14), children: [
      Text(AppStrings.t('All taxpayers'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      Text('${filtered.length} / ${taxpayers.length} ${AppStrings.t('taxpayer accounts')}'),
      TextField(
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: AppStrings.t('Search taxpayers by NTN, name, business, email or phone'),
          suffixIcon: query.isEmpty ? null : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => query = '')),
        ),
        onChanged: (value) => setState(() => query = value),
      ),
      const SizedBox(height: 8),
      if (filtered.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(AppStrings.t('No taxpayers match this search.'))),
      for (final t in filtered) Card(child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.business_outlined)),
        title: Text(t['business_name']?.toString().isNotEmpty == true ? t['business_name'].toString() : t['name'].toString()),
        subtitle: Text('NTN: ${t['ntn']} • ${t['name']}\n${t['email']} • ${t['phone']}\n${AppStrings.t('Status:')} ${AppStrings.t(t['status'].toString())}'),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openTaxpayerProfile(t),
      )),
    ]);
  }

  Widget usersPage() => ListView(padding: const EdgeInsets.all(14), children: [
    Row(children: [Expanded(child: Text(AppStrings.t('System users'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))), FilledButton.icon(onPressed: addStaff, icon: const Icon(Icons.person_add_alt_1), label: Text(AppStrings.t('Add staff')))]),
    for (final u in users) Card(child: ListTile(
      leading: Icon(u['role'] == 'admin' ? Icons.admin_panel_settings_outlined : Icons.badge_outlined),
      title: Text(u['name'].toString()),
      subtitle: Text('${u['email']} • ${AppStrings.t(u['role'].toString())} • ${AppStrings.t(u['active'] == 1 ? 'Active' : 'Disabled')}'),
      trailing: Text(AppStrings.t(u['must_change_password'] == 1 ? 'Password reset required' : 'Ready'), style: const TextStyle(fontSize: 10)),
    )),
  ]);

  Widget revenuePage() {
    final submitted = returns.where((r) => r['status'] == 'Submitted').toList();
    final byPeriod = <String, double>{};
    final taxpayerPeriods = <String, Map<String, double>>{};
    for (final r in submitted) {
      final period = r['period'].toString();
      if (!period.startsWith('$selectedYear-')) continue;
      byPeriod[period] = (byPeriod[period] ?? 0) + ((r['payable'] as num?)?.toDouble() ?? 0);
      final id = r['taxpayer_id'].toString();
      taxpayerPeriods.putIfAbsent(id, () => {})[period] = ((taxpayerPeriods[id]?[period] ?? 0) + ((r['payable'] as num?)?.toDouble() ?? 0));
    }
    final values = periods.map((p) => byPeriod[p] ?? 0).toList();
    final maxValue = values.fold<double>(0, (a, b) => a > b ? a : b);
    final dips = <Map<String, Object>>[];
    for (final entry in taxpayerPeriods.entries) {
      for (int i = 1; i < periods.length; i++) {
        if (!entry.value.containsKey(periods[i-1]) || !entry.value.containsKey(periods[i])) continue;
        final previous = entry.value[periods[i-1]] ?? 0;
        final current = entry.value[periods[i]] ?? 0;
        if (previous > 0 && current < previous) {
          dips.add({'taxpayer': taxpayerName(int.tryParse(entry.key)), 'period': periods[i], 'previous': previous, 'current': current, 'drop': (1 - current / previous) * 100});
        }
      }
    }
    return ListView(padding: const EdgeInsets.all(14), children: [
      Text(AppStrings.t('Revenue monitoring'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      Text(AppStrings.t('Month-on-month local return balance monitoring; this is not live government revenue data.')),
      Row(children: [Text(AppStrings.t('Year'), style: TextStyle(fontWeight: FontWeight.w700)), SizedBox(width: 12), DropdownButton<int>(value: selectedYear, items: [for (int y = DateTime.now().year; y >= 2018; y--) DropdownMenuItem(value: y, child: Text(y.toString()))], onChanged: (v) => setState(() => selectedYear = v ?? selectedYear))]),
      Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(AppStrings.t('Monthly tax payable reported in submitted returns'), style: TextStyle(fontWeight: FontWeight.w700)),
        SizedBox(height: 14),
        SizedBox(height: 190, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (int i = 0; i < 12; i++) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            Text(values[i] == 0 ? '—' : (values[i] / 1000).toStringAsFixed(0) + 'k', style: const TextStyle(fontSize: 8)),
            Container(height: maxValue == 0 ? 2.0 : (values[i] / maxValue * 130).clamp(2, 130).toDouble(), decoration: BoxDecoration(color: const Color(0xFF16834A), borderRadius: BorderRadius.circular(4))),
            SizedBox(height: 5),
            Text(['J','F','M','A','M','J','J','A','S','O','N','D'][i], style: const TextStyle(fontSize: 10)),
          ]))),
        ])),
      ]))),
      Text(AppStrings.t('Taxpayer month-on-month declines'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
      if (dips.isEmpty) Card(child: Padding(padding: EdgeInsets.all(14), child: Text(AppStrings.t('No month-on-month declines found across adjacent filed months in the selected year.')))),
      for (final dip in dips) Card(child: ListTile(
        leading: const Icon(Icons.trending_down, color: Color(0xFFB45309)),
        title: Text(dip['taxpayer'].toString()),
        subtitle: Text('${dip['period']} • ${AppStrings.t('Previous')} ${money(dip['previous'])} → ${AppStrings.t('Current')} ${money(dip['current'])}'),
        trailing: Text('-${(dip['drop'] as num).toStringAsFixed(1)}%', style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w800)),
      )),
      Padding(padding: EdgeInsets.only(top: 8), child: Text(AppStrings.t('A dip is a monitoring flag, not evidence of non-compliance. Zero, missing or draft returns are not treated as verified revenue.'), style: TextStyle(fontSize: 12, color: Colors.black54))),
    ]);
  }

  Widget particularUpdateRequestsPage() => ListView(
    padding: const EdgeInsets.all(14),
    children: [
      Text(AppStrings.t('Particular Update Requests'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      Text(AppStrings.t('Review taxpayer requests to amend the local taxpayer register. Approval updates this prototype’s local record only; it does not amend BRA/eBRA records.')),
      SizedBox(height: 10),
      if (updateRequests.isEmpty) Card(child: Padding(padding: EdgeInsets.all(16), child: Text(AppStrings.t('No update applications have been submitted.')))),
      for (final request in updateRequests) Card(child: ExpansionTile(
        leading: Icon(request['status'] == 'Pending' ? Icons.pending_actions : request['status'] == 'Approved' ? Icons.check_circle_outline : Icons.cancel_outlined),
        title: Text('${request['taxpayer_name']} • ${request['application_number']}'),
        subtitle: Text('${request['taxpayer_ntn']} • ${AppStrings.t(request['status'].toString())} • ${request['created_at']}'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text('${AppStrings.t('Reason:')} ${request['reason']}'),
          SizedBox(height: 8),
          Text('${AppStrings.t('Requested changes:')} ${request['requested_particulars']}'),
          if (request['status'] == 'Pending') ...[
            SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              OutlinedButton.icon(onPressed: () => _reviewParticularUpdate(request, 'Rejected'), icon: const Icon(Icons.close), label: Text(AppStrings.t('Reject'))),
              FilledButton.icon(onPressed: () => _reviewParticularUpdate(request, 'Approved'), icon: const Icon(Icons.check), label: Text(AppStrings.t('Approve'))),
            ]),
          ],
        ],
      )),
    ],
  );

  Future<void> _reviewParticularUpdate(Map<String, dynamic> request, String decision) async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('${AppStrings.t(decision)} ${AppStrings.t('particular update?')}'),
      content: Text(AppStrings.t(decision == 'Approved'
        ? 'This will update the taxpayer details in this app’s local register. It will not change any official BRA record.'
        : 'This will mark the local application as rejected.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(AppStrings.t('Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(AppStrings.t(decision))),
      ],
    ));
    if (confirmed != true) return;
    try {
      await TaxDatabase.instance.reviewParticularUpdate(request['id'] as int, decision);
      await refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${AppStrings.t('Particular update request')} ${AppStrings.t(decision)}.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Could not review request:') + ' $error')));
    }
  }

  Future<void> editCpcTaxRate({Map<String, dynamic>? existing}) async {
    final rate = TextEditingController(text: existing?['rate_percent']?.toString() ?? '15');
    Map<String, String> selected = {
      if (existing != null) 'code': existing['cpc_code'].toString(),
      if (existing != null) 'description': existing['description'].toString(),
      if (existing != null) 'cpcVersion': existing['cpc_version'].toString(),
    };
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(AppStrings.t(existing == null ? 'Configure CPC tax rate' : 'Edit CPC tax rate')),
      content: SizedBox(width: 520, child: SingleChildScrollView(child: Form(
        key: formKey,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(AppStrings.t('Choose the exact five-digit UN CPC service subclass. The configured rate is applied to returns on this device that use this CPC code.')),
          SizedBox(height: 12),
          CpcServicePicker(initialValue: existing == null ? null : {
            'code': existing['cpc_code'].toString(),
          }, onChanged: (value) => selected = value),
          SizedBox(height: 12),
          TextFormField(controller: rate, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: AppStrings.t('Administrator tax rate (%)'), border: OutlineInputBorder()),
            validator: (value) {
              final parsed = double.tryParse(value?.trim() ?? '');
              return parsed == null || !parsed.isFinite || parsed < 0 || parsed > 100 || parsed == 15
                ? AppStrings.t('Enter a rate below 15% or above 15%; exactly 15% is the default and must not be configured.') : null;
            }),
          SizedBox(height: 8),
          Text(AppStrings.t('Configure only a rate below 15% or above 15%. CPC codes without an administrator rate use the default 15%. Rates below 15% block input-tax claims and carry-forward.'),
            style: Theme.of(context).textTheme.bodySmall),
        ]),
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(AppStrings.t('Cancel'))),
        FilledButton(onPressed: () {
          if (formKey.currentState!.validate() && (selected['code'] ?? '').isNotEmpty) Navigator.pop(ctx, true);
        }, child: Text(AppStrings.t('Save CPC rate'))),
      ],
    ));
    if (saved == true) {
      try {
        await TaxDatabase.instance.saveCpcTaxRate(
          code: selected['code']!, version: selected['cpcVersion'] ?? 'UN CPC Version 1.1',
          description: selected['description'] ?? '', rate: double.parse(rate.text.trim()),
          adminId: widget.user['id'] as int?,
        );
        await refresh();
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Could not save CPC rate:') + ' $error')));
      }
    }
    rate.dispose();
  }

  Widget cpcTaxRatesPage() => ListView(padding: const EdgeInsets.all(14), children: [
    Row(children: [
      Expanded(child: Text(AppStrings.t('Administrator CPC tax rates'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
      FilledButton.icon(onPressed: () => editCpcTaxRate(), icon: const Icon(Icons.add), label: Text(AppStrings.t('Add CPC rate'))),
    ]),
    SizedBox(height: 8),
    Text(AppStrings.t('Tax rates are configured against CPC codes, not individual taxpayer accounts. When a return loads its registered CPC code, the app retrieves the matching configured rate from the local database on this device.')),
    Card(child: Padding(padding: const EdgeInsets.all(12), child: Text(AppStrings.t('A configured rate below 15% disables input-tax credit and carry-forward for that CPC code in Professional and Template filing. Easy Filing records purchases only.')))),
    if (cpcRates.isEmpty) Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(AppStrings.t('No CPC-specific rates configured yet. This device uses its standard default rate until an administrator adds a CPC override. Rates do not synchronize to other devices in this offline prototype.')))),
    for (final item in cpcRates) Card(child: ListTile(
      leading: Icon(Icons.category_outlined, color: ((item['rate_percent'] as num).toDouble() < 15) ? Colors.deepOrange : Colors.green),
      title: Text('${item['cpc_code']} • ${(item['rate_percent'] as num).toString()}%'),
      subtitle: Text('${item['description']}\n${item['cpc_version']} • ${AppStrings.t((item['rate_percent'] as num).toDouble() < 15 ? 'Input tax blocked' : 'Standard input-tax rules')}'),
      isThreeLine: true,
      trailing: PopupMenuButton<String>(onSelected: (action) async {
        if (action == 'edit') { await editCpcTaxRate(existing: item); }
        if (action == 'delete') {
          await TaxDatabase.instance.deleteCpcTaxRate(item['cpc_code'].toString());
          await refresh();
        }
      }, itemBuilder: (_) => [
        PopupMenuItem(value: 'edit', child: Text(AppStrings.t('Edit'))),
        PopupMenuItem(value: 'delete', child: Text(AppStrings.t('Delete'))),
      ]),
    )),
  ]);

  Widget currentPage() {
    switch (section) {
      case 0: return overview();
      case 1: return megaRegister();
      case 2: return returnsPage();
      case 3: return noticesPage();
      case 4: return paymentsPage();
      case 5: return paymentsPage(searchOnly: true);
      case 6: return isAdmin ? usersPage() : overview();
      case 7: return isAdmin ? taxpayersPage() : overview();
      case 8: return isAdmin ? revenuePage() : overview();
      case 9: return particularUpdateRequestsPage();
      case 10: return isAdmin ? cpcTaxRatesPage() : overview();
      default: return overview();
    }
  }

  List<int> get visibleSections => isAdmin ? List.generate(labels.length, (i) => i) : [0,1,2,3,4,5,9];
  IconData sectionIcon(int index) => switch (index) {
    0 => Icons.dashboard_outlined, 1 => Icons.table_chart_outlined, 2 => Icons.receipt_long_outlined,
    3 => Icons.notifications_active_outlined, 4 => Icons.payments_outlined, 5 => Icons.search,
    6 => Icons.manage_accounts_outlined, 7 => Icons.groups_outlined, 8 => Icons.query_stats_outlined, 9 => Icons.assignment_outlined, _ => Icons.percent_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.t(labels[section])),
        leading: Builder(builder: (context) => IconButton(icon: const Icon(Icons.menu), onPressed: () => Scaffold.of(context).openDrawer())),
        actions: [
          TextButton(onPressed: widget.onToggleLanguage, child: Text(AppStrings.isUrdu ? 'English' : 'اردو', style: const TextStyle(color: Colors.white))),
          IconButton(onPressed: refresh, tooltip: AppStrings.t('Refresh'), icon: const Icon(Icons.refresh)),
          IconButton(onPressed: widget.onSignOut, tooltip: AppStrings.t('Sign out'), icon: const Icon(Icons.logout)),
        ],
      ),
      drawer: Drawer(child: SafeArea(child: Column(children: [
        Container(width: double.infinity, padding: const EdgeInsets.fromLTRB(18, 18, 18, 16), color: const Color(0xFF0B2340), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const BraBrand(compact: true, onDark: true),
          SizedBox(height: 12),
          Text(widget.user['name'].toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          Text(AppStrings.t(isAdmin ? 'Administrator' : 'Staff account'), style: const TextStyle(color: Color(0xFFD1E1D9), fontSize: 12)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
          for (final index in visibleSections) ListTile(
            selected: section == index,
            selectedTileColor: const Color(0xFFE3EEE8),
            leading: Icon(sectionIcon(index), color: section == index ? const Color(0xFF087044) : null),
            title: Text(AppStrings.t(labels[index]), style: TextStyle(fontWeight: section == index ? FontWeight.w800 : FontWeight.w500)),
            onTap: () { setState(() { section = index; query = ''; }); Navigator.pop(context); },
          ),
        ])),
        Divider(height: 1),
        ListTile(leading: const Icon(Icons.logout), title: Text(AppStrings.t('Sign out')), onTap: widget.onSignOut),
      ]))),
      body: Column(children: [
        if (loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(child: currentPage()),
        Material(color: Color(0xFFFFF4D6), child: Padding(padding: EdgeInsets.all(8), child: Text(AppStrings.t('Independent offline prototype • Not connected to eBRA • Staff data is local to this device.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Color(0xFF604900))))),
      ]),
    );
  }
}
