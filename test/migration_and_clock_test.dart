import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import 'package:work_hours_tracker/features/tracking/local_time.dart';
import 'package:work_hours_tracker/features/tracking/store.dart';
import 'package:work_hours_tracker/main.dart';

void main() {
  zones.initializeTimeZones();
  sqfliteFfiInit();

  test(
    'version-one job records migrate with default fields and diagnostics',
    () async {
      final directory = await Directory.systemTemp.createTemp('wht-upgrade-');
      addTearDown(() => directory.delete(recursive: true));
      final name = path.join(directory.path, 'old.db');
      final old = await databaseFactoryFfi.openDatabase(
        name,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''
          CREATE TABLE jobs (id INTEGER PRIMARY KEY, name TEXT, rate INTEGER,
            currency TEXT, weekly_seconds INTEGER, daily_seconds INTEGER,
            multiplier INTEGER, archived INTEGER)
        ''');
            await db.insert('jobs', {
              'id': 1,
              'name': 'Earlier job',
              'rate': 1800,
              'currency': 'USD',
              'weekly_seconds': 144000,
              'daily_seconds': 0,
              'multiplier': 1500,
              'archived': 0,
            });
          },
        ),
      );
      await old.close();
      final upgraded = await WorkStore.open(
        factory: databaseFactoryFfi,
        filename: name,
      );
      addTearDown(upgraded.database.close);
      expect(await upgraded.database.getVersion(), 3);
      final job = (await upgraded.jobs()).single;
      expect(job['name'], 'Earlier job');
      expect(job['rate'], 1800);
      expect(job['employer'], '');
      expect(job['default_paid'], 0);
      await upgraded.incrementDiagnostic('launch');
      expect(await upgraded.database.query('diagnostics'), isEmpty);
      await upgraded.setDiagnostics(true);
      await upgraded.incrementDiagnostic('launch');
      expect((await upgraded.database.query('diagnostics')).single['count'], 1);
      await upgraded.setDiagnostics(false);
      expect(await upgraded.database.query('diagnostics'), isEmpty);
    },
  );

  test('same boot recovery uses uptime and detects a changed wall clock', () {
    const session = {'started': 100000, 'boot': 3, 'elapsed': 5000};
    expect(
      const ClockReading(106000, 'UTC', 3, 10000).forShift(session),
      105000,
    );
    const changed = ClockReading(900000, 'UTC', 3, 10000);
    expect(() => changed.forShift(session), throwsStateError);
    expect(changed.forShift(session, allowSameBootCorrection: true), 105000);
    expect(const ClockReading(110000, 'UTC', 4, 100).forShift(session), 110000);
    expect(
      () => const ClockReading(90000, 'UTC', 4, 100).forShift(session),
      throwsStateError,
    );
  });

  test(
    'manual DST entry rejects skipped time and exposes both repeated instants',
    () {
      final zone = tz.getLocation('America/New_York');
      expect(
        localTimeCandidates(zone, DateTime.utc(2026, 3, 8, 2, 30)),
        isEmpty,
      );
      final choices = localTimeCandidates(
        zone,
        DateTime.utc(2026, 11, 1, 1, 30),
      );
      expect(choices, hasLength(2));
      expect(choices.last.difference(choices.first), const Duration(hours: 1));
    },
  );

  test('active session cannot be changed using a stale identifier', () async {
    final store = await WorkStore.open(
      factory: databaseFactoryFfi,
      filename: inMemoryDatabasePath,
    );
    addTearDown(store.database.close);
    await store.clockIn(1, 1000, 'UTC');
    final id = (await store.active())!['id'] as int;
    await expectLater(
      store.clockOut(2000, expectedSession: id + 1),
      throwsStateError,
    );
    expect((await store.active())!['id'], id);
    await store.clockOut(2000, expectedSession: id);
  });
}
