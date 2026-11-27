// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:work_hours_tracker/features/tracking/store.dart';
import 'package:work_hours_tracker/main.dart';

void main() {
  zones.initializeTimeZones();
  sqfliteFfiInit();

  testWidgets('Home, Calendar, Reports, and Settings open from navigation', (
    tester,
  ) async {
    final store = await WorkStore.open(
      factory: databaseFactoryFfiNoIsolate,
      filename: inMemoryDatabasePath,
    );
    addTearDown(store.database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storeProvider.overrideWithValue(store)],
        child: const WorkApp(),
      ),
    );
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 8)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (find.text('Clock in').evaluate().isNotEmpty) break;
    }
    expect(find.text('Clock in'), findsOneWidget);
    for (final name in ['Calendar', 'Reports', 'Settings']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(name),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.widgetWithText(AppBar, name), findsOneWidget);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );
    addTearDown(
      tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
    tester.binding.platformDispatcher.platformBrightnessTestValue =
        Brightness.dark;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      Theme.of(tester.element(find.byType(AppBar))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
