import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

enum SessionState { idle, working, onBreak, completed }

typedef RecordRow = Map<String, Object?>;

class WorkStore {
  WorkStore(this.database);

  final Database database;

  static Future<WorkStore> open({
    DatabaseFactory? factory,
    String? filename,
  }) async {
    final driver = factory ?? databaseFactory;
    final db = await driver.openDatabase(
      filename ?? path.join(await driver.getDatabasesPath(), 'work-hours.db'),
      options: OpenDatabaseOptions(
        version: 3,
        onUpgrade: (db, from, _) async {
          if (from < 2) {
            await db.execute(
              "ALTER TABLE jobs ADD COLUMN employer TEXT NOT NULL DEFAULT ''",
            );
            await db.execute(
              'ALTER TABLE jobs ADD COLUMN color INTEGER NOT NULL DEFAULT 0',
            );
            await db.execute(
              'ALTER TABLE jobs ADD COLUMN default_paid INTEGER NOT NULL DEFAULT 0',
            );
            await _createSettings(db);
          }
          if (from < 3) await _createDiagnostics(db);
        },
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE jobs (
              id INTEGER PRIMARY KEY, name TEXT NOT NULL,
              rate INTEGER NOT NULL DEFAULT 0 CHECK(rate >= 0),
              currency TEXT NOT NULL DEFAULT 'USD',
              weekly_seconds INTEGER NOT NULL DEFAULT 144000,
              daily_seconds INTEGER NOT NULL DEFAULT 0,
              multiplier INTEGER NOT NULL DEFAULT 1500,
              archived INTEGER NOT NULL DEFAULT 0,
              employer TEXT NOT NULL DEFAULT '',
              color INTEGER NOT NULL DEFAULT 0,
              default_paid INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.execute('''
            CREATE TABLE sessions (
              id INTEGER PRIMARY KEY,
              job INTEGER NOT NULL REFERENCES jobs(id),
              job_name TEXT NOT NULL, rate INTEGER NOT NULL, currency TEXT NOT NULL,
              weekly_seconds INTEGER NOT NULL, daily_seconds INTEGER NOT NULL,
              multiplier INTEGER NOT NULL, started INTEGER NOT NULL,
              ended INTEGER CHECK(ended IS NULL OR ended > started),
              zone TEXT NOT NULL, notes TEXT NOT NULL DEFAULT '',
              source TEXT NOT NULL CHECK(source IN ('timer', 'manual')),
              boot INTEGER, elapsed INTEGER
            )
          ''');
          await db.execute(
            'CREATE UNIQUE INDEX single_active_session ON sessions((1)) WHERE ended IS NULL',
          );
          await db.execute(
            'CREATE UNIQUE INDEX session_identity ON sessions(job, started, ended)',
          );
          await db.execute('CREATE INDEX session_started ON sessions(started)');
          await db.execute('''
            CREATE TABLE breaks (
              id INTEGER PRIMARY KEY, session INTEGER NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
              started INTEGER NOT NULL, ended INTEGER CHECK(ended IS NULL OR ended > started),
              paid INTEGER NOT NULL CHECK(paid IN (0, 1))
            )
          ''');
          await db.execute(
            'CREATE INDEX breaks_session ON breaks(session, started)',
          );
          await db.execute(
            'CREATE UNIQUE INDEX single_open_break ON breaks(session) WHERE ended IS NULL',
          );
          await _createSettings(db);
          await _createDiagnostics(db);
          await db.insert('jobs', {'name': 'Work'});
        },
      ),
    );
    return WorkStore(db);
  }

  Future<List<RecordRow>> jobs() =>
      database.query('jobs', orderBy: 'archived, id');

