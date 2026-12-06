import 'dart:convert';
import 'package:flutter/services.dart';

/// Central runtime string catalogue. UI code uses AppStrings.t(...) so the
/// language choice is applied consistently across taxpayer and staff screens.
class AppStrings {
  AppStrings._();
  static String languageCode = 'en';
  static Map<String, String> _english = {};
  static Map<String, String> _urdu = {};

  static Future<void> load() async {
    final en = jsonDecode(await rootBundle.loadString('assets/translations/en.json')) as Map<String, dynamic>;
    final ur = jsonDecode(await rootBundle.loadString('assets/translations/ur.json')) as Map<String, dynamic>;
    _english = en.map((key, value) => MapEntry(key, value.toString()));
    _urdu = ur.map((key, value) => MapEntry(key, value.toString()));
  }

  static String t(String source) {
    if (languageCode != 'ur') return _english[source] ?? source;
    return _urdu[source] ?? _english[source] ?? source;
  }

  static String format(String source, Map<String, Object?> values) {
    var result = t(source);
    for (final entry in values.entries) {
      result = result.replaceAll('{${entry.key}}', entry.value?.toString() ?? '');
    }
    return result;
  }

  static bool get isUrdu => languageCode == 'ur';
}
