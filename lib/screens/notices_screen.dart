import 'package:flutter/material.dart';
import '../app_strings.dart';
import '../services/tax_database.dart';

class NoticesScreen extends StatefulWidget {
  const NoticesScreen({super.key, required this.user});
  final Map<String, dynamic> user;
  @override
  State<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends State<NoticesScreen> {
  List<Map<String, dynamic>> notices = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final result = await TaxDatabase.instance.rows('notices', widget.user['id'] as int);
    if (mounted) setState(() { notices = result; loading = false; });
  }

  Future<void> setStatus(int id, String status) async {
    await TaxDatabase.instance.updateNotice(id, status);
    await load();
  }

  void showNotice(Map<String, dynamic> notice) {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            Text(notice['title'], style: Theme.of(context).textTheme.titleLarge),
            Text(notice['body']),
            Text('${AppStrings.t('Issued:')} ${(notice['issued_at'] as String).split('T').first}'),
            Text('${AppStrings.t('Due:')} ${(notice['due_date'] as String).split('T').first}'),
            Text('${AppStrings.t('Status:')} ${AppStrings.t(notice['status'].toString())}'),
            OutlinedButton(
              onPressed: () async {
                await setStatus(notice['id'] as int, 'Read');
                if (mounted) Navigator.pop(sheetContext);
              },
              child: Text(AppStrings.t('Mark as read')),
            ),
            FilledButton(
              onPressed: () async {
                await setStatus(notice['id'] as int, 'Resolved');
                if (mounted) Navigator.pop(sheetContext);
              },
              child: Text(AppStrings.t('Mark resolved')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return Center(child: CircularProgressIndicator());
    if (notices.isEmpty) return Center(child: Text(AppStrings.t('No notices have been issued.')));
    return ListView(
      padding: const EdgeInsets.all(12),
      children: notices.map((notice) => Card(
        child: ListTile(
          leading: const Icon(Icons.notifications_active_outlined),
          title: Text(notice['title']),
          subtitle: Text(
            '${notice['body']}\nDue: ${(notice['due_date'] as String).split('T').first}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          isThreeLine: true,
          trailing: PopupMenuButton<String>(
            onSelected: (status) => setStatus(notice['id'] as int, status),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'Read', child: Text(AppStrings.t('Mark read'))),
              PopupMenuItem(value: 'Resolved', child: Text(AppStrings.t('Mark resolved'))),
            ],
          ),
          onTap: () => showNotice(notice),
        ),
      )).toList(),
    );
  }
}
