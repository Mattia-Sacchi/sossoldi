import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import 'sync_server_page.dart';
import 'sync_setup_scaffold.dart';

const String syncServerRepoUrl =
    'https://github.com/Mattia-Sacchi/Sossoldi-Server';

class SyncIntroPage extends StatelessWidget {
  const SyncIntroPage({super.key, required this.onDone});

  final SyncSetupDone onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.primary,
    );
    Widget feature(IconData icon, String label) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Sizes.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.secondary),
          const SizedBox(width: Sizes.md),
          Expanded(child: Text(label, style: text)),
        ],
      ),
    );

    return SyncSetupScaffold(
      step: 1,
      title: l10n.syncSetupIntroTitle,
      actionLabel: l10n.syncSetupStart,
      onAction: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SyncServerPage(onDone: onDone)),
      ),
      body: Column(
        children: [
          Icon(
            Icons.cloud_sync_outlined,
            size: 80,
            color: Theme.of(context).colorScheme.secondary,
          ),
          const SizedBox(height: Sizes.lg),
          Text(
            l10n.syncSetupIntroBody,
            textAlign: TextAlign.center,
            style: text,
          ),
          const SizedBox(height: Sizes.lg),
          feature(Icons.devices_outlined, l10n.syncFeatureDevices),
          feature(Icons.lock_outline, l10n.syncFeatureEncrypted),
          feature(Icons.dns_outlined, l10n.syncFeatureSelfHosted),
          feature(Icons.cloud_off_outlined, l10n.syncFeatureOffline),
          const SizedBox(height: Sizes.lg),
          SyncSetupCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                    const SizedBox(width: Sizes.sm),
                    Expanded(
                      child: Text(
                        l10n.syncRequirementTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Sizes.sm),
                Text(l10n.syncRequirementBody, style: text),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(syncServerRepoUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(l10n.syncInstallGuide),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
