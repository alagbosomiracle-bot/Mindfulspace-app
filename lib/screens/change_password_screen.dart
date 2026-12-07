import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_service.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({
    super.key,
    required this.service,
    required this.isCurrentAccount,
    required this.userId,
  });

  final AccountPasswordService service;
  final bool Function() isCurrentAccount;
  final String userId;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _code = TextEditingController();
  bool _busy = false;
  bool _codeSent = false;
  String? _message;

  Future<void> _run({required bool sendCode}) async {
    if (_busy || !widget.isCurrentAccount()) return;
    if (!sendCode && !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (sendCode) {
        await widget.service.requestPasswordCode(widget.userId);
        if (mounted && widget.isCurrentAccount()) {
          setState(() {
            _codeSent = true;
            _message = 'Check your account email for the verification code.';
          });
        }
      } else {
        await widget.service.changePassword(
          expectedUserId: widget.userId,
          currentPassword: _current.text,
          code: _code.text.trim(),
          newPassword: _password.text,
        );
        if (mounted && widget.isCurrentAccount()) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Password changed.')));
          Navigator.of(context).pop();
        }
      }
    } catch (error) {
      if (mounted && widget.isCurrentAccount()) {
        final authError = error is AuthException ? error : null;
        setState(
          () => _message = switch (authError?.code) {
            'weak_password' => 'Choose a stronger password.',
            'same_password' => 'Choose a different password.',
            'invalid_credentials' ||
            'current_password_invalid' ||
            'invalid_current_password' => 'Check your current password.',
            'reauthentication_not_valid' || 'otp_expired' =>
              'The verification code is invalid or expired. Request a new code.',
            'over_email_send_rate_limit' || 'over_request_rate_limit' =>
              'Wait a moment before requesting another code.',
            _
                when error is AuthSessionMissingException ||
                    authError?.statusCode == '401' =>
              'Your session changed. Sign in again before changing your password.',
            _ =>
              sendCode
                  ? 'The code could not be sent. Check your connection and try again.'
                  : 'The password change could not be confirmed. Check your connection. If needed, use password recovery.',
          },
        );
      }
    } finally {
      if (mounted) {
        if (!sendCode) {
          _current.clear();
          _password.clear();
          _confirmation.clear();
          _code.clear();
        }
        setState(() => _busy = false);
      }
    }
  }

  @override
  void dispose() {
    for (final controller in [_current, _password, _confirmation, _code]) {
      controller.clear();
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change password')),
    body: SafeArea(
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Verify your identity with a code sent to your account email.',
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => _run(sendCode: true),
              child: Text(
                _codeSent ? 'Send another code' : 'Send verification code',
              ),
            ),
            if (_codeSent) ...[
              TextFormField(
                controller: _code,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Verification code',
                ),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Enter the verification code.'
                    : null,
              ),
              PasswordInput(
                controller: _current,
                label: 'Current password',
                enabled: !_busy,
                validator: (value) => (value ?? '').isEmpty
                    ? 'Enter your current password.'
                    : null,
              ),
              PasswordInput(
                controller: _password,
                label: 'New password',
                enabled: !_busy,
                validator: (value) => (value ?? '').length < 8
                    ? 'Use at least 8 characters.'
                    : null,
              ),
              PasswordInput(
                controller: _confirmation,
                label: 'Confirm new password',
                enabled: !_busy,
                validator: (value) => value != _password.text
                    ? 'The passwords do not match.'
                    : null,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : () => _run(sendCode: false),
                child: const Text('Update password'),
              ),
            ],
            if (_busy) const LinearProgressIndicator(semanticsLabel: 'Working'),
            if (_message case final message?)
              Semantics(liveRegion: true, child: Text(message)),
          ],
        ),
      ),
    ),
  );
}

class PasswordInput extends StatefulWidget {
  const PasswordInput({
    super.key,
    required this.controller,
    required this.label,
    required this.enabled,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final FormFieldValidator<String>? validator;

  @override
  State<PasswordInput> createState() => _PasswordInputState();
}

class _PasswordInputState extends State<PasswordInput> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      validator: widget.validator,
      obscureText: _hidden,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: widget.label,
        suffixIcon: IconButton(
          tooltip: '${_hidden ? 'Show' : 'Hide'} ${widget.label.toLowerCase()}',
          onPressed: widget.enabled
              ? () => setState(() => _hidden = !_hidden)
              : null,
          icon: Icon(
            _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          ),
        ),
      ),
    ),
  );
}
