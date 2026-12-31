import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import '../../../ui/widgets/default_card.dart';

typedef SyncSetupDone = void Function(String username, String serverUrl);

const int syncSetupSteps = 3;

// Same username limits as the server. The password never reaches the
// server, so only the app can check its length.
const int syncMinUsernameLength = 3;
const int syncMaxUsernameLength = 64;
const int syncMinPasswordLength = 10;

class SyncSetupScaffold extends StatelessWidget {
  const SyncSetupScaffold({
    super.key,
    this.step,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
    this.secondary,
    this.canGoBack = true,
    this.busy = false,
    this.error,
  });

  final int? step;
  final String title;
  final Widget body;
  final String actionLabel;
  final VoidCallback onAction;

  final Widget? secondary;

  final bool canGoBack;
  final bool busy;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return PopScope(
      canPop: canGoBack && !busy,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: canGoBack
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new),
                  onPressed: busy
                      ? null
                      : () => Navigator.of(context).maybePop(),
                )
              : null,
          title: Text(l10n.syncTitle),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Sizes.lg),
            child: Column(
              children: [
                if (step != null)
                  Text(
                    l10n.syncStep('$step', '$syncSetupSteps').toUpperCase(),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                const SizedBox(height: Sizes.lg),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: Sizes.lg),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: body,
                  ),
                ),
                const SizedBox(height: Sizes.sm),
                if (busy) const LinearProgressIndicator(),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Sizes.sm),
                    child: Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ElevatedButton(
                  onPressed: busy ? null : onAction,
                  child: Center(child: Text(actionLabel)),
                ),
                if (secondary != null)
                  IgnorePointer(ignoring: busy, child: secondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SyncSetupCard extends StatelessWidget {
  const SyncSetupCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: DefaultCard(
      onTap: null,
      child: Padding(padding: const EdgeInsets.all(Sizes.sm), child: child),
    ),
  );
}
