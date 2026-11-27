part of '../../main.dart';

Future<bool> confirmTime(
  BuildContext context,
  String title,
  String message,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ??
    false;

class Home extends ConsumerWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(dashboard)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => storageError(ref),
        data: (data) {
          final active = data.active;
          final jobs = availableJobs(data.jobs);
          final selected = ref.watch(selectedJob);
          final firstJob =
              jobs.where((job) => job['id'] == selected).firstOrNull ??
              jobs.first;
          final onBreak = sessionState(active) == SessionState.onBreak;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                DateFormat('EEEE, MMMM d').format(DateTime.now()),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              Card.filled(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        active == null
                            ? 'Ready to clock in'
                            : onBreak
                            ? 'On break'
                            : 'Shift in progress',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text((active?['job_name'] ?? firstJob['name']) as String),
                      if (active == null && jobs.length > 1)
                        DropdownButton<int>(
                          value: firstJob['id'] as int,
                          isExpanded: true,
                          onChanged: ref.read(selectedJob.notifier).select,
                          items: [
                            for (final job in jobs)
                              DropdownMenuItem(
                                value: job['id'] as int,
                                child: Text(job['name'] as String),
                              ),
                          ],
                        ),

                      const SizedBox(height: 16),
                      LiveDuration(shift: active),
                      const SizedBox(height: 20),
                      if (active == null)
                        FilledButton.icon(
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Clock in'),
                          onPressed: () => perform(context, ref, (store) async {
                            final now = await ClockReading.read();
                            await store.clockIn(
                              firstJob['id'] as int,
                              now.utc,
                              location(now.zone).name,
                              boot: now.boot,
                              elapsed: now.elapsed,
                            );
                            unawaited(syncReminderShift(now.utc));
                            ref
                                .read(diagnosticsProvider)
                                ?.record(DiagnosticEvent.clockIn);
                          }),
                        )
                      else ...[
                        FilledButton.icon(
                          icon: const Icon(Icons.stop),
                          label: const Text('Clock out'),
                          onPressed: () async {
                            final reading = await ClockReading.read();
                            if (!context.mounted) return;
                            final sameBoot =
                                reading.boot != null &&
                                reading.boot == active['boot'];
                            final zone = location(active['zone'] as String);
                            final stamp = DateFormat.yMMMd().add_jm();
                            int? end;
                            try {
                              end = reading.forShift(active);
                              if (!sameBoot) {
                                final label = stamp.format(
                                  tz.TZDateTime.fromMillisecondsSinceEpoch(
                                    zone,
                                    end,
                                  ),
                                );
                                final approved = await confirmTime(
                                  context,
                                  'Confirm clock-out after restart',
                                  'The phone clock reads $label. Use this as the end of your shift?',
                                );
                                if (!approved) end = null;
                              }
                            } on StateError {
                              if (!context.mounted) return;
                              if (!sameBoot) {
                                await confirmTime(
                                  context,
                                  'Check the phone clock',
                                  'The phone clock is earlier than clock-in. Correct it before ending this shift.',
                                );
                              } else {
                                final corrected = reading.forShift(
                                  active,
                                  allowSameBootCorrection: true,
                                );
                                final label = stamp.format(
                                  tz.TZDateTime.fromMillisecondsSinceEpoch(
                                    zone,
                                    corrected,
                                  ),
                                );
                                final approved = await confirmTime(
                                  context,
                                  'Phone clock changed',
                                  'Elapsed time on this device gives a clock-out time of $label. Use this time?',
                                );
                                if (approved) end = corrected;
                              }
                            }
                            if (end == null || !context.mounted) return;
                            final endTime = end;
                            var unpaid = 0;
                            final saved = await perform(context, ref, (
                              store,
                            ) async {
                              unpaid = await store.clockOut(
                                endTime,
                                expectedSession: active['id'] as int,
                              );
                            });
                            if (saved) unawaited(syncReminderShift(null));
                            if (saved && context.mounted) {
                              ref
                                  .read(diagnosticsProvider)
                                  ?.record(DiagnosticEvent.clockOut);
                              workAds.completedWorkAction();
                              final viewReports = await showShiftSummary(
                                context,
                                endTime - (active['started'] as int),
                                unpaid,
                              );
                              if (viewReports && context.mounted) {
                                await workAds.showReportTransition(
                                  mayShow: () =>
                                      context.mounted &&
                                      router
                                              .routeInformationProvider
                                              .value
                                              .uri
                                              .path ==
                                          '/' &&
                                      WidgetsBinding.instance.lifecycleState ==
                                          AppLifecycleState.resumed,
                                );
                                if (context.mounted &&
                                    router
                                            .routeInformationProvider
                                            .value
                                            .uri
                                            .path ==
                                        '/') {
                                  context.go('/reports');
                                }
                              }
                            }
                          },
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final bool? paid = onBreak
                                ? false
                                : await showDialog<bool>(
                                    context: context,
                                    builder: (context) => SimpleDialog(
                                      title: const Text('Start break'),
                                      children: [
                                        SimpleDialogOption(
                                          onPressed: () =>
                                              Navigator.pop(context, false),
                                          child: Text(
                                            firstJob['default_paid'] == 0
                                                ? 'Unpaid break · default'
                                                : 'Unpaid break',
                                          ),
                                        ),
                                        SimpleDialogOption(
                                          onPressed: () =>
                                              Navigator.pop(context, true),
                                          child: Text(
                                            firstJob['default_paid'] == 1
                                                ? 'Paid break · default'
                                                : 'Paid break',
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                            if (paid == null || !context.mounted) return;
                            await perform(context, ref, (store) async {
                              final now = (await ClockReading.read()).forShift(
                                active,
                              );
                              if (onBreak) {
                                await store.endBreak(
                                  now,
                                  expectedSession: active['id'] as int,
                                );
                                ref
                                    .read(diagnosticsProvider)
                                    ?.record(DiagnosticEvent.breakEnded);
                              } else {
                                await store.startBreak(
                                  now,
                                  paid,
                                  expectedSession: active['id'] as int,
                                );
                                ref
                                    .read(diagnosticsProvider)
                                    ?.record(DiagnosticEvent.breakStarted);
                              }
                            });
                          },
                          child: Text(onBreak ? 'End break' : 'Start break'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add manual entry'),
                onPressed: () => openEntry(
                  context,
                  firstJob['id'] as int,
                  data.reading.zone,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Recent shifts',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (data.completed.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Your completed shifts will appear here.'),
                ),
              for (final row in data.completed.reversed.take(5))
                ShiftTile(row: row),
              if (data.completed.isNotEmpty && active == null)
                const WorkBanner(history: false),
            ],
          );
        },
      );
}

class LiveDuration extends StatefulWidget {
  const LiveDuration({super.key, this.shift});
  final RecordRow? shift;

  @override
  State<LiveDuration> createState() => _LiveDurationState();
}

class _LiveDurationState extends State<LiveDuration>
    with WidgetsBindingObserver {
  Timer? _timer;
  String _label = '00:00:00';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshTicker();
  }

  void _refreshTicker() {
    _timer?.cancel();
    final appState = WidgetsBinding.instance.lifecycleState;
    if (appState != null && appState != AppLifecycleState.resumed) return;
    unawaited(_tick());
    if (widget.shift != null) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => unawaited(_tick()),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _refreshTicker();

  Future<void> _tick() async {
    final shift = widget.shift;
    if (shift == null) {
      if (_label != '00:00:00') setState(() => _label = '00:00:00');
      return;
    }
    String label;
    try {
      final now = (await ClockReading.read()).forShift(shift);
      label = durationLabel(now - (shift['started'] as int), seconds: true);
    } on StateError {
      label = 'Check device time';
    }
    if (mounted && identical(shift, widget.shift) && label != _label) {
      setState(() => _label = label);
    }
  }

  @override
  void didUpdateWidget(covariant LiveDuration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.shift, widget.shift)) _refreshTicker();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    _label,
    style: Theme.of(context).textTheme.displayMedium,
    semanticsLabel: 'Elapsed shift time $_label',
  );
}

Future<bool> showShiftSummary(
  BuildContext context,
  int elapsed,
  int unpaid,
) async =>
    await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Shift saved',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text('Elapsed ${durationLabel(elapsed, seconds: true)}'),
              Text('Unpaid break ${durationLabel(unpaid, seconds: true)}'),
              Text(
                'Paid time ${durationLabel(elapsed - unpaid, seconds: true)}',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Done'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('View reports'),
              ),
            ],
          ),
        ),
      ),
    ) ??
    false;
