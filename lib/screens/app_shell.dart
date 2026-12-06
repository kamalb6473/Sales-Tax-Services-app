import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/tax_database.dart';
import '../app_strings.dart';
import 'returns_screen.dart';
import '../widgets/cpc_service_picker.dart';
import 'challans_screen.dart';
import 'notices_screen.dart';
import 'profile_screen.dart';
import 'deregistration_screen.dart';
import '../widgets/bra_brand.dart';
import 'staff_dashboard_screen.dart';
import 'guidelines_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  Map<String, dynamic>? user;
  int tab = 0;
  bool get urdu => AppStrings.isUrdu;

  void toggleLanguage() {
    final next = urdu ? 'en' : 'ur';
    setState(() => AppStrings.languageCode = next);
    TaxDatabase.instance.setLanguage(next);
  }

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
    if (currentUser == null) return Directionality(
      textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
      child: AuthScreen(onSignedIn: signedIn, urdu: urdu, onToggleLanguage: toggleLanguage),
    );
    if (currentUser['account_type'] == 'staff') return Directionality(
      textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
      child: StaffDashboardScreen(user: currentUser, onSignOut: signOut, onToggleLanguage: toggleLanguage),
    );

    final pages = <Widget>[
      DashboardScreen(user: currentUser, onNavigate: (value) => setState(() => tab = value)),
      ReturnsScreen(user: currentUser, onOpenProfile: () => setState(() => tab = 4)),
      ChallansScreen(user: currentUser),
      NoticesScreen(user: currentUser),
      ProfileScreen(
        user: currentUser,
        onSignOut: signOut,
        onChanged: (changes) => setState(() => user = {...currentUser, ...changes}),
      ),
      GuidelinesScreen(urdu: urdu),
    ];

    return Directionality(
      textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
      appBar: AppBar(
        title: const BraBrand(compact: true, onDark: true),
        actions: [
          TextButton(onPressed: toggleLanguage,
            child: Text(urdu ? 'English' : 'اردو', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
          IconButton(onPressed: signOut, tooltip: AppStrings.t('Sign out'), icon: const Icon(Icons.logout)),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: IndexedStack(index: tab, children: pages)),
          const _IndependentAppNotice(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: AppStrings.t('Home')),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: AppStrings.t('Returns')),
          NavigationDestination(icon: Icon(Icons.payments_outlined), label: AppStrings.t('Challans')),
          NavigationDestination(icon: Icon(Icons.notifications_outlined), label: AppStrings.t('Notices')),
          NavigationDestination(icon: Icon(Icons.person_outline), label: AppStrings.t('Profile')),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), label: AppStrings.t('Guides')),
        ],
      ),
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.onSignedIn, required this.urdu, required this.onToggleLanguage});
  final ValueChanged<Map<String, dynamic>> onSignedIn;
  final bool urdu;
  final VoidCallback onToggleLanguage;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool registering = false;
  bool staffMode = false;

  @override
  void dispose() { email.dispose(); password.dispose(); super.dispose(); }

  Future<void> login() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final result = staffMode ? await TaxDatabase.instance.staffLogin(email.text, password.text) : await TaxDatabase.instance.login(email.text, password.text);
      if (result == null) throw Exception('Invalid email or password.');
      if (mounted) widget.onSignedIn(result);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.t(error.toString().replaceFirst('Exception: ', '')))));
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> openRegistration() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context, MaterialPageRoute(builder: (_) => Bsts01RegistrationPage()),
    );
    if (result == null || !mounted) return;
    try {
      await TaxDatabase.instance.register(result);
      email.text = result['email'] as String;
      password.text = result['password'] as String;
      await login();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.t('Registration could not be saved:') + ' $error')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(alignment: AlignmentDirectional.topEnd, child: TextButton(onPressed: widget.onToggleLanguage, child: Text(widget.urdu ? 'English' : 'اردو'))),
          const BraBrand(centered: true, showDisclaimer: true),
          SizedBox(height: 22),
          Text(AppStrings.t('Taxpayer Services'), textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text(AppStrings.t('Prepare and organize your provincial tax records'), textAlign: TextAlign.center),
          SizedBox(height: 28),
          TextField(controller: email, keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(labelText: AppStrings.t('Email address'))),
          SizedBox(height: 12),
          TextField(controller: password, obscureText: true,
            decoration: InputDecoration(labelText: AppStrings.t('Password'))),
          SizedBox(height: 20),
          FilledButton(onPressed: busy ? null : login, child: Text(AppStrings.t(busy ? 'Please wait...' : staffMode ? 'Staff / Admin login' : 'Taxpayer login'))),
          TextButton.icon(onPressed: busy ? null : () => setState(() { staffMode = !staffMode; email.clear(); password.clear(); }), icon: Icon(staffMode ? Icons.person_outline : Icons.admin_panel_settings_outlined), label: Text(AppStrings.t(staffMode ? 'Switch to taxpayer login' : 'Admin / Staff access'))),
          if (!staffMode) OutlinedButton.icon(onPressed: busy ? null : openRegistration,
            icon: const Icon(Icons.person_add_alt_1), label: Text(AppStrings.t('New taxpayer? Register using BRA BSTS-01'))),
          SizedBox(height: 12),
          Text(AppStrings.t(staffMode ? 'First-run administrator setup • Change the temporary password at sign-in' : 'Demo taxpayer: demo@taxpayer.pk  •  Demo@123'), textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey)),
          SizedBox(height: 12),
          Text(AppStrings.t('Independent offline prototype only. Not developed, operated, endorsed or authorised by BRA. This app is NOT connected to the official eBRA website. Registration is stored locally and is not submitted to BRA.'),
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
        ]),
      ),
    ))),
  );
}

