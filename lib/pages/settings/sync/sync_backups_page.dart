import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import '../../../ui/snack_bars/snack_bar.dart';
import '../../../ui/widgets/default_card.dart';

enum BackupFrequency { daily, weekly, monthly }

class SampleBackup {
  const SampleBackup({
    required this.createdAt,
    required this.manual,
    required this.size,
    this.deviceName,
  });

  final DateTime createdAt;
  final bool manual;
  final int size;
  final String? deviceName;
}

class SampleBackups extends ChangeNotifier {
  SampleBackups() {
    final now = DateTime.now();
    _items = [
      SampleBackup(
        createdAt: now.subtract(const Duration(days: 2)),
        manual: false,
        size: 48 * 1024,
        deviceName: 'Pixel 8',
      ),
      SampleBackup(
        createdAt: now.subtract(const Duration(days: 9)),
        manual: true,
        size: 46 * 1024,
        deviceName: 'Pixel 8',
      ),
    ];
  }

  static const int maxBackups = 10;

  late final List<SampleBackup> _items;
  BackupFrequency _frequency = BackupFrequency.weekly;

  List<SampleBackup> get items => List.unmodifiable(_items);
  BackupFrequency get frequency => _frequency;

  set frequency(BackupFrequency value) {
    _frequency = value;
    notifyListeners();
  }

  void addManual() {
    _items.insert(
      0,
      SampleBackup(
        createdAt: DateTime.now(),
        manual: true,
        size: 48 * 1024,
        deviceName: 'Pixel 8',
      ),
    );
    if (_items.length > maxBackups) _items.removeLast();
    notifyListeners();
  }
}

class SyncBackupsPage extends StatelessWidget {
  const SyncBackupsPage({super.key, required this.backups});

  final SampleBackups backups;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.backupSectionTitle)),
      body: ListenableBuilder(
        listenable: backups,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(Sizes.lg),
          children: [
            for (final (frequency, label) in [
              (BackupFrequency.daily, l10n.backupDaily),
              (BackupFrequency.weekly, l10n.backupWeekly),
              (BackupFrequency.monthly, l10n.backupMonthly),
            ])
              _FrequencyOption(
                label: label,
                selected: backups.frequency == frequency,
                onTap: () => backups.frequency = frequency,
              ),
            const SizedBox(height: Sizes.sm),
            Text(
              l10n.backupFrequencyHelp('${SampleBackups.maxBackups}'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: Sizes.md),
            FilledButton.tonalIcon(
              onPressed: () {
                backups.addManual();
                showSnackBar(context, message: l10n.backupCreated);
              },
              icon: const Icon(Icons.backup_outlined),
              label: Text(l10n.backupNow),
            ),
            const SizedBox(height: Sizes.lg),
            Text(
              l10n.backupListTitle(
                '${backups.items.length}',
                '${SampleBackups.maxBackups}',
              ),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: Sizes.sm),
            if (backups.items.isEmpty)
              Text(l10n.backupEmpty)
            else
              for (final b in backups.items) _BackupTile(backup: b),
          ],
        ),
      ),
    );
  }
}

class _FrequencyOption extends StatelessWidget {
  const _FrequencyOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Sizes.xs),
      child: FilledButton.icon(
        style: selected
            ? null
            : FilledButton.styleFrom(
                backgroundColor: colors.surface,
                foregroundColor: colors.primary,
              ),
        onPressed: onTap,
        icon: Icon(
          selected ? Icons.check_circle : Icons.radio_button_unchecked,
        ),
        label: Text(label),
      ),
    );
  }
}

String formatSyncDate(BuildContext context, DateTime d) {
  final locale = Localizations.localeOf(context).toString();
  return DateFormat.yMd(locale).add_Hm().format(d.toLocal());
}

class _BackupTile extends StatelessWidget {
  const _BackupTile({required this.backup});

  final SampleBackup backup;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final kb = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    ).format((backup.size / 1024).ceil());
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Sizes.xs),
      child: DefaultCard(
        onTap: () => _askRestore(context),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          tileColor: Colors.transparent,
          leading: Icon(
            backup.manual ? Icons.touch_app_outlined : Icons.schedule,
          ),
          title: Text(formatSyncDate(context, backup.createdAt)),
          subtitle: Text(
            [
              backup.manual ? l10n.backupManual : l10n.backupAuto,
              ?backup.deviceName,
              l10n.backupSizeKb(kb),
            ].join(' · '),
          ),
          trailing: const Icon(Icons.restore),
        ),
      ),
    );
  }

  Future<void> _askRestore(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final choice = await showDialog<_RestoreChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.backupRestoreTitle),
        content: Text(
          l10n.backupRestoreContent(formatSyncDate(context, backup.createdAt)),
        ),
        actionsOverflowDirection: VerticalDirection.up,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.backupRestoreNo),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_RestoreChoice.restore),
            child: Text(l10n.backupRestoreYes),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_RestoreChoice.backupThenRestore),
            child: Text(l10n.backupRestoreYesWithBackup),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    // UI only: nothing is actually restored.
    showSnackBar(context, message: l10n.backupRestored);
  }
}

enum _RestoreChoice { restore, backupThenRestore }
