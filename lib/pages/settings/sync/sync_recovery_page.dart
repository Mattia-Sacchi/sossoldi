import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import 'sync_setup_scaffold.dart';

const String _sampleRecoveryCode = 'ABCD-EFGH-IJKL-MNOP\nQRST-UVWX-YZ23-4567';

class SyncRecoveryPage extends StatelessWidget {
  const SyncRecoveryPage({super.key, required this.onConfirm});

  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SyncSetupScaffold(
      title: l10n.syncRecoveryTitle,
      actionLabel: l10n.syncRecoveryConfirm,
      onAction: onConfirm,
      canGoBack: false,
      body: Column(
        children: [
          Icon(
            Icons.key_outlined,
            size: 64,
            color: Theme.of(context).colorScheme.secondary,
          ),
          const SizedBox(height: Sizes.lg),
          Text(
            l10n.syncRecoveryBody,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: Sizes.xl),
          SyncSetupCard(
            child: Column(
              children: [
                const SelectableText(
                  _sampleRecoveryCode,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 18,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: Sizes.sm),
                TextButton.icon(
                  onPressed: () => Clipboard.setData(
                    const ClipboardData(text: _sampleRecoveryCode),
                  ),
                  icon: const Icon(Icons.copy, size: 18),
                  label: Text(l10n.syncCopy),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