class Bsts01RegistrationPage extends StatefulWidget {
  const Bsts01RegistrationPage({super.key});
  @override
  State<Bsts01RegistrationPage> createState() => _Bsts01RegistrationPageState();
}

class _Bsts01RegistrationPageState extends State<Bsts01RegistrationPage> {
  final _formKey = GlobalKey<FormState>();
  int step = 0;
  String applyFor = 'New Registration with BRA as Service Provider';
  String basis = 'As per Law';
  String taxpayerType = 'Individual';
  String residency = 'Resident';
  String representative = 'Self';
  String premises = 'Owned';
  bool authorizeTransfer = false;
  final Map<String, TextEditingController> c = {
    for (final key in [
      'token','turnover','country','cnic','dob','passport','incorporation','incorporationDate',
      'name','tradeName','officeNo','street','block','province','district','city','area',
      'capacity','agentCnicNtn','agentName','agentAddress',
      'agentPhone','agentMobile','agentFax','agentEmail','email','password','phone',
      'fax','declarantCapacity','declarantCnic','declarantName','declarationDate',
      'fbrNtn','areaType','electricity','gas','premisesOwner','branchName','branchTradeName',
      'branchAddress','branchPhone','branchStart','branchClose','bankAccount','bankTitle',
      'bankType','bankName','bankCity','bankBranch','bankOpen','bankClose'
    ]) key: TextEditingController(),
  };
  final List<Map<String, String>> owners = [];
  final List<Map<String, String>> branches = [];
  final List<Map<String, String>> banks = [];
  final List<Map<String, String>> bankAccounts = [];
  Map<String, String> serviceSelection = {};

  @override
  void dispose() { for (final value in c.values) { value.dispose(); } super.dispose(); }