  static Future<void> _createSettings(DatabaseExecutor db) => db.execute(
    'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );

  static Future<void> _createDiagnostics(DatabaseExecutor db) => db.execute(
    'CREATE TABLE diagnostics (event TEXT PRIMARY KEY, count INTEGER NOT NULL)',
  );

  Future<void> incrementDiagnostic(String event) =>
      database.transaction((tx) async {
        final prefs = await tx.query(
          'settings',
          where: "key = 'diagnostics' AND value = 'on'",
        );
        if (prefs.isEmpty) return;
        await tx.insert('diagnostics', {
          'event': event,
          'count': 0,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await tx.rawUpdate(
          'UPDATE diagnostics SET count = count + 1 WHERE event = ?',
          [event],
        );
      });

  Future<void> setDiagnostics(bool enabled) => database.transaction((tx) async {
    await tx.insert('settings', {
      'key': 'diagnostics',
      'value': enabled ? 'on' : 'off',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    if (!enabled) await tx.delete('diagnostics');
  });

  Future<String?> preference(String key) async =>
      (await database.query(
            'settings',
            where: 'key = ?',
            whereArgs: [key],
          )).firstOrNull?['value']
          as String?;

  Future<void> setPreference(String key, String value) async {
    await database.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> clearRecords() => database.transaction((tx) async {
    if (await active(tx) != null) {
      throw StateError('Clock out before deleting your work data.');
    }
    await tx.delete('sessions');
    await tx.delete('jobs');
    await tx.insert('jobs', {'name': 'Work'});
  });

  Future<void> editJob(
    int? id,
    String name,
    int rate,
    String currency,
    int weeklySeconds, {
    int dailySeconds = 0,
    int multiplier = 1500,
    String employer = '',
    int color = 0,
    bool defaultPaid = false,
    bool advanced = false,
  }) async {
    if (name.trim().isEmpty ||
        name.trim().length > 120 ||
        employer.trim().length > 120 ||
        rate < 0 ||
        rate > 9999999999 ||
        weeklySeconds < 0 ||
        weeklySeconds > 604800 ||
        dailySeconds < 0 ||
        dailySeconds > 86400 ||
        multiplier < 1000 ||
        multiplier > 10000 ||
        color < 0 ||
        color > 4 ||
        !{'USD', 'GBP', 'EUR', 'CAD', 'AUD', 'INR', 'BDT'}.contains(currency)) {
      throw StateError('Enter a valid job name, rate and overtime threshold.');
    }
    final changes = <String, Object?>{
      'name': name.trim(),
      'rate': rate,
      'currency': currency,
      'weekly_seconds': weeklySeconds,
      'employer': employer.trim(),
      'color': color,
      'default_paid': defaultPaid ? 1 : 0,
      if (advanced) 'daily_seconds': dailySeconds,
      if (advanced) 'multiplier': multiplier,
    };
    if (id == null) {
      if (!advanced) throw StateError('Adding a job requires Pro.');
      await database.insert('jobs', changes);
    } else {
      await database.update('jobs', changes, where: 'id = ?', whereArgs: [id]);
    }
  }

  Future<void> archiveJob(int id, bool archived, {required bool advanced}) =>
      database.transaction((tx) async {
        if (!archived && !advanced) {
          throw StateError('Restoring an archived job requires Pro.');
        }
        if (archived) {
          final rows = await tx.query(
            'jobs',
            columns: ['id'],
            where: 'archived = 0',
          );
          if (rows.length <= 1 && rows.any((row) => row['id'] == id)) {
            throw StateError('Keep at least one active job.');
          }
          if ((await active(tx))?['job'] == id) {
            throw StateError('Clock out before archiving this job.');
          }
        }
        await tx.update(
          'jobs',
          {'archived': archived ? 1 : 0},
          where: 'id = ?',
          whereArgs: [id],
        );
      });

  Future<RecordRow?> active([DatabaseExecutor? executor]) async {
    final rows = await (executor ?? database).rawQuery('''
      SELECT sessions.*, breaks.id AS break_id, breaks.started AS break_started, breaks.paid AS break_paid
      FROM sessions LEFT JOIN breaks ON breaks.session = sessions.id AND breaks.ended IS NULL
      WHERE sessions.ended IS NULL
    ''');
    return rows.firstOrNull;
  }

  Future<List<RecordRow>> completed() => database.query(
    'sessions',
    where: 'ended IS NOT NULL',
    orderBy: 'started, id',
  );
  Future<Map<int, List<RecordRow>>> completedBreaks() async {
    final rows = await database.rawQuery('''
      SELECT breaks.* FROM breaks JOIN sessions ON sessions.id = breaks.session
      WHERE sessions.ended IS NOT NULL ORDER BY breaks.session, breaks.started
    ''');
    final result = <int, List<RecordRow>>{};
    for (final row in rows) {
      (result[row['session'] as int] ??= []).add(row);
    }
    return result;
  }

  Future<List<RecordRow>> breaks(int session) => database.query(
    'breaks',
    where: 'session = ?',
    whereArgs: [session],
    orderBy: 'started',
  );

  Future<RecordRow> _snapshot(Transaction tx, int job) async {
    final row = (await tx.query(
      'jobs',
      where: 'id = ? AND archived = 0',
      whereArgs: [job],
    )).firstOrNull;
    if (row == null) throw StateError('Choose an active job.');
    return {
      'job': job,
      'job_name': row['name'],
      'rate': row['rate'],
      'currency': row['currency'],
      'weekly_seconds': row['weekly_seconds'],
      'daily_seconds': row['daily_seconds'],
      'multiplier': row['multiplier'],
    };
  }

  Future<void> clockIn(
    int job,
    int now,
    String zone, {
    int? boot,
    int? elapsed,
  }) => database.transaction((tx) async {
    if (await active(tx) != null) {
      throw StateError('A shift is already active.');
    }
    await tx.insert('sessions', {
      ...await _snapshot(tx, job),
      'started': now,
      'zone': zone,
      'source': 'timer',
      'boot': boot,
      'elapsed': elapsed,
    });
  });

  Future<RecordRow> _requireActive(
    Transaction tx,
    int now,
    int? expectedSession,
  ) async {
    final shift = await active(tx);
    if (shift == null) throw StateError('Clock in first.');
    if (expectedSession != null && shift['id'] != expectedSession) {
      throw StateError('The active shift changed. Try again.');
    }
    if (now <= (shift['started'] as int)) {
      throw StateError('The operation must occur after clock-in.');
    }
    final previous = await tx.rawQuery(
      'SELECT MAX(ended) AS last FROM breaks WHERE session = ?',
      [shift['id']],
    );
    final last = previous.single['last'] as int?;
    if (last != null && now < last) {
      throw StateError(
        'This time is earlier than the end of the previous break.',
      );
    }
    return shift;
  }

  Future<void> startBreak(int now, bool paid, {int? expectedSession}) =>
      database.transaction((tx) async {
        final shift = await _requireActive(tx, now, expectedSession);
        if (shift['break_id'] != null) {
          throw StateError('End the current break first.');
        }
        await tx.insert('breaks', {
          'session': shift['id'],
          'started': now,
          'paid': paid ? 1 : 0,
        });
      });

  Future<void> endBreak(int now, {int? expectedSession}) =>
      database.transaction((tx) async {
        final shift = await _requireActive(tx, now, expectedSession);
        await _closeBreak(tx, shift, now);
      });

  Future<void> _closeBreak(Transaction tx, RecordRow shift, int now) async {
    final id = shift['break_id'];
    if (id == null) throw StateError('There is no active break.');
    if (now <= (shift['break_started'] as int)) {
      throw StateError('The break end must follow its start.');
    }
    await tx.update('breaks', {'ended': now}, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> clockOut(
    int now, {
    int? expectedSession,
  }) => database.transaction((tx) async {
    final shift = await _requireActive(tx, now, expectedSession);
    if (shift['break_id'] != null) await _closeBreak(tx, shift, now);
    await tx.update(
      'sessions',
      {'ended': now},
      where: 'id = ?',
      whereArgs: [shift['id']],
    );
    final deduction = await tx.rawQuery(
      'SELECT COALESCE(SUM(ended - started), 0) AS unpaid FROM breaks WHERE session = ? AND paid = 0',
      [shift['id']],
    );
    return deduction.single['unpaid'] as int;
  });

  Future<void> saveManual({
    int? id,
    required int job,
    required int start,
    required int end,
    required String zone,
    required String notes,
    required List<WorkBreak> entries,
  }) => database.transaction((tx) async {
    if (end <= start) throw StateError('End time must follow start time.');
    final ordered = [...entries]..sort((a, b) => a.start.compareTo(b.start));
    var previous = start;
    for (final entry in ordered) {
      if (entry.start < previous ||
          entry.end <= entry.start ||
          entry.end > end) {
        throw StateError(
          'Breaks must fall within the shift and cannot overlap.',
        );
      }
      previous = entry.end;
    }
    final duplicate = await tx.query(
      'sessions',
      where: 'job = ? AND started = ? AND ended = ? AND id != ?',
      whereArgs: [job, start, end, id ?? -1],
      limit: 1,
    );
    if (duplicate.isNotEmpty) {
      throw StateError('This shift is already recorded.');
    }
    final times = {
      'started': start,
      'ended': end,
      'zone': zone,
      'notes': notes,
    };
    final session =
        id ??
        await tx.insert('sessions', {
          ...await _snapshot(tx, job),
          ...times,
          'source': 'manual',
        });
    if (id != null) {
      final affected = await tx.update(
        'sessions',
        times,
        where: 'id = ? AND job = ? AND ended IS NOT NULL',
        whereArgs: [id, job],
      );
      if (affected != 1) {
        throw StateError('This completed shift is no longer available.');
      }
      await tx.delete('breaks', where: 'session = ?', whereArgs: [id]);
    }
    for (final entry in ordered) {
      await tx.insert('breaks', {
        'session': session,
        'started': entry.start,
        'ended': entry.end,
        'paid': entry.paid ? 1 : 0,
      });
    }
  });

  Future<void> delete(int id) async {
    await database.delete(
      'sessions',
      where: 'id = ? AND ended IS NOT NULL',
      whereArgs: [id],
    );
  }
}

class WorkBreak {
  const WorkBreak(this.start, this.end, this.paid);
  final int start;
  final int end;
  final bool paid;
}

SessionState sessionState(RecordRow? row) {
  if (row == null) return SessionState.idle;
  if (row['ended'] != null) return SessionState.completed;
  return row['break_id'] == null ? SessionState.working : SessionState.onBreak;
}
