import 'package:flutter/material.dart';
import '../services/tax_database.dart';
import '../services/tax_documents.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  Map<String,dynamic>? user;
  int tab = 0;
  bool loading = true;

  @override
  void initState() { super.initState(); loading = false; }

  void _signedIn(Map<String,dynamic> value) => setState(() { user=value; tab=0; });
  void _signOut() => setState(() { user=null; tab=0; });

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child:CircularProgressIndicator()));
    if (user == null) return AuthScreen(onSignedIn:_signedIn);
    final pages = [
      DashboardScreen(user:user!, onNavigate:(v)=>setState(()=>tab=v)),
      ReturnsScreen(user:user!),
      ChallansScreen(user:user!),
      NoticesScreen(user:user!),
      ProfileScreen(user:user!, onSignOut:_signOut, onChanged:(v)=>setState(()=>user={...user!,...v})),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Sales Tax Services'),
        actions:[IconButton(onPressed:_signOut, tooltip:'Sign out', icon:const Icon(Icons.logout))]),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(selectedIndex:tab,
        onDestinationSelected:(v)=>setState(()=>tab=v),
        destinations: const [
          NavigationDestination(icon:Icon(Icons.dashboard_outlined),selectedIcon:Icon(Icons.dashboard),label:'Home'),
          NavigationDestination(icon:Icon(Icons.receipt_long_outlined),label:'Returns'),
          NavigationDestination(icon:Icon(Icons.payments_outlined),label:'Challans'),
          NavigationDestination(icon:Icon(Icons.notifications_outlined),label:'Notices'),
          NavigationDestination(icon:Icon(Icons.person_outline),label:'Profile'),
        ]),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.onSignedIn});
  final ValueChanged<Map<String,dynamic>> onSignedIn;
  @override
  State<AuthScreen> createState()=>_AuthScreenState();
}
class _AuthScreenState extends State<AuthScreen> {
  final email=TextEditingController(), password=TextEditingController();
  bool register=false, busy=false;
  final fields = <String,TextEditingController>{
    'name':TextEditingController(),'ntn':TextEditingController(),
    'phone':TextEditingController(),'business_name':TextEditingController(),
    'address':TextEditingController(),
  };
  Future<void> submit() async {
    setState(()=>busy=true);
    try {
      if(register) {
        final data=<String,dynamic>{for(final e in fields.entries)e.key:e.value.text.trim(),
          'email':email.text.trim(),'password':password.text};
        if(data.values.any((v)=>v.toString().trim().isEmpty)) throw Exception('Please complete all fields.');
        if(!email.text.contains('@')) throw Exception('Enter a valid email address.');
        if(password.text.length<8) throw Exception('Password must contain at least 8 characters.');
        await TaxDatabase.instance.register(data);
      }
      final result=await TaxDatabase.instance.login(email.text,password.text);
      if(result==null) throw Exception('Invalid email or password.');
      widget.onSignedIn(result);
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));
    } finally { if(mounted)setState(()=>busy=false); }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    body:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),
      child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const Icon(Icons.account_balance, size:64, color:Color(0xFF087E8B)),
        const SizedBox(height:12), Text('Taxpayer Portal',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.bold)),
        const SizedBox(height:8), const Text('Public Taxpayer Services',textAlign:TextAlign.center),
        const SizedBox(height:28),
        if(register) ...fields.entries.map((e)=>Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:e.value,decoration:InputDecoration(labelText:e.key.replaceAll('_',' ').toUpperCase())))),
        TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Email address')),
        const SizedBox(height:12),TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Password')),
        const SizedBox(height:20),FilledButton(onPressed:busy?null:submit,child:Text(busy?'Please wait...':register?'Create account':'Login')),
        TextButton(onPressed:()=>setState(()=>register=!register),child:Text(register?'Already registered? Login':'Create a taxpayer account')),
        const SizedBox(height:8),const Text('Demo: demo@taxpayer.pk  •  Demo@123',textAlign:TextAlign.center,style:TextStyle(color:Colors.grey)),
        const SizedBox(height:12),const Text('Offline demonstration only. No tax authority or payment network is connected.',textAlign:TextAlign.center,style:TextStyle(fontSize:12,color:Colors.grey)),
      ]))))));
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key,required this.user,required this.onNavigate});
  final Map<String,dynamic> user; final ValueChanged<int> onNavigate;
  @override State<DashboardScreen> createState()=>_DashboardScreenState();
}
class _DashboardScreenState extends State<DashboardScreen>{
  Map<String,Object?> totals={}; bool loading=true;
  @override void initState(){super.initState();load();}
  Future<void> load()async{final t=await TaxDatabase.instance.totals(widget.user['id'] as int);if(mounted)setState(() { totals=t; loading=false; });}
  @override Widget build(BuildContext context){
    final u=widget.user;
    final active = u['status'] == 'Active';
    return RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(16),children:[
      Text('Assalam-o-Alaikum, ${u['name']}',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.bold)),
      const SizedBox(height:4),Text('NTN: ${u['ntn']}  •  ${u['business_name']}'),
      const SizedBox(height:18),
      Card(child:Padding(padding:const EdgeInsets.all(18),child:Row(children:[
        CircleAvatar(backgroundColor:active?const Color(0xFFE1F4ED):const Color(0xFFFCE8E8),child:Icon(active?Icons.verified:Icons.block,color:active?Colors.green:Colors.red)),
        const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Taxpayer status',style:TextStyle(color:Colors.grey)),
          Text(u['status'] as String,style:TextStyle(fontSize:20,fontWeight:FontWeight.bold,color:active?Colors.green:Colors.red)),
          const Text('Local demo status • not authority verified',style:TextStyle(fontSize:11,color:Colors.grey)),
        ]))
      ]))),
      const SizedBox(height:12),
      if(loading) const Center(child:CircularProgressIndicator()) else GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,childAspectRatio:1.45,mainAxisSpacing:10,crossAxisSpacing:10,children:[
        _metric('Returns filed','${totals['return_count']}',Icons.receipt_long),
        _metric('Outstanding','Rs. ${(totals['outstanding'] as num? ?? 0).toStringAsFixed(0)}',Icons.account_balance_wallet),
        _metric('Open notices','${totals['notice_count']}',Icons.notifications_active),
        _metric('Taxpayer ID','${u['ntn']}',Icons.badge),
      ]),
      const SizedBox(height:18),const Text('Taxpayer services',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      _action('File a sales tax return','Prepare and submit a return',Icons.post_add,()=>widget.onNavigate(1)),
      _action('View tax challans','Review dues and simulated payments',Icons.receipt,()=>widget.onNavigate(2)),
      _action('Notices','View notices issued to your account',Icons.mark_email_unread,()=>widget.onNavigate(3)),
    ]));
  }
  Widget _metric(String title,String value,IconData icon)=>Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:const Color(0xFF087E8B)),const Spacer(),Text(value,style:const TextStyle(fontSize:19,fontWeight:FontWeight.bold)),Text(title,style:const TextStyle(color:Colors.grey,fontSize:12))])));
  Widget _action(String title,String subtitle,IconData icon,VoidCallback tap)=>Card(child:ListTile(leading:Icon(icon,color:const Color(0xFF087E8B)),title:Text(title),subtitle:Text(subtitle),trailing:const Icon(Icons.chevron_right),onTap:tap));
}

