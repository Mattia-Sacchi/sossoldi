import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import 'sync_backups_page.dart';

class RestoreBackupDialog extends StatefulWidget {
  const RestoreBackupDialog({required this.createdAt, super.key});

  final DateTime createdAt;

  @override
  State<RestoreBackupDialog> createState() => _RestoreBackupDialogState();
}

class _RestoreBackupDialogState extends State<RestoreBackupDialog> {
  bool _backupFirst = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.backupRestoreTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.backupRestoreContent(
              formatSyncDate(context, widget.createdAt),
            ),
          ),
          const SizedBox(height: Sizes.md),
          CheckboxListTile(
            value: _backupFirst,
            onChanged: (value) => setState(() => _backupFirst = value!),
            title: Text(l10n.backupRestoreBackupFirst),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
        ],
      ),
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Sizes.sm,
          children: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(_backupFirst),
              child: Text(l10n.confirm),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      ],
    );
  }
}
