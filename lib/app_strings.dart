import 'dart:convert';
import 'dart:ui' show Locale;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Central runtime string catalogue. UI code uses AppStrings.t(...) so the
/// language choice is applied consistently across taxpayer and staff screens.
class AppStrings {
  AppStrings._();
  static final ValueNotifier<Locale> localeNotifier = ValueNotifier(const Locale('en'));
  static String _languageCode = 'en';
  static String get languageCode => _languageCode;
  static set languageCode(String value) {
    _languageCode = value == 'ur' ? 'ur' : 'en';
    localeNotifier.value = Locale(_languageCode);
  }
  static Map<String, String> _english = {};
  static Map<String, String> _urdu = {};

  static Future<void> load() async {
    final en = jsonDecode(await rootBundle.loadString('assets/translations/en.json')) as Map<String, dynamic>;
    final ur = jsonDecode(await rootBundle.loadString('assets/translations/ur.json')) as Map<String, dynamic>;
    _english = en.map((key, value) => MapEntry(key, value.toString()));
    _urdu = ur.map((key, value) => MapEntry(key, value.toString()));
  }

  static String t(String source) => tFor(source, languageCode: languageCode);

  static String tFor(String source, {required String languageCode}) {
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

  static Set<String> get englishKeys => _english.keys.toSet();
  static Set<String> get urduKeys => _urdu.keys.toSet();
  static List<String> get missingUrduKeys => _english.keys.where((key) => !_urdu.containsKey(key)).toList();

  static bool get isUrdu => languageCode == 'ur';
}
