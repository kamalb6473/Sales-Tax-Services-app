import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'services/tax_database.dart';
import 'app_strings.dart';
import 'screens/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppStrings.load();
  await TaxDatabase.instance.database;
  AppStrings.languageCode = await TaxDatabase.instance.getLanguage();
  runApp(const SalesTaxApp());
}

class SalesTaxApp extends StatelessWidget {
  const SalesTaxApp({super.key});

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0B2340);
    const teal = Color(0xFF087044);
    return ValueListenableBuilder<Locale>(
      valueListenable: AppStrings.localeNotifier,
      builder: (context, locale, _) => MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ur')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,

      title: 'BRA e-Portal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: teal, primary: navy, secondary: const Color(0xFFD6B45B)),
        scaffoldBackgroundColor: const Color(0xFFF0F4F2),
        dividerColor: const Color(0xFFD7E0DC),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: navy,
          indicatorColor: const Color(0xFF176B4B),
          iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? Colors.white : const Color(0xFFBED0C7),
          )),
          labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            color: states.contains(WidgetState.selected) ? Colors.white : const Color(0xFFBED0C7),
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          )),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          elevation: 1,
          shadowColor: const Color(0x180B2340),
          color: const Color(0xFFF9FBF8),
          margin: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFD8E2DD), width: 1)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF4F8F5),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFB9C9C1), width: 1)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFD0DCD5), width: 1)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF087044), width: 1.8)),
        ),
      ),
      home: const AppShell(),
    ));
  }
}
