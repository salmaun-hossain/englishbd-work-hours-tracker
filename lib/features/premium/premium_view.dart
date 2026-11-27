part of '../../main.dart';

void showPremium(BuildContext context) {
  unawaited(purchases.load());
  Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => const PremiumScreen()));
}

class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Work Hours Tracker Pro')),
    body: ListenableBuilder(
      listenable: purchases,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'One purchase. Lifetime access.',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const ListTile(
            leading: Icon(Icons.picture_as_pdf_outlined),
            title: Text('Export PDF and CSV timesheets'),
          ),
          const ListTile(
            leading: Icon(Icons.work_outline),
            title: Text('Multiple jobs and custom overtime rules'),
          ),
          const ListTile(
            leading: Icon(Icons.calendar_month_outlined),
            title: Text('Custom pay periods and reports'),
          ),
          const ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Password-protected backups'),
          ),
          const ListTile(
            leading: Icon(Icons.remove_circle_outline),
            title: Text('Export without watching ads'),
          ),
          if (purchases.loading) const LinearProgressIndicator(),
          if (purchases.message != null) Text(purchases.message!),
          if (purchases.premium)
            const Text('Pro is active.')
          else if (purchases.product != null)
            FilledButton(
              onPressed: purchases.busy ? null : purchases.buy,
              child: Text('Buy Pro · ${purchases.product!.price}'),
            ),
          OutlinedButton(
            onPressed: purchases.busy ? null : purchases.restore,
            child: const Text('Restore purchases'),
          ),
          const Text(
            'Google Play processes the purchase. Online verification is required periodically.',
          ),
          TextButton(
            onPressed: () => showPrivacy(context),
            child: const Text('Privacy'),
          ),
          TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Purchase terms'),
                content: const Text(
                  'Pro is a one-time Google Play purchase with no subscription. Restore with the same Play account. Google Play handles payments and refunds.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
            child: const Text('Purchase terms'),
          ),
        ],
      ),
    ),
  );
}
