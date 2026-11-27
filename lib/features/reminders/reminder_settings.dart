// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _alarms = MethodChannel('englishbd.work_hours/reminders');
const _labels = <int, String>{
  1: 'Clock in',
  2: 'Clock out',
  3: 'Break',
  4: 'Long shift',
  5: 'Daily summary',
  6: 'Weekly timesheet',
};

Future<void> syncReminderShift(int? start) async {
  try {
    await _alarms.invokeMethod<void>('syncShift', {'start': start});
  } on PlatformException {
    // Work tracking succeeds independently of notification scheduling.
  } on MissingPluginException {
    // The Android-only channel is unavailable in host tests.
  }
}

class ReminderSettings extends StatefulWidget {
  const ReminderSettings({super.key});

  @override
  State<ReminderSettings> createState() => _ReminderSettingsState();
}

class _ReminderSettingsState extends State<ReminderSettings> {
  late var schedules = load();

  Future<Map<String, int>> load() async =>
      await _alarms.invokeMapMethod<String, int>('list') ?? {};

  Future<void> save(int id, int minutes) async {
    try {
      await _alarms.invokeMethod<void>('set', {'id': id, 'minutes': minutes});
      if (mounted) setState(() => schedules = load());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update the reminder.')),
        );
      }
    }
  }

  Future<void> chooseDelay() async {
    final minutes = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Remind me after clock-in'),
        children: [
          for (final hours in [2, 4, 6, 8, 10, 12])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, hours * 60),
              child: Text('$hours hours'),
            ),
        ],
      ),
    );
    if (mounted && minutes != null) await save(4, minutes);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reminders')),
    body: FutureBuilder(
      future: schedules,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: OutlinedButton(
              onPressed: () => setState(() => schedules = load()),
              child: const Text('Retry reminders'),
            ),
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Allow notifications in Android settings to receive reminders. Android can delay delivery.',
            ),
            for (final entry in _labels.entries)
              Builder(
                builder: (context) {
                  final minutes = data[entry.key.toString()] ?? -1;
                  final time = minutes >= 0
                      ? TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60)
                      : null;
                  final frequency = entry.key == 6 ? 'Sunday' : 'Daily';
                  return ListTile(
                    title: Text(entry.value),
                    subtitle: Text(
                      time == null
                          ? 'Off'
                          : entry.key == 4
                          ? '${minutes ~/ 60}h after clock-in'
                          : '$frequency · ${time.format(context)}',
                    ),
                    trailing: time == null
                        ? null
                        : IconButton(
                            tooltip: 'Disable ${entry.value} reminder',
                            onPressed: () => save(entry.key, -1),
                            icon: const Icon(Icons.notifications_off_outlined),
                          ),
                    onTap: () async {
                      if (entry.key == 4) return chooseDelay();
                      final picked = await showTimePicker(
                        context: context,
                        initialTime:
                            time ?? const TimeOfDay(hour: 9, minute: 0),
                      );
                      if (mounted && picked != null) {
                        await save(entry.key, picked.hour * 60 + picked.minute);
                      }
                    },
                  );
                },
              ),
          ],
        );
      },
    ),
  );
}
