import 'package:flutter/material.dart';
import '../app_strings.dart';
import '../services/tax_database.dart';
import '../services/tax_documents.dart';

class ChallansScreen extends StatefulWidget {
  const ChallansScreen({super.key, required this.user});
  final Map<String, dynamic> user;
  @override
  State<ChallansScreen> createState() => _ChallansScreenState();
}

class _ChallansScreenState extends State<ChallansScreen> {
  List<Map<String, dynamic>> challans = [];
  List<Map<String, dynamic>> payments = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final taxpayerId = widget.user['id'] as int;
    final currentChallans = await TaxDatabase.instance.rows('challans', taxpayerId);
    final history = await TaxDatabase.instance.rows('payments', taxpayerId);
    if (mounted) {
      setState(() {
        challans = currentChallans;
        payments = history;
        loading = false;
      });
    }
  }

  DateTime _paymentDueDate(String period) {
    final parts = period.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    return DateTime(month == 12 ? year + 1 : year, month == 12 ? 1 : month + 1, 15);
  }

  Future<void> generate() async {
    final returns = await TaxDatabase.instance.rows('returns', widget.user['id'] as int);
    final submitted = returns.where((item) => item['status'] == 'Submitted').toList();
    if (submitted.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.t('Submit a return before generating a challan.'))),
      );
      return;
    }

    final selected = submitted.first;
    final existing = await TaxDatabase.instance.challanForReturn(selected['id'] as int);
    if (existing != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${AppStrings.t('Challan')} ${existing['number']} ${AppStrings.t('already exists for this return.')}')),
      );
      return;
    }

    final amount = (selected['payable'] as num).toDouble();
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.t('No payment is due for this return.'))),
      );
      return;
    }

    final now = DateTime.now();
    await TaxDatabase.instance.saveChallan({
      'taxpayer_id': widget.user['id'],
      'return_id': selected['id'],
      'number': 'LOCAL-DRAFT-${now.millisecondsSinceEpoch}',
      'amount': amount,
      'due_date': _paymentDueDate(selected['period'] as String).toIso8601String(),
      'status': 'Unpaid',
      'created_at': now.toIso8601String(),
    });
    await load();
  }

  Future<void> pay(Map<String, dynamic> challan) async {
    if (challan['status'] != 'Unpaid') return;
    final method = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(AppStrings.t('Simulate payment')),
        children: [
          for (final option in ['Bank transfer (demo)', 'Mobile wallet (demo)', 'Cash counter (demo)'])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, option),
              child: Text(AppStrings.t(option)),
            ),
        ],
      ),
    );
    if (method == null) return;
    await TaxDatabase.instance.payChallan(challan, widget.user['id'] as int, method);
    await load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.t('Local demo payment recorded. This is not a BRA payment or CPR.'))),
      );
    }
  }

  Widget detailRow(String label, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [Text(label), Text(value, style: const TextStyle(fontWeight: FontWeight.w600))],
  );

  void showChallan(Map<String, dynamic> challan) {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            Text('${AppStrings.t('BSTS-04 local draft')} • ${challan['number']}', style: Theme.of(context).textTheme.titleLarge),
            Text(AppStrings.t('This is not a BRA-issued PSID and cannot be used to pay at a bank or payment gateway.'), style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
            detailRow('Amount', 'Rs. ${(challan['amount'] as num).toStringAsFixed(2)}'),
            detailRow('Status', challan['status']),
            detailRow('Due date', (challan['due_date'] as String).split('T').first),
            FilledButton.icon(
              onPressed: () => TaxDocuments.shareChallan(challan, widget.user),
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(AppStrings.t('Export PDF')),
            ),
            if (challan['status'] == 'Unpaid')
              FilledButton(
                onPressed: () => pay(challan),
                child: Text(AppStrings.t('Simulate payment')),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: generate,
        icon: const Icon(Icons.add),
        label: Text(AppStrings.t('Generate local draft')),
      ),
      body: loading
        ? Center(child: CircularProgressIndicator())
        : (challans.isEmpty && payments.isEmpty)
          ? Center(child: Padding(padding: EdgeInsets.all(24), child: Text(AppStrings.t('No challans or payments yet. Generate a local BSTS-04 draft for preview only. A valid PSID must be obtained from the official eBRA portal.'))))
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                ...challans.map((challan) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.receipt),
                    title: Text(challan['number']),
                    subtitle: Text('Rs. ${(challan['amount'] as num).toStringAsFixed(2)} • ${AppStrings.t(challan['status'].toString())}'),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) {
                        if (action == 'pdf') TaxDocuments.shareChallan(challan, widget.user);
                        if (action == 'pay') pay(challan);
                      },
                      itemBuilder: (_) => [
                        if (challan['status'] == 'Unpaid')
                          PopupMenuItem(value: 'pay', child: Text(AppStrings.t('Simulate payment'))),
                        PopupMenuItem(value: 'pdf', child: Text(AppStrings.t('Export challan PDF'))),
                      ],
                    ),
                    onTap: () => showChallan(challan),
                  ),
                )),
                if (payments.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(8, 20, 8, 8),
                    child: Text(AppStrings.t('Payment history'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                ...payments.map((payment) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.check_circle, color: Colors.green),
                    title: Text('Rs. ${(payment['amount'] as num).toStringAsFixed(2)}'),
                    subtitle: Text('${AppStrings.t(payment['method'].toString())} • ${payment['reference']}'),
                    trailing: Text(
                      (payment['paid_at'] as String).split('T').first,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                )),
              ],
            ),
    );
  }
}
