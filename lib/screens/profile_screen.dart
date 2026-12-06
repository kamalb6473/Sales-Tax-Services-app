import 'package:flutter/material.dart';
import '../services/tax_database.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.onSignOut,
    required this.onChanged,
  });
  final Map<String, dynamic> user;
  final VoidCallback onSignOut;
  final ValueChanged<Map<String, dynamic>> onChanged;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<void> edit() async {
    final business = TextEditingController(text: widget.user['business_name']);
    final phone = TextEditingController(text: widget.user['phone']);
    final address = TextEditingController(text: widget.user['address']);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit taxpayer profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: business, decoration: const InputDecoration(labelText: 'Business name')),
              const SizedBox(height: 10),
              TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
              const SizedBox(height: 10),
              TextField(controller: address, maxLines: 2, decoration: const InputDecoration(labelText: 'Address')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save changes')),
        ],
      ),
    );
    if (saved != true) {
      business.dispose();
      phone.dispose();
      address.dispose();
      return;
    }
    if (business.text.trim().isEmpty || phone.text.trim().isEmpty || address.text.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please complete all profile fields.')),
        );
      }
      business.dispose();
      phone.dispose();
      address.dispose();
      return;
    }

    final changes = <String, Object?>{
      'business_name': business.text.trim(),
      'phone': phone.text.trim(),
      'address': address.text.trim(),
    };
    await TaxDatabase.instance.updateProfile(widget.user['id'] as int, changes);
    widget.onChanged(changes);
    business.dispose();
    phone.dispose();
    address.dispose();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated on this device.')),
      );
    }
  }

  Future<void> toggleDemoStatus() async {
    final next = widget.user['status'] == 'Active' ? 'Blocked' : 'Active';
    await TaxDatabase.instance.updateTaxpayerStatus(widget.user['id'] as int, next);
    widget.onChanged({'status': next});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Demo taxpayer status changed to $next.')),
      );
    }
  }

  Widget detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: const TextStyle(color: Colors.grey))),
        Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final active = widget.user['status'] == 'Active';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                const CircleAvatar(radius: 34, child: Icon(Icons.person, size: 36)),
                const SizedBox(height: 12),
                Text(widget.user['name'], style: Theme.of(context).textTheme.titleLarge),
                Text(widget.user['email']),
                const Divider(height: 28),
                detail('NTN / Registration number', widget.user['ntn']),
                detail('Business', widget.user['business_name']),
                detail('Phone', widget.user['phone']),
                detail('Address', widget.user['address']),
                detail('Taxpayer status', widget.user['status']),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'This profile and its status are stored only on this device. They are not verified by a tax authority.',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: edit,
          icon: const Icon(Icons.edit),
          label: const Text('Edit business details'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: toggleDemoStatus,
          icon: Icon(active ? Icons.block : Icons.verified_user),
          label: Text('Set demo status: ${active ? 'Blocked' : 'Active'}'),
        ),
        const SizedBox(height: 6),
        const Text(
          'Status control is for testing only; a real tax authority would set this status.',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: widget.onSignOut,
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
        ),
      ],
    );
  }
}
