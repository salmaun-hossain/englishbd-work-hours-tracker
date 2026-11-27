part of '../../main.dart';

class ShiftTile extends StatelessWidget {
  const ShiftTile({super.key, required this.row});
  final RecordRow row;
  @override
  Widget build(BuildContext context) {
    final time = tz.TZDateTime.fromMillisecondsSinceEpoch(
      location(row['zone'] as String),
      row['started'] as int,
    );
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.work_history_outlined),
      title: Text(row['job_name'] as String),
      subtitle: Text(shiftTime(context, time)),
      trailing: Text(
        durationLabel((row['ended'] as int) - (row['started'] as int)),
      ),
      onTap: () => openEntry(
        context,
        row['job'] as int,
        row['zone'] as String,
        row: row,
      ),
    );
  }
}

void openEntry(
  BuildContext context,
  int job,
  String zone, {
  RecordRow? row,
  DateTime? date,
}) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => Entry(job: job, zone: zone, row: row, date: date),
    ),
  );
}

class Entry extends ConsumerStatefulWidget {
  const Entry({
    super.key,
    required this.job,
    required this.zone,
    this.row,
    this.date,
  });
  final int job;
  final String zone;
  final RecordRow? row;
  final DateTime? date;
  @override
  ConsumerState<Entry> createState() => _EntryState();
}

class _EntryState extends ConsumerState<Entry> {
  late DateTime start;
  late DateTime end;
  late tz.Location selectedZone;
  late final TextEditingController notes;
  final entries = <WorkBreak>[];
  bool loading = false;
  bool saving = false;
  String? loadError;

  @override
  void initState() {
    super.initState();
    final zone = selectedZone = location(widget.zone);
    final row = widget.row;
    final now = tz.TZDateTime.now(zone);
    final date = widget.date ?? now;
    start = row == null
        ? tz.TZDateTime(zone, date.year, date.month, date.day, 9)
        : tz.TZDateTime.fromMillisecondsSinceEpoch(zone, row['started'] as int);
    end = row == null
        ? tz.TZDateTime(zone, date.year, date.month, date.day, 17)
        : tz.TZDateTime.fromMillisecondsSinceEpoch(zone, row['ended'] as int);
    notes = TextEditingController(text: row?['notes'] as String?);
    if (row != null) {
      loading = true;
      loadBreaks(row['id'] as int);
    }
  }