class ReturnsScreen extends StatefulWidget{
 const ReturnsScreen({super.key,required this.user});final Map<String,dynamic> user;
 @override State<ReturnsScreen> createState()=>_ReturnsScreenState();
}
class _ReturnsScreenState extends State<ReturnsScreen>{
 List<Map<String,dynamic>> items=[];bool loading=true;
 @override void initState(){super.initState();load();}
 Future<void> load()async{final v=await TaxDatabase.instance.rows('returns',widget.user['id']);if(mounted)setState(() { items=v; loading=false; });}
 void _showReturnDetails(Map<String,dynamic> r){
  showModalBottomSheet(context:context,isScrollControlled:true,builder:(ctx)=>Padding(
   padding:const EdgeInsets.all(20),child:Wrap(spacing:10,runSpacing:8,children:[
    Text('Return ${r['period']}',style:Theme.of(context).textTheme.titleLarge),
    _detailRow('Reference','RET-${r['id']}'),
    _detailRow('Status',r['status']),
    _detailRow('Taxable sales','Rs. ${(r['sales'] as num).toStringAsFixed(2)}'),
    _detailRow('Eligible purchases','Rs. ${(r['purchases'] as num).toStringAsFixed(2)}'),
    _detailRow('Output tax','Rs. ${(r['output_tax'] as num).toStringAsFixed(2)}'),
    _detailRow('Input tax','Rs. ${(r['input_tax'] as num).toStringAsFixed(2)}'),
    _detailRow('Net payable','Rs. ${(r['payable'] as num).toStringAsFixed(2)}'),
    if(r['status']=='Draft')FilledButton(onPressed:()async{await TaxDatabase.instance.updateReturnStatus(r['id'] as int,'Submitted');if(mounted){Navigator.pop(ctx);await load();}},child:const Text('Submit this draft')),
    FilledButton.icon(onPressed:()=>TaxDocuments.shareReturn(r,widget.user),icon:const Icon(Icons.picture_as_pdf),label:const Text('Export PDF')),
   ]),
  ));
 }
 Widget _detailRow(String label,String value)=>Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(label),Text(value,style:const TextStyle(fontWeight:FontWeight.w600))]);

 Future<void> create()async{
  final period=TextEditingController(text:'${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2,'0')}');
  final sales=TextEditingController(),purchases=TextEditingController();
  final action=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Prepare sales tax return'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
   TextField(controller:period,decoration:const InputDecoration(labelText:'Tax period (YYYY-MM)')),
   TextField(controller:sales,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Taxable sales (Rs.)')),
   TextField(controller:purchases,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Eligible purchases (Rs.)')),
   const SizedBox(height:8),const Text('Demo calculation uses 18% sales tax. Verify applicable rates before any real filing.',style:TextStyle(fontSize:12,color:Colors.grey))
  ])),actions:[
    TextButton(onPressed:()=>Navigator.pop(ctx,null),child:const Text('Cancel')),
    TextButton(onPressed:()=>Navigator.pop(ctx,'Draft'),child:const Text('Save draft')),
    FilledButton(onPressed:()=>Navigator.pop(ctx,'Submitted'),child:const Text('Submit return')),
   ]));
   if(action==null)return;
   final s=double.tryParse(sales.text),p=double.tryParse(purchases.text);
   if(s==null||p==null||s<0||p<0||!RegExp(r'^\d{4}-(0[1-9]|1[0-2])\$').hasMatch(period.text.trim())){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter a valid period and non-negative amounts.')));return;}
   if(await TaxDatabase.instance.returnPeriodExists(widget.user['id'] as int,period.text.trim())){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('A return already exists for this tax period.')));return;}
   final output=s*.18,input=p*.18,payable=(output-input).clamp(0,double.infinity);
   await TaxDatabase.instance.saveReturn({'taxpayer_id':widget.user['id'],'period':period.text.trim(),'sales':s,'purchases':p,'output_tax':output,'input_tax':input,'payable':payable,'status':action,'created_at':DateTime.now().toIso8601String()});
   await load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(action=='Draft'?'Return saved as a local draft.':'Return saved locally as submitted.')));
  }
  

  @override
  Widget build(BuildContext context)=>Scaffold(
    backgroundColor:Colors.transparent,
    floatingActionButton:FloatingActionButton.extended(
      onPressed:create,icon:const Icon(Icons.add),label:const Text('New return')),
    body:loading
      ? const Center(child:CircularProgressIndicator())
      : items.isEmpty
        ? const Center(child:Text('No returns yet. Tap New return to begin.'))
        : ListView(padding:const EdgeInsets.all(12),children:items.map((r)=>Card(child:ListTile(
          leading:const Icon(Icons.receipt_long),
          title:Text('Tax period ${r['period']}'),
          subtitle:Text('Payable: Rs. ${(r['payable'] as num).toStringAsFixed(2)} • ${r['status']}'),
          trailing:PopupMenuButton<String>(
            onSelected:(action){if(action=='pdf')TaxDocuments.shareReturn(r,widget.user);else _showReturnDetails(r);},
            itemBuilder:(_)=>const [
              PopupMenuItem(value:'details',child:Text('View details')),
              PopupMenuItem(value:'pdf',child:Text('Export PDF')),
            ]),
          onTap:()=>_showReturnDetails(r),
        ))).toList()),
  );
}

