// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:work_hours_tracker/features/tracking/store.dart';
import 'package:work_hours_tracker/main.dart' as app;

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 60; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  expect(finder, findsOneWidget);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  zones.initializeTimeZones();

  testWidgets('Android uptime and active shift survive database reopen', (
    tester,
  ) async {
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
  });

  testWidgets('Android timer, unpaid break, saved shift and report', (
    tester,
  ) async {
    final filename = '${await getDatabasesPath()}/integration-ui.db';
    await deleteDatabase(filename);
    final store = await WorkStore.open(filename: filename);
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [app.storeProvider.overrideWithValue(store)],
          child: const app.WorkApp(),
        ),
      );
      for (final (button, outcome) in [
        ('Clock in', 'Shift in progress'),
        ('Start break', 'Unpaid break · default'),
        ('Unpaid break · default', 'On break'),
        ('End break', 'Shift in progress'),
        ('Clock out', 'Shift saved'),
        ('View reports', 'Estimated gross earnings'),
      ]) {
        final control = find.text(button);
        await waitFor(tester, control);
        await tester.tap(control);
        await tester.pump(const Duration(milliseconds: 300));
        await waitFor(tester, find.text(outcome));
      }
      final rows = await store.completed();
      expect(rows, hasLength(1));
      final breaks = await store.breaks(rows.single['id'] as int);
      expect(breaks.single['paid'], 0);
      expect(breaks.single['ended'], isNotNull);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await store.database.close();
      await deleteDatabase(filename);
    }
  });
}
