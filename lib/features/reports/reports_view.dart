part of '../../main.dart';

final workBreaks = FutureProvider((ref) {
  ref.watch(revision);
  return ref.watch(storeProvider).completedBreaks();
});

enum Period { day, week, biweekly, semimonthly, month, year, custom }

class Reports extends ConsumerStatefulWidget {
  const Reports({super.key});
  @override
  ConsumerState<Reports> createState() => _ReportsState();
}

class _ReportsState extends ConsumerState<Reports> {
  var period = Period.week;
  int offset = 0;
  int? job;
  DateTimeRange? custom;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: purchases,
    builder: (context, _) => buildReport(context),
  );

  Widget buildReport(BuildContext context) {
    final data = ref.watch(dashboard);
    final breaks = ref.watch(workBreaks);
    if (data.hasError || breaks.hasError) return storageError(ref);
    if (!data.hasValue || !breaks.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }
    final snapshot = data.requireValue;
    final zone = location(snapshot.reading.zone);
    final now = tz.TZDateTime.now(zone);
    final advanced = purchases.premium;
    final current =
        !advanced &&
            {
              Period.biweekly,
              Period.semimonthly,
              Period.custom,
            }.contains(period)
        ? Period.week
        : period;
    final weekDay = now.day - (now.weekday - snapshot.weekStart + 7) % 7;
    final anchor = DateTime.utc(1970, 1, 5 + snapshot.weekStart - 1);
    final weekIndex =
        DateTime.utc(now.year, now.month, weekDay).difference(anchor).inDays ~/
        7;
    final fortnight = weekDay - (weekIndex % 2) * 7 + offset * 14;
    final half = (now.month - 1) * 2 + (now.day < 16 ? 0 : 1) + offset;
    tz.TZDateTime startHalf(int index) => tz.TZDateTime(
      zone,
      now.year,
      index ~/ 2 + 1 - (index < 0 && index.isOdd ? 1 : 0),
      index.isEven ? 1 : 16,
    );
    tz.TZDateTime reportDay(DateTime value, [int days = 0]) =>
        tz.TZDateTime(zone, value.year, value.month, value.day + days);
    final (from, to) = switch (current) {
      Period.day => (
        tz.TZDateTime(zone, now.year, now.month, now.day + offset),
        tz.TZDateTime(zone, now.year, now.month, now.day + offset + 1),
      ),
      Period.week => (
        tz.TZDateTime(zone, now.year, now.month, weekDay + offset * 7),
        tz.TZDateTime(zone, now.year, now.month, weekDay + 7 + offset * 7),
      ),
      Period.biweekly => (
        tz.TZDateTime(zone, now.year, now.month, fortnight),
        tz.TZDateTime(zone, now.year, now.month, fortnight + 14),
      ),
      Period.semimonthly => (startHalf(half), startHalf(half + 1)),
      Period.custom => (reportDay(custom!.start), reportDay(custom!.end, 1)),
      Period.month => (
        tz.TZDateTime(zone, now.year, now.month + offset),
        tz.TZDateTime(zone, now.year, now.month + offset + 1),
      ),
      Period.year => (
        tz.TZDateTime(zone, now.year + offset),
        tz.TZDateTime(zone, now.year + offset + 1),
      ),
    };
    final report = calculateReport(
      sessions: advanced && job != null
          ? snapshot.completed
                .where((session) => session['job'] == job)
                .toList()
          : snapshot.completed,
      breaksBySession: breaks.requireValue,
      zone: zone,
      from: epoch(from),
      to: epoch(to),
      weekStart: snapshot.weekStart,
    );
    final money = <String, BigInt>{};
    var paid = 0;
    var unpaid = 0;
    var overtime = 0;
    final dayTotals = <String, int>{};
    for (final line in report) {
      paid += line.paidMs;
      final day = DateFormat.yMMMd().format(
        tz.TZDateTime.fromMillisecondsSinceEpoch(zone, line.start),
      );
      dayTotals.update(
        day,
        (total) => total + line.paidMs,
        ifAbsent: () => line.paidMs,
      );
      unpaid += line.unpaidMs;
      overtime += line.overtimeMs;
      money.update(
        line.currency,
        (value) => value + line.regularNumerator + line.overtimeNumerator,
        ifAbsent: () => line.regularNumerator + line.overtimeNumerator,
      );
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final item in Period.values.where(
              (item) =>
                  advanced ||
                  const {
                    Period.day,
                    Period.week,
                    Period.month,
                    Period.year,
                  }.contains(item),
            ))
              ChoiceChip(
                label: Text(switch (item) {
                  Period.biweekly => 'Biweekly',
                  Period.semimonthly => 'Semimonthly',
                  _ => item.name[0].toUpperCase() + item.name.substring(1),
                }),
                selected: item == current,
                onSelected: (_) async {
                  if (item == Period.custom) {
                    final range = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(1970),
                      lastDate: DateTime(2100),
                      initialDateRange: custom,
                    );
                    if (!mounted || range == null) return;
                    custom = range;
                  }
                  setState(() {
                    period = item;
                    offset = 0;
                  });
                },
              ),
          ],
        ),
        if (advanced && snapshot.jobs.length > 1)
          DropdownButton<int>(
            value: snapshot.jobs.any((row) => row['id'] == job) ? job : null,
            hint: const Text('All jobs'),
            isExpanded: true,
            onChanged: (value) =>
                setState(() => job = value == 0 ? null : value),
            items: [
              const DropdownMenuItem(value: 0, child: Text('All jobs')),
              for (final item in snapshot.jobs)
                DropdownMenuItem(
                  value: item['id'] as int,
                  child: Text(item['name'] as String),
                ),
            ],
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Previous period',
              onPressed: current == Period.custom
                  ? null
                  : () => setState(() => offset--),
              icon: const Icon(Icons.chevron_left),
            ),
            Flexible(
              child: Text(
                '${RegionalDates.format(context).format(from)} – ${RegionalDates.format(context).format(to.subtract(const Duration(milliseconds: 1)))}',
                textAlign: TextAlign.center,
              ),
            ),
            IconButton(
              tooltip: 'Next period',
              onPressed: current == Period.custom
                  ? null
                  : () => setState(() => offset++),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        if (report.isNotEmpty)
          ReportExport(
            report: report,
            zone: zone,
            from: from,
            to: to,
            active: snapshot.active != null,
          ),
        if (report.isEmpty)
          const Text('No completed work in this period.')
        else ...[
          Card.filled(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Paid time',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    durationLabel(paid),
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                  const SizedBox(height: 12),
                  Text('Regular time ${durationLabel(paid - overtime)}'),
                  Text('Overtime ${durationLabel(overtime)}'),
                  Text('Unpaid breaks ${durationLabel(unpaid)}'),
                  Text(
                    'Average per recorded day ${durationLabel(paid ~/ dayTotals.length)}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Estimated gross earnings',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final entry in money.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(entry.key),
              trailing: Text(minorLabel(roundMinor(entry.value))),
            ),
          const Text('Estimates use your saved rates and overtime settings.'),
          if (advanced && dayTotals.length > 1 && dayTotals.length <= 31)
            for (final entry in dayTotals.entries)
              Semantics(
                label: '${entry.key}, ${durationLabel(entry.value)} paid',
                child: ExcludeSemantics(
                  child: ListTile(
                    title: Text(entry.key),
                    subtitle: LinearProgressIndicator(
                      value: paid == 0
                          ? 0
                          : entry.value /
                                dayTotals.values.reduce(
                                  (a, b) => a > b ? a : b,
                                ),
                    ),
                    trailing: Text(durationLabel(entry.value)),
                  ),
                ),
              ),

          for (final row in {
            for (final line in report) line.session['id']: line.session,
          }.values)
            ShiftTile(row: row),
          if (snapshot.active == null) const NativeReportAd(),
        ],
      ],
    );
  }
}

