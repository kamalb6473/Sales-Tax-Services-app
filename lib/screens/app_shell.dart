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
  String bankChoice = 'No';
  bool authorizeTransfer = false;
  bool declarationAccepted = false;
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

  List<Map<String, Object?>> get questions {
    final result = <Map<String, Object?>>[];
    void ask(String id, String title, String help, Widget content,
        {bool Function()? valid}) {
      result.add({'id':id,'title':title,'help':help,'content':content,'valid':valid ?? () => true});
    }
    ask('application','What do you want to do?','Choose the application that matches your situation.',
      choice('Application type',applyFor,['New Registration with BRA as Service Provider','Change in particulars','Duplicate Certificate'],(v)=>setState(()=>applyFor=v!)));
    if (applyFor == 'New Registration with BRA as Service Provider') {
      ask('basis','Why are you registering?','If the law requires you to register, choose “As per Law”.',
        Column(children:[choice('Registration basis',basis,['As per Law','Voluntary Registration','Compulsory Registration'],(v)=>setState(()=>basis=v!)),
          if (basis == 'As per Law') field('turnover','Annual turnover (Rs.)',type:TextInputType.number)]));
    }
    ask('authorization','Are you already registered with FBR?','You may authorise BRA to obtain your registration particulars from FBR or other provincial authorities. This is optional.',
      CheckboxListTile(contentPadding:EdgeInsets.zero,value:authorizeTransfer,onChanged:(v)=>setState(()=>authorizeTransfer=v??false),
        title:Text(AppStrings.t('Authorize BRA to obtain registration particulars from FBR / other provincial authorities'))));
    ask('email','What email address should be used to sign in?','Use an email address you can access. Account messages may be sent here.',
      field('email','Portal login email',required:true,type:TextInputType.emailAddress),valid:()=>value('email').contains('@'));
    ask('password','Create a password','Use at least 8 characters for this app account.',
      field('password','Portal password (local app account)',required:true),valid:()=>value('password').length>=8);
    ask('type','Who is providing the service?','Choose Individual for a person, AOP for a partnership or association, or Company for an incorporated company.',
      choice('Taxpayer type',taxpayerType,['Individual','AOP','Company'],(v)=>setState(()=>taxpayerType=v!)));
    ask('residency','Are you a resident of Pakistan?','This determines which identity details are relevant.',
      choice('Status',residency,['Resident','Non-Resident'],(v)=>setState(()=>residency=v!)));
    if(residency=='Non-Resident'){
      ask('country','Which country are you resident in?','Enter your country of residence.',field('country','Country',required:true),valid:()=>value('country').isNotEmpty);
      ask('passport','What is your passport number?','Enter the passport used for identification.',field('passport','Passport number',required:true),valid:()=>value('passport').isNotEmpty);
    } else if(taxpayerType=='Individual'){
      ask('cnic','What is your CNIC number?','Enter your own 13-digit CNIC number.',field('cnic','CNIC number',required:true),valid:()=>value('cnic').isNotEmpty);
      ask('dob','What is your date of birth?','Enter your date of birth.',field('dob','Date of birth',required:true),valid:()=>value('dob').isNotEmpty);
    }
    if(taxpayerType!='Individual'){
      ask('incorporation','What is the entity registration number?','Enter the official AOP or company registration / incorporation number.',
        field('incorporation','Registration / incorporation number',required:true),valid:()=>value('incorporation').isNotEmpty);
      ask('inc-date','When was the entity incorporated?','Enter the date if available.',field('incorporationDate','Date of incorporation'));
    }
    ask('name','What is your registered legal name?','For an individual, enter your full legal name. For an entity, use the name on its registration documents.',
      field('name','Registered person name',required:true),valid:()=>value('name').isNotEmpty);
    ask('trade','Do you use a business or trade name?','Leave blank if you provide services under your registered name.',field('tradeName','Trade name'));
    ask('ntn','Do you have an FBR NTN?','Enter it if already allotted. Otherwise leave blank.',field('fbrNtn','FBR NTN (if already allotted)'));
    ask('office','What is your office, shop or house number?','Enter the premises number. If there is no number, give a clear description.',
      field('officeNo','Office / shop / house / flat / plot no.',required:true),valid:()=>value('officeNo').isNotEmpty);
    ask('street','What is the street or address?','Include the street, lane, plaza, floor or village.',
      field('street','Street / lane / plaza / floor / village',required:true),valid:()=>value('street').isNotEmpty);
    ask('block','Any additional address detail?','Block, mohalla, sector, road or post office. This can be left blank.',
      field('block','Block / mohalla / sector / road / post office'));
    ask('province','Which province is the business in?','Enter the province where the service is provided.',
      field('province','Province',required:true),valid:()=>value('province').isNotEmpty);
    ask('district','Which district is the business in?','Enter the district of the business premises.',
      field('district','District',required:true),valid:()=>value('district').isNotEmpty);
    ask('city','Which city or tehsil is the business in?','Include the postal code if known.',
      field('city','City / Tehsil (with ZIP code)',required:true),valid:()=>value('city').isNotEmpty);
    ask('area','Which area or town?','Optional neighbourhood or town.',field('area','Area / town'));
    ask('premises','What are the details of your business premises?','These details help identify the registered premises. Complete what applies to your business.',
      Column(children:[
        choice('Premises ownership',premises,['Owned','Rented','Other'],(v)=>setState(()=>premises=v!)),
        field('premisesOwner','Premises owner name / CNIC / NTN'),
        field('areaType','Area type'),
        field('electricity','Electricity reference number'),
        field('gas','Gas consumer number'),
      ]));
    ask('service','What service do you mainly provide?','Choose the closest match. Only CPC service chapters are shown. You can add other services later.',
      Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(AppStrings.t('Choose the service that best describes the work you do. You can search the service chapters below; goods chapters are not shown here.')),
        const SizedBox(height:10),CpcServicePicker(initialValue:serviceSelection,onChanged:(v)=>setState(()=>serviceSelection=v)),
      ]),valid:()=>serviceSelection['code']!=null);
    ask('representative','Will you complete this application yourself?','Choose an authorised representative only if someone else is submitting it for you.',
      choice('Representative type',representative,['Self','Authorised Person U/s 73'],(v)=>setState(()=>representative=v!)));
    if(representative!='Self'){
      ask('agent-capacity','What is the representative’s role?','For example, authorised agent or accountant.',
        field('capacity','Capacity / designation',required:true),valid:()=>value('capacity').isNotEmpty);
      ask('agent-id','What is the representative’s CNIC or NTN?','Enter the representative’s own identity number.',
        field('agentCnicNtn','Agent CNIC / NTN',required:true),valid:()=>value('agentCnicNtn').isNotEmpty);
      ask('agent-name','What is the representative’s full name?','Enter their legal name.',
        field('agentName','Agent name',required:true),valid:()=>value('agentName').isNotEmpty);
      ask('agent-address','What is the representative’s address?','Enter a complete contact address.',
        field('agentAddress','Agent address',required:true,lines:2),valid:()=>value('agentAddress').isNotEmpty);
      ask('agent-contact','How can the representative be contacted?','These contact details are optional.',
        Column(children:[field('agentPhone','Phone'),field('agentMobile','Mobile'),field('agentFax','Fax'),field('agentEmail','Email',type:TextInputType.emailAddress)]));
    }
    ask('phone','What is your contact mobile or phone number?','Use a number where you can be reached.',
      field('phone','Taxpayer phone / mobile',required:true,type:TextInputType.phone),valid:()=>value('phone').isNotEmpty);
    ask('fax','Do you have another contact number or fax?','Optional: add a fax number if your business uses one.',
      field('fax','Fax number'));
    ask('owners','Does the business have directors, partners or shareholders?','Usually relevant to companies and AOPs. Add each person where applicable; otherwise skip.',
      Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(owners.isEmpty) Text(AppStrings.t('No entries added yet.')),
        for(final e in owners.asMap().entries) ListTile(contentPadding:EdgeInsets.zero,title:Text(e.value['name']??''),
          subtitle:Text([e.value['type'],e.value['identity']].whereType<String>().where((x)=>x.isNotEmpty).join(' • ')),
          trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>setState(()=>owners.removeAt(e.key)))),
        OutlinedButton.icon(onPressed:()=>addRecord('Add director / partner / shareholder',
          ['type','identity','name','capital','share'],['Type','NTN / CNIC / Passport no.','Full name','Share capital','Share %'],owners),
          icon:const Icon(Icons.add),label:Text(AppStrings.t('Add person'))),
      ]));
    ask('other-services','Do you provide any other services?','Add another CPC service only if you carry out more than one type of taxable service.',
      Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(branches.isEmpty) Text(AppStrings.t('No entries added yet.')),
        for(final e in branches.asMap().entries) ListTile(contentPadding:EdgeInsets.zero,title:Text(e.value['activity']??''),
          subtitle:Text(e.value['code']??''),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>setState(()=>branches.removeAt(e.key)))),
        OutlinedButton.icon(onPressed:addCpcActivity,icon:const Icon(Icons.add),label:Text(AppStrings.t('Add other service activity'))),
      ]));
    ask('branches','Do you have more than one business location?','Add branches, outlets or offices where applicable. Otherwise skip.',
      Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(banks.isEmpty) Text(AppStrings.t('No entries added yet.')),
        for(final e in banks.asMap().entries) ListTile(contentPadding:EdgeInsets.zero,title:Text(e.value['name']??e.value['type']??''),
          subtitle:Text(e.value['address']??''),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>setState(()=>banks.removeAt(e.key)))),
        OutlinedButton.icon(onPressed:()=>addRecord('Add business / branch',
          ['action','type','name','trade','address','premises','owner','electricity','gas','phone','start','close'],
          ['Action Add / Change / Close','Branch type (HQ / factory / office etc.)','Branch name','Trade name','Full address','Premises Owned / Rented / Other','Owner name / CNIC / NTN','Electricity reference','Gas consumer no.','Phone','Start date','Close date'],banks),
          icon:const Icon(Icons.add),label:Text(AppStrings.t('Add branch'))),
      ]));
    ask('bank','Would you like to provide a bank account?','This is optional here. Choose Yes if you want to enter the account details now.',
      choice('Add bank account',bankChoice,['Yes','No'],(v)=>setState(()=>bankChoice=v!)));
    if(bankChoice=='Yes'){
      ask('bank-number','What is the bank account number?','Enter the account number.',field('bankAccount','Account number'));
      ask('bank-title','What is the account title?','Enter the name on the bank account.',field('bankTitle','Account title'));
      ask('bank-type','What type of bank account is it?','For example, current or savings.',field('bankType','Account type'));
      ask('bank-name','Which bank holds this account?','Enter the bank name.',field('bankName','Bank name'));
      ask('bank-city','In which city is the bank branch?','Enter the branch city.',field('bankCity','City'));
      ask('bank-branch','Which bank branch is it?','Enter the branch name or number.',field('bankBranch','Branch'));
      ask('bank-open','When was the account opened?','Enter the opening date if known.',field('bankOpen','Account opening date'));
      ask('bank-close','Is the account being closed?','If applicable, enter the closing date. Otherwise leave blank.',field('bankClose','Account closing date (if closing)'));
    }
    ask('additional-bank','Do you have another bank account to add?','Add additional accounts if applicable. Otherwise continue.',
      recordList('Additional bank accounts',bankAccounts,()=>addRecord('Add bank account',
        ['account','title','type','bank','city','branch','open','close'],
        ['Account number','Account title','Type','Bank name','City','Branch','Opening date','Closing date'],bankAccounts)));
    ask('declaration','Please confirm your declaration','You confirm that the information provided is correct and complete, and understand that notices may be sent to the email, e-portal or address in the registry.',
      CheckboxListTile(contentPadding:EdgeInsets.zero,value:declarationAccepted,
        onChanged:(v)=>setState(()=>declarationAccepted=v??false),
        title:Text(AppStrings.t('I solemnly declare that the information given above is correct and complete.'))),
      valid:()=>declarationAccepted);
    ask('decl-capacity','In what capacity are you signing?','For example, taxpayer, proprietor, partner or director.',
      field('declarantCapacity','Applicant capacity',required:true),valid:()=>value('declarantCapacity').isNotEmpty);
    ask('decl-id','What is your CNIC or passport number?','Enter the identity number of the person making this declaration.',
      field('declarantCnic','Applicant CNIC / Passport',required:true),valid:()=>value('declarantCnic').isNotEmpty);
    ask('decl-name','What is the declarant’s full name?','Enter the name of the person confirming this application.',
      field('declarantName','Applicant name',required:true),valid:()=>value('declarantName').isNotEmpty);
    ask('decl-date','What date are you making this declaration?','Enter the date of signing.',
      field('declarationDate','Date',required:true),valid:()=>value('declarationDate').isNotEmpty);
    return result;
  }

  void next() {
    final valid = questions[step]['valid'] as bool Function();
    if (!valid()) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppStrings.t('Please complete this answer before continuing.'))));
      return;
    }
    if (step < questions.length - 1) setState(() => step++);
    else showReview();
  }

  void back() { if (step > 0) setState(() => step--); }

  Future<void> showReview() async {
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(AppStrings.t('Review your registration')),
      content: SizedBox(width:500,child:SingleChildScrollView(child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
          for(final e in <String,String>{
            'Registered name':value('name'),'Taxpayer type':taxpayerType,
            'Identity / registration number':value('cnic').isNotEmpty?value('cnic'):value('passport').isNotEmpty?value('passport'):value('incorporation'),
            'Principal service':serviceSelection['description']??'','CPC code':serviceSelection['code']??'',
            'Address':[value('officeNo'),value('street'),value('city'),value('district'),value('province')].where((v)=>v.isNotEmpty).join(', '),
            'Contact phone':value('phone'),'Email':value('email'),
            'Other services':branches.length.toString(),'Branches':banks.length.toString(),
          }.entries) Padding(padding:const EdgeInsets.only(bottom:8),child:Text('${AppStrings.t(e.key)}: ${e.value}')),
          Text(AppStrings.t('Please check the details before saving. You can go back to change any answer.')),
        ]))),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(AppStrings.t('Go back'))),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(AppStrings.t('Confirm and save'))),
      ],
    ));
    if(accepted==true&&mounted) submit();
  }

  void submit() {
    if (!declarationAccepted || value('declarantName').isEmpty || value('declarantCnic').isEmpty) {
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
      'premises':{'ownership':premises,'owner':value('premisesOwner'),'areaType':value('areaType'),
        'electricityReference':value('electricity'),'gasConsumerNumber':value('gas')},
      'principalService':serviceSelection['description'] ?? '',
      'serviceCategory':serviceSelection['category'] ?? '',
      'serviceSubcategory':serviceSelection['subcategory'] ?? '',
      'serviceCode':serviceSelection['code'] ?? '',
      'cpcVersion':serviceSelection['cpcVersion'] ?? 'UN CPC Version 1.1',
      'otherServices':[],
      'representative':representative,'agent':{for (final key in ['capacity','agentCnicNtn','agentName','agentAddress','agentPhone','agentMobile','agentFax','agentEmail']) key:value(key)},
      'contact':{'phone':value('phone'),'fax':value('fax'),'email':value('email')},
      'directorsPartnersShareholders':owners,'otherActivities':branches,'branches':banks,
      'bankAccounts':[...bankAccounts, if (value('bankAccount').isNotEmpty) {
        'account':value('bankAccount'),'title':value('bankTitle'),'type':value('bankType'),
        'bank':value('bankName'),'city':value('bankCity'),'branch':value('bankBranch'),
        'open':value('bankOpen'),'close':value('bankClose'),
      }],
      'declaration':{'accepted':declarationAccepted,'capacity':value('declarantCapacity'),'cnic':value('declarantCnic'),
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
  Widget build(BuildContext context) {
    final pages=questions;
    if(step>=pages.length) step=pages.length-1;
    final current=pages[step];
    return Scaffold(
      appBar:AppBar(title:Text(AppStrings.t('BRA BSTS-01 Registration'))),
      body:SafeArea(child:Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(20,16,20,12),child:Column(
          crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Text(AppStrings.t('Let’s complete your registration together'),
              style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),
            const SizedBox(height:8),LinearProgressIndicator(value:(step+1)/pages.length),
            const SizedBox(height:6),
            Text('${AppStrings.t('Question')} ${step+1} ${AppStrings.t('of')} ${pages.length}',
              textAlign:TextAlign.end,style:Theme.of(context).textTheme.bodySmall),
          ])),
        Expanded(child:SingleChildScrollView(key:ValueKey(current['id']),padding:const EdgeInsets.fromLTRB(20,12,20,24),
          child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),child:Column(
            crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Text(AppStrings.t(current['title'] as String),
                style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.bold)),
              const SizedBox(height:10),
              Text(AppStrings.t(current['help'] as String),
                style:Theme.of(context).textTheme.bodyMedium?.copyWith(color:Theme.of(context).colorScheme.onSurfaceVariant)),
              const SizedBox(height:24),
              Card(child:Padding(padding:const EdgeInsets.all(16),child:current['content'] as Widget)),
              if(step==pages.length-1) Padding(padding:const EdgeInsets.only(top:12),
                child:Text(AppStrings.t('The signature and stamp/seal are not captured as a legally binding signature in this offline prototype.'),
                  style:Theme.of(context).textTheme.bodySmall)),
            ])))),
        Padding(padding:const EdgeInsets.fromLTRB(16,8,16,16),child:Row(children:[
          if(step>0) OutlinedButton.icon(onPressed:back,icon:const Icon(Icons.arrow_back),label:Text(AppStrings.t('Back'))),
          const Spacer(),
          FilledButton.icon(onPressed:next,icon:Icon(step==pages.length-1?Icons.fact_check:Icons.arrow_forward),
            label:Text(AppStrings.t(step==pages.length-1?'Review answers':'Continue'))),
        ])),
      ])),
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
