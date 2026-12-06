import 'dart:convert';
import 'package:flutter/material.dart';
import '../app_strings.dart';
import '../services/tax_database.dart';

class DeregistrationScreen extends StatefulWidget {
  const DeregistrationScreen({super.key, required this.user});
  final Map<String, dynamic> user;

  @override
  State<DeregistrationScreen> createState() => _DeregistrationScreenState();
}

class _DeregistrationScreenState extends State<DeregistrationScreen> {
  List<Map<String, dynamic>> applications = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final rows = await TaxDatabase.instance.deregistrationApplications(widget.user['id'] as int);
    if (mounted) setState(() { applications = rows; loading = false; });
  }

  Future<void> startApplication() async {
    final registration = <String, dynamic>{};
    try {
      final raw = widget.user['registration_data'];
      if (raw is String && raw.isNotEmpty) {
        registration.addAll(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (_) {}

    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => Bsts02ApplicationPage(
        taxpayer: widget.user,
        registration: registration,
      )),
    );
    if (result == null || !mounted) return;
    await TaxDatabase.instance.saveDeregistrationApplication({
      'taxpayer_id': widget.user['id'],
      'application_number': 'BSTS02-${DateTime.now().millisecondsSinceEpoch}',
      'reason': (result['reasons'] as List).join(', '),
      'status': 'Submitted locally',
      'created_at': DateTime.now().toIso8601String(),
      'form_data': jsonEncode(result),
    });
    await load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.t('BSTS-02 application saved on this device. It has not been submitted to BRA.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppStrings.t('Taxpayer De-registration'))),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: startApplication,
      icon: const Icon(Icons.assignment_add),
      label: Text(AppStrings.t('Apply for deregistration')),
    ),
    body: loading
        ? Center(child: CircularProgressIndicator())
        : applications.isEmpty
            ? Center(child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(AppStrings.t('No deregistration applications yet. Start a BSTS-02 application when your business meets a valid deregistration ground.'),
                  textAlign: TextAlign.center),
              ))
            : RefreshIndicator(
                onRefresh: load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(AppStrings.t('Applications are saved locally for this prototype. BRA approval is not automatic; use the official BRA process for a legally effective deregistration.')),
                    )),
                    for (final item in applications)
                      Card(child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.assignment_outlined)),
                        title: Text(item['application_number'].toString()),
                        subtitle: Text('${item['reason']}\n${item['created_at']}'),
                        isThreeLine: true,
                        trailing: Chip(label: Text(AppStrings.t('Local'))),
                        onTap: () => _viewApplication(item),
                      )),
                  ],
                ),
              ),
  );

  Future<void> _viewApplication(Map<String, dynamic> item) async {
    Map<String, dynamic> data = {};
    try { data = jsonDecode(item['form_data'] as String) as Map<String, dynamic>; } catch (_) {}
    if (!mounted) return;
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text(AppStrings.t('BSTS-02 application')),
      content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${AppStrings.t('Reference:')} ${item['application_number']}'),
          Text('${AppStrings.t('Reasons:')} ${(data['reasons'] as List? ?? []).map((x) => AppStrings.t(x.toString())).join(', ')}'),
          Divider(),
          for (final entry in (data['answers'] as Map? ?? {}).entries)
            Padding(padding: const EdgeInsets.only(bottom: 8),
              child: Text('${AppStrings.t(entry.key)}: ${entry.value}')),
          Text(AppStrings.t('Declaration captured as an applicant acknowledgement; no legally binding signature or BRA filing is created.')),
        ],
      ))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(AppStrings.t('Close')))],
    ));
  }
}

class Bsts02ApplicationPage extends StatefulWidget {
  const Bsts02ApplicationPage({super.key, required this.taxpayer, required this.registration});
  final Map<String, dynamic> taxpayer;
  final Map<String, dynamic> registration;

  @override
  State<Bsts02ApplicationPage> createState() => _Bsts02ApplicationPageState();
}

class _Bsts02ApplicationPageState extends State<Bsts02ApplicationPage> {
  final formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> fields = {};
  final Set<String> reasons = {};
  bool declarationAccepted = false;

  static const reasonOptions = [
    'Ceased to carry on business',
    'Service has become exempt or non-taxable',
    'Taxable turnover during the last 12 months remained below the threshold',
    'Transfer or sale of business',
    'Merger with another person or business',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    final data = widget.registration;
    final taxpayerType = data['taxpayerType']?.toString() ?? 'Individual';
    final resident = data['residency']?.toString() ?? 'Resident';
    final identity = resident == 'Non-Resident'
        ? (data['passport'] ?? '')
        : (data['cnic'] ?? '');
    final address = [
      data['officeNo'], data['street'], data['block'], data['area'],
      data['city'], data['district'], data['province'],
    ].where((v) => v != null && v.toString().trim().isNotEmpty).join(', ');
    final initial = <String, String>{
      'bntn': widget.taxpayer['ntn']?.toString() ?? '',
      'token': data['token']?.toString() ?? '',
      'taxpayerType': taxpayerType,
      'residency': resident,
      'country': data['country']?.toString() ?? '',
      'cnicPassport': identity.toString(),
      'dob': data['dob']?.toString() ?? '',
      'incorporation': data['incorporation']?.toString() ?? '',
      'incorporationDate': data['incorporationDate']?.toString() ?? '',
      'name': data['name']?.toString() ?? widget.taxpayer['name']?.toString() ?? '',
      'tradeName': data['tradeName']?.toString() ?? widget.taxpayer['business_name']?.toString() ?? '',
      'address': address.isEmpty ? (widget.taxpayer['address']?.toString() ?? '') : address,
      'taxableTurnover': '',
      'exemptionDetails': '',
      'turnoverReductionReasons': '',
      'transferDetails': '',
      'mergerDetails': '',
      'otherReason': '',
      'supportingDocuments': '',
      'applicantCapacity': data['declarantCapacity']?.toString() ?? 'Proprietor / Authorised representative',
      'applicantIdentity': data['declarantCnic']?.toString() ?? identity.toString(),
      'applicantName': data['declarantName']?.toString() ?? data['name']?.toString() ?? widget.taxpayer['name']?.toString() ?? '',
      'applicationDate': DateTime.now().toIso8601String().substring(0, 10),
    };
    for (final entry in initial.entries) {
      fields[entry.key] = TextEditingController(text: entry.value);
    }
  }

