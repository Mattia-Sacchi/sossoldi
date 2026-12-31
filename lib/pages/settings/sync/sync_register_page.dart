import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../providers/sync_provider.dart';
import '../../../ui/device.dart';
import 'sync_errors.dart';
import 'sync_login_page.dart';
import 'sync_recovery_page.dart';
import 'sync_setup_scaffold.dart';

class SyncRegisterPage extends ConsumerStatefulWidget {
  const SyncRegisterPage({
    super.key,
    required this.serverUrl,
    required this.onDone,
  });

  final String serverUrl;
  final SyncSetupDone onDone;

  @override
  ConsumerState<SyncRegisterPage> createState() => _SyncRegisterPageState();
}

class _SyncRegisterPageState extends ConsumerState<SyncRegisterPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _passwordConfirm = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _passwordConfirm.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final username = _username.text.trim();
      final recoveryCode = await ref
          .read(syncServiceProvider)
          .register(
            serverUrl: widget.serverUrl,
            username: username,
            password: _password.text,
          );
      _password.clear();
      _passwordConfirm.clear();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SyncRecoveryPage(
            recoveryCode: recoveryCode,
            onConfirm: () => widget.onDone(username, widget.serverUrl),
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = syncRegisterErrorText(l10n, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
    String? required(String? value) =>
        (value == null || value.isEmpty) ? l10n.syncFieldRequired : null;
    return SyncSetupScaffold(
      step: 3,
      title: l10n.syncRegisterTitle,
      actionLabel: l10n.syncCreateAccount,
      onAction: _createAccount,
      busy: _busy,
      error: _error,
      secondary: TextButton(
        onPressed: _goToLogin,
        child: Text(l10n.syncHaveAccount),
      ),
      body: Column(
        children: [
          SyncSetupCard(
            child: Form(
              key: _form,
              child: AutofillGroup(
                child: Column(
                  children: [
                    TextFormField(
                      controller: _username,
                      enabled: !_busy,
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
                      validator: (value) {
                        final length = value?.trim().runes.length ?? 0;
                        if (length == 0) return l10n.syncFieldRequired;
                        if (length < syncMinUsernameLength ||
                            length > syncMaxUsernameLength) {
                          return l10n.syncUsernameLength;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: Sizes.md),
                    TextFormField(
                      controller: _password,
                      enabled: !_busy,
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
                      validator: (value) =>
                          required(value) ??
                          (value!.length < syncMinPasswordLength
                              ? l10n.syncPasswordTooShort
                              : null),
                    ),
                    const SizedBox(height: Sizes.md),
                    TextFormField(
                      controller: _passwordConfirm,
                      enabled: !_busy,
                      obscureText: !_showPassword,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                        labelText: l10n.syncPasswordConfirm,
                        prefixIcon: const Icon(Icons.lock_outline),
                      ),
                      validator: (value) =>
                          required(value) ??
                          (value != _password.text
                              ? l10n.syncPasswordMismatch
                              : null),
                    ),
                  ],
                ),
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
