part of '../../main.dart';

const documents = MethodChannel('englishbd.work_hours/documents');

Future<bool> saveBackup(
  WorkStore store,
  String name, {
  String? password,
}) async {
  if (await store.active() != null) {
    throw StateError('Clock out before creating a backup.');
  }
  final bytes = await createBackup(store);
  return await documents.invokeMethod<bool>('save', {
        'bytes': password == null
            ? bytes
            : await Isolate.run(() => encryptBackup(bytes, password)),
        'name': name,
        'type': 'application/json',
      }) ??
      false;
}

class BackupSettings extends ConsumerStatefulWidget {
  const BackupSettings({super.key});
  @override
  ConsumerState<BackupSettings> createState() => _BackupSettingsState();
}

class _BackupSettingsState extends ConsumerState<BackupSettings> {
  bool busy = false;

  Future<void> run(Future<void> Function(WorkStore) action) async {
    setState(() => busy = true);
    await perform(context, ref, action);
    if (mounted) setState(() => busy = false);
  }

  Future<String?> passwordDialog({required bool creating}) async {
    var value = '';
    var confirmation = '';
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(creating ? 'Protect your backup' : 'Unlock your backup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (creating)
                  const Text(
                    'Keep your password somewhere safe. You’ll need it to restore this backup.',
                  ),
                TextField(
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                  onChanged: (text) => update(() => value = text),
                ),
                if (creating)
                  TextField(
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm password',
                    ),
                    onChanged: (text) => update(() => confirmation = text),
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
              onPressed: value.isEmpty || (creating && value != confirmation)
                  ? null
                  : () => Navigator.pop(context, value),
              child: Text(creating ? 'Continue' : 'Unlock'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Backup and restore')),
    body: ListenableBuilder(
      listenable: purchases,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Save a copy of your jobs, completed shifts, breaks, and notes. Anyone with access to an unprotected file can read it.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: busy
                ? null
                : () => run((store) async {
                    if (await saveBackup(store, 'work-hours-backup.json') &&
                        context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Backup saved.')),
                      );
                    }
                  }),
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save backup'),
          ),
          if (purchases.premium)
            OutlinedButton.icon(
              onPressed: busy
                  ? null
                  : () => run((store) async {
                      final password = await passwordDialog(creating: true);
                      if (password == null || !purchases.premium) return;
                      if (await saveBackup(
                            store,
                            'work-hours-protected.json',
                            password: password,
                          ) &&
                          context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Protected backup saved.'),
                          ),
                        );
                      }
                    }),
              icon: const Icon(Icons.lock_outline),
              label: const Text('Save protected backup'),
            ),
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () => run((store) async {
                    final bytes = await documents.invokeMethod<Uint8List>(
                      'openBackup',
                    );
                    if (bytes == null || !context.mounted) return;
                    final protected = isEncryptedBackup(bytes);
                    final password = protected
                        ? await passwordDialog(creating: false)
                        : null;
                    if (protected && password == null) return;
                    final decoded = password == null
                        ? bytes
                        : await Isolate.run(
                            () => decryptBackup(bytes, password),
                          );
                    validateBackup(decoded);
                    if (!context.mounted) return;
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Replace your work records?'),
                        content: const Text(
                          'Save a recovery copy before replacing jobs, shifts, and breaks with the selected backup.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Save recovery copy'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true ||
                        !await saveBackup(
                          store,
                          'work-hours-before-restore.json',
                          password: password,
                        )) {
                      return;
                    }
                    await restoreBackup(store, decoded);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Work records restored.')),
                      );
                    }
                  }),
            icon: const Icon(Icons.restore),
            label: const Text('Restore backup'),
          ),
        ],
      ),
    ),
  );
}
