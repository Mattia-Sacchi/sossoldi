import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import 'sync_register_page.dart';
import 'sync_setup_scaffold.dart';

class SyncLoginPage extends StatefulWidget {
  const SyncLoginPage({
    super.key,
    required this.serverUrl,
    required this.onDone,
    this.registrationOpen = true,
  });

  final String serverUrl;
  final SyncSetupDone onDone;
  final bool registrationOpen;

  @override
  State<SyncLoginPage> createState() => _SyncLoginPageState();
}

class _SyncLoginPageState extends State<SyncLoginPage> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    FocusScope.of(context).unfocus();
    _password.clear();
    if (await _confirmReplace() && mounted) {
      widget.onDone(_username.text.trim(), widget.serverUrl);
    }
  }

  Future<bool> _confirmReplace() async {
    final l10n = AppLocalizations.of(context)!;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l10n.syncReplaceTitle),
            content: Text(l10n.syncReplaceContent),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l10n.syncReplaceConfirm),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _goToRegister() => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) =>
          SyncRegisterPage(serverUrl: widget.serverUrl, onDone: widget.onDone),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SyncSetupScaffold(
      step: 3,
      title: l10n.syncLoginTitle,
      actionLabel: l10n.syncLogIn,
      onAction: _logIn,
      secondary: widget.registrationOpen
          ? TextButton(
              onPressed: _goToRegister,
              child: Text(l10n.syncNoAccount),
            )
          : null,
      body: SyncSetupCard(
        child: AutofillGroup(
          child: Column(
            children: [
              TextField(
                controller: _username,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.none,
                autofillHints: const [AutofillHints.username],
                decoration: InputDecoration(
                  labelText: l10n.syncUsername,
                  prefixIcon: const Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: Sizes.md),
              TextField(
                controller: _password,
                obscureText: !_showPassword,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(
                  labelText: l10n.syncPassword,
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: l10n.syncShowPassword,
                    icon: Icon(
                      _showPassword ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
