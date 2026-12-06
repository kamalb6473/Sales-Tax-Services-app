import 'package:flutter/material.dart';
import '../services/tax_database.dart';
import '../services/tax_documents.dart';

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
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final result = await TaxDatabase.instance.rows('returns', widget.user['id'] as int);
    if (mounted) setState(() { items = result; loading = false; });
  }

  Widget detailRow(String label, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [Text(label), Text(value, style: const TextStyle(fontWeight: FontWeight.w600))],
  );

  void showDetails(Map<String, dynamic> item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            Text('Return ${item['period']}', style: Theme.of(context).textTheme.titleLarge),
            detailRow('Reference', 'RET-${item['id']}'),
            detailRow('Status', item['status']),
            detailRow('Taxable sales', 'Rs. ${(item['sales'] as num).toStringAsFixed(2)}'),
            detailRow('Eligible purchases', 'Rs. ${(item['purchases'] as num).toStringAsFixed(2)}'),
            detailRow('Output tax', 'Rs. ${(item['output_tax'] as num).toStringAsFixed(2)}'),
            detailRow('Input tax', 'Rs. ${(item['input_tax'] as num).toStringAsFixed(2)}'),
            detailRow('Net payable', 'Rs. ${(item['payable'] as num).toStringAsFixed(2)}'),
            if (item['status'] == 'Draft')
              FilledButton(
                onPressed: () async {
                  await TaxDatabase.instance.updateReturnStatus(item['id'] as int, 'Submitted');
                  if (mounted) {
                    Navigator.pop(sheetContext);
                    await load();
                  }
                },
                child: const Text('Submit this draft'),
              ),
            FilledButton.icon(
              onPressed: () => TaxDocuments.shareReturn(item, widget.user),
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Export PDF'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> create() async {
    final period = TextEditingController(
      text: '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}',
    );
    final sales = TextEditingController();
    final purchases = TextEditingController();
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Prepare sales tax return'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: period, decoration: const InputDecoration(labelText: 'Tax period (YYYY-MM)')),
              TextField(controller: sales, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Taxable sales (Rs.)')),
              TextField(controller: purchases, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Eligible purchases (Rs.)')),
              const SizedBox(height: 8),
              const Text('Demo calculation uses 18% sales tax. Verify applicable rates before any real filing.',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'Draft'), child: const Text('Save draft')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, 'Submitted'), child: const Text('Submit return')),
        ],
      ),
    );

    if (action == null) return;
    final salesValue = double.tryParse(sales.text);
    final purchasesValue = double.tryParse(purchases.text);
    final taxPeriod = period.text.trim();
    if (salesValue == null || purchasesValue == null ||
        salesValue < 0 || purchasesValue < 0 ||
        !RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$').hasMatch(taxPeriod)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid YYYY-MM period and non-negative amounts.')),
        );
      }
      return;
    }

    final taxpayerId = widget.user['id'] as int;
    if (await TaxDatabase.instance.returnPeriodExists(taxpayerId, taxPeriod)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A return already exists for this tax period.')),
        );
      }
      return;
    }

    const rate = 0.18;
    final outputTax = salesValue * rate;
    final inputTax = purchasesValue * rate;
    final payable = (outputTax - inputTax).clamp(0, double.infinity);
    await TaxDatabase.instance.saveReturn({
      'taxpayer_id': taxpayerId,
      'period': taxPeriod,
      'sales': salesValue,
      'purchases': purchasesValue,
      'output_tax': outputTax,
      'input_tax': inputTax,
      'payable': payable,
      'status': action,
      'created_at': DateTime.now().toIso8601String(),
    });
    await load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(action == 'Draft' ? 'Return saved as a local draft.' : 'Return saved locally as submitted.')),
      );
    }
    period.dispose();
    sales.dispose();
    purchases.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: create,
        icon: const Icon(Icons.add),
        label: const Text('New return'),
      ),
      body: loading
        ? const Center(child: CircularProgressIndicator())
        : items.isEmpty
          ? const Center(child: Text('No returns yet. Tap New return to begin.'))
          : ListView(
              padding: const EdgeInsets.all(12),
              children: items.map((item) => Card(
                child: ListTile(
                  leading: const Icon(Icons.receipt_long),
                  title: Text('Tax period ${item['period']}'),
                  subtitle: Text('Payable: Rs. ${(item['payable'] as num).toStringAsFixed(2)} • ${item['status']}'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) {
                      if (action == 'pdf') TaxDocuments.shareReturn(item, widget.user);
                      else showDetails(item);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'details', child: Text('View details')),
                      PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
                    ],
                  ),
                  onTap: () => showDetails(item),
                ),
              )).toList(),
            ),
    );
  }
}
