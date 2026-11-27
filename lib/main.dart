import 'dart:async';
import 'dart:isolate';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import 'features/reports/calculator.dart';
import 'features/backup/backup_encryption.dart';
import 'features/reminders/reminder_settings.dart';
import 'features/reports/export.dart';
import 'core/monetization/ads.dart';
import 'core/monetization/banner.dart';
import 'core/monetization/native_report_ad.dart';
import 'core/diagnostics/local_diagnostics.dart';
import 'core/monetization/purchases.dart';
import 'features/tracking/store.dart';
import 'features/tracking/local_time.dart';
import 'features/tracking/backup.dart';

part 'features/home/home.dart';
part 'features/tracking/entry.dart';
part 'features/calendar/calendar_view.dart';
part 'features/reports/reports_view.dart';
part 'features/premium/premium_view.dart';
part 'features/backup/backup_view.dart';
part 'features/settings/settings_view.dart';
part 'features/jobs/jobs_view.dart';

final storeProvider = Provider<WorkStore>(
  (ref) => throw StateError('Storage unavailable'),
);
final revision = NotifierProvider<Revision, int>(Revision.new);
final theme = NotifierProvider<Appearance, ThemeMode>(Appearance.new);
final initialTheme = Provider((_) => ThemeMode.system);
final diagnosticsProvider = Provider<LocalDiagnostics?>((_) => null);
final regionalPreferences = FutureProvider((ref) async {
  ref.watch(revision);
  final store = ref.watch(storeProvider);
  return (
    time: await store.preference('time_format'),
    date: await store.preference('date_format'),
  );
});

class RegionalDates extends InheritedWidget {
  const RegionalDates({
    super.key,
    required this.dateStyle,
    required super.child,
  });
  final String? dateStyle;

  static DateFormat format(BuildContext context) => switch (context
      .dependOnInheritedWidgetOfExactType<RegionalDates>()
      ?.dateStyle) {
    'iso' => DateFormat('yyyy-MM-dd'),
    'day_first' => DateFormat('dd MMM yyyy'),
    _ => DateFormat.yMMMd(),
  };

  @override
  bool updateShouldNotify(RegionalDates oldWidget) =>
      dateStyle != oldWidget.dateStyle;
}

String shiftTime(BuildContext context, DateTime time) {
  final localizations = MaterialLocalizations.of(context);
  final label = localizations.formatTimeOfDay(
    TimeOfDay.fromDateTime(time),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '${RegionalDates.format(context).format(time)} · $label';
}

final selectedJob = NotifierProvider<SelectedJob, int?>(SelectedJob.new);

class SelectedJob extends Notifier<int?> {
  @override
  int? build() => null;
  void select(int? id) => state = id;
}

List<RecordRow> availableJobs(List<RecordRow> jobs) {
  final active = jobs.where((job) => job['archived'] == 0);
  return purchases.premium ? active.toList() : active.take(1).toList();
}

class Revision extends Notifier<int> {
  @override
  int build() => 0;
  void refresh() => state++;
}

class Appearance extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(initialTheme);
  Future<void> choose(ThemeMode mode) async {
    await ref.read(storeProvider).setPreference('theme', mode.name);
    state = mode;
  }
}

const nativeClock = MethodChannel('englishbd.work_hours/clock');

class ClockReading {
  const ClockReading(this.utc, this.zone, this.boot, this.elapsed);
  final int utc;
  final String zone;
  final int? boot;
  final int? elapsed;

  static Future<ClockReading> read() async {
    try {
      final values = await nativeClock.invokeMapMethod<String, Object?>(
        'sample',
      );
      if (values != null) {
        return ClockReading(
          values['utc'] as int,
          values['zone'] as String,
          values['boot'] as int?,
          values['elapsed'] as int?,
        );
      }
    } on MissingPluginException {
      // Host widget tests do not have the Android clock channel.
    }
    return ClockReading(
      DateTime.now().millisecondsSinceEpoch,
      'UTC',
      null,
      null,
    );
  }

  int forShift(RecordRow shift, {bool allowSameBootCorrection = false}) {
    final start = shift['started'] as int;
    final savedElapsed = shift['elapsed'] as int?;
    if (boot != null &&
        boot == shift['boot'] &&
        savedElapsed != null &&
        elapsed! >= savedElapsed) {
      final expected = start + elapsed! - savedElapsed;
      if ((utc - expected).abs() > 120000 && !allowSameBootCorrection) {
        throw StateError(
          'Device time changed during this shift. Correct the active shift time before continuing.',
        );
      }
      return expected;
    }
    if (utc < start) {
      throw StateError('Device time is earlier than this shift.');
    }
    return utc;
  }
}

