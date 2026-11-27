import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import 'package:work_hours_tracker/features/reports/calculator.dart';
import 'package:work_hours_tracker/features/reports/export.dart';
import 'package:work_hours_tracker/features/tracking/backup.dart';
import 'package:work_hours_tracker/features/tracking/store.dart';

void main() {
  zones.initializeTimeZones();
  sqfliteFfiInit();
  late WorkStore store;

  setUp(() async {
    store = await WorkStore.open(
      factory: databaseFactoryFfi,
      filename: inMemoryDatabasePath,
    );
  });

  tearDown(() => store.database.close());

  test(
    'rejects duplicate transitions and persists paid and unpaid breaks',
    () async {
      expect(sessionState(await store.active()), SessionState.idle);
      await store.clockIn(1, 1000, 'UTC');
      await expectLater(store.clockIn(1, 1001, 'UTC'), throwsStateError);
      await store.startBreak(2000, false);
      expect(sessionState(await store.active()), SessionState.onBreak);
      await expectLater(store.startBreak(2001, true), throwsStateError);
      await store.endBreak(3000);
      await store.startBreak(4000, true);
      await store.clockOut(5000);
      await expectLater(store.clockOut(5001), throwsStateError);
      final completed = (await store.completed()).single;
      expect(sessionState(completed), SessionState.completed);
      final breaks = await store.breaks(completed['id'] as int);
      final result = calculateReport(
        sessions: [completed],
        breaksBySession: {completed['id'] as int: breaks},
        zone: tz.UTC,
        from: 0,
        to: 6000,
      );
      expect(result.fold(0, (sum, line) => sum + line.paidMs), 3000);
      expect(result.fold(0, (sum, line) => sum + line.unpaidMs), 1000);
    },
  );

  test(
    'historical rates remain fixed and weekly earnings reach USD 950',
    () async {
      await store.editJob(1, 'Example', 2000, 'USD', 40 * 3600);
      final start = epoch(DateTime.utc(2026, 11, 23));
      for (var day = 0; day < 5; day++) {
        final at = start + day * 24 * hour;
        await store.saveManual(
          job: 1,
          start: at,
          end: at + 9 * hour,
          zone: 'UTC',
          notes: '',
          entries: [],
        );
      }
      await store.editJob(1, 'Example', 3000, 'GBP', 40 * 3600);
      final results = calculateReport(
        sessions: await store.completed(),
        breaksBySession: {},
        zone: tz.UTC,
        from: start,
        to: start + 7 * 24 * hour,
      );
      expect(results.map((row) => row.currency).toSet(), {'USD'});
      expect(results.fold(0, (sum, row) => sum + row.overtimeMs), 5 * hour);
      expect(
        roundMinor(
          results.fold(
            BigInt.zero,
            (sum, row) => sum + row.regularNumerator + row.overtimeNumerator,
          ),
        ),
        BigInt.from(95000),
      );
    },
  );

  test('manual entry rejects overlapping breaks and duplicates', () async {
    Future<void> save(List<WorkBreak> breaks) => store.saveManual(
      job: 1,
      start: 1000,
      end: 9000,
      zone: 'UTC',
      notes: '',
      entries: breaks,
    );
    await expectLater(
      save([
        const WorkBreak(2000, 4000, false),
        const WorkBreak(3000, 4500, true),
      ]),
      throwsStateError,
    );
    await save([]);
    await expectLater(save([]), throwsStateError);
    expect(await store.completed(), hasLength(1));
  });

  test('checksummed backup replacement is atomic and repeatable', () async {
    await store.saveManual(
      job: 1,
      start: 1000,
      end: 9000,
      zone: 'UTC',
      notes: 'Example',
      entries: [],
    );
    final bytes = await createBackup(store);
    await expectLater(
      restoreBackup(store, Uint8List.fromList([0, ...bytes])),
      throwsStateError,
    );
    expect(await store.completed(), hasLength(1));
    await store.delete((await store.completed()).single['id'] as int);
    await restoreBackup(store, bytes);
    await restoreBackup(store, bytes);
    expect((await store.completed()).single['notes'], 'Example');
  });

  for (final (month, day, hours) in [(3, 8, 23), (11, 1, 25)]) {
    test(
      'report counts $hours elapsed hours on DST date $month/$day',
      () async {
        final zone = tz.getLocation('America/New_York');
        final from = epoch(tz.TZDateTime(zone, 2026, month, day));
        final to = epoch(tz.TZDateTime(zone, 2026, month, day + 1));
        await store.saveManual(
          job: 1,
          start: from - hour,
          end: to + hour,
          zone: zone.name,
          notes: '',
          entries: [],
        );
        final result = calculateReport(
          sessions: await store.completed(),
          breaksBySession: {},
          zone: zone,
          from: from,
          to: to,
        );
        expect(result.single.paidMs, hours * hour);
      },
    );
  }

  test('CSV escapes formulas and quotes, PDF generates valid header', () async {
    expect(csvField(' =1+1'), '''"' =1+1"''');
    expect(csvField('a,"b"'), '"a,""b"""');
    final bytes = await timesheetPdf(
      report: [],
      zone: tz.UTC,
      title: 'Work hours',
      dateRange: 'November',
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test(
    'daily and weekly overtime do not double-count at reporting boundaries',
    () async {
      final monday = epoch(DateTime.utc(2026, 11, 23, 9));
      await store.editJob(
        1,
        'Combined',
        2000,
        'USD',
        12 * 3600,
        dailySeconds: 8 * 3600,
        advanced: true,
      );
      for (var day = 0; day < 2; day++) {
        final start = monday + 24 * hour * day;
        await store.saveManual(
          job: 1,
          start: start,
          end: start + 10 * hour,
          zone: 'UTC',
          notes: '',
          entries: [],
        );
      }
      final results = calculateReport(
        sessions: await store.completed(),
        breaksBySession: {},
        zone: tz.UTC,
        from: monday + 24 * hour,
        to: monday + 48 * hour,
      );
      expect(results.fold(0, (sum, row) => sum + row.regularMs), 2 * hour);
      expect(results.fold(0, (sum, row) => sum + row.overtimeMs), 8 * hour);
    },
  );

  test(
    'reports preserve currencies and partition an overnight month boundary',
    () async {
      final cut = epoch(DateTime.utc(2026, 12, 1));
      await store.editJob(1, 'First job', 2000, 'USD', 0);
      await store.editJob(null, 'Second job', 1000, 'GBP', 0, advanced: true);
      await store.saveManual(
        job: 1,
        start: cut - hour,
        end: cut + hour,
        zone: 'UTC',
        notes: '',
        entries: [],
      );
      await store.saveManual(
        job: 2,
        start: cut + hour,
        end: cut + 2 * hour,
        zone: 'UTC',
        notes: '',
        entries: [],
      );
      final completed = await store.completed();
      List<ReportLine> range(int start, int end) => calculateReport(
        sessions: completed,
        breaksBySession: {},
        zone: tz.UTC,
        from: start,
        to: end,
      );
      expect(range(cut - 2 * hour, cut).single.paidMs, hour);
      final december = range(cut, cut + 2 * hour);
      expect(december.map((row) => row.currency), ['USD', 'GBP']);
      expect(december.map((row) => row.paidMs), [hour, hour]);
    },
  );
}
