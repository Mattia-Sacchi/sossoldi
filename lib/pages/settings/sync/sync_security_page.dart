import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import 'change_password_page.dart';

class SyncSecurityPage extends StatelessWidget {
  const SyncSecurityPage({
    super.key,
    required this.onDisconnect,
    required this.onAccountDeleted,
  });

  final VoidCallback onDisconnect;
  final VoidCallback onAccountDeleted;

  Future<void> _disconnect(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.syncDisconnect),
        content: Text(l10n.syncDisconnectContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.syncDisconnect),
          ),
        ],
      ),
    );
    if (confirmed ?? false) onDisconnect();
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final error = Theme.of(context).colorScheme.error;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: error, size: 48),
        title: Text(
          l10n.syncDeleteAccountTitle,
          style: TextStyle(color: error),
        ),
        content: Text(l10n.syncDeleteAccountBody),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Sizes.sm,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: error,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l10n.syncDeleteAccountConfirm),
              ),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l10n.cancel),
              ),
            ],
          ),
        ],
      ),
    );
    if (confirmed ?? false) onAccountDeleted();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.syncSecurityTitle)),
      body: ListView(
        padding: const EdgeInsets.all(Sizes.lg),
        children: [
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<bool>(
                builder: (_) => const ChangePasswordPage(),
              ),
            ),
            icon: const Icon(Icons.password),
            label: Text(l10n.syncChangePasswordTitle),
          ),
          const SizedBox(height: Sizes.md),
          FilledButton.icon(
            onPressed: () => _disconnect(context),
            icon: const Icon(Icons.link_off),
            label: Text(l10n.syncDisconnect),
          ),
          const SizedBox(height: Sizes.xl),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => _deleteAccount(context),
            icon: const Icon(Icons.delete_forever_outlined),
            label: Text(l10n.syncDeleteAccount),
          ),
        ],
      ),
    );
  }
}
