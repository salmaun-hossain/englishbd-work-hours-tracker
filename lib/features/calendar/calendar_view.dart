part of '../../main.dart';

class CalendarView extends ConsumerStatefulWidget {
  const CalendarView({super.key});
  @override
  ConsumerState<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends ConsumerState<CalendarView> {
  DateTime selected = DateUtils.dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) => ref
      .watch(dashboard)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => storageError(ref),
        data: (data) {
          final zone = location(data.reading.zone);
          final start = tz.TZDateTime(
            zone,
            selected.year,
            selected.month,
            selected.day,
          );
          final end = tz.TZDateTime(
            zone,
            selected.year,
            selected.month,
            selected.day + 1,
          );
          final shifts = data.completed.where(
            (row) =>
                (row['started'] as int) < epoch(end) &&
                (row['ended'] as int) > epoch(start),
          );
          final first = DateTime(selected.year, selected.month);
          final count = DateUtils.getDaysInMonth(first.year, first.month);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    onPressed: () => setState(
                      () => selected = DateTime(first.year, first.month - 1),
                    ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Flexible(
                    child: Text(
                      DateFormat.yMMMM().format(first),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    onPressed: () => setState(
                      () => selected = DateTime(first.year, first.month + 1),
                    ),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Row(
                children: [
                  for (var column = 0; column < 7; column++)
                    Expanded(
                      child: Text(
                        const [
                          'Mo',
                          'Tu',
                          'We',
                          'Th',
                          'Fr',
                          'Sa',
                          'Su',
                        ][(data.weekStart + column - 1) % 7],
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                ],
              ),
              for (
                var index = 0;
                index < (count + (first.weekday - data.weekStart + 7) % 7) / 7;
                index++
              )
                Row(
                  children: [
                    for (var column = 0; column < 7; column++)
                      Expanded(
                        child: dayCell(
                          context,
                          first,
                          index * 7 +
                              column -
                              (first.weekday - data.weekStart + 7) % 7 +
                              1,
                          count,
                          zone,
                          data.completed,
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 24),
              Text(
                RegionalDates.format(context).format(selected),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (shifts.isEmpty)
                const Text('No shifts recorded for this day.'),
              for (final row in shifts.toList().reversed) ShiftTile(row: row),
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add shift for this day'),
                onPressed: () => openEntry(
                  context,
                  data.jobs.first['id'] as int,
                  data.reading.zone,
                  date: selected,
                ),
              ),
              if (data.completed.isNotEmpty && data.active == null)
                const WorkBanner(history: true),
            ],
          );
        },
      );

  Widget dayCell(
    BuildContext context,
    DateTime month,
    int day,
    int count,
    tz.Location zone,
    List<RecordRow> rows,
  ) {
    if (day < 1 || day > count) return const SizedBox(height: 48);
    final date = DateTime(month.year, month.month, day);
    final start = epoch(tz.TZDateTime(zone, date.year, date.month, day));
    final end = epoch(tz.TZDateTime(zone, date.year, date.month, day + 1));
    final marked = rows.any(
      (row) => (row['started'] as int) < end && (row['ended'] as int) > start,
    );
    return Semantics(
      selected: date == selected,
      child: IconButton(
        tooltip:
            '${RegionalDates.format(context).format(date)}${marked ? ', work recorded' : ''}',
        isSelected: date == selected,
        onPressed: () => setState(() => selected = date),
        icon: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$day'),
            Icon(
              Icons.circle,
              size: 5,
              color: marked
                  ? Theme.of(context).colorScheme.primary
                  : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }
}
