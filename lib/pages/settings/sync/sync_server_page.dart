import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../providers/sync_provider.dart';
import '../../../services/sync/sync_api_client.dart';
import '../../../ui/device.dart';
import 'sync_errors.dart';
import 'sync_login_page.dart';
import 'sync_register_page.dart';
import 'sync_setup_scaffold.dart';

class SyncServerPage extends ConsumerStatefulWidget {
  const SyncServerPage({super.key, required this.onDone});

  final SyncSetupDone onDone;

  @override
  ConsumerState<SyncServerPage> createState() => _SyncServerPageState();
}

class _SyncServerPageState extends ConsumerState<SyncServerPage> {
  final _url = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final url = SyncApiClient.normalizeBaseUrl(_url.text);
      final info = await ref.read(syncServiceProvider).checkServer(url);
      if (!mounted) return;
      if (SyncApiClient.isPlainHttp(url) && !await _acceptPlainHttp()) return;
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => info.registrationOpen
              ? SyncRegisterPage(serverUrl: url, onDone: widget.onDone)
              : SyncLoginPage(
                  serverUrl: url,
                  onDone: widget.onDone,
                  registrationOpen: false,
                ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = syncServerErrorText(l10n, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _acceptPlainHttp() async {
    final l10n = AppLocalizations.of(context)!;
    final warning = Theme.of(context).colorScheme.error;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(Icons.lock_open_outlined, color: warning, size: 48),
        title: Text(l10n.syncInsecureTitle),
        content: Text(l10n.syncInsecureBody),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Sizes.sm,
            children: [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l10n.cancel),
              ),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l10n.syncInsecureContinue),
              ),
            ],
          ),
        ],
      ),
    );
    return accepted ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SyncSetupScaffold(
      step: 2,
      title: l10n.syncServerTitle,
      actionLabel: l10n.syncServerVerify,
      onAction: _verify,
      busy: _busy,
      error: _error,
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
              enabled: !_busy,
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _verify(),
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
