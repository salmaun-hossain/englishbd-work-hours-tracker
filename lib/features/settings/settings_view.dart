part of '../../main.dart';

class Settings extends ConsumerWidget {
  const Settings({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(revision);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: const Text('Appearance'),
          trailing: DropdownButton<ThemeMode>(
            value: ref.watch(theme),
            onChanged: (mode) async {
              if (mode == null) return;
              try {
                await ref.read(theme.notifier).choose(mode);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not save appearance.')),
                  );
                }
              }
            },
            items: [
              for (final mode in ThemeMode.values)
                DropdownMenuItem(
                  value: mode,
                  child: Text(
                    mode.name[0].toUpperCase() + mode.name.substring(1),
                  ),
                ),
            ],
          ),
        ),
        ListTile(
          leading: const Icon(Icons.backup_outlined),
          title: const Text('Backup and restore'),
          onTap: () => Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute<void>(builder: (_) => const BackupSettings()),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.notifications_outlined),
          title: const Text('Reminders'),
          onTap: () => Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute<void>(builder: (_) => const ReminderSettings()),
          ),
        ),
        if (Purchases.enabled)
          ListTile(
            leading: const Icon(Icons.workspace_premium_outlined),
            title: const Text('Work Hours Tracker Pro'),
            onTap: () => showPremium(context),
          ),
        if (WorkAds.hasAny)
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Ad privacy options'),
            onTap: () async {
              try {
                await workAds.privacyOptions();
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Privacy options are unavailable.'),
                    ),
                  );
                }
              }
            },
          ),
        ListTile(
          leading: const Icon(Icons.work_outline),
          title: const Text('Jobs and hourly rates'),
          onTap: () => Navigator.of(
            context,
            rootNavigator: true,
          ).push(MaterialPageRoute<void>(builder: (_) => const JobsPage())),
        ),
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Privacy'),
          onTap: () => showPrivacy(context),
        ),
        for (final (key, label, options) in const [
          (
            'time_format',
            'Time format',
            {'system': 'System default', '12': '12-hour', '24': '24-hour'},
          ),
          (
            'date_format',
            'Date format',
            {
              'system': 'Nov 28, 2026',
              'iso': '2026-11-28',
              'day_first': '28 Nov 2026',
            },
          ),
        ])
          ListTile(
            leading: const Icon(Icons.language_outlined),
            title: Text(label),
            subtitle: Text(
              options[(key == 'time_format'
                          ? ref.watch(regionalPreferences).value?.time
                          : ref.watch(regionalPreferences).value?.date) ??
                      'system'] ??
                  options['system']!,
            ),
            onTap: () async {
              final value = await showDialog<String>(
                context: context,
                builder: (context) => SimpleDialog(
                  title: Text(label),
                  children: [
                    for (final option in options.entries)
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(context, option.key),
                        child: Text(option.value),
                      ),
                  ],
                ),
              );
              if (value != null && context.mounted) {
                await perform(
                  context,
                  ref,
                  (store) => store.setPreference(key, value),
                );
              }
            },
          ),
        ListTile(
          leading: const Icon(Icons.date_range_outlined),
          title: const Text('Week starts on'),
          subtitle: Text(
            ref.watch(dashboard).value?.weekStart == DateTime.sunday
                ? 'Sunday'
                : 'Monday',
          ),
          onTap: () async {
            final value = await showDialog<int>(
              context: context,
              builder: (context) => SimpleDialog(
                title: const Text('Week starts on'),
                children: [
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, DateTime.monday),
                    child: const Text('Monday'),
                  ),
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, DateTime.sunday),
                    child: const Text('Sunday'),
                  ),
                ],
              ),
            );
            if (value != null && context.mounted) {
              await perform(
                context,
                ref,
                (store) => store.setPreference('week_start', value.toString()),
              );
            }
          },
        ),
        if (ref.watch(diagnosticsProvider) case final diagnostics?)
          SwitchListTile(
            title: const Text('Local diagnostics'),
            value: diagnostics.enabled,
            subtitle: const Text(
              'Count app events and errors on this device. Turning this off clears the counters.',
            ),
            onChanged: (enabled) => perform(context, ref, (store) async {
              await store.setDiagnostics(enabled);
              diagnostics.enabled = enabled;
            }),
          ),
        ListTile(
          leading: const Icon(Icons.delete_outline),
          title: const Text('Delete work records'),
          onTap: () async {
            final approved = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Delete all work records?'),
                content: const Text(
                  'Jobs, shifts, breaks and notes will be deleted from this device. Files previously saved with the document picker remain where you saved them.',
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
            if (approved == true && context.mounted) {
              await perform(context, ref, (store) => store.clearRecords());
            }
          },
        ),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: const Text('About'),
          onTap: () => showAboutDialog(
            context: context,
            applicationName: 'Work Hours Tracker',
            applicationVersion: '1.0.0',
            children: const [
              Text('EnglishBD · VidCarry LLC'),
              SelectableText('support@englishbd.com'),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> showPrivacy(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Privacy'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Work records, rates and notes stay in the app’s private database. You choose where to save or share exports and backups.',
          ),
          const SizedBox(height: 12),
          const Text(
            'Local diagnostics are optional and count events without recording shift details. Clear counters by turning diagnostics off.',
          ),
          if (Purchases.enabled)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Purchase verification sends the Play purchase token and an app-specific installation identifier to the verification service.',
              ),
            ),
          if (WorkAds.hasAny)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Google can process device and ad interaction information when ads are requested. See Settings for ad privacy options.',
              ),
            ),
          const SizedBox(height: 12),
          const SelectableText('support@englishbd.com'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () async {
          try {
            await const MethodChannel(
              'englishbd.work_hours/privacy',
            ).invokeMethod<void>('openPolicy');
          } on PlatformException {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Open englishbd.com/privacy in your browser.'),
                ),
              );
            }
          }
        },
        child: const Text('Privacy policy'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  ),
);