class ChallansScreen extends StatefulWidget {
  const ChallansScreen({super.key, required this.user});
  final Map<String,dynamic> user;
  @override
  State<ChallansScreen> createState() => _ChallansScreenState();
}

class _ChallansScreenState extends State<ChallansScreen> {
  List<Map<String,dynamic>> items = [];
  List<Map<String,dynamic>> payments = [];
  bool loading = true;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    final id = widget.user['id'] as int;
    final challans = await TaxDatabase.instance.rows('challans', id);
    final history = await TaxDatabase.instance.rows('payments', id);
    if (mounted) setState(() { items = challans; payments = history; loading = false; });
  }

  Future<void> generate() async {
    final returns = await TaxDatabase.instance.rows('returns', widget.user['id'] as int);
    final submitted = returns.where((r) => r['status'] == 'Submitted').toList();
    if (submitted.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Submit a return before generating a challan.')));
      return;
    }
    final selected = submitted.first;
    final existing = await TaxDatabase.instance.challanForReturn(selected['id'] as int);
    if (existing != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Challan ${existing['number']} already exists for this return.')));
      return;
    }
    final amount = (selected['payable'] as num).toDouble();
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No payment is due for this return.')));
      return;
    }
    final now = DateTime.now();
    await TaxDatabase.instance.saveChallan({
      'taxpayer_id': widget.user['id'], 'return_id': selected['id'],
      'number': 'DEMO-${now.millisecondsSinceEpoch}', 'amount': amount,
      'due_date': now.add(const Duration(days: 15)).toIso8601String(),
      'status': 'Unpaid', 'created_at': now.toIso8601String(),
    });
    await load();
  }

  Future<void> pay(Map<String,dynamic> challan) async {
    if (challan['status'] != 'Unpaid') return;
    final method = await showDialog<String>(context: context, builder: (ctx) => SimpleDialog(
      title: const Text('Simulate payment'),
      children: [
        for (final option in ['Bank transfer (demo)', 'Mobile wallet (demo)', 'Cash counter (demo)'])
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, option), child: Text(option)),
      ],
    ));
    if (method == null) return;
    await TaxDatabase.instance.payChallan(challan, widget.user['id'] as int, method);
    await load();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Demo payment recorded locally. No money was transferred.')));
  }

  Widget _line(String label, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [Text(label), Text(value, style: const TextStyle(fontWeight: FontWeight.w600))],
  );

  void _showChallan(Map<String,dynamic> challan) {
    showModalBottomSheet(context: context, builder: (ctx) => Padding(
      padding: const EdgeInsets.all(20),
      child: Wrap(spacing: 12, runSpacing: 10, children: [
        Text('Challan ${challan['number']}', style: Theme.of(context).textTheme.titleLarge),
        _line('Amount', 'Rs. ${(challan['amount'] as num).toStringAsFixed(2)}'),
        _line('Status', challan['status']),
        _line('Due date', (challan['due_date'] as String).split('T').first),
        FilledButton.icon(onPressed: () => TaxDocuments.shareChallan(challan, widget.user),
          icon: const Icon(Icons.picture_as_pdf), label: const Text('Export PDF')),
        if (challan['status'] == 'Unpaid')
          FilledButton(onPressed: () => pay(challan), child: const Text('Simulate payment')),
      ]),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton.extended(
      onPressed: generate, icon: const Icon(Icons.add), label: const Text('Generate challan')),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : (items.isEmpty && payments.isEmpty)
        ? const Center(child: Text('No challans or payments yet.'))
        : ListView(padding: const EdgeInsets.all(12), children: [
          ...items.map((challan) => Card(child: ListTile(
            leading: const Icon(Icons.receipt), title: Text(challan['number']),
            subtitle: Text('Rs. ${(challan['amount'] as num).toStringAsFixed(2)} • ${challan['status']}'),
            trailing: PopupMenuButton<String>(
              onSelected: (action) {
                if (action == 'pdf') TaxDocuments.shareChallan(challan, widget.user);
                if (action == 'pay') pay(challan);
              },
              itemBuilder: (_) => [
                if (challan['status'] == 'Unpaid') const PopupMenuItem(value: 'pay', child: Text('Simulate payment')),
                const PopupMenuItem(value: 'pdf', child: Text('Export challan PDF')),
              ]),
            onTap: () => _showChallan(challan),
          ))),
          if (payments.isNotEmpty) const Padding(
            padding: EdgeInsets.fromLTRB(8, 20, 8, 8),
            child: Text('Payment history', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
          ...payments.map((payment) => Card(child: ListTile(
            leading: const Icon(Icons.check_circle, color: Colors.green),
            title: Text('Rs. ${(payment['amount'] as num).toStringAsFixed(2)}'),
            subtitle: Text('${payment['method']} • ${payment['reference']}'),
            trailing: Text((payment['paid_at'] as String).split('T').first, style: const TextStyle(fontSize: 11)),
          ))),
        ]),
  );
}

class NoticesScreen extends StatefulWidget{const NoticesScreen({super.key,required this.user});final Map<String,dynamic> user;@override State<NoticesScreen> createState()=>_NoticesScreenState();}
class _NoticesScreenState extends State<NoticesScreen>{
 List<Map<String,dynamic>> items=[];bool loading=true;
 @override void initState(){super.initState();load();}
 Future<void> load()async{final v=await TaxDatabase.instance.rows('notices',widget.user['id']);if(mounted)setState(() { items=v; loading=false; });}
 @override Widget build(BuildContext context)=>loading?const Center(child:CircularProgressIndicator()):items.isEmpty?const Center(child:Text('No notices have been issued.')):ListView(padding:const EdgeInsets.all(12),children:items.map((n)=>Card(child:ListTile(leading:const Icon(Icons.notifications_active_outlined),title:Text(n['title']),subtitle:Text('${n['body']}\nDue: ${(n['due_date'] as String).substring(0,10)}'),isThreeLine:true,trailing:PopupMenuButton<String>(onSelected:(s)async{await TaxDatabase.instance.updateNotice(n['id'],s);load();},itemBuilder:(_)=>const [PopupMenuItem(value:'Read',child:Text('Mark read')),PopupMenuItem(value:'Resolved',child:Text('Mark resolved'))])))).toList());
}

class ProfileScreen extends StatefulWidget{
 const ProfileScreen({super.key,required this.user,required this.onSignOut,required this.onChanged});
 final Map<String,dynamic> user;
 final VoidCallback onSignOut;
 final ValueChanged<Map<String,dynamic>> onChanged;
 @override State<ProfileScreen> createState()=>_ProfileScreenState();
}
class _ProfileScreenState extends State<ProfileScreen>{
 Future<void> edit()async{
  final business=TextEditingController(text:widget.user['business_name']);
  final phone=TextEditingController(text:widget.user['phone']);
  final address=TextEditingController(text:widget.user['address']);
  final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
   title:const Text('Edit taxpayer profile'),
   content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextField(controller:business,decoration:const InputDecoration(labelText:'Business name')),
    const SizedBox(height:10),TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone')),
    const SizedBox(height:10),TextField(controller:address,maxLines:2,decoration:const InputDecoration(labelText:'Address')),
   ])),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save changes'))],
  ));
  if(ok!=true)return;
  if(business.text.trim().isEmpty||phone.text.trim().isEmpty||address.text.trim().isEmpty){
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Please complete all profile fields.')));return;
  }
  final changes=<String,Object?>{'business_name':business.text.trim(),'phone':phone.text.trim(),'address':address.text.trim()};
  await TaxDatabase.instance.updateProfile(widget.user['id'] as int,changes);
  widget.onChanged(changes);
  if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profile updated on this device.')));
 }
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(16),children:[
  Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(children:[
   const CircleAvatar(radius:34,child:Icon(Icons.person,size:36)),
   const SizedBox(height:12),Text(widget.user['name'],style:Theme.of(context).textTheme.titleLarge),
   Text(widget.user['email']),const Divider(height:28),
   _detail('NTN / Registration number',widget.user['ntn']),
   _detail('Business',widget.user['business_name']),
   _detail('Phone',widget.user['phone']),
   _detail('Address',widget.user['address']),
   _detail('Taxpayer status',widget.user['status']),
  ]))),
  const SizedBox(height:12),
  const Text('This profile and its status are stored only on this device. They are not verified by a tax authority.',style:TextStyle(color:Colors.grey,fontSize:12)),
  const SizedBox(height:12),
  OutlinedButton.icon(onPressed:edit,icon:const Icon(Icons.edit),label:const Text('Edit business details')),
  const SizedBox(height:8),
  OutlinedButton.icon(
   onPressed:()async{
    final next=widget.user['status']=='Active'?'Blocked':'Active';
    await TaxDatabase.instance.updateTaxpayerStatus(widget.user['id'] as int,next);
    widget.onChanged({'status':next});
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Demo taxpayer status changed to $next.')));
   },
   icon:Icon(widget.user['status']=='Active'?Icons.block:Icons.verified_user),
   label:Text('Set demo status: ${widget.user['status']=='Active'?'Blocked':'Active'}'),
  ),
  const SizedBox(height:6),
  const Text('Status control is for testing only; a real tax authority would set this status.',style:TextStyle(fontSize:11,color:Colors.grey)),
  const SizedBox(height:8),OutlinedButton.icon(onPressed:widget.onSignOut,icon:const Icon(Icons.logout),label:const Text('Sign out')),
 ]);
 Widget _detail(String a,String b)=>Padding(padding:const EdgeInsets.symmetric(vertical:7),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Expanded(child:Text(a,style:const TextStyle(color:Colors.grey))),
  Expanded(child:Text(b,style:const TextStyle(fontWeight:FontWeight.w600))),
 ]));
}
).hasMatch(period.text.trim())){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter a valid period and non-negative amounts.')));return;}
   final output=s*.18,input=p*.18,payable=(output-input).clamp(0,double.infinity);
   await TaxDatabase.instance.saveReturn({'taxpayer_id':widget.user['id'],'period':period.text.trim(),'sales':s,'purchases':p,'output_tax':output,'input_tax':input,'payable':payable,'status':action,'created_at':DateTime.now().toIso8601String()});
   await load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(action=='Draft'?'Return saved as a local draft.':'Return saved locally as submitted.')));
  }
  

  @override
  Widget build(BuildContext context)=>Scaffold(
    backgroundColor:Colors.transparent,
    floatingActionButton:FloatingActionButton.extended(
      onPressed:create,icon:const Icon(Icons.add),label:const Text('New return')),
    body:loading
      ? const Center(child:CircularProgressIndicator())
      : items.isEmpty
        ? const Center(child:Text('No returns yet. Tap New return to begin.'))
        : ListView(padding:const EdgeInsets.all(12),children:items.map((r)=>Card(child:ListTile(
          leading:const Icon(Icons.receipt_long),
          title:Text('Tax period ${r['period']}'),
          subtitle:Text('Payable: Rs. ${(r['payable'] as num).toStringAsFixed(2)} • ${r['status']}'),
          trailing:PopupMenuButton<String>(
            onSelected:(action){if(action=='pdf')TaxDocuments.shareReturn(r,widget.user);else _showReturnDetails(r);},
            itemBuilder:(_)=>const [
              PopupMenuItem(value:'details',child:Text('View details')),
              PopupMenuItem(value:'pdf',child:Text('Export PDF')),
            ]),
          onTap:()=>_showReturnDetails(r),
        ))).toList()),
  );
}