tz.Location location(String name) {
  try {
    return tz.getLocation(name);
  } on tz.LocationNotFoundException {
    return tz.UTC;
  }
}

final dashboard = FutureProvider((ref) async {
  ref.watch(revision);
  final store = ref.watch(storeProvider);
  return (
    active: await store.active(),
    jobs: await store.jobs(),
    completed: await store.completed(),
    reading: await ClockReading.read(),
    weekStart: int.tryParse(await store.preference('week_start') ?? '1') ?? 1,
  );
});

final router = GoRouter(
  routes: [
    ShellRoute(
      builder: (context, state, child) =>
          Frame(path: state.uri.path, child: child),
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Home()),
        GoRoute(path: '/calendar', builder: (_, _) => const CalendarView()),
        GoRoute(path: '/reports', builder: (_, _) => const Reports()),
        GoRoute(path: '/settings', builder: (_, _) => const Settings()),
      ],
    ),
  ],
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  zones.initializeTimeZones();
  try {
    final store = await WorkStore.open();
    final diagnostics = LocalDiagnostics(store)
      ..enabled = await store.preference('diagnostics') == 'on';
    diagnostics.install();
    diagnostics.record(DiagnosticEvent.launch);
    final savedTheme = await store.preference('theme');
    final mode =
        ThemeMode.values.where((mode) => mode.name == savedTheme).firstOrNull ??
        ThemeMode.system;
    unawaited(purchases.start());
    unawaited(syncReminderShift((await store.active())?['started'] as int?));
    runApp(
      ProviderScope(
        overrides: [
          storeProvider.overrideWithValue(store),
          initialTheme.overrideWithValue(mode),
          diagnosticsProvider.overrideWithValue(diagnostics),
        ],
        child: const WorkApp(),
      ),
    );
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Work records could not be opened. Restart the app to retry.',
            ),
          ),
        ),
      ),
    );
  }
}

class WorkApp extends ConsumerStatefulWidget {
  const WorkApp({super.key});
  @override
  ConsumerState<WorkApp> createState() => _WorkAppState();
}

class _WorkAppState extends ConsumerState<WorkApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(revision.notifier).refresh();
      unawaited(purchases.reconcile());
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Work Hours Tracker',
    debugShowCheckedModeBanner: false,
    themeMode: ref.watch(theme),
    theme: ThemeData(
      colorSchemeSeed: const Color(0xff076d65),
      useMaterial3: true,
    ),
    darkTheme: ThemeData(
      colorSchemeSeed: const Color(0xff076d65),
      useMaterial3: true,
      brightness: Brightness.dark,
    ),
    routerConfig: router,
    builder: (context, child) {
      final region = ref.watch(regionalPreferences).value;
      final media = MediaQuery.of(context);
      final use24 = switch (region?.time) {
        '12' => false,
        '24' => true,
        _ => media.alwaysUse24HourFormat,
      };
      return MediaQuery(
        data: media.copyWith(alwaysUse24HourFormat: use24),
        child: RegionalDates(
          dateStyle: region?.date,
          child: child ?? const SizedBox.shrink(),
        ),
      );
    },
  );
}

class Frame extends StatelessWidget {
  const Frame({super.key, required this.path, required this.child});
  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const paths = ['/', '/calendar', '/reports', '/settings'];
    const labels = ['Work Hours Tracker', 'Calendar', 'Reports', 'Settings'];
    final index = paths.indexOf(path);
    return Scaffold(
      appBar: AppBar(title: Text(labels[index])),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (index) => context.go(paths[index]),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

Future<bool> perform(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function(WorkStore) action,
) async {
  final store = ref.read(storeProvider);
  final changes = ref.read(revision.notifier);
  try {
    await action(store);
    changes.refresh();
    return true;
  } on StateError catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the change. Try again.')),
      );
    }
  }
  return false;
}

Widget storageError(WidgetRef ref) => Center(
  child: OutlinedButton(
    onPressed: () => ref.invalidate(dashboard),
    child: const Text('Retry loading work records'),
  ),
);
