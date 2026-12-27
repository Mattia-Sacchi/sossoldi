import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/device.dart';
import '../../../ui/snack_bars/snack_bar.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _show = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _save() {
    FocusScope.of(context).unfocus();
    showSnackBar(
      context,
      message: AppLocalizations.of(context)!.syncChangePasswordDone,
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.syncChangePasswordTitle)),
      body: ListView(
        padding: const EdgeInsets.all(Sizes.lg),
        children: [
          Text(l10n.syncChangePasswordBody),
          const SizedBox(height: Sizes.xl),
          TextField(
            controller: _password,
            obscureText: !_show,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(
              labelText: l10n.syncNewPassword,
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: l10n.syncShowPassword,
                icon: Icon(_show ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _show = !_show),
              ),
            ),
          ),
          const SizedBox(height: Sizes.md),
          TextField(
            controller: _confirm,
            obscureText: !_show,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: l10n.syncPasswordConfirm,
              prefixIcon: const Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: Sizes.xl),
          FilledButton(
            onPressed: _save,
            child: Text(l10n.syncChangePasswordTitle),
          ),
        ],
      ),
    );
  }
}
