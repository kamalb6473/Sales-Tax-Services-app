import 'package:flutter/material.dart';
import '../services/cpc_catalog.dart';

/// Three-level, offline CPC selector: category -> subcategory -> CPC code.
class CpcServicePicker extends StatefulWidget {
  const CpcServicePicker({super.key, required this.onChanged, this.initialValue});
  final ValueChanged<Map<String, String>> onChanged;
  final Map<String, String>? initialValue;

  @override
  State<CpcServicePicker> createState() => _CpcServicePickerState();
}

class _CpcServicePickerState extends State<CpcServicePicker> {
  String? category;
  String? subcategory;
  String? code;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialValue ?? const <String, String>{};
    if (cpcServiceCatalog.containsKey(initial['category'])) {
      category = initial['category'];
      final groups = cpcSubcategories(category!);
      if (groups.contains(initial['subcategory'])) {
        subcategory = initial['subcategory'];
      } else if (groups.isNotEmpty) {
        subcategory = groups.first;
      }
      final options = cpcCodes(category!, subcategory!);
      if (options.containsKey(initial['code'])) {
        code = initial['code'];
      } else if (options.isNotEmpty) {
        code = options.keys.first;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _notify());
  }

  void _notify() {
    if (!mounted) return;
    if (category == null || subcategory == null || code == null) return;
    final description = cpcCodes(category!, subcategory!)[code!];
    if (description == null) return;
    widget.onChanged({
      'cpcVersion': cpcVersion,
      'category': category!,
      'subcategory': subcategory!,
      'code': code!,
      'description': description,
    });
  }

  void _selectCategory(String? value) {
    if (value == null) return;
    setState(() {
      category = value;
      final groups = cpcSubcategories(value);
      subcategory = groups.isEmpty ? null : groups.first;
      final options = subcategory == null ? const <String, String>{} : cpcCodes(value, subcategory!);
      code = options.isEmpty ? null : options.keys.first;
    });
    _notify();
  }

  void _selectSubcategory(String? value) {
    if (value == null) return;
    setState(() {
      subcategory = value;
      final options = cpcCodes(category!, value);
      code = options.isEmpty ? null : options.keys.first;
    });
    _notify();
  }

  void _selectCode(String? value) {
    if (value == null) return;
    setState(() => code = value);
    _notify();
  }

  @override
  Widget build(BuildContext context) {
    final groups = category == null ? const <String>[] : cpcSubcategories(category!);
    final options = category == null || subcategory == null
        ? const <String, String>{} : cpcCodes(category!, subcategory!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          value: category,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Business / service category',
            border: OutlineInputBorder(),
          ),
          items: cpcCategories.map((item) =>
            DropdownMenuItem(value: item, child: Text(item, overflow: TextOverflow.ellipsis))).toList(),
          onChanged: _selectCategory,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: subcategory,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Service subcategory',
            border: OutlineInputBorder(),
          ),
          items: groups.map((item) =>
            DropdownMenuItem(value: item, child: Text(item, overflow: TextOverflow.ellipsis))).toList(),
          onChanged: category == null ? null : _selectSubcategory,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: code,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Suggested UN CPC code',
            border: OutlineInputBorder(),
            helperText: 'Choose the closest description; confirm the code before filing.',
          ),
          items: options.entries.map((entry) => DropdownMenuItem(
            value: entry.key,
            child: Text('${entry.key} — ${entry.value}', overflow: TextOverflow.ellipsis),
          )).toList(),
          onChanged: options.isEmpty ? null : _selectCode,
        ),
        const SizedBox(height: 6),
        Text('Classification source: $cpcVersion • service-sector index',
          style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
