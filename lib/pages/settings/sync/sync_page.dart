import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import '../../../ui/snack_bars/snack_bar.dart';
import '../../../ui/widgets/default_card.dart';
import '../backup/widgets/backup_option_card.dart';
import 'sync_backups_page.dart';
import 'sync_intro_page.dart';
import 'sync_security_page.dart';

// UI only: no server behind these pages, the data shown is sample data.
class SyncPage extends StatefulWidget {
  const SyncPage({super.key});

  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  bool _connected = false;
  String _username = '';
  String _serverUrl = '';
  DateTime? _lastSyncAt;
  final _backups = SampleBackups();

  @override
  void dispose() {
    _backups.dispose();
    super.dispose();
  }

  void _onSetupDone(String username, String serverUrl) {
    setState(() {
      _connected = true;
      _username = username.isEmpty ? 'mario' : username;
      _serverUrl = serverUrl.isEmpty ? 'https://sync.example.org' : serverUrl;
      _lastSyncAt = DateTime.now();
    });
    final route = ModalRoute.of(context);
    Navigator.of(context).popUntil((r) => r == route);
  }

  void _syncNow() {
    setState(() => _lastSyncAt = DateTime.now());
    showSnackBar(context, message: AppLocalizations.of(context)!.syncCompleted);
  }

  void _disconnect() {
    setState(() => _connected = false);
    final route = ModalRoute.of(context);
    Navigator.of(context).popUntil((r) => r == route);
  }

  void _accountDeleted() {
    _disconnect();
    showSnackBar(
      context,
      message: AppLocalizations.of(context)!.syncAccountDeleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_connected) return SyncIntroPage(onDone: _onSetupDone);

    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(l10n.syncTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Sizes.lg),
        children: [
          Text(l10n.syncIntro),
          const SizedBox(height: Sizes.xl),
          _status(),
        ],
      ),
    );
  }

  Widget _status() {
    final l10n = AppLocalizations.of(context)!;
    final last = _lastSyncAt == null
        ? l10n.syncNeverSynced
        : l10n.syncLastSync(formatSyncDate(context, _lastSyncAt!));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DefaultCard(
          onTap: null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.syncConnectedAs(_username),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: Sizes.sm),
              Text(l10n.syncServerLabel(_serverUrl)),
              Text(last),
              Text(l10n.syncPendingChanges('0')),
            ],
          ),
        ),
        const SizedBox(height: Sizes.lg),
        FilledButton.icon(
          onPressed: _syncNow,
          icon: const Icon(Icons.sync),
          label: Text(l10n.syncNow),
        ),
        const SizedBox(height: Sizes.xl),
        const SizedBox(height: Sizes.xl),
        _pageButton(
          icon: Icons.backup_outlined,
          title: l10n.backupSectionTitle,
          subtitle: l10n.backupListTitle(
            '${_backups.items.length}',
            '${SampleBackups.maxBackups}',
          ),
          page: SyncBackupsPage(backups: _backups),
        ),
        _pageButton(
          icon: Icons.shield_outlined,
          title: l10n.syncSecurityTitle,
          subtitle: l10n.syncSecurityDesc,
          page: SyncSecurityPage(
            onDisconnect: _disconnect,
            onAccountDeleted: _accountDeleted,
          ),
        ),
      ],
    );
  }

  Widget _pageButton({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget page,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Sizes.sm),
    child: BackupOptionCard(
      icon: icon,
      title: title,
      description: subtitle,
      onTap: () async {
        await Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => page));
        // The backup count on the card may have changed.
        if (mounted) setState(() {});
      },
    ),
  );
}