  Future<void> loadBreaks(int id) async {
    try {
      final rows = await ref.read(storeProvider).breaks(id);
      if (!mounted) return;
      setState(() {
        entries.addAll(
          rows.map(
            (row) => WorkBreak(
              row['started'] as int,
              row['ended'] as int,
              row['paid'] == 1,
            ),
          ),
        );
        loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          loadError = 'Could not load this shift’s breaks.';
        });
      }
    }
  }

  Future<DateTime?> pick(DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(1970),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return null;
    final candidates = localTimeCandidates(
      selectedZone,
      DateTime.utc(date.year, date.month, date.day, time.hour, time.minute),
    );
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'That local time was skipped by a clock change. Choose another time.',
          ),
        ),
      );
      return null;
    }
    if (candidates.length == 1) return candidates.single;
    return showDialog<DateTime>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose the time occurrence'),
        children: [
          for (final item in candidates)
            SimpleDialogOption(
              child: Text(
                '${DateFormat.jm().format(item)} ${item.timeZoneName}',
              ),
              onPressed: () => Navigator.pop(context, item),
            ),
        ],
      ),
    );
  }

  Future<void> editBreak([int? index]) async {
    final old = index == null ? null : entries[index];
    final zone = selectedZone;
    final a = await pick(
      old == null
          ? start
          : tz.TZDateTime.fromMillisecondsSinceEpoch(zone, old.start),
    );
    if (!mounted || a == null) return;
    final b = await pick(
      old == null
          ? a.add(const Duration(minutes: 30))
          : tz.TZDateTime.fromMillisecondsSinceEpoch(zone, old.end),
    );
    if (!mounted || b == null) return;
    final paid = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Break type'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Unpaid'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Paid'),
          ),
        ],
      ),
    );
    if (!mounted || paid == null) return;
    setState(() {
      final entry = WorkBreak(epoch(a), epoch(b), paid);
      if (index == null) {
        entries.add(entry);
      } else {
        entries[index] = entry;
      }
    });
  }

  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.row?['id'] as int?;
    return Scaffold(
      appBar: AppBar(
        title: Text(id == null ? 'Manual entry' : 'Shift details'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ListTile(
            title: const Text('Shift timezone'),
            subtitle: Text(selectedZone.name),
            leading: const Icon(Icons.public_outlined),
            onTap: () async {
              final choice = await Navigator.push<tz.Location>(
                context,
                MaterialPageRoute(builder: (_) => const ZonePicker()),
              );
              if (choice == null || !mounted) return;
              setState(() {
                selectedZone = choice;
                start = tz.TZDateTime.fromMillisecondsSinceEpoch(
                  choice,
                  epoch(start),
                );
                end = tz.TZDateTime.fromMillisecondsSinceEpoch(
                  choice,
                  epoch(end),
                );
              });
            },
          ),
          for (final (label, value) in [
            ('Clock in', start),
            ('Clock out', end),
          ])
            ListTile(
              title: Text(label),
              subtitle: Text(shiftTime(context, value)),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: () async {
                final picked = await pick(value);
                if (mounted && picked != null) {
                  setState(() {
                    if (label == 'Clock in') {
                      start = picked;
                    } else {
                      end = picked;
                    }
                  });
                }
              },
            ),
          TextField(
            controller: notes,
            maxLength: 1000,
            decoration: const InputDecoration(labelText: 'Notes'),
          ),
          if (loadError != null) Text(loadError!),
          if (loading) const LinearProgressIndicator(),
          for (var i = 0; i < entries.length; i++)
            ListTile(
              title: Text(entries[i].paid ? 'Paid break' : 'Unpaid break'),
              subtitle: Text(durationLabel(entries[i].end - entries[i].start)),
              onTap: () => editBreak(i),
              trailing: IconButton(
                tooltip: 'Remove break',
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () => setState(() => entries.removeAt(i)),
              ),
            ),
          TextButton.icon(
            onPressed: loading ? null : () => editBreak(),
            icon: const Icon(Icons.add),
            label: const Text('Add break'),
          ),
          FilledButton(
            onPressed: loading || saving || loadError != null
                ? null
                : () async {
                    setState(() => saving = true);
                    final success = await perform(
                      context,
                      ref,
                      (store) => store.saveManual(
                        id: id,
                        job: widget.job,
                        start: epoch(start),
                        end: epoch(end),
                        zone: selectedZone.name,
                        notes: notes.text,
                        entries: entries,
                      ),
                    );
                    if (!context.mounted) return;
                    if (success) {
                      workAds.completedWorkAction();
                      Navigator.pop(context);
                    } else {
                      setState(() => saving = false);
                    }
                  },
            child: const Text('Save shift'),
          ),
          if (id != null)
            TextButton(
              onPressed: saving
                  ? null
                  : () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Delete this shift?'),
                          content: const Text(
                            'The shift and its breaks will be removed.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true &&
                          context.mounted &&
                          await perform(
                            context,
                            ref,
                            (store) => store.delete(id),
                          ) &&
                          context.mounted) {
                        Navigator.pop(context);
                      }
                    },
              child: const Text('Delete shift'),
            ),
        ],
      ),
    );
  }
}

class ZonePicker extends StatefulWidget {
  const ZonePicker({super.key});
  @override
  State<ZonePicker> createState() => _ZonePickerState();
}

class _ZonePickerState extends State<ZonePicker> {
  var query = '';
  final names = [
    'UTC',
    ...tz.timeZoneDatabase.locations.keys.where(
      (name) => name.contains('/') && name != 'Etc/UTC',
    ),
  ]..sort();

  @override
  Widget build(BuildContext context) {
    final filtered = names
        .where(
          (name) => name.replaceAll('_', ' ').toLowerCase().contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Shift timezone')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Search timezones',
              ),
              onChanged: (value) =>
                  setState(() => query = value.trim().toLowerCase()),
            ),
          ),
          if (filtered.isEmpty) const Text('No matching timezone.'),
          Expanded(
            child: ListView.builder(
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final name = filtered[index];
                return ListTile(
                  title: Text(name.replaceAll('_', ' ')),
                  onTap: () => Navigator.pop(context, location(name)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
