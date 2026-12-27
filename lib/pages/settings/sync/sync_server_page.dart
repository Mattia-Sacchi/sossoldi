import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import 'sync_register_page.dart';
import 'sync_setup_scaffold.dart';

class SyncServerPage extends StatefulWidget {
  const SyncServerPage({super.key, required this.onDone});

  final SyncSetupDone onDone;

  @override
  State<SyncServerPage> createState() => _SyncServerPageState();
}

class _SyncServerPageState extends State<SyncServerPage> {
  final _url = TextEditingController();

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  void _next() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SyncRegisterPage(
          serverUrl: _url.text.trim(),
          onDone: widget.onDone,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SyncSetupScaffold(
      step: 2,
      title: l10n.syncServerTitle,
      actionLabel: l10n.syncServerVerify,
      onAction: _next,
      body: Column(
        children: [
          Text(
            l10n.syncServerBody,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: Sizes.xl),
          SyncSetupCard(
            child: TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _next(),
              decoration: InputDecoration(
                labelText: l10n.syncServerUrl,
                prefixIcon: const Icon(Icons.dns_outlined),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
