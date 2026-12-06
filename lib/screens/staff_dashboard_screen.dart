import 'package:flutter/material.dart';
import '../services/tax_database.dart';
import '../widgets/bra_brand.dart';

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key,required this.user,required this.onSignOut});
  final Map<String,dynamic> user; final VoidCallback onSignOut;
  @override State<StaffDashboardScreen> createState()=>_StaffDashboardScreenState();
}
class _StaffDashboardScreenState extends State<StaffDashboardScreen>{
  List<Map<String,dynamic>> taxpayers=[]; Map<String,int> counts={}; bool loading=true; String query='';
  late final List<DateTime> months=List.generate(12,(i){final n=DateTime.now();return DateTime(n.year,n.month-11+i,1);});
  List<String> get periods=>months.map((m)=>'${m.year.toString().padLeft(4,'0')}-${m.month.toString().padLeft(2,'0')}').toList();
  String label(DateTime m)=>const ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][m.month-1];
  @override void initState(){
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
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Set a new staff password'),
          content: Form(
            key: key,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('For security, change the demonstration or temporary password before continuing. Use at least 10 characters.'),
              const SizedBox(height: 12),
              TextFormField(
                controller: controller,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password'),
                validator: (value) => value == null || value.length < 10
                    ? 'Use at least 10 characters' : null,
              ),
              TextFormField(
                controller: confirm,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirm password'),
                validator: (value) => value != controller.text
                    ? 'Passwords do not match' : null,
              ),
            ]),
          ),
          actions: [
            FilledButton(
              onPressed: () async {
                if (!key.currentState!.validate()) return;
                await TaxDatabase.instance.updateStaffPassword(
                  widget.user['id'] as int, controller.text);
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              },
              child: const Text('Save password'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    confirm.dispose();
    if (changed != true && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _requirePasswordChange();
      });
    }
  }
  Future<void> refresh() async {
    if (mounted) setState(() => loading = true);
    try {
      final results = await Future.wait([
        TaxDatabase.instance.staffRegister(periods),
        TaxDatabase.instance.staffCounts(),
      ]);
      if (!mounted) return;
      setState(() {
        taxpayers = results[0] as List<Map<String, dynamic>>;
        counts = results[1] as Map<String, int>;
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load taxpayer register: $error')),
      );
    }
  }
  Color color(String s)=>switch(s){'paid'=>const Color(0xFF16834A),'nil_filed'=>const Color(0xFFB7791F),'filed_unpaid'=>const Color(0xFF2463A6),_=>const Color(0xFFB7BEC8)};
  IconData glyph(String s)=>switch(s){'paid'=>Icons.payments_rounded,'nil_filed'=>Icons.do_not_disturb_on_rounded,'filed_unpaid'=>Icons.receipt_long_rounded,_=>Icons.remove_circle_outline_rounded};
  String description(String s)=>switch(s){'paid'=>'Filed; payment recorded locally','nil_filed'=>'Nil return filed','filed_unpaid'=>'Filed; payment not recorded','_'=>'Not filed'};
  Widget metric(String title,int value,IconData icon,Color tint)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[Icon(icon,color:tint,size:25),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$value',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),Text(title,style:const TextStyle(fontSize:11))]))])));
  Future<void> addStaff() async {
    final n=TextEditingController(),e=TextEditingController(),p=TextEditingController();final key=GlobalKey<FormState>();
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Create staff account'),content:Form(key:key,child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextFormField(controller:n,decoration:const InputDecoration(labelText:'Staff name'),validator:(v)=>v==null||v.trim().isEmpty?'Required':null),
      TextFormField(controller:e,decoration:const InputDecoration(labelText:'Email'),validator:(v)=>v==null||!v.contains('@')?'Enter valid email':null),
      TextFormField(controller:p,obscureText:true,decoration:const InputDecoration(labelText:'Temporary password (8+ characters)'),validator:(v)=>v==null||v.length<8?'Use at least 8 characters':null),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:(){if(key.currentState!.validate())Navigator.pop(c,true);},child:const Text('Create'))]));
    if(ok==true){try{await TaxDatabase.instance.createStaff(name:n.text,email:e.text,password:p.text);if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Staff account created locally.')));}catch(err){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not create staff: $err')));}}
    n.dispose();e.dispose();p.dispose();
  }
  Widget legend(String text,String status)=>Row(mainAxisSize:MainAxisSize.min,children:[Icon(glyph(status),size:16,color:color(status)),const SizedBox(width:4),Text(text,style:const TextStyle(fontSize:11))]);
  @override Widget build(BuildContext context){
    final visible=taxpayers.where((t){final q=query.toLowerCase();return q.isEmpty||['name','business_name','ntn','email'].any((k)=>(t[k]?.toString().toLowerCase()??'').contains(q));}).toList();
    final admin=widget.user['role']=='admin';
    return Scaffold(appBar:AppBar(title:const Text('Staff Console'),automaticallyImplyLeading:false,actions:[if(admin)IconButton(onPressed:addStaff,tooltip:'Add staff',icon:const Icon(Icons.person_add_alt_1)),IconButton(onPressed:refresh,tooltip:'Refresh',icon:const Icon(Icons.refresh)),IconButton(onPressed:widget.onSignOut,tooltip:'Sign out',icon:const Icon(Icons.logout))]),
      body:Column(children:[Expanded(child:RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(14),children:[
        const BraBrand(compact:true),const SizedBox(height:8),
        Text('Welcome, ${widget.user['name']}',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.bold)),
        Text(admin?'Administrator • Local records':'Staff user • Read-only register',style:const TextStyle(color:Colors.black54)),
        const SizedBox(height:12),if(loading)const LinearProgressIndicator(),
        GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,childAspectRatio:2.25,crossAxisSpacing:8,mainAxisSpacing:8,children:[
          metric('All taxpayers',counts['taxpayers']??0,Icons.groups,Colors.blueGrey),metric('Returns filed',counts['filed']??0,Icons.receipt_long,Colors.blue),metric('Nil returns',counts['nil']??0,Icons.do_not_disturb_on,Colors.orange),metric('Payments recorded',counts['paid']??0,Icons.payments,Colors.green)]),
        const SizedBox(height:14),Text('Taxpayer filing register',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.bold)),
        const Text('Latest 12 tax periods • Local records only',style:TextStyle(fontSize:12,color:Colors.black54)),const SizedBox(height:8),
        TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search taxpayer, business, NTN or email'),onChanged:(v)=>setState(()=>query=v)),
        const SizedBox(height:10),Wrap(spacing:12,runSpacing:6,children:[legend('Not filed','not_filed'),legend('Nil filed','nil_filed'),legend('Filed, unpaid','filed_unpaid'),legend('Paid','paid')]),
        const SizedBox(height:8),if(visible.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Text('No matching taxpayers.')) else Card(child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:DataTable(headingRowHeight:52,dataRowMinHeight:56,dataRowMaxHeight:64,
          columns:[const DataColumn(label:Text('Taxpayer')),for(final m in months)DataColumn(label:SizedBox(width:42,child:Text(label(m),textAlign:TextAlign.center)))],
          rows:[for(final t in visible)DataRow(cells:[
            DataCell(SizedBox(width:190,child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text((t['business_name']?.toString().isNotEmpty==true?t['business_name']:t['name']).toString(),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w600)),
              Text('${t['name']} • ${t['ntn']}',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10,color:Colors.black54))])),
            for(final period in periods)DataCell(Tooltip(message:'$period • ${description((t['months'] as Map<String,String>)[period]??'not_filed')}',child:Center(child:Icon(glyph((t['months'] as Map<String,String>)[period]??'not_filed'),size:20,color:color((t['months'] as Map<String,String>)[period]??'not_filed')))))
          ])]))),
        const SizedBox(height:10),const Text('“Paid” means a payment record exists locally. It is not a BRA or bank confirmation.',style:TextStyle(fontSize:11,color:Colors.black54))
      ]))),const Material(color:Color(0xFFFFF4D6),child:Padding(padding:EdgeInsets.all(8),child:Text('Independent offline prototype • Not connected to eBRA • Staff view shows local records only.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Color(0xFF604900))))) ]));
  }
}
