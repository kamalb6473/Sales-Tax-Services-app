import 'package:flutter/material.dart';
import '../services/tax_database.dart';
import 'returns_screen.dart';
import 'challans_screen.dart';
import 'notices_screen.dart';
import 'profile_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  Map<String, dynamic>? user;
  int tab = 0;

  void signedIn(Map<String, dynamic> value) => setState(() {
    user = value;
    tab = 0;
  });

  void signOut() => setState(() {
    user = null;
    tab = 0;
  });

  @override
  Widget build(BuildContext context) {
    final currentUser = user;
    if (currentUser == null) return AuthScreen(onSignedIn: signedIn);

    final pages = <Widget>[
      DashboardScreen(user: currentUser, onNavigate: (value) => setState(() => tab = value)),
      ReturnsScreen(user: currentUser),
      ChallansScreen(user: currentUser),
      NoticesScreen(user: currentUser),
      ProfileScreen(
        user: currentUser,
        onSignOut: signOut,
        onChanged: (changes) => setState(() => user = {...currentUser, ...changes}),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales Tax Services'),
        actions: [IconButton(onPressed: signOut, tooltip: 'Sign out', icon: const Icon(Icons.logout))],
      ),
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Returns'),
          NavigationDestination(icon: Icon(Icons.payments_outlined), label: 'Challans'),
          NavigationDestination(icon: Icon(Icons.notifications_outlined), label: 'Notices'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.onSignedIn});
  final ValueChanged<Map<String, dynamic>> onSignedIn;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final fields = <String, TextEditingController>{
    'name': TextEditingController(),
    'ntn': TextEditingController(),
    'phone': TextEditingController(),
    'business_name': TextEditingController(),
    'address': TextEditingController(),
  };
  bool registering = false;
  bool busy = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    for (final controller in fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (registering) {
        final values = <String, dynamic>{
          for (final entry in fields.entries) entry.key: entry.value.text.trim(),
          'email': email.text.trim(),
          'password': password.text,
        };
        if (values.values.any((value) => value.toString().trim().isEmpty)) {
          throw Exception('Please complete all registration fields.');
        }
        if (!email.text.contains('@')) throw Exception('Enter a valid email address.');
        if (password.text.length < 8) throw Exception('Password must contain at least 8 characters.');
        await TaxDatabase.instance.register(values);
      }
      final result = await TaxDatabase.instance.login(email.text, password.text);
      if (result == null) throw Exception('Invalid email or password.');
      if (mounted) widget.onSignedIn(result);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.account_balance, size: 64, color: Color(0xFF087E8B)),
                  const SizedBox(height: 12),
                  Text('Taxpayer Portal', textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('Public Taxpayer Services', textAlign: TextAlign.center),
                  const SizedBox(height: 28),
                  if (registering)
                    ...fields.entries.map((entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextField(
                        controller: entry.value,
                        decoration: InputDecoration(labelText: entry.key.replaceAll('_', ' ').toUpperCase()),
                      ),
                    )),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email address'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(busy ? 'Please wait...' : registering ? 'Create account' : 'Login'),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => setState(() => registering = !registering),
                    child: Text(registering ? 'Already registered? Login' : 'Create a taxpayer account'),
                  ),
                  const SizedBox(height: 8),
                  const Text('Demo: demo@taxpayer.pk  •  Demo@123', textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 12),
                  const Text('Offline demonstration only. No tax authority or payment network is connected.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.user, required this.onNavigate});
  final Map<String, dynamic> user;
  final ValueChanged<int> onNavigate;
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, Object?> totals = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final result = await TaxDatabase.instance.totals(widget.user['id'] as int);
    if (mounted) setState(() { totals = result; loading = false; });
  }

  Widget metric(String title, String value, IconData icon) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF087E8B)),
          const Spacer(),
          Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ],
      ),
    ),
  );

  Widget action(String title, String subtitle, IconData icon, int destination) => Card(
    child: ListTile(
      leading: Icon(icon, color: const Color(0xFF087E8B)),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => widget.onNavigate(destination),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final active = widget.user['status'] == 'Active';
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Assalam-o-Alaikum, ${widget.user['name']}',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('NTN: ${widget.user['ntn']}  •  ${widget.user['business_name']}'),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: active ? const Color(0xFFE1F4ED) : const Color(0xFFFCE8E8),
                    child: Icon(active ? Icons.verified : Icons.block, color: active ? Colors.green : Colors.red),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Taxpayer status', style: TextStyle(color: Colors.grey)),
                        Text(widget.user['status'], style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold,
                          color: active ? Colors.green : Colors.red,
                        )),
                        const Text('Local demo status • not authority verified',
                          style: TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (loading)
            const Center(child: CircularProgressIndicator())
          else
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              childAspectRatio: 1.45,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: [
                metric('Returns filed', '${totals['return_count']}', Icons.receipt_long),
                metric('Outstanding', 'Rs. ${(totals['outstanding'] as num? ?? 0).toStringAsFixed(0)}', Icons.account_balance_wallet),
                metric('Open notices', '${totals['notice_count']}', Icons.notifications_active),
                metric('Taxpayer ID', '${widget.user['ntn']}', Icons.badge),
              ],
            ),
          const SizedBox(height: 18),
          const Text('Taxpayer services', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          action('File a sales tax return', 'Prepare and submit a return', Icons.post_add, 1),
          action('View tax challans', 'Review dues and simulated payments', Icons.receipt, 2),
          action('Notices', 'View notices issued to your account', Icons.mark_email_unread, 3),
        ],
      ),
    );
  }
}