  String value(String key) => c[key]!.text.trim();
  Widget field(String key, String label, {bool required = false, TextInputType type = TextInputType.text, int lines = 1}) =>
    Padding(padding: const EdgeInsets.only(bottom: 12), child: TextFormField(
      controller: c[key], keyboardType: type, maxLines: lines,
      decoration: InputDecoration(labelText: AppStrings.t(label), border: const OutlineInputBorder()),
      validator: required ? (v) => v == null || v.trim().isEmpty ? AppStrings.t('This field is required') : null : null,
    ));
  Widget choice(String label, String selected, List<String> options, ValueChanged<String?> changed) =>
    Padding(padding: const EdgeInsets.only(bottom: 12), child: DropdownButtonFormField<String>(
      value: selected, isExpanded: true, decoration: InputDecoration(labelText: AppStrings.t(label), border: const OutlineInputBorder()),
      items: options.map((x) => DropdownMenuItem(value: x, child: Text(AppStrings.t(x), overflow: TextOverflow.ellipsis))).toList(),
      onChanged: changed,
    ));
  Widget section(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(AppStrings.t(title), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        SizedBox(height: 12), ...children,
      ],
    )),
  );

  Future<void> addRecord(String title, List<String> keys, List<String> labels, List<Map<String,String>> target) async {
    final controllers = {for (var i=0;i<keys.length;i++) keys[i]:TextEditingController()};
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(AppStrings.t(title)),
      content: SizedBox(width: 500, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [for (var i=0;i<keys.length;i++) Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextField(controller: controllers[keys[i]], decoration: InputDecoration(labelText: AppStrings.t(labels[i]))),
        )],
      ))),
      actions: [
        TextButton(onPressed:()=>Navigator.pop(ctx,false), child: Text(AppStrings.t('Cancel'))),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true), child: Text(AppStrings.t('Add'))),
      ],
    ));
    if (saved == true) setState(() => target.add({for (final e in controllers.entries) e.key:e.value.text.trim()}));
    for (final controller in controllers.values) { controller.dispose(); }
  }

  Future<void> addCpcActivity() async {
    Map<String, String> selection = {};
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.t('Add other service activity')),
        content: SingleChildScrollView(
          child: CpcServicePicker(onChanged: (value) => selection = value),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(AppStrings.t('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(AppStrings.t('Add activity'))),
        ],
      ),
    );
    if (saved == true && selection['code'] != null && mounted) {
      setState(() => branches.add({
        'activity': selection['description'] ?? '',
        'code': selection['code'] ?? '',
        'category': selection['category'] ?? '',
        'subcategory': selection['subcategory'] ?? '',
        'cpcVersion': selection['cpcVersion'] ?? 'UN CPC Version 1.1',
      }));
    }
  }

  Widget recordList(String title, List<Map<String,String>> list, VoidCallback add) => section(title, [
    if (list.isEmpty) Text(AppStrings.t('No entries added yet.')),
    for (final row in list.asMap().entries) ListTile(
      contentPadding: EdgeInsets.zero, title: Text(AppStrings.t(row.value.values.firstWhere((v)=>v.isNotEmpty,orElse:()=>'Entry ${row.key+1}'))),
      subtitle: Text(row.value.values.where((v)=>v.isNotEmpty).skip(1).take(3).join(' • ')),
      trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed:()=>setState(()=>list.removeAt(row.key))),
    ),
    OutlinedButton.icon(onPressed:add, icon: const Icon(Icons.add), label: Text(AppStrings.t('Add entry'))),
  ]);

  List<Step> get steps => [
    Step(title: Text(AppStrings.t('Application')), isActive: step >= 0, state: step > 0 ? StepState.complete : StepState.indexed,
      content: Column(children: [
        section('1 • Apply for BRA registration', [
          choice('Application type', applyFor, ['New Registration with BRA as Service Provider','Change in particulars','Duplicate Certificate'], (v)=>setState(()=>applyFor=v!)),
          if (applyFor == 'New Registration with BRA as Service Provider')
            choice('Registration basis', basis, ['As per Law','Voluntary Registration','Compulsory Registration'], (v)=>setState(()=>basis=v!)),
          if (basis == 'As per Law') field('turnover','Annual turnover (Rs.)',type:TextInputType.number),
          CheckboxListTile(contentPadding: EdgeInsets.zero, value: authorizeTransfer,
            onChanged:(v)=>setState(()=>authorizeTransfer=v??false),
            title: Text(AppStrings.t('Authorize BRA to obtain registration particulars from FBR / other provincial authorities'))),
          Text(AppStrings.t('Authorization is intended for taxpayers already registered with FBR.')),
          field('email','Portal login email',required:true,type:TextInputType.emailAddress),
          field('password','Portal password (local app account)',required:true),
        ]),
      ])),
    Step(title: Text(AppStrings.t('Taxpayer identity')), isActive: step >= 1, state: step > 1 ? StepState.complete : StepState.indexed,
      content: Column(children: [
        section('2–8 • Registry and taxpayer particulars', [
          choice('Taxpayer type',taxpayerType,['Individual','AOP','Company'],(v)=>setState(()=>taxpayerType=v!)),
          choice('Status',residency,['Resident','Non-Resident'],(v)=>setState(()=>residency=v!)),
          if (residency == 'Non-Resident') field('country','Country',required:true),
          if (residency == 'Resident' && taxpayerType == 'Individual') ...[
            field('cnic','CNIC number',required:true),
            field('dob','Date of birth',required:true),
          ],
          if (residency == 'Non-Resident') field('passport','Passport number',required:true),
          if (taxpayerType != 'Individual') ...[
            field('incorporation','Registration / incorporation number',required:true),
            field('incorporationDate','Date of incorporation'),
          ],
          field('name','Registered person name',required:true),
          field('tradeName','Trade name'),
          field('fbrNtn','FBR NTN (if already allotted)'),
        ]),
      ])),
    Step(title: Text(AppStrings.t('Services and address')), isActive: step >= 2, state: step > 2 ? StepState.complete : StepState.indexed,
      content: Column(children: [
        section('9–12 • Business address and services', [
          field('officeNo','Office / shop / house / flat / plot no.',required:true),
          field('street','Street / lane / plaza / floor / village',required:true),
          field('block','Block / mohalla / sector / road / post office'),
          field('province','Province',required:true),
          field('district','District',required:true),
          field('city','City / Tehsil (with ZIP code)',required:true),
          field('area','Area / town'),
          Text(
            AppStrings.t('Choose the service that best describes the work you do. You can search the service chapters below; goods chapters are not shown here.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          CpcServicePicker(
            onChanged: (selection) => setState(() => serviceSelection = selection),
          ),
        ]),
      ])),
    Step(title: Text(AppStrings.t('Agent and contact')), isActive: step >= 3, state: step > 3 ? StepState.complete : StepState.indexed,
      content: Column(children: [
        section('13–17 • Agent particulars under section 73', [
          choice('Representative type',representative,['Self','Authorised Person U/s 73'],(v)=>setState(()=>representative=v!)),
          if (representative != 'Self') ...[
            field('capacity','Capacity / designation',required:true),
            field('agentCnicNtn','Agent CNIC / NTN',required:true),
            field('agentName','Agent name',required:true),
            field('agentAddress','Agent address',required:true,lines:2),
            field('agentPhone','Phone'),
            field('agentMobile','Mobile'),
            field('agentFax','Fax'),
            field('agentEmail','Email',type:TextInputType.emailAddress),
          ],
          field('phone','Taxpayer phone / mobile',required:true,type:TextInputType.phone),
        ]),
      ])),
    Step(title: Text(AppStrings.t('Other details (if applicable)')), isActive: step >= 4, state: step > 4 ? StepState.complete : StepState.indexed,
      content: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(AppStrings.t('Most individual service providers can skip this step. Open the sections only if they apply to your business.')),
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(AppStrings.t('Directors, partners or shareholders')),
          children: [
            recordList('18–19 • Directors / shareholders / partners',owners,()=>addRecord('Add director / partner / shareholder',['type','identity','name','capital','share'],['Type','NTN / CNIC / Passport no.','Full name','Share capital','Share %'],owners)),
          ],
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(AppStrings.t('Other services and business branches')),
          children: [
            recordList('20 • Other business activities (CPC)',branches,addCpcActivity),
            recordList('21–27 • Business / branch / outlet details',banks,()=>addRecord('Add business / branch',['action','type','name','trade','address','premises','owner','electricity','gas','phone','start','close'],['Action Add / Change / Close','Branch type (HQ / factory / office etc.)','Branch name','Trade name','Full address','Premises Owned / Rented / Other','Owner name / CNIC / NTN','Electricity reference','Gas consumer no.','Phone','Start date','Close date'],banks)),
          ],
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(AppStrings.t('Bank account details')),
          children: [
            section('28–32 • Bank accounts',[
              field('bankAccount','Account number'),
              field('bankTitle','Account title'),
              field('bankType','Account type'),
              field('bankName','Bank name'),
              field('bankCity','City'),
              field('bankBranch','Branch'),
              field('bankOpen','Account opening date'),
              field('bankClose','Account closing date (if closing)'),
              Text(AppStrings.t('Use Add account below to record additional accounts.')),
              recordList('Additional bank accounts',bankAccounts,()=>addRecord('Add bank account',['account','title','type','bank','city','branch','open','close'],['Account number','Account title','Type','Bank name','City','Branch','Opening date','Closing date'],bankAccounts)),
            ]),
          ],
        ),
      ])),
    Step(title: Text(AppStrings.t('Declaration')), isActive: step >= 5, state: step == 5 ? StepState.indexed : StepState.indexed,
      content: Column(children: [
        section('33 • Applicant declaration',[
          Text(AppStrings.t('I solemnly declare that the information given above is correct and complete. I acknowledge that notices sent to the email, e-portal or address provided in the registry may be treated as legal notice under applicable law. I authorize BRA to obtain registration data from FBR and other provincial tax authorities.')),
          field('declarantCapacity','Applicant capacity',required:true),
          field('declarantCnic','Applicant CNIC / Passport',required:true),
          field('declarantName','Applicant name',required:true),
          field('declarationDate','Date',required:true),
          Text(AppStrings.t('The signature and stamp/seal are not captured as a legally binding signature in this offline prototype.')),
        ]),
      ])),
  ];

  void next() {
    if (step == 0 && (value('email').isEmpty || !value('email').contains('@') || value('password').length < 8)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter a valid portal email and password of at least 8 characters.'))));
      return;
    }
    if (step == 1 && (value('name').isEmpty || value('cnic').isEmpty && value('passport').isEmpty && value('incorporation').isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter the registered name and applicable identity / incorporation number.'))));
      return;
    }
    if (step == 2 && (value('province').isEmpty || value('district').isEmpty || value('city').isEmpty || serviceSelection['code'] == null)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Complete province, district, city and principal service.'))));
      return;
    }
    if (step == 3 && value('phone').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Enter a contact phone number.'))));
      return;
    }
    if (step < steps.length - 1) setState(()=>step++);
    else submit();
  }

  void submit() {
    if (value('declarantName').isEmpty || value('declarantCnic').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Complete the applicant declaration before saving.'))));
      return;
    }
    final registration = <String,dynamic>{
      'form':'BSTS-01','applyFor':applyFor,'basis':basis,'authorization':authorizeTransfer,
      'taxpayerType':taxpayerType,'residency':residency,'country':value('country'),
      'cnic':value('cnic'),'dob':value('dob'),'passport':value('passport'),
      'incorporation':value('incorporation'),'incorporationDate':value('incorporationDate'),
      'registeredName':value('name'),'tradeName':value('tradeName'),'fbrNtn':value('fbrNtn'),
      'address':{'officeNo':value('officeNo'),'street':value('street'),'block':value('block'),
        'province':value('province'),'district':value('district'),'city':value('city'),'area':value('area')},
      'principalService':serviceSelection['description'] ?? '',
      'serviceCategory':serviceSelection['category'] ?? '',
      'serviceSubcategory':serviceSelection['subcategory'] ?? '',
      'serviceCode':serviceSelection['code'] ?? '',
      'cpcVersion':serviceSelection['cpcVersion'] ?? 'UN CPC Version 1.1',
      'otherServices':[],
      'representative':representative,'agent':{for (final key in ['capacity','agentCnicNtn','agentName','agentAddress','agentPhone','agentMobile','agentFax','agentEmail']) key:value(key)},
      'contact':{'phone':value('phone'),'email':value('email')},
      'directorsPartnersShareholders':owners,'otherActivities':branches,'branches':banks,
      'bankAccounts':[...bankAccounts, if (value('bankAccount').isNotEmpty) {
        'account':value('bankAccount'),'title':value('bankTitle'),'type':value('bankType'),
        'bank':value('bankName'),'city':value('bankCity'),'branch':value('bankBranch'),
        'open':value('bankOpen'),'close':value('bankClose'),
      }],
      'declaration':{'capacity':value('declarantCapacity'),'cnic':value('declarantCnic'),
        'name':value('declarantName'),'date':value('declarationDate')},
    };
    final address = [value('officeNo'),value('street'),value('block'),value('area'),value('city'),value('district'),value('province')].where((x)=>x.isNotEmpty).join(', ');
    final registrationId = value('fbrNtn').isNotEmpty ? value('fbrNtn')
      : value('cnic').isNotEmpty ? value('cnic') : value('passport').isNotEmpty ? value('passport') : value('incorporation');
    Navigator.pop(context, <String,dynamic>{
      'name':value('name'),'ntn':registrationId,'phone':value('phone'),
      'business_name':value('tradeName').isEmpty ? value('name') : value('tradeName'),
      'address':address,'email':value('email'),'password':value('password'),
      'registration_data':jsonEncode(registration),
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppStrings.t('BRA BSTS-01 Registration'))),
    body: SafeArea(child: Form(key:_formKey, child: Column(children:[
      Padding(padding: const EdgeInsets.fromLTRB(16,8,16,0), child: Column(children:[
        Text(AppStrings.t('Taxpayer Registration Form • BRA'),style:TextStyle(fontWeight:FontWeight.bold)),
        SizedBox(height:4),
        LinearProgressIndicator(value:(step+1)/steps.length),
        Align(alignment:Alignment.centerRight,child:Text('${AppStrings.t('Step')} ${step+1} ${AppStrings.t('of')} ${steps.length}')),
      ])),
      Expanded(child: Stepper(
        currentStep:step, type:StepperType.vertical, steps:steps,
        onStepTapped:(v)=>setState(()=>step=v),
        controlsBuilder:(context, details)=>Padding(padding:const EdgeInsets.only(top:12),child:Row(children:[
          if (step > 0) TextButton(onPressed:details.onStepCancel,child:Text(AppStrings.t('Back'))),
          const Spacer(),
          FilledButton(onPressed:details.onStepContinue,child:Text(AppStrings.t(step==steps.length-1?'Save registration':'Continue'))),
        ])),
        onStepContinue:next,
        onStepCancel:()=>setState(()=>step--),
      )),
    ]))),
  );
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
          Icon(icon, color: const Color(0xFF087044)),
          const Spacer(),
          Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ],
      ),
    ),
  );

  Widget action(String title, String subtitle, IconData icon, int destination) => Card(
    child: ListTile(
      leading: Icon(icon, color: const Color(0xFF087044)),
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
          const BraBrand(compact: false),
          SizedBox(height: 18),
          Text('${AppStrings.t('Assalam-o-Alaikum')}, ${widget.user['name']}',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          SizedBox(height: 4),
          Text('${AppStrings.t('NTN:')} ${widget.user['ntn']}  •  ${widget.user['business_name']}'),
          SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: active ? const Color(0xFFE1F4ED) : const Color(0xFFFCE8E8),
                    child: Icon(active ? Icons.verified : Icons.block, color: active ? Colors.green : Colors.red),
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AppStrings.t('Taxpayer status'), style: TextStyle(color: Colors.grey)),
                        Text(AppStrings.t(widget.user['status'].toString()), style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold,
                          color: active ? Colors.green : Colors.red,
                        )),
                        Text(AppStrings.t('Local demo status • not authority verified'),
                          style: TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 12),
          if (loading)
            Center(child: CircularProgressIndicator())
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
          SizedBox(height: 18),
          Text(AppStrings.t('Taxpayer services'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          action('File a sales tax return', 'Prepare and submit a return', Icons.post_add, 1),
          action('View tax challans', 'Review dues and simulated payments', Icons.receipt, 2),
          action('Notices', 'View notices issued to your account', Icons.mark_email_unread, 3),
          Card(
            child: ListTile(
              leading: const Icon(Icons.assignment_return_outlined, color: Color(0xFF087044)),
              title: Text(AppStrings.t('Apply for taxpayer deregistration')),
              subtitle: Text(AppStrings.t('Complete BRA form BSTS-02 under Section 29')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => DeregistrationScreen(user: widget.user),
              )),
            ),
          ),
        ],
      ),
    );
  }
}


/// Persistent notice shown on every authenticated screen so local records,
/// simulated statuses and generated documents cannot be mistaken for BRA data.
class _IndependentAppNotice extends StatelessWidget {
  const _IndependentAppNotice();

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFFFF4D6),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, size: 18, color: Color(0xFF795500)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Independent prototype — not developed, operated, endorsed or authorised by BRA. '
                'This app is NOT connected to the official eBRA website; registrations, returns '
                'and payments are not submitted to BRA.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF604900),
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