  @override
  void dispose() {
    for (final controller in fields.values) { controller.dispose(); }
    super.dispose();
  }

  Widget input(String key, String label, {bool required = false, int lines = 1, TextInputType type = TextInputType.text}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: fields[key],
          maxLines: lines,
          keyboardType: type,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          validator: required ? (value) => value == null || value.trim().isEmpty ? AppStrings.t('Required') : null : null,
        ),
      );

  Widget section(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        SizedBox(height: 12),
        ...children,
      ],
    )),
  );

  void save() {
    if (!formKey.currentState!.validate()) return;
    if (reasons.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Select at least one reason for de-registration.'))));
      return;
    }
    if (!declarationAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('Please acknowledge the declaration before saving.'))));
      return;
    }
    final answers = {for (final entry in fields.entries) entry.key: entry.value.text.trim()};
    Navigator.pop(context, {
      'form': 'BSTS-02',
      'formVersion': 'Balochistan Sales Tax on Services Rules, 2018',
      'reasons': reasons.toList(),
      'answers': answers,
      'declarationAccepted': declarationAccepted,
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppStrings.t('BSTS-02 De-registration'))),
    body: Form(key: formKey, child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(child: Padding(
          padding: EdgeInsets.all(14),
          child: Text(AppStrings.t('Taxpayer De-Registration Form • Section 29 • Rule 11/163\\nReview the prefilled details and select the reason(s) that apply. Attachments are represented by a supporting-document description in this offline version.')),
        )),
        section('Registry and taxpayer particulars', [
          input('bntn','BNTN / NTN / FTN',required:true),
          input('token','B-Sheet / Token number'),
          input('taxpayerType','Taxpayer type (Individual / AOP / Company)',required:true),
          input('residency','Status (Resident / Non-Resident)',required:true),
          if (fields['residency']!.text == 'Non-Resident') input('country','Country'),
          input('cnicPassport','CNIC / Passport number'),
          input('dob','Date of birth (resident individual)'),
          input('incorporation','Registration / incorporation number'),
          input('incorporationDate','Date of incorporation'),
          input('name','Registered taxpayer name',required:true),
          input('tradeName','Trade name'),
          input('address','Registered / mailing / business address',required:true,lines:3),
        ]),
        section('Reasons for de-registration (select all that apply)', [
          for (final reason in reasonOptions)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: reasons.contains(reason),
              title: Text(reason),
              onChanged: (checked) => setState(() {
                if (checked == true) { reasons.add(reason); } else { reasons.remove(reason); }
              }),
            ),
          if (reasons.contains(reasonOptions[1]))
            input('exemptionDetails','Details of exempt / non-taxable service',required:true,lines:3),
          if (reasons.contains(reasonOptions[2])) ...[
            input('taxableTurnover','Taxable services provided in last 12 months (Rs.)',required:true,type:TextInputType.number),
            input('turnoverReductionReasons','Reasons for reduction in taxable turnover',required:true,lines:3),
          ],
          if (reasons.contains(reasonOptions[3]))
            input('transferDetails','Business transfer / sale details and proof reference',required:true,lines:3),
          if (reasons.contains(reasonOptions[4]))
            input('mergerDetails','Merger details and proof reference',required:true,lines:3),
          if (reasons.contains(reasonOptions[5]))
            input('otherReason','Other reason (describe)',required:true,lines:3),
          input('supportingDocuments','Supporting documents / attachment references (describe)',lines:3),
        ]),
        section('Applicant declaration', [
          Text(AppStrings.t('I solemnly declare that the information given above is correct and complete to the best of my knowledge and belief. I acknowledge that notices sent to the email, e-portal or address given in the registry may be accepted as legal notice under the law. I authorize BRA to obtain my/our registration data from FBR and other Provincial Tax Authorities.')),
          input('applicantCapacity','Applicant capacity',required:true),
          input('applicationDate','Date',required:true),
          input('applicantIdentity','Applicant CNIC / Passport number',required:true),
          input('applicantName','Applicant name',required:true),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: declarationAccepted,
            onChanged: (value) => setState(() => declarationAccepted = value ?? false),
            title: Text(AppStrings.t('I confirm that the declaration above is true and complete.')),
          ),
          Text(AppStrings.t('Signature and official stamp/seal are not digitally captured. This local application is not a legal BRA filing or approval.'),
            style: TextStyle(fontSize: 12, color: Colors.grey)),
        ]),
        FilledButton.icon(
          onPressed: save,
          icon: const Icon(Icons.save_outlined),
          label: Text(AppStrings.t('Save BSTS-02 application locally')),
        ),
        SizedBox(height: 30),
      ],
    )),
  );
}