class ChallansScreen extends StatefulWidget {
  const ChallansScreen({super.key, required this.user});
  final Map<String,dynamic> user;
  @override
  State<ChallansScreen> createState() => _ChallansScreenState();
}

class _ChallansScreenState extends State<ChallansScreen> {
  List<Map<String,dynamic>> items = [];
  List<Map<String,dynamic>> payments = [];
  bool loading = true;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    final id = widget.user['id'] as int;
    final challans = await TaxDatabase.instance.rows('challans', id);
    final history = await TaxDatabase.instance.rows('payments', id);
    if (mounted) setState(() { items = challans; payments = history; loading = false; });
  }

  Future<void> generate() async {
    final returns = await TaxDatabase.instance.rows('returns', widget.user['id'] as int);
    final submitted = returns.where((r) => r['status'] == 'Submitted').toList();
    if (submitted.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Submit a return before generating a challan.')));
      return;
    }
    final selected = submitted.first;
    final existing = await TaxDatabase.instance.challanForReturn(selected['id'] as int);
    if (existing != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Challan ${existing['number']} already exists for this return.')));
      return;
    }
    final amount = (selected['payable'] as num).toDouble();
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No payment is due for this return.')));
      return;
    }
    final now = DateTime.now();
    await TaxDatabase.instance.saveChallan({
      'taxpayer_id': widget.user['id'], 'return_id': selected['id'],
      'number': 'DEMO-${now.millisecondsSinceEpoch}', 'amount': amount,
      'due_date': now.add(const Duration(days: 15)).toIso8601String(),
      'status': 'Unpaid', 'created_at': now.toIso8601String(),
    });
    await load();
  }

  Future<void> pay(Map<String,dynamic> challan) async {
    if (challan['status'] != 'Unpaid') return;
    final method = await showDialog<String>(context: context, builder: (ctx) => SimpleDialog(
      title: const Text('Simulate payment'),
      children: [
        for (final option in ['Bank transfer (demo)', 'Mobile wallet (demo)', 'Cash counter (demo)'])
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, option), child: Text(option)),
      ],
    ));
    if (method == null) return;
    await TaxDatabase.instance.payChallan(challan, widget.user['id'] as int, method);
    await load();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Demo payment recorded locally. No money was transferred.')));
  }

  Widget _line(String label, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [Text(label), Text(value, style: const TextStyle(fontWeight: FontWeight.w600))],
  );

  void _showChallan(Map<String,dynamic> challan) {
    showModalBottomSheet(context: context, builder: (ctx) => Padding(
      padding: const EdgeInsets.all(20),
      child: Wrap(spacing: 12, runSpacing: 10, children: [
        Text('Challan ${challan['number']}', style: Theme.of(context).textTheme.titleLarge),
        _line('Amount', 'Rs. ${(challan['amount'] as num).toStringAsFixed(2)}'),
        _line('Status', challan['status']),
        _line('Due date', (challan['due_date'] as String).split('T').first),
        FilledButton.icon(onPressed: () => TaxDocuments.shareChallan(challan, widget.user),
          icon: const Icon(Icons.picture_as_pdf), label: const Text('Export PDF')),
        if (challan['status'] == 'Unpaid')
          FilledButton(onPressed: () => pay(challan), child: const Text('Simulate payment')),
      ]),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton.extended(
      onPressed: generate, icon: const Icon(Icons.add), label: const Text('Generate challan')),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : (items.isEmpty && payments.isEmpty)
        ? const Center(child: Text('No challans or payments yet.'))
        : ListView(padding: const EdgeInsets.all(12), children: [
          ...items.map((challan) => Card(child: ListTile(
            leading: const Icon(Icons.receipt), title: Text(challan['number']),
            subtitle: Text('Rs. ${(challan['amount'] as num).toStringAsFixed(2)} • ${challan['status']}'),
            trailing: PopupMenuButton<String>(
              onSelected: (action) {
                if (action == 'pdf') TaxDocuments.shareChallan(challan, widget.user);
                if (action == 'pay') pay(challan);
              },
              itemBuilder: (_) => [
                if (challan['status'] == 'Unpaid') const PopupMenuItem(value: 'pay', child: Text('Simulate payment')),
                const PopupMenuItem(value: 'pdf', child: Text('Export challan PDF')),
              ]),
            onTap: () => _showChallan(challan),
          ))),
          if (payments.isNotEmpty) const Padding(
            padding: EdgeInsets.fromLTRB(8, 20, 8, 8),
            child: Text('Payment history', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
          ...payments.map((payment) => Card(child: ListTile(
            leading: const Icon(Icons.check_circle, color: Colors.green),
            title: Text('Rs. ${(payment['amount'] as num).toStringAsFixed(2)}'),
            subtitle: Text('${payment['method']} • ${payment['reference']}'),
            trailing: Text((payment['paid_at'] as String).split('T').first, style: const TextStyle(fontSize: 11)),
          ))),
        ]),
  );
}

class NoticesScreen extends StatefulWidget{const NoticesScreen({super.key,required this.user});final Map<String,dynamic> user;@override State<NoticesScreen> createState()=>_NoticesScreenState();}
class _NoticesScreenState extends State<NoticesScreen>{
 List<Map<String,dynamic>> items=[];bool loading=true;
 @override void initState(){super.initState();load();}
 Future<void> load()async{final v=await TaxDatabase.instance.rows('notices',widget.user['id']);if(mounted)setState(() { items=v; loading=false; });}
 @override Widget build(BuildContext context)=>loading?const Center(child:CircularProgressIndicator()):items.isEmpty?const Center(child:Text('No notices have been issued.')):ListView(padding:const EdgeInsets.all(12),children:items.map((n)=>Card(child:ListTile(leading:const Icon(Icons.notifications_active_outlined),title:Text(n['title']),subtitle:Text('${n['body']}\nDue: ${(n['due_date'] as String).substring(0,10)}'),isThreeLine:true,trailing:PopupMenuButton<String>(onSelected:(s)async{await TaxDatabase.instance.updateNotice(n['id'],s);load();},itemBuilder:(_)=>const [PopupMenuItem(value:'Read',child:Text('Mark read')),PopupMenuItem(value:'Resolved',child:Text('Mark resolved'))])))).toList());
}

class ProfileScreen extends StatefulWidget{
 const ProfileScreen({super.key,required this.user,required this.onSignOut,required this.onChanged});
 final Map<String,dynamic> user;
 final VoidCallback onSignOut;
 final ValueChanged<Map<String,dynamic>> onChanged;
 @override State<ProfileScreen> createState()=>_ProfileScreenState();
}
class _ProfileScreenState extends State<ProfileScreen>{
 Future<void> edit()async{
  final business=TextEditingController(text:widget.user['business_name']);
  final phone=TextEditingController(text:widget.user['phone']);
  final address=TextEditingController(text:widget.user['address']);
  final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
   title:const Text('Edit taxpayer profile'),
   content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextField(controller:business,decoration:const InputDecoration(labelText:'Business name')),
    const SizedBox(height:10),TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone')),
    const SizedBox(height:10),TextField(controller:address,maxLines:2,decoration:const InputDecoration(labelText:'Address')),
   ])),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save changes'))],
  ));
  if(ok!=true)return;
  if(business.text.trim().isEmpty||phone.text.trim().isEmpty||address.text.trim().isEmpty){
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Please complete all profile fields.')));return;
  }
  final changes=<String,Object?>{'business_name':business.text.trim(),'phone':phone.text.trim(),'address':address.text.trim()};
  await TaxDatabase.instance.updateProfile(widget.user['id'] as int,changes);
  widget.onChanged(changes);
  if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Profile updated on this device.')));
 }
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(16),children:[
  Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(children:[
   const CircleAvatar(radius:34,child:Icon(Icons.person,size:36)),
   const SizedBox(height:12),Text(widget.user['name'],style:Theme.of(context).textTheme.titleLarge),
   Text(widget.user['email']),const Divider(height:28),
   _detail('NTN / Registration number',widget.user['ntn']),
   _detail('Business',widget.user['business_name']),
   _detail('Phone',widget.user['phone']),
   _detail('Address',widget.user['address']),
   _detail('Taxpayer status',widget.user['status']),
  ]))),
  const SizedBox(height:12),
  const Text('This profile and its status are stored only on this device. They are not verified by a tax authority.',style:TextStyle(color:Colors.grey,fontSize:12)),
  const SizedBox(height:12),
  OutlinedButton.icon(onPressed:edit,icon:const Icon(Icons.edit),label:const Text('Edit business details')),
  const SizedBox(height:8),
  OutlinedButton.icon(
   onPressed:()async{
    final next=widget.user['status']=='Active'?'Blocked':'Active';
    await TaxDatabase.instance.updateTaxpayerStatus(widget.user['id'] as int,next);
    widget.onChanged({'status':next});
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Demo taxpayer status changed to $next.')));
   },
   icon:Icon(widget.user['status']=='Active'?Icons.block:Icons.verified_user),
   label:Text('Set demo status: ${widget.user['status']=='Active'?'Blocked':'Active'}'),
  ),
  const SizedBox(height:6),
  const Text('Status control is for testing only; a real tax authority would set this status.',style:TextStyle(fontSize:11,color:Colors.grey)),
  const SizedBox(height:8),OutlinedButton.icon(onPressed:widget.onSignOut,icon:const Icon(Icons.logout),label:const Text('Sign out')),
 ]);
 Widget _detail(String a,String b)=>Padding(padding:const EdgeInsets.symmetric(vertical:7),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Expanded(child:Text(a,style:const TextStyle(color:Colors.grey))),
  Expanded(child:Text(b,style:const TextStyle(fontWeight:FontWeight.w600))),
 ]));
}
