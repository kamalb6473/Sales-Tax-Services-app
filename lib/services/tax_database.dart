import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class TaxDatabase {
  TaxDatabase._();
  static final TaxDatabase instance = TaxDatabase._();
  Database? _db;

  String hash(String value) => sha256.convert(utf8.encode(value)).toString();

  Future<String> getLanguage() async {
    final rows = await (await database).query('app_settings',
      columns: ['setting_value'], where: 'setting_key = ?', whereArgs: ['language'], limit: 1);
    return rows.isEmpty ? 'en' : rows.first['setting_value'] as String;
  }

  Future<void> setLanguage(String language) async {
    if (language != 'en' && language != 'ur') throw ArgumentError('Unsupported language');
    await (await database).insert('app_settings', {
      'setting_key': 'language', 'setting_value': language,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Database> get database async {
    if (_db != null) return _db!;
    final root = await getDatabasesPath();
    _db = await openDatabase(join(root, 'sales_tax_services.db'),
      version: 12, onUpgrade: (db, oldVersion, newVersion) async {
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
        if (oldVersion < 5) {
          await db.execute('''CREATE TABLE staff_users(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,email TEXT NOT NULL UNIQUE,password_hash TEXT NOT NULL,role TEXT NOT NULL,active INTEGER NOT NULL DEFAULT 1,created_at TEXT NOT NULL)''');
          await db.insert('staff_users', {'name':'System Administrator','email':'admin@taxpayer.pk','password_hash':hash('Admin@123'),'role':'admin','active':1,'created_at':DateTime.now().toIso8601String()});
        }
        if (oldVersion < 6) {
          await db.execute('ALTER TABLE staff_users ADD COLUMN must_change_password INTEGER NOT NULL DEFAULT 1');
        }
        if (oldVersion < 8) {
          await db.execute('''CREATE TABLE tax_credit_balances(taxpayer_id INTEGER PRIMARY KEY, period TEXT NOT NULL, amount REAL NOT NULL DEFAULT 0, source_return_id INTEGER, updated_at TEXT NOT NULL)''');
        }
        if (oldVersion < 12) {
          await db.execute('''CREATE TABLE cpc_tax_rates(
            cpc_code TEXT PRIMARY KEY, cpc_version TEXT NOT NULL,
            description TEXT NOT NULL,
            rate_percent REAL NOT NULL CHECK(rate_percent >= 0 AND rate_percent <= 100),
            updated_at TEXT NOT NULL, updated_by INTEGER)''');
        }
        if (oldVersion < 11) {
          await db.execute("ALTER TABLE returns ADD COLUMN filing_method TEXT NOT NULL DEFAULT 'easy'");
          // Preserve the actual method for existing records using the
          // filingMode already stored in their serialized BSTS-03 form.
          final existingReturns = await db.query('returns', columns: ['id', 'form_data']);
          for (final row in existingReturns) {
            var method = 'easy';
            try {
              final form = jsonDecode(row['form_data'] as String? ?? '{}') as Map<String, dynamic>;
              final stored = form['filingMode']?.toString();
              if (stored == 'manual' || stored == 'one_click' || stored == 'easy') {
                method = stored!;
              }
            } catch (_) {}
            await db.update('returns', {'filing_method': method},
              where: 'id = ?', whereArgs: [row['id']]);
          }
        }
        if (oldVersion < 10) {
          await db.execute('CREATE TABLE app_settings(setting_key TEXT PRIMARY KEY, setting_value TEXT NOT NULL)');
          await db.insert('app_settings', {'setting_key':'language','setting_value':'en'});
        }
        if (oldVersion < 9) {
          await db.execute('ALTER TABLE tax_credit_balances RENAME TO tax_credit_balances_old');
          await db.execute('''CREATE TABLE tax_credit_balances(taxpayer_id INTEGER NOT NULL, period TEXT NOT NULL, amount REAL NOT NULL DEFAULT 0, source_return_id INTEGER, updated_at TEXT NOT NULL, PRIMARY KEY(taxpayer_id, period))''');
          await db.execute('INSERT INTO tax_credit_balances SELECT taxpayer_id, period, amount, source_return_id, updated_at FROM tax_credit_balances_old');
          await db.execute('DROP TABLE tax_credit_balances_old');
        }
        if (oldVersion < 7) {
          await db.execute('''CREATE TABLE particular_update_applications(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            taxpayer_id INTEGER NOT NULL,
            application_number TEXT NOT NULL UNIQUE,
            requested_particulars TEXT NOT NULL,
            reason TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'Pending',
            created_at TEXT NOT NULL,
            reviewed_at TEXT)''');
        }
      }, onCreate: (db, version) async {
        await db.execute('''CREATE TABLE cpc_tax_rates(
          cpc_code TEXT PRIMARY KEY, cpc_version TEXT NOT NULL,
          description TEXT NOT NULL,
          rate_percent REAL NOT NULL CHECK(rate_percent >= 0 AND rate_percent <= 100),
          updated_at TEXT NOT NULL, updated_by INTEGER)''');
        await db.execute('''CREATE TABLE staff_users(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,email TEXT NOT NULL UNIQUE,password_hash TEXT NOT NULL,role TEXT NOT NULL,active INTEGER NOT NULL DEFAULT 1,created_at TEXT NOT NULL,must_change_password INTEGER NOT NULL DEFAULT 1)''');
        await db.insert('staff_users', {'name':'System Administrator','email':'admin@taxpayer.pk','password_hash':hash('Admin@123'),'role':'admin','active':1,'created_at':DateTime.now().toIso8601String(),'must_change_password':1});
        await db.execute('CREATE TABLE app_settings(setting_key TEXT PRIMARY KEY, setting_value TEXT NOT NULL)');
        await db.insert('app_settings', {'setting_key':'language','setting_value':'en'});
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
          status TEXT NOT NULL, created_at TEXT NOT NULL, form_data TEXT NOT NULL DEFAULT '{}', filing_method TEXT NOT NULL DEFAULT 'easy')''');
        await db.execute('''CREATE TABLE tax_credit_balances(
          taxpayer_id INTEGER NOT NULL, period TEXT NOT NULL,
          amount REAL NOT NULL DEFAULT 0, source_return_id INTEGER,
          updated_at TEXT NOT NULL, PRIMARY KEY(taxpayer_id, period))''');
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
        await db.execute('''CREATE TABLE particular_update_applications(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          taxpayer_id INTEGER NOT NULL,
          application_number TEXT NOT NULL UNIQUE,
          requested_particulars TEXT NOT NULL,
          reason TEXT NOT NULL,
          status TEXT NOT NULL DEFAULT 'Pending',
          created_at TEXT NOT NULL,
          reviewed_at TEXT)''');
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


  Future<Map<String,dynamic>?> staffLogin(String email, String password) async {
    final rows = await (await database).query('staff_users', where:'email = ? AND password_hash = ? AND active = 1', whereArgs:[email.trim().toLowerCase(),hash(password)],limit:1);
    return rows.isEmpty ? null : {...rows.first,'account_type':'staff'};
  }

  Future<void> updateStaffPassword(int id, String password) async {
    await (await database).update('staff_users', {
      'password_hash': hash(password),
      'must_change_password': 0,
    }, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> createStaff({required String name,required String email,required String password}) async =>
    (await database).insert('staff_users', {'name':name.trim(),'email':email.trim().toLowerCase(),'password_hash':hash(password),'role':'staff','active':1,'created_at':DateTime.now().toIso8601String(),'must_change_password':1});

  bool _isNilSubmittedReturn(Map<String, dynamic> record) {
    bool zero(Object? value) => ((value as num?)?.toDouble() ?? 0) == 0;
    if (!zero(record['sales']) || !zero(record['purchases']) ||
        !zero(record['output_tax']) || !zero(record['input_tax']) ||
        !zero(record['payable'])) return false;
    try {
      final form = jsonDecode(record['form_data'] as String? ?? '{}') as Map;
      final annexures = form['annexures'];
      if (annexures is Map && annexures.values.any((rows) => rows is List && rows.isNotEmpty)) return false;
    } catch (_) {}
    return true;
  }

  Future<List<Map<String,dynamic>>> staffRegister(List<String> periods) async {
    final db=await database;
    final taxpayers=await db.query('taxpayers',orderBy:'name COLLATE NOCASE');
    final returns=await db.query('returns',where:'period IN (${List.filled(periods.length,'?').join(',')})',whereArgs:periods);
    final challans=await db.query('challans');
    final payments=await db.query('payments');
    return taxpayers.map((taxpayer) {
      final id=taxpayer['id'];
      final months=<String,String>{};
      for(final period in periods) {
        final filed=returns.where((r)=>r['taxpayer_id']==id && r['period']==period && r['status']=='Submitted').toList();
        if(filed.isEmpty){months[period]='not_filed';continue;}
        final paid=filed.any((r)=>challans.where((c)=>c['return_id']==r['id']).any((c)=>c['status']=='Paid'||payments.any((p)=>p['challan_id']==c['id'])));
        final nil=filed.every(_isNilSubmittedReturn);
        months[period]=paid?'paid':nil?'nil_filed':'filed_unpaid';
      }
      return {...taxpayer,'months':months};
    }).toList();
  }

  Future<Map<String,int>> staffCounts() async {
    final db=await database;
    Future<int> count(String sql) async => Sqflite.firstIntValue(await db.rawQuery(sql))??0;
    final methods = await db.rawQuery("SELECT filing_method, COUNT(*) AS total FROM returns WHERE status='Submitted' GROUP BY filing_method");
    final result = <String,int>{
      'taxpayers':await count('SELECT COUNT(*) FROM taxpayers'),
      'filed':await count("SELECT COUNT(*) FROM returns WHERE status='Submitted'"),
      'nil':(await db.query('returns', where: "status = 'Submitted'")).where(_isNilSubmittedReturn).length,
      'paid':await count("SELECT COUNT(DISTINCT return_id) FROM challans WHERE status='Paid' AND return_id IS NOT NULL"),
      'method_easy':0,'method_manual':0,'method_template':0,
    };
    for (final row in methods) {
      final method = (row['filing_method'] ?? 'easy').toString();
      final key = method == 'manual' ? 'method_manual' : method == 'one_click' ? 'method_template' : 'method_easy';
      result[key] = (result[key] ?? 0) + ((row['total'] as num?)?.toInt() ?? 0);
    }
    return result;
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

  Future<int> saveReturn(Map<String,dynamic> data) async {
    final id = await (await database).insert('returns', data);
    await _syncCreditBalance(data, id);
    return id;
  }

  Future<int> saveReturnDraft(Map<String, dynamic> data, {int? draftId}) async {
    final db = await database;
    if (draftId != null) {
      await db.update('returns', data, where: 'id = ? AND status = ?', whereArgs: [draftId, 'Draft']);
      return draftId;
    }
    final existingPeriod = await db.query('returns', columns: ['id', 'status'],
      where: 'taxpayer_id = ? AND period = ?',
      whereArgs: [data['taxpayer_id'], data['period']]);
    if (existingPeriod.any((row) => row['status'] == 'Submitted')) {
      throw StateError('A submitted return already exists for this tax period.');
    }
    final existing = await db.query('returns', columns: ['id'],
      where: 'taxpayer_id = ? AND period = ? AND status = ?',
      whereArgs: [data['taxpayer_id'], data['period'], 'Draft'], limit: 1);
    if (existing.isNotEmpty) {
      final id = existing.first['id'] as int;
      await db.update('returns', data, where: 'id = ?', whereArgs: [id]);
      return id;
    }
    return db.insert('returns', data);
  }

  Future<void> updateReturnRecord(int id, Map<String, dynamic> data) async {
    await (await database).update('returns', data, where: 'id = ?', whereArgs: [id]);
    await _syncCreditBalance(data, id);
  }

  Future<bool> returnPeriodExists(int taxpayerId, String period) async {
    final found = await (await database).query('returns', columns:['id'], where:'taxpayer_id = ? AND period = ?', whereArgs:[taxpayerId, period], limit:1);
    return found.isNotEmpty;
  }

  Future<void> _syncCreditBalance(Map<String, dynamic> data, int returnId) async {
    if (data['status'] != 'Submitted') return;
    final form = jsonDecode(data['form_data'] as String? ?? '{}') as Map<String, dynamic>;
    final lines = Map<String, dynamic>.from(form['lines'] as Map? ?? {});
    final balance = (lines['21'] as num?)?.toDouble() ?? 0;
    await (await database).insert('tax_credit_balances', {
      'taxpayer_id': data['taxpayer_id'],
      'period': data['period'],
      'amount': balance,
      'source_return_id': returnId,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Gets the unused eligible credit from the immediately preceding submitted month.
  Future<double> previousPeriodCredit(int taxpayerId, String period) async {
    final match = RegExp(r'^([0-9]{4})-(0[1-9]|1[0-2])$').firstMatch(period);
    if (match == null) return 0;
    var year = int.parse(match.group(1)!);
    var month = int.parse(match.group(2)!)-1;
    if (month == 0) { month=12; year--; }
    final previous = '${year.toString().padLeft(4,'0')}-${month.toString().padLeft(2,'0')}';
    final rows = await (await database).query('tax_credit_balances', columns:['amount'],
      where:'taxpayer_id = ? AND period = ?', whereArgs:[taxpayerId,previous], limit:1);
    return rows.isEmpty ? 0 : (rows.first['amount'] as num?)?.toDouble() ?? 0;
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

  /// Gets only the administrator-configured rate for this CPC code.
  Future<double?> cpcTaxRate(String cpcCode) async {
    final code = cpcCode.trim();
    if (code.isEmpty) return null;
    final rows = await (await database).query('cpc_tax_rates', columns: ['rate_percent'],
      where: 'cpc_code = ?', whereArgs: [code], limit: 1);
    return rows.isEmpty ? null : (rows.first['rate_percent'] as num).toDouble();
  }

  Future<List<Map<String, dynamic>>> allCpcTaxRates() async =>
      (await database).query('cpc_tax_rates', orderBy: 'cpc_code COLLATE NOCASE');

  Future<void> saveCpcTaxRate({required String code, required String version,
      required String description, required double rate, int? adminId}) async {
    final normalized = code.trim();
    if (!RegExp(r'^[0-9]{5}$').hasMatch(normalized)) {
      throw ArgumentError('CPC code must be a five-digit service subclass');
    }
    if (!rate.isFinite || rate < 0 || rate > 100 || rate == 15) {
      throw ArgumentError('Configure only rates below or above 15%; exactly 15% is the default');
    }
    await (await database).insert('cpc_tax_rates', {
      'cpc_code': normalized,
      'cpc_version': version.trim().isEmpty ? 'UN CPC Version 1.1' : version.trim(),
      'description': description.trim(),
      'rate_percent': rate,
      'updated_at': DateTime.now().toIso8601String(),
      'updated_by': adminId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteCpcTaxRate(String code) async {
    await (await database).delete('cpc_tax_rates',
      where: 'cpc_code = ?', whereArgs: [code.trim()]);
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

  Future<Map<String, dynamic>?> taxpayerById(int id) async {
    final rows = await (await database).query('taxpayers', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> submitParticularUpdate({required int taxpayerId, required Map<String, String> requestedParticulars, required String reason}) async {
    final db = await database;
    final reference = 'PU-' + DateTime.now().millisecondsSinceEpoch.toString();
    return db.insert('particular_update_applications', {
      'taxpayer_id': taxpayerId, 'application_number': reference,
      'requested_particulars': jsonEncode(requestedParticulars), 'reason': reason.trim(),
      'status': 'Pending', 'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> particularUpdateApplications(int taxpayerId) async =>
      (await database).query('particular_update_applications', where: 'taxpayer_id = ?', whereArgs: [taxpayerId], orderBy: 'id DESC');

  Future<List<Map<String, dynamic>>> allParticularUpdateApplications() async {
    final db = await database;
    final requests = await db.query('particular_update_applications', orderBy: 'id DESC');
    final result = <Map<String, dynamic>>[];
    for (final request in requests) {
      final taxpayer = await taxpayerById(request['taxpayer_id'] as int);
      result.add({...request, 'taxpayer_name': taxpayer?['name'] ?? 'Unknown', 'taxpayer_ntn': taxpayer?['ntn'] ?? ''});
    }
    return result;
  }

  Future<void> reviewParticularUpdate(int id, String decision) async {
    if (!['Approved', 'Rejected'].contains(decision)) throw ArgumentError('Invalid decision');
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('particular_update_applications', where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty || rows.first['status'] != 'Pending') throw StateError('This application is no longer pending.');
      if (decision == 'Approved') {
        final request = rows.first;
        final requested = Map<String, dynamic>.from(jsonDecode(request['requested_particulars'] as String) as Map);
        final taxpayerRows = await txn.query('taxpayers', where: 'id = ?', whereArgs: [request['taxpayer_id']], limit: 1);
        if (taxpayerRows.isEmpty) throw StateError('Taxpayer record not found.');
        final taxpayer = taxpayerRows.first;
        final registration = Map<String, dynamic>.from(jsonDecode(taxpayer['registration_data'] as String? ?? '{}') as Map);
        final address = Map<String, dynamic>.from(registration['address'] as Map? ?? {});
        final contact = Map<String, dynamic>.from(registration['contact'] as Map? ?? {});
        final updates = <String, Object?>{};
        for (final entry in requested.entries) {
          switch (entry.key) {
            case 'Registered person name': registration['registeredName'] = entry.value; updates['name'] = entry.value; break;
            case 'Business / trade name': registration['tradeName'] = entry.value; updates['business_name'] = entry.value; break;
            case 'NTN / CNIC / incorporation number': registration['cnic'] = entry.value; updates['ntn'] = entry.value; break;
            case 'Contact phone': contact['phone'] = entry.value; updates['phone'] = entry.value; break;
            case 'Registered business address': {
              address..clear()..['line'] = entry.value;
              updates['address'] = entry.value;
              break;
            }
            case 'Principal taxable service': registration['principalService'] = entry.value; break;
            case 'CPC service code': registration['serviceCode'] = entry.value; break;
            case 'Bank account number':
              final accounts = (registration['bankAccounts'] as List? ?? []).map((v) => Map<String, dynamic>.from(v as Map)).toList();
              if (accounts.isEmpty) accounts.add({'account': entry.value}); else accounts.first['account'] = entry.value;
              registration['bankAccounts'] = accounts; break;
            case 'Bank account title':
              final accounts = (registration['bankAccounts'] as List? ?? []).map((v) => Map<String, dynamic>.from(v as Map)).toList();
              if (accounts.isEmpty) accounts.add({'title': entry.value}); else accounts.first['title'] = entry.value;
              registration['bankAccounts'] = accounts; break;
            case 'Bank name':
              final accounts = (registration['bankAccounts'] as List? ?? []).map((v) => Map<String, dynamic>.from(v as Map)).toList();
              if (accounts.isEmpty) accounts.add({'bank': entry.value}); else accounts.first['bank'] = entry.value;
              registration['bankAccounts'] = accounts; break;
          }
        }
        registration['address'] = address;
        registration['contact'] = contact;
        updates['registration_data'] = jsonEncode(registration);
        if (updates.isNotEmpty) await txn.update('taxpayers', updates, where: 'id = ?', whereArgs: [request['taxpayer_id']]);
      }
      await txn.update('particular_update_applications', {
        'status': decision, 'reviewed_at': DateTime.now().toIso8601String(),
      }, where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> updateNotice(int id, String status) async {
    await (await database).update('notices', {'status':status}, where:'id = ?', whereArgs:[id]);
  }

}
).hasMatch(normalized)) throw ArgumentError('A five-digit CPC subclass code is required.');
    if (!rate.isFinite || rate < 0 || rate > 100) throw ArgumentError('Tax rate must be between 0 and 100 percent.');
    await (await database).insert('cpc_tax_rates', {
      'cpc_code': normalized, 'cpc_version': version.trim(), 'description': description.trim(),
      'rate_percent': rate, 'updated_at': DateTime.now().toIso8601String(), 'updated_by': adminId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteCpcTaxRate(String code) async =>
      (await database).delete('cpc_tax_rates', where: 'cpc_code = ?', whereArgs: [code.trim()]);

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

  Future<Map<String, dynamic>?> taxpayerById(int id) async {
    final rows = await (await database).query('taxpayers', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> submitParticularUpdate({required int taxpayerId, required Map<String, String> requestedParticulars, required String reason}) async {
    final db = await database;
    final reference = 'PU-' + DateTime.now().millisecondsSinceEpoch.toString();
    return db.insert('particular_update_applications', {
      'taxpayer_id': taxpayerId, 'application_number': reference,
      'requested_particulars': jsonEncode(requestedParticulars), 'reason': reason.trim(),
      'status': 'Pending', 'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> particularUpdateApplications(int taxpayerId) async =>
      (await database).query('particular_update_applications', where: 'taxpayer_id = ?', whereArgs: [taxpayerId], orderBy: 'id DESC');

  Future<List<Map<String, dynamic>>> allParticularUpdateApplications() async {
    final db = await database;
    final requests = await db.query('particular_update_applications', orderBy: 'id DESC');
    final result = <Map<String, dynamic>>[];
    for (final request in requests) {
      final taxpayer = await taxpayerById(request['taxpayer_id'] as int);
      result.add({...request, 'taxpayer_name': taxpayer?['name'] ?? 'Unknown', 'taxpayer_ntn': taxpayer?['ntn'] ?? ''});
    }
    return result;
  }

  Future<void> reviewParticularUpdate(int id, String decision) async {
    if (!['Approved', 'Rejected'].contains(decision)) throw ArgumentError('Invalid decision');
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('particular_update_applications', where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty || rows.first['status'] != 'Pending') throw StateError('This application is no longer pending.');
      if (decision == 'Approved') {
        final request = rows.first;
        final requested = Map<String, dynamic>.from(jsonDecode(request['requested_particulars'] as String) as Map);
        final taxpayerRows = await txn.query('taxpayers', where: 'id = ?', whereArgs: [request['taxpayer_id']], limit: 1);
        if (taxpayerRows.isEmpty) throw StateError('Taxpayer record not found.');
        final taxpayer = taxpayerRows.first;
        final registration = Map<String, dynamic>.from(jsonDecode(taxpayer['registration_data'] as String? ?? '{}') as Map);
        final address = Map<String, dynamic>.from(registration['address'] as Map? ?? {});
        final contact = Map<String, dynamic>.from(registration['contact'] as Map? ?? {});
        final updates = <String, Object?>{};
        for (final entry in requested.entries) {
          switch (entry.key) {
            case 'Registered person name': registration['registeredName'] = entry.value; updates['name'] = entry.value; break;
            case 'Business / trade name': registration['tradeName'] = entry.value; updates['business_name'] = entry.value; break;
            case 'NTN / CNIC / incorporation number': registration['cnic'] = entry.value; updates['ntn'] = entry.value; break;
            case 'Contact phone': contact['phone'] = entry.value; updates['phone'] = entry.value; break;
            case 'Registered business address': {
              address..clear()..['line'] = entry.value;
              updates['address'] = entry.value;
              break;
            }
            case 'Principal taxable service': registration['principalService'] = entry.value; break;
            case 'CPC service code': registration['serviceCode'] = entry.value; break;
            case 'Bank account number':
              final accounts = (registration['bankAccounts'] as List? ?? []).map((v) => Map<String, dynamic>.from(v as Map)).toList();
              if (accounts.isEmpty) accounts.add({'account': entry.value}); else accounts.first['account'] = entry.value;
              registration['bankAccounts'] = accounts; break;
            case 'Bank account title':
              final accounts = (registration['bankAccounts'] as List? ?? []).map((v) => Map<String, dynamic>.from(v as Map)).toList();
              if (accounts.isEmpty) accounts.add({'title': entry.value}); else accounts.first['title'] = entry.value;
              registration['bankAccounts'] = accounts; break;
            case 'Bank name':
              final accounts = (registration['bankAccounts'] as List? ?? []).map((v) => Map<String, dynamic>.from(v as Map)).toList();
              if (accounts.isEmpty) accounts.add({'bank': entry.value}); else accounts.first['bank'] = entry.value;
              registration['bankAccounts'] = accounts; break;
          }
        }
        registration['address'] = address;
        registration['contact'] = contact;
        updates['registration_data'] = jsonEncode(registration);
        if (updates.isNotEmpty) await txn.update('taxpayers', updates, where: 'id = ?', whereArgs: [request['taxpayer_id']]);
      }
      await txn.update('particular_update_applications', {
        'status': decision, 'reviewed_at': DateTime.now().toIso8601String(),
      }, where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> updateNotice(int id, String status) async {
    await (await database).update('notices', {'status':status}, where:'id = ?', whereArgs:[id]);
  }

}
