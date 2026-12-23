import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import 'auth_providers.dart';

/// Email and password: sign in, create an account or reset the password.
class EmailSignInForm extends ConsumerStatefulWidget {
  const EmailSignInForm({super.key});

  @override
  ConsumerState<EmailSignInForm> createState() => _EmailSignInFormState();
}

class _EmailSignInFormState extends ConsumerState<EmailSignInForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _hidden = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _checkEmail(String? value) =>
      (value ?? '').trim().contains('@') ? null : 'Enter your email.';

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final auth = ref.read(signInControllerProvider.notifier);
    final email = _email.text.trim();
    if (_creating) {
      auth.register(_name.text.trim(), email, _password.text);
    } else {
      auth.signInWithEmail(email, _password.text);
    }
  }

  Future<void> _resetPassword() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_checkEmail(_email.text) != null) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Enter your email first, then tap again.')));
      return;
    }
    final sent = await ref
        .read(signInControllerProvider.notifier)
        .resetPassword(_email.text.trim());
    if (sent) {
      messenger.showSnackBar(const SnackBar(
          content: Text(
              'If that email has an account, a reset link is on its way.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(signInControllerProvider).isLoading;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_creating) ...[
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              maxLength: 60,
              decoration: const InputDecoration(
                  labelText: 'Your name', counterText: ''),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Enter your name.' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Email'),
            validator: _checkEmail,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: _password,
            obscureText: _hidden,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Password',
              suffixIcon: IconButton(
                tooltip: _hidden ? 'Show password' : 'Hide password',
                icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _hidden = !_hidden),
              ),
            ),
            validator: (v) =>
                (v ?? '').length >= 6 ? null : 'Use at least 6 characters.',
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: _creating ? 'Create account' : 'Sign in',
            isLoading: busy,
            onPressed: _submit,
          ),
          if (!_creating)
            AppButton(
              label: 'Forgot password?',
              variant: AppButtonVariant.text,
              onPressed: busy ? null : _resetPassword,
            ),
          AppButton(
            label: _creating
                ? 'I already have an account'
                : 'New here? Create an account',
            variant: AppButtonVariant.text,
            onPressed:
                busy ? null : () => setState(() => _creating = !_creating),
          ),
        ],
      ),
    );
  }
}
