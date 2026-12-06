import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class TaxDatabase {
  TaxDatabase._();
  static final TaxDatabase instance = TaxDatabase._();
  Database? _db;

  String hash(String value) => sha256.convert(utf8.encode(value)).toString();

  Future<Database> get database async {
    if (_db != null) return _db!;
    final root = await getDatabasesPath();
    _db = await openDatabase(join(root, 'sales_tax_services.db'),
      version: 4, onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) { await db.execute("ALTER TABLE returns ADD COLUMN form_data TEXT NOT NULL DEFAULT '{}'"); }
        if (oldVersion < 3) { await db.execute("ALTER TABLE taxpayers ADD COLUMN registration_data TEXT NOT NULL DEFAULT '{}'"); }
        if (oldVersion < 4) {
          await db.execute('''CREATE TABLE deregistration_applications(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            taxpayer_id INTEGER NOT NULL,
            application_number TEXT NOT NULL UNIQUE,
            reason TEXT NOT NULL,
            status TEXT NOT NULL,
            created_at TEXT NOT NULL,
            form_data TEXT NOT NULL)''');
        }
      }, onCreate: (db, version) async {
        await db.execute('''CREATE TABLE taxpayers(
          id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
          email TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL,
          ntn TEXT NOT NULL UNIQUE, phone TEXT NOT NULL, business_name TEXT NOT NULL,
          address TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'Active',
          created_at TEXT NOT NULL, registration_data TEXT NOT NULL DEFAULT '{}')''');
        await db.execute('''CREATE TABLE returns(
          id INTEGER PRIMARY KEY AUTOINCREMENT, taxpayer_id INTEGER NOT NULL,
          period TEXT NOT NULL, sales REAL NOT NULL, purchases REAL NOT NULL,
          output_tax REAL NOT NULL, input_tax REAL NOT NULL, payable REAL NOT NULL,
          status TEXT NOT NULL, created_at TEXT NOT NULL, form_data TEXT NOT NULL DEFAULT '{}')''');
        await db.execute('''CREATE TABLE challans(
          id INTEGER PRIMARY KEY AUTOINCREMENT, taxpayer_id INTEGER NOT NULL,
          return_id INTEGER, number TEXT NOT NULL UNIQUE, amount REAL NOT NULL,
          due_date TEXT NOT NULL, status TEXT NOT NULL, created_at TEXT NOT NULL)''');
        await db.execute('''CREATE TABLE payments(
          id INTEGER PRIMARY KEY AUTOINCREMENT, taxpayer_id INTEGER NOT NULL,
          challan_id INTEGER NOT NULL, amount REAL NOT NULL,
          method TEXT NOT NULL, reference TEXT NOT NULL, paid_at TEXT NOT NULL)''');
        await db.execute('''CREATE TABLE deregistration_applications(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          taxpayer_id INTEGER NOT NULL,
          application_number TEXT NOT NULL UNIQUE,
          reason TEXT NOT NULL,
          status TEXT NOT NULL,
          created_at TEXT NOT NULL,
          form_data TEXT NOT NULL)''');
        await db.execute('''CREATE TABLE notices(
          id INTEGER PRIMARY KEY AUTOINCREMENT, taxpayer_id INTEGER NOT NULL,
          title TEXT NOT NULL, body TEXT NOT NULL, issued_at TEXT NOT NULL,
          due_date TEXT NOT NULL, status TEXT NOT NULL)''');
        await db.insert('taxpayers', {
          'name':'Demo Taxpayer','email':'demo@taxpayer.pk',
          'password_hash':hash('Demo@123'),'ntn':'1234567-8',
          'phone':'03001234567','business_name':'Demo Traders',
          'address':'Karachi, Sindh','status':'Active',
          'created_at':DateTime.now().toIso8601String(), 'registration_data':'{}',
        });
        await db.insert('notices', {
          'taxpayer_id':1,'title':'Reminder: Monthly return filing',
          'body':'Please review your monthly sales tax return and submit it before the due date. This is sample demonstration data.',
          'issued_at':DateTime.now().subtract(const Duration(days:2)).toIso8601String(),
          'due_date':DateTime.now().add(const Duration(days:10)).toIso8601String(),
          'status':'Unread',
        });
      });
    return _db!;
  }

  Future<Map<String,dynamic>?> login(String email, String password) async {
    final db = await database;
    final rows = await db.query('taxpayers',
      where:'email = ? AND password_hash = ?',
      whereArgs:[email.trim().toLowerCase(), hash(password)], limit:1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> register(Map<String,dynamic> data) async {
    final db = await database;
    final password = data.remove('password') as String;
    final email = (data['email'] as String).trim().toLowerCase();
    return db.insert('taxpayers', {
      ...data,
      'email':email,
      'password_hash':hash(password),
      'status':'Active',
      'created_at':DateTime.now().toIso8601String(),
      'registration_data': data['registration_data'] ?? '{}',
    });
  }

  Future<List<Map<String,dynamic>>> rows(String table, int taxpayerId) async {
    final db = await database;
    return db.query(table, where:'taxpayer_id = ?', whereArgs:[taxpayerId],
      orderBy: table == 'returns' || table == 'challans' || table == 'payments'
        ? 'id DESC' : 'id DESC');
  }

  Future<Map<String,Object?>> totals(int id) async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT
      (SELECT COUNT(*) FROM returns WHERE taxpayer_id=? AND status='Submitted') AS return_count,
      (SELECT COALESCE(SUM(amount),0) FROM challans WHERE taxpayer_id=? AND status='Unpaid') AS outstanding,
      (SELECT COUNT(*) FROM notices WHERE taxpayer_id=? AND status!='Resolved') AS notice_count
    ''',[id,id,id]);
    return result.first;
  }

  Future<int> saveReturn(Map<String,dynamic> data) async =>
    (await database).insert('returns', data);

  Future<bool> returnPeriodExists(int taxpayerId, String period) async {
    final found = await (await database).query('returns', columns:['id'], where:'taxpayer_id = ? AND period = ?', whereArgs:[taxpayerId, period], limit:1);
    return found.isNotEmpty;
  }

  Future<void> updateReturnStatus(int id, String status) async {
    if (status != 'Draft' && status != 'Submitted') {
      throw ArgumentError('Unsupported return status');
    }
    await (await database).update('returns', {'status':status},
      where:'id = ?', whereArgs:[id]);
  }

  Future<int> saveChallan(Map<String,dynamic> data) async =>
    (await database).insert('challans', data);

  Future<Map<String,dynamic>?> challanForReturn(int returnId) async {
    final found = await (await database).query('challans',
      where:'return_id = ?', whereArgs:[returnId], limit:1);
    return found.isEmpty ? null : found.first;
  }

  Future<void> updateTaxpayerStatus(int id, String status) async {
    if (status != 'Active' && status != 'Blocked') {
      throw ArgumentError('Unsupported taxpayer status');
    }
    await (await database).update('taxpayers', {'status':status},
      where:'id = ?', whereArgs:[id]);
  }

  Future<void> payChallan(Map<String,dynamic> challan, int taxpayerId, String method) async {
    final db = await database;
    await db.transaction((txn) async {
      final reference = 'DEMO-${DateTime.now().millisecondsSinceEpoch}';
      await txn.insert('payments', {
        'taxpayer_id':taxpayerId,'challan_id':challan['id'],
        'amount':challan['amount'],'method':method,'reference':reference,
        'paid_at':DateTime.now().toIso8601String(),
      });
      await txn.update('challans', {'status':'Paid'},
        where:'id = ?', whereArgs:[challan['id']]);
    });
  }

  Future<int> saveDeregistrationApplication(Map<String, dynamic> data) async =>
    (await database).insert('deregistration_applications', data);

  Future<List<Map<String, dynamic>>> deregistrationApplications(int taxpayerId) async =>
    (await database).query('deregistration_applications',
      where: 'taxpayer_id = ?', whereArgs: [taxpayerId], orderBy: 'id DESC');

  Future<void> updateNotice(int id, String status) async {
    await (await database).update('notices', {'status':status}, where:'id = ?', whereArgs:[id]);
  }

  Future<void> updateProfile(int id, Map<String,Object?> values) async {
    await (await database).update('taxpayers', values, where:'id = ?', whereArgs:[id]);
  }
}
