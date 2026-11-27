part of '../../main.dart';

const jobColors = [
  Colors.teal,
  Colors.indigo,
  Colors.orange,
  Colors.purple,
  Colors.blueGrey,
];

class JobsPage extends ConsumerWidget {
  const JobsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Jobs')),
    body: ListenableBuilder(
      listenable: purchases,
      builder: (context, _) => ref
          .watch(dashboard)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => storageError(ref),
            data: (data) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (purchases.premium)
                  FilledButton.icon(
                    onPressed: () => open(context),
                    icon: const Icon(Icons.add),
                    label: const Text('Add job'),
                  ),
                for (final job in data.jobs)
                  ListTile(
                    leading: Icon(
                      Icons.work_outline,
                      color: jobColors[job['color'] as int],
                    ),
                    title: Text(job['name'] as String),
                    subtitle: Text(
                      job['archived'] == 1
                          ? 'Archived'
                          : '${job['currency']} ${minorLabel(BigInt.from(job['rate'] as int))} per hour',
                    ),
                    onTap: () => open(context, job),
                  ),
              ],
            ),
          ),
    ),
  );

  void open(BuildContext context, [RecordRow? job]) {
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => JobSettings(job: job)));
  }
}

class JobSettings extends ConsumerStatefulWidget {
  const JobSettings({super.key, this.job});
  final RecordRow? job;

  @override
  ConsumerState<JobSettings> createState() => _JobSettingsState();
}

class _JobSettingsState extends ConsumerState<JobSettings> {
  late final name = TextEditingController(text: widget.job?['name'] as String?);
  late final employer = TextEditingController(
    text: widget.job?['employer'] as String?,
  );
  late final rate = TextEditingController(
    text: minorLabel(BigInt.from(widget.job?['rate'] as int? ?? 0)),
  );
  late final weekly = TextEditingController(
    text: ((widget.job?['weekly_seconds'] as int? ?? 144000) ~/ 3600)
        .toString(),
  );
  late final daily = TextEditingController(
    text: ((widget.job?['daily_seconds'] as int? ?? 0) ~/ 3600).toString(),
  );
  late final multiplier = TextEditingController(
    text: ((widget.job?['multiplier'] as int? ?? 1500) / 1000).toString(),
  );
  late String currency = widget.job?['currency'] as String? ?? 'USD';
  late int color = widget.job?['color'] as int? ?? 0;
  late bool paid = widget.job?['default_paid'] == 1;
  bool saving = false;

  int? decimal(String input, int digits) {
    final match = RegExp(r'^(\d{1,8})(?:\.(\d+))?$').firstMatch(input.trim());
    if (match == null || (match[2]?.length ?? 0) > digits) return null;
    final decimal = int.parse((match[2] ?? '').padRight(digits, '0'));
    return int.parse(match[1]!) * (digits == 2 ? 100 : 1000) + decimal;
  }

  @override
  void dispose() {
    for (final controller in [
      name,
      employer,
      rate,
      weekly,
      daily,
      multiplier,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget field(
    TextEditingController controller,
    String label, {
    bool number = false,
  }) => TextField(
    controller: controller,
    maxLength: number ? null : 120,
    keyboardType: number
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) {
    final id = widget.job?['id'] as int?;
    final archived = widget.job?['archived'] == 1;
    return Scaffold(
      appBar: AppBar(title: Text(id == null ? 'Add job' : 'Job settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          field(name, 'Job name'),
          field(employer, 'Employer or client'),
          field(rate, 'Hourly rate', number: true),
          DropdownButton<String>(
            value: currency,
            isExpanded: true,
            onChanged: (value) {
              if (value != null) setState(() => currency = value);
            },
            items: [
              for (final code in [
                'USD',
                'GBP',
                'EUR',
                'CAD',
                'AUD',
                'INR',
                'BDT',
              ])
                DropdownMenuItem(value: code, child: Text(code)),
            ],
          ),
          field(weekly, 'Weekly overtime threshold (hours)', number: true),
          if (purchases.premium) ...[
            field(daily, 'Daily overtime threshold (hours)', number: true),
            field(multiplier, 'Overtime multiplier', number: true),
          ],
          const Text('A threshold of zero turns that rule off.'),
          SwitchListTile(
            value: paid,
            title: const Text('Prefer paid breaks'),
            onChanged: (value) => setState(() => paid = value),
          ),
          DropdownButton<int>(
            value: color,
            isExpanded: true,
            onChanged: (value) {
              if (value != null) setState(() => color = value);
            },
            items: [
              for (final (index, name) in [
                'Teal',
                'Indigo',
                'Orange',
                'Purple',
                'Slate',
              ].indexed)
                DropdownMenuItem(
                  value: index,
                  child: Text(name, style: TextStyle(color: jobColors[index])),
                ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: saving
                ? null
                : () async {
                    setState(() => saving = true);
                    final saved = await perform(context, ref, (store) async {
                      final minor = decimal(rate.text, 2);
                      final weeklyHours = int.tryParse(weekly.text.trim());
                      final dailyHours = int.tryParse(daily.text.trim());
                      final factor = decimal(multiplier.text, 3);
                      if (minor == null ||
                          weeklyHours == null ||
                          dailyHours == null ||
                          factor == null) {
                        throw StateError(
                          'Enter a valid rate, threshold, and multiplier.',
                        );
                      }
                      await store.editJob(
                        id,
                        name.text,
                        minor,
                        currency,
                        weeklyHours * 3600,
                        dailySeconds: dailyHours * 3600,
                        multiplier: factor,
                        advanced: purchases.premium,
                        employer: employer.text,
                        color: color,
                        defaultPaid: paid,
                      );
                    });
                    if (!context.mounted) return;
                    if (saved) {
                      Navigator.pop(context);
                    } else {
                      setState(() => saving = false);
                    }
                  },
            child: const Text('Save job'),
          ),
          if (id != null && (purchases.premium || !archived))
            OutlinedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (await perform(
                            context,
                            ref,
                            (store) => store.archiveJob(
                              id,
                              !archived,
                              advanced: purchases.premium,
                            ),
                          ) &&
                          context.mounted) {
                        Navigator.pop(context);
                      }
                    },
              child: Text(archived ? 'Restore job' : 'Archive job'),
            ),
        ],
      ),
    );
  }
}
