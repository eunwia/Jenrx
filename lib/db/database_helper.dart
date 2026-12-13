import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/medication.dart';
import '../models/med_log.dart';
import '../models/appointment.dart';

class DatabaseHelper {
  DatabaseHelper._privateConstructor();
  static final DatabaseHelper instance = DatabaseHelper._privateConstructor();

  static const int _dbVersion = 13;
  static Database? _database;
  static int? _openedVersion;

  Future<Database> get database async {
    if (_database != null && _openedVersion == _dbVersion) return _database!;
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
    _database = await _initDatabase();
    _openedVersion = _dbVersion;
    return _database!;
  }

  Future<String> getDatabaseFilePath() async {
    return join(await getDatabasesPath(), 'med_tracker.db');
  }

  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
      _openedVersion = null;
    }
  }

  Future<Database> _initDatabase() async {
    String path = await getDatabaseFilePath();
    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE medications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        dosage TEXT NOT NULL,
        times TEXT NOT NULL,
        frequency TEXT NOT NULL,
        is_archived INTEGER NOT NULL DEFAULT 0,
        icon TEXT NOT NULL DEFAULT 'pill',
        purpose TEXT NOT NULL DEFAULT '',
        color TEXT NOT NULL DEFAULT '1565F5'
      )
    ''');

    await db.execute('''
      CREATE TABLE logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medication_id INTEGER NOT NULL,
        scheduled_time TEXT NOT NULL,
        taken_at TEXT,
        log_date TEXT NOT NULL,
        FOREIGN KEY (medication_id) REFERENCES medications (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE bp_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        log_date TEXT NOT NULL,
        log_time TEXT NOT NULL,
        systolic INTEGER NOT NULL,
        diastolic INTEGER NOT NULL,
        pulse INTEGER,
        note TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE albums (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT,
        date_created TEXT NOT NULL,
        color TEXT NOT NULL DEFAULT '1565F5',
        parent_id INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE album_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        album_id INTEGER NOT NULL,
        image_path TEXT NOT NULL,
        date_added TEXT NOT NULL,
        label TEXT,
        FOREIGN KEY (album_id) REFERENCES albums (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE medicine_stock (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        unit TEXT NOT NULL,
        date_bought TEXT NOT NULL,
        medication_id INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE appointments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        hospital TEXT NOT NULL,
        doctor TEXT,
        date TEXT NOT NULL,
        time TEXT NOT NULL,
        location TEXT,
        notes TEXT,
        reminder_minutes INTEGER DEFAULT 60
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute("ALTER TABLE medications ADD COLUMN icon TEXT DEFAULT 'pill'");
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE bp_logs (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          log_date TEXT NOT NULL,
          log_time TEXT NOT NULL,
          systolic INTEGER NOT NULL,
          diastolic INTEGER NOT NULL,
          pulse INTEGER
        )
      ''');
    }
    if (oldVersion < 4) {
      await db.execute("ALTER TABLE bp_logs ADD COLUMN note TEXT");
    }
    if (oldVersion < 6) {
      await db.execute('''
        CREATE TABLE albums (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          description TEXT,
          date_created TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE album_items (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          album_id INTEGER NOT NULL,
          image_path TEXT NOT NULL,
          date_added TEXT NOT NULL,
          FOREIGN KEY (album_id) REFERENCES albums (id)
        )
      ''');
    }
    if (oldVersion < 7) {
      await db.execute('''
        CREATE TABLE medicine_stock (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          quantity INTEGER NOT NULL,
          unit TEXT NOT NULL,
          date_bought TEXT NOT NULL,
          medication_id INTEGER
        )
      ''');
    }
    if (oldVersion < 8) {
      await db.execute("ALTER TABLE albums ADD COLUMN color TEXT DEFAULT '1565F5'");
    }
    if (oldVersion < 9) {
      await db.execute("ALTER TABLE medications ADD COLUMN purpose TEXT DEFAULT ''");
    }
    if (oldVersion < 10) {
      await db.execute("ALTER TABLE medications ADD COLUMN color TEXT DEFAULT '1565F5'");
    }
    if (oldVersion < 11) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS appointments (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          hospital TEXT NOT NULL,
          doctor TEXT,
          date TEXT NOT NULL,
          time TEXT NOT NULL,
          location TEXT,
          notes TEXT,
          reminder_minutes INTEGER DEFAULT 60
        )
      ''');
    }
    if (oldVersion < 12) {
      await db.execute("ALTER TABLE albums ADD COLUMN parent_id INTEGER");
    }
    if (oldVersion < 13) {
      await db.execute("ALTER TABLE album_items ADD COLUMN label TEXT");
    }
  }

  // --- Medications ---

  Future<int> insertMedication(Medication med) async {
    final db = await database;
    return await db.insert('medications', med.toMap());
  }

  Future<List<Medication>> getActiveMedications() async {
    final db = await database;
    final maps = await db.query('medications', where: 'is_archived = 0');
    return maps.map((m) => Medication.fromMap(m)).toList();
  }

  Future<void> updateMedication(Medication med) async {
    final db = await database;
    await db.update('medications', med.toMap(),
        where: 'id = ?', whereArgs: [med.id]);
  }

  Future<void> archiveMedication(int id) async {
    final db = await database;
    await db.update('medications', {'is_archived': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  // --- Logs ---

  Future<int> insertLog(MedLog log) async {
    final db = await database;
    return await db.insert('logs', log.toMap());
  }

  Future<void> markTaken(int logId, String takenAt) async {
    final db = await database;
    final rows = await db.query(
      'logs',
      columns: ['medication_id', 'taken_at'],
      where: 'id = ?',
      whereArgs: [logId],
      limit: 1,
    );
    final wasTaken = rows.isNotEmpty && rows.first['taken_at'] != null;
    final medId = rows.isNotEmpty ? rows.first['medication_id'] as int? : null;

    await db.update('logs', {'taken_at': takenAt},
        where: 'id = ?', whereArgs: [logId]);

    if (!wasTaken && medId != null) {
      final stocks = await db.query(
        'medicine_stock',
        where: 'medication_id = ? AND quantity > 0',
        whereArgs: [medId],
        orderBy: 'date_bought ASC, id ASC',
        limit: 1,
      );
      if (stocks.isNotEmpty) {
        final stockId = stocks.first['id'] as int;
        final currentQty = stocks.first['quantity'] as int;
        await db.update(
          'medicine_stock',
          {'quantity': (currentQty - 1).clamp(0, 999999)},
          where: 'id = ?',
          whereArgs: [stockId],
        );
      }
    }
  }

  Future<void> undoTaken(int logId) async {
    final db = await database;
    final rows = await db.query(
      'logs',
      columns: ['medication_id', 'taken_at'],
      where: 'id = ?',
      whereArgs: [logId],
      limit: 1,
    );
    final wasTaken = rows.isNotEmpty && rows.first['taken_at'] != null;
    final medId = rows.isNotEmpty ? rows.first['medication_id'] as int? : null;

    await db.update('logs', {'taken_at': null},
        where: 'id = ?', whereArgs: [logId]);

    if (wasTaken && medId != null) {
      final stocks = await db.query(
        'medicine_stock',
        where: 'medication_id = ?',
        whereArgs: [medId],
        orderBy: 'date_bought ASC, id ASC',
        limit: 1,
      );
      if (stocks.isNotEmpty) {
        final stockId = stocks.first['id'] as int;
        final currentQty = stocks.first['quantity'] as int;
        await db.update(
          'medicine_stock',
          {'quantity': currentQty + 1},
          where: 'id = ?',
          whereArgs: [stockId],
        );
      }
    }
  }

  Future<void> deleteLog(int id) async {
    final db = await database;
    await db.delete('logs', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<MedLog>> getLogsForDate(String date) async {
    final db = await database;
    final maps = await db.query('logs', where: 'log_date = ?', whereArgs: [date]);
    return maps.map((m) => MedLog.fromMap(m)).toList();
  }

  String formatDate(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> ensureLogsForToday() async {
    final db = await database;
    final today = DateTime.now();
    final todayStr = formatDate(today);
    final weekday = today.weekday.toString();

    final meds = await getActiveMedications();
    for (final med in meds) {
      final scheduledToday = med.frequency == 'daily' ||
          med.frequency.split(',').contains(weekday);
      if (!scheduledToday) continue;

      for (final time in med.timeList) {
        final existing = await db.query('logs',
            where: 'medication_id = ? AND scheduled_time = ? AND log_date = ?',
            whereArgs: [med.id, time, todayStr]);
        if (existing.isEmpty) {
          await insertLog(MedLog(
            medicationId: med.id!,
            scheduledTime: time,
            logDate: todayStr,
          ));
        }
      }
    }
  }

  Future<Map<String, String>> getComplianceForMonth(int year, int month) async {
    final db = await database;
    final start = '$year-${month.toString().padLeft(2, '0')}-01';
    final end = '$year-${month.toString().padLeft(2, '0')}-31';

    final logs = await db.query('logs',
        where: 'log_date >= ? AND log_date <= ?',
        whereArgs: [start, end]);

    final logsByDate = <String, List<Map<String, dynamic>>>{};
    for (final l in logs) {
      final date = l['log_date'] as String;
      logsByDate.putIfAbsent(date, () => []).add(l);
    }

    final result = <String, String>{};
    for (final entry in logsByDate.entries) {
      final total = entry.value.length;
      final taken = entry.value.where((l) => l['taken_at'] != null).length;
      if (taken == total && total > 0) {
        result[entry.key] = 'green';
      } else if (taken > 0) {
        result[entry.key] = 'yellow';
      } else {
        result[entry.key] = 'red';
      }
    }
    return result;
  }

  // --- Blood Pressure ---

  Future<int> insertBp(String date, String time, int sys, int dia, int? pulse, String? note) async {
    final db = await database;
    return db.insert('bp_logs', {
      'log_date': date,
      'log_time': time,
      'systolic': sys,
      'diastolic': dia,
      'pulse': pulse,
      'note': note,
    });
  }

  Future<List<Map<String, dynamic>>> getBpForDate(String date) async {
    final db = await database;
    return db.query('bp_logs', where: 'log_date = ?', whereArgs: [date], orderBy: 'log_time DESC');
  }

  Future<List<Map<String, dynamic>>> getRecentBp({int limit = 10}) async {
    final db = await database;
    return db.query('bp_logs', orderBy: 'log_date DESC, log_time DESC', limit: limit);
  }

  Future<void> updateBp(int id, int sys, int dia, int? pulse, String? note) async {
    final db = await database;
    await db.update('bp_logs', {
      'systolic': sys, 'diastolic': dia, 'pulse': pulse, 'note': note,
    }, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteBp(int id) async {
    final db = await database;
    await db.delete('bp_logs', where: 'id = ?', whereArgs: [id]);
  }

  // --- Albums (Prescriptions / Lab Results) ---

  Future<int> insertAlbum(
    String title,
    String? desc,
    String date,
    String color, {
    int? parentId,
  }) async {
    final db = await database;
    return db.insert('albums', {
      'title': title,
      'description': desc,
      'date_created': date,
      'color': color,
      'parent_id': parentId,
    });
  }

  Future<List<Map<String, dynamic>>> getAlbums({int? parentId}) async {
    final db = await database;
    if (parentId == null) {
      return db.query(
        'albums',
        where: 'parent_id IS NULL',
        orderBy: 'date_created DESC, id DESC',
      );
    }
    return db.query(
      'albums',
      where: 'parent_id = ?',
      whereArgs: [parentId],
      orderBy: 'date_created DESC, id DESC',
    );
  }

  Future<int> getTotalPhotoCount() async {
    final db = await database;
    final rows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM album_items');
    return (rows.first['cnt'] as int?) ?? 0;
  }

  Future<Map<int, Map<String, dynamic>>> getAlbumSummaries() async {
    final db = await database;
    final photoRows = await db.rawQuery('''
      SELECT a.album_id AS album_id, a.cnt AS cnt, i.image_path AS cover
      FROM (SELECT album_id, COUNT(*) AS cnt, MAX(id) AS last_id
            FROM album_items GROUP BY album_id) a
      JOIN album_items i ON i.id = a.last_id
    ''');
    final subRows = await db.rawQuery('''
      SELECT parent_id AS album_id, COUNT(*) AS sub_cnt
      FROM albums
      WHERE parent_id IS NOT NULL
      GROUP BY parent_id
    ''');

    final map = <int, Map<String, dynamic>>{};
    for (final r in photoRows) {
      final id = r['album_id'] as int;
      map[id] = {
        'count': r['cnt'] as int,
        'cover': r['cover'],
        'subCount': 0,
      };
    }
    for (final r in subRows) {
      final id = r['album_id'] as int;
      final existing = map[id];
      if (existing != null) {
        existing['subCount'] = r['sub_cnt'] as int;
      } else {
        map[id] = {
          'count': 0,
          'cover': null,
          'subCount': r['sub_cnt'] as int,
        };
      }
    }
    return map;
  }

  Future<void> updateAlbum(int id, String title, String? desc, String color) async {
    final db = await database;
    await db.update('albums', {'title': title, 'description': desc, 'color': color}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteAlbum(int id) async {
    final db = await database;
    // Recursively delete any nested sub-albums and their photos first.
    final children = await db.query(
      'albums',
      columns: ['id'],
      where: 'parent_id = ?',
      whereArgs: [id],
    );
    for (final child in children) {
      await deleteAlbum(child['id'] as int);
    }
    await db.delete('album_items', where: 'album_id = ?', whereArgs: [id]);
    await db.delete('albums', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> insertAlbumItem(
    int albumId,
    String imagePath,
    String date, {
    String? label,
  }) async {
    final db = await database;
    return db.insert('album_items', {
      'album_id': albumId,
      'image_path': imagePath,
      'date_added': date,
      'label': (label != null && label.trim().isNotEmpty) ? label.trim() : null,
    });
  }

  Future<void> updateAlbumItemLabel(int id, String? label) async {
    final db = await database;
    await db.update(
      'album_items',
      {
        'label':
            (label != null && label.trim().isNotEmpty) ? label.trim() : null,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<Map<String, dynamic>>> getAlbumItems(int albumId) async {
    final db = await database;
    return db.query('album_items', where: 'album_id = ?', whereArgs: [albumId], orderBy: 'date_added DESC');
  }

  Future<List<Map<String, dynamic>>> getAllAlbums() async {
    final db = await database;
    return db.query('albums', orderBy: 'date_created DESC, id DESC');
  }

  Future<void> moveAlbumItems(List<int> itemIds, int targetAlbumId) async {
    if (itemIds.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final id in itemIds) {
      batch.update(
        'album_items',
        {'album_id': targetAlbumId},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteAlbumItems(List<int> itemIds) async {
    if (itemIds.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final id in itemIds) {
      batch.delete('album_items', where: 'id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteAlbumItem(int id) async {
    final db = await database;
    await db.delete('album_items', where: 'id = ?', whereArgs: [id]);
  }

  // --- Medicine Stock ---

  Future<int> insertStock(String name, int qty, String unit, String date, int? medId) async {
    final db = await database;
    return db.insert('medicine_stock', {
      'name': name, 'quantity': qty, 'unit': unit, 'date_bought': date, 'medication_id': medId,
    });
  }

  Future<List<Map<String, dynamic>>> getStock() async {
    final db = await database;
    return db.query('medicine_stock', orderBy: 'date_bought DESC');
  }

  Future<void> updateStockQuantity(int id, int qty) async {
    final db = await database;
    await db.update('medicine_stock', {'quantity': qty}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteStock(int id) async {
    final db = await database;
    await db.delete('medicine_stock', where: 'id = ?', whereArgs: [id]);
  }

  // --- Hospital Appointments ---

  Future<int> insertAppointment(Appointment appt) async {
    final db = await database;
    return db.insert('appointments', appt.toMap());
  }

  Future<void> updateAppointment(Appointment appt) async {
    final db = await database;
    await db.update('appointments', appt.toMap(),
        where: 'id = ?', whereArgs: [appt.id]);
  }

  Future<void> deleteAppointment(int id) async {
    final db = await database;
    await db.delete('appointments', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Appointment>> getAllAppointments() async {
    final db = await database;
    final rows = await db.query('appointments', orderBy: 'date ASC, time ASC');
    return rows.map((r) => Appointment.fromMap(r)).toList();
  }

  Future<List<Appointment>> getUpcomingAppointments() async {
    final db = await database;
    final today = formatDate(DateTime.now());
    final rows = await db.query(
      'appointments',
      where: 'date >= ?',
      whereArgs: [today],
      orderBy: 'date ASC, time ASC',
    );
    return rows.map((r) => Appointment.fromMap(r)).toList();
  }

  Future<List<Appointment>> getAppointmentsForDate(String date) async {
    final db = await database;
    final rows = await db.query(
      'appointments',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'time ASC',
    );
    return rows.map((r) => Appointment.fromMap(r)).toList();
  }

  Future<Set<String>> getAppointmentDatesForMonth(int year, int month) async {
    final db = await database;
    final start = '$year-${month.toString().padLeft(2, '0')}-01';
    final end = '$year-${month.toString().padLeft(2, '0')}-31';
    final rows = await db.query(
      'appointments',
      columns: ['date'],
      where: 'date >= ? AND date <= ?',
      whereArgs: [start, end],
    );
    return rows.map((r) => r['date'] as String).toSet();
  }
}
