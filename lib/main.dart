import 'package:flutter/material.dart';
import 'services/tax_database.dart';
import 'screens/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await TaxDatabase.instance.database;
  runApp(const SalesTaxApp());
}

class SalesTaxApp extends StatelessWidget {
  const SalesTaxApp({super.key});

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0B2340);
    const teal = Color(0xFF087044);
    return MaterialApp(
      title: 'Balochistan Taxpayer Services',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: teal, primary: navy, secondary: const Color(0xFFD6B45B)),
        scaffoldBackgroundColor: const Color(0xFFF5F8F6),
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF7F9FC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: const AppShell(),
    );
  }
}