class ReportExport extends ConsumerStatefulWidget {
  const ReportExport({
    super.key,
    required this.report,
    required this.zone,
    required this.from,
    required this.to,
    required this.active,
  });
  final List<ReportLine> report;
  final tz.Location zone;
  final DateTime from;
  final DateTime to;
  final bool active;

  @override
  ConsumerState<ReportExport> createState() => _ReportExportState();
}

class _ReportExportState extends ConsumerState<ReportExport> {
  bool busy = false;
  bool reward = false;

  void notify(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> export(bool pdf) async {
    if (busy) return;
    final snapshot = widget;
    var title = 'Work timesheet';
    var worker = '';
    var employer = '';
    (String, String, String)? labels;
    if (pdf) {
      labels = await showDialog<(String, String, String)>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('PDF details'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: title,
                  onChanged: (value) => title = value,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  onChanged: (value) => worker = value,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Worker name (optional)',
                  ),
                ),
                TextField(
                  onChanged: (value) => employer = value,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Employer or client (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, (title.trim(), worker, employer)),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
    }
    if (!mounted || (pdf && labels == null)) return;
    setState(() => busy = true);
    try {
      if (!purchases.premium && !reward) {
        if (!WorkAds.enabled || snapshot.active || purchases.initializing) {
          return;
        }
        final consent = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Watch an ad for one export?'),
            content: const Text(
              'Complete the ad to save one timesheet. You can also export with Pro.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Watch ad'),
              ),
            ],
          ),
        );
        if (consent != true || !mounted) return;
        reward = await workAds.show(
          mayShow: () async =>
              mounted &&
              !widget.active &&
              !purchases.premium &&
              !purchases.busy &&
              !purchases.initializing,
        );
        if (!reward && !purchases.premium) {
          notify('The ad did not complete. Try again when ads are available.');
          return;
        }
      }
      if (!mounted) return;
      final date = DateFormat.yMMMd();
      final bytes = pdf
          ? await timesheetPdf(
              report: snapshot.report,
              zone: snapshot.zone,
              title: labels!.$1.isEmpty ? 'Work timesheet' : labels.$1,
              worker: labels.$2,
              employer: labels.$3,
              dateRange:
                  '${date.format(snapshot.from)} – ${date.format(snapshot.to.subtract(const Duration(milliseconds: 1)))}',
            )
          : timesheetCsv(snapshot.report, snapshot.zone);
      final saved = await documents.invokeMethod<bool>('save', {
        'bytes': bytes,
        'name': pdf ? 'work-timesheet.pdf' : 'work-timesheet.csv',
        'type': pdf ? 'application/pdf' : 'text/csv',
      });
      if (saved == true) {
        reward = false;
        if (mounted) {
          ref.read(diagnosticsProvider)?.record(DiagnosticEvent.exportSaved);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Timesheet saved.'),
              action: SnackBarAction(
                label: 'Share',
                onPressed: () async {
                  try {
                    await documents.invokeMethod<void>('share', {
                      'bytes': bytes,
                      'name': pdf ? 'work-timesheet.pdf' : 'work-timesheet.csv',
                    });
                  } catch (_) {
                    notify('Could not open Android sharing.');
                  }
                },
              ),
            ),
          );
        }
      }
    } catch (_) {
      notify('Could not generate or save the timesheet.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: purchases,
    builder: (context, _) {
      final canExport =
          purchases.premium ||
          reward ||
          (WorkAds.enabled && !widget.active && !purchases.initializing);
      return Wrap(
        spacing: 8,
        children: [
          if (canExport) ...[
            OutlinedButton(
              onPressed: busy ? null : () => export(true),
              child: const Text('Export PDF'),
            ),
            OutlinedButton(
              onPressed: busy ? null : () => export(false),
              child: const Text('Export CSV'),
            ),
          ],
          if (!purchases.premium && Purchases.enabled)
            TextButton(
              onPressed: busy ? null : () => showPremium(context),
              child: const Text('Work Hours Tracker Pro'),
            ),
        ],
      );
    },
  );
}
