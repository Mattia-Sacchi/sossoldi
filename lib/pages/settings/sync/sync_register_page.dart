import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import 'sync_login_page.dart';
import 'sync_recovery_page.dart';
import 'sync_setup_scaffold.dart';

class SyncRegisterPage extends StatefulWidget {
  const SyncRegisterPage({
    super.key,
    required this.serverUrl,
    required this.onDone,
  });

  final String serverUrl;
  final SyncSetupDone onDone;

  @override
  State<SyncRegisterPage> createState() => _SyncRegisterPageState();
}

class _SyncRegisterPageState extends State<SyncRegisterPage> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _passwordConfirm = TextEditingController();
  bool _showPassword = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _passwordConfirm.dispose();
    super.dispose();
  }

  void _createAccount() {
    FocusScope.of(context).unfocus();
    _password.clear();
    _passwordConfirm.clear();
    final username = _username.text.trim();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SyncRecoveryPage(
          onConfirm: () => widget.onDone(username, widget.serverUrl),
        ),
      ),
    );
  }

  void _goToLogin() => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) =>
          SyncLoginPage(serverUrl: widget.serverUrl, onDone: widget.onDone),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SyncSetupScaffold(
      step: 3,
      title: l10n.syncRegisterTitle,
      actionLabel: l10n.syncCreateAccount,
      onAction: _createAccount,
      secondary: TextButton(
        onPressed: _goToLogin,
        child: Text(l10n.syncHaveAccount),
      ),
      body: Column(
        children: [
          SyncSetupCard(
            child: AutofillGroup(
              child: Column(
                children: [
                  TextField(
                    controller: _username,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.none,
                    autofillHints: const [AutofillHints.newUsername],
                    decoration: InputDecoration(
                      labelText: l10n.syncUsername,
                      helperText: l10n.syncUsernameHelp,
                      helperMaxLines: 2,
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: Sizes.md),
                  TextField(
                    controller: _password,
                    obscureText: !_showPassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: l10n.syncPassword,
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: l10n.syncShowPassword,
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                  ),
                  const SizedBox(height: Sizes.md),
                  TextField(
                    controller: _passwordConfirm,
                    obscureText: !_showPassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: l10n.syncPasswordConfirm,
                      prefixIcon: const Icon(Icons.lock_outline),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Sizes.lg),
          Text(
            l10n.syncCreateWarning,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
