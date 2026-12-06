import 'dart:convert';
import 'package:flutter/material.dart';
import '../app_strings.dart';
import 'package:flutter/services.dart';
import '../services/cpc_catalog.dart';

/// Three-level, offline CPC selector: service chapter -> group -> CPC subclass.
/// Uses the full imported CPC 1.1 asset when present and falls back to the
/// bundled service-sector quick index otherwise.
class CpcServicePicker extends StatefulWidget {
  const CpcServicePicker({super.key, required this.onChanged, this.initialValue});
  final ValueChanged<Map<String, String>> onChanged;
  final Map<String, String>? initialValue;

  @override
  State<CpcServicePicker> createState() => _CpcServicePickerState();
}

class _CpcServicePickerState extends State<CpcServicePicker> {
  Map<String, Map<String, Map<String, String>>> catalog = cpcServiceCatalog;
  String? category;
  String? subcategory;
  String? code;
  bool loadedFullMaster = false;

  @override
  void initState() {
    super.initState();
    _restoreSelection();
    WidgetsBinding.instance.addPostFrameCallback((_) => _notify());
    _loadImportedMaster();
  }

  void _restoreSelection() {
    final initial = widget.initialValue ?? const <String, String>{};
    if (catalog.containsKey(initial['category'])) {
      category = initial['category'];
      final groups = catalog[category!]!.keys.toList();
      subcategory = groups.contains(initial['subcategory'])
          ? initial['subcategory'] : (groups.isEmpty ? null : groups.first);
      final options = subcategory == null
          ? const <String, String>{} : catalog[category!]![subcategory!]!;
      code = options.containsKey(initial['code'])
          ? initial['code'] : (options.isEmpty ? null : options.keys.first);
    } else if ((initial['code'] ?? '').isNotEmpty) {
      for (final categoryEntry in catalog.entries) {
        for (final subcategoryEntry in categoryEntry.value.entries) {
          if (subcategoryEntry.value.containsKey(initial['code'])) {
            category = categoryEntry.key;
            subcategory = subcategoryEntry.key;
            code = initial['code'];
            return;
          }
        }
      }
    }
  }

  Future<void> _loadImportedMaster() async {
    try {
      final decoded = jsonDecode(
        await rootBundle.loadString('assets/data/cpc_v1_1_full.json'),
      ) as Map<String, dynamic>;
      final entries = decoded['entries'] as List<dynamic>? ?? const [];
      if (entries.isEmpty) return;

      // Registration only needs CPC service chapters (50–99), not the
      // goods chapters (00–49). Show the hierarchy as chapter -> group -> subclass.
      final chapters = <String, String>{};
      final groups = <String, String>{};
      for (final item in entries) {
        if (item is! Map) continue;
        final codeValue = item['code']?.toString() ?? '';
        final description = item['description']?.toString() ?? '';
        if (codeValue.length == 2 && int.tryParse(codeValue) != null &&
            int.parse(codeValue) >= 50) {
          chapters[codeValue] = description;
        }
        if (codeValue.length == 3 && codeValue.startsWith(RegExp(r'[5-9]'))) {
          groups[codeValue] = description;
        }
      }

      final imported = <String, Map<String, Map<String, String>>>{};
      for (final item in entries) {
        if (item is! Map || item['kind'] != 'service' || item['level'] != 5) continue;
        final itemCode = item['code']?.toString() ?? '';
        final description = item['description']?.toString() ?? '';
        if (itemCode.length != 5 || !itemCode.startsWith(RegExp(r'[5-9]')) ||
            description.isEmpty) continue;
        final chapterCode = itemCode.substring(0, 2);
        final groupCode = itemCode.substring(0, 3);
        final chapterName = '$chapterCode — ${chapters[chapterCode] ?? 'CPC service chapter'}';
        final groupName = '$groupCode — ${groups[groupCode] ?? 'Service group'}';
        imported.putIfAbsent(chapterName, () => {});
        imported[chapterName]!.putIfAbsent(groupName, () => {});
        imported[chapterName]![groupName]![itemCode] = description;
      }

      if (!mounted || imported.isEmpty) return;
      setState(() {
        catalog = imported;
        loadedFullMaster = true;
        category = null;
        subcategory = null;
        code = null;
        final savedCode = widget.initialValue?['code'];
        for (final categoryEntry in catalog.entries) {
          for (final subcategoryEntry in categoryEntry.value.entries) {
            if (subcategoryEntry.value.containsKey(savedCode)) {
              category = categoryEntry.key;
              subcategory = subcategoryEntry.key;
              code = savedCode;
              return;
            }
          }
        }
      });
      _notify();
    } catch (_) {
      // A fresh checkout can use the compact bundled index until the full
      // master file has been generated with scripts/import_cpc_v1_1.py.
    }
  }

  void _notify() {
    if (!mounted || category == null || subcategory == null || code == null) return;
    final description = catalog[category!]?[subcategory!]?[code!];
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
      final groups = catalog[value]!.keys.toList();
      subcategory = groups.isEmpty ? null : groups.first;
      final options = subcategory == null
          ? const <String, String>{} : catalog[value]![subcategory!]!;
      code = options.isEmpty ? null : options.keys.first;
    });
    _notify();
  }

  void _selectSubcategory(String? value) {
    if (value == null) return;
    setState(() {
      subcategory = value;
      final options = catalog[category!]![value]!;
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
    final sourceLabel = loadedFullMaster
        ? 'full service subclass hierarchy' : 'service-sector quick index';
    final groups = category == null ? const <String>[] : catalog[category!]!.keys.toList();
    final options = category == null || subcategory == null
        ? const <String, String>{} : catalog[category!]![subcategory!]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          value: category,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: AppStrings.t('CPC service chapter'),
            border: OutlineInputBorder(),
          ),
          items: catalog.keys.map((item) =>
            DropdownMenuItem(value: item, child: Text(AppStrings.t(item), overflow: TextOverflow.ellipsis))).toList(),
          onChanged: _selectCategory,
        ),
        SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: subcategory,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: AppStrings.t('Service group'),
            border: OutlineInputBorder(),
          ),
          items: groups.map((item) =>
            DropdownMenuItem(value: item, child: Text(item, overflow: TextOverflow.ellipsis))).toList(),
          onChanged: category == null ? null : _selectSubcategory,
        ),
        SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: code,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: AppStrings.t('Suggested UN CPC code'),
            border: OutlineInputBorder(),
            helperText: AppStrings.t('Choose the closest description; confirm the code before filing.'),
          ),
          items: options.entries.map((entry) => DropdownMenuItem(
            value: entry.key,
            child: Text('${entry.key} — ${AppStrings.t(entry.value)}', overflow: TextOverflow.ellipsis),
          )).toList(),
          onChanged: options.isEmpty ? null : _selectCode,
        ),
        SizedBox(height: 6),
        Text('${AppStrings.t('Classification source')}: $cpcVersion • ${AppStrings.t(sourceLabel)}',
          style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
