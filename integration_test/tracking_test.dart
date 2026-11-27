import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:work_hours_tracker/features/tracking/store.dart';
import 'package:work_hours_tracker/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android sample advances and an active shift survives database reopen',
    (tester) async {
      final clock = await app.ClockReading.read();
      expect(clock.elapsed, isNotNull);
      final filename = '${await getDatabasesPath()}/integration-clock.db';
      await deleteDatabase(filename);
      var store = await WorkStore.open(filename: filename);
      try {
        await store.clockIn(
          1,
          clock.utc,
          clock.zone,
          boot: clock.boot,
          elapsed: clock.elapsed,
        );
        await store.database.close();
        store = await WorkStore.open(filename: filename);
        final old = (await store.active())!;
        final current = await app.ClockReading.read();
        expect(current.forShift(old), greaterThanOrEqualTo(clock.utc));
        await store.clockOut(clock.utc + 1000);
        expect(await store.active(), isNull);
      } finally {
        await store.database.close();
        await deleteDatabase(filename);
      }
    },
  );
}
