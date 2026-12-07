import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_sizes.dart';
import '../services/auth_service.dart';

class PasswordRecoveryScreen extends StatefulWidget {
  final AuthService authService;
  final VoidCallback onPasswordUpdated;

  const PasswordRecoveryScreen({
    super.key,
    required this.authService,
    required this.onPasswordUpdated,
  });

  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmationController = TextEditingController();

  bool _isUpdating = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  Future<void> _updatePassword() async {
    if (_isUpdating || !(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isUpdating = true;
      _errorMessage = null;
    });

    try {
      await widget.authService.updatePassword(_passwordController.text);
      if (mounted) {
        widget.onPasswordUpdated();
      }
    } on AuthWeakPasswordException {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Choose a stronger password and try again.';
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.code == 'weak_password'
            ? 'Choose a stronger password and try again.'
            : _isRecoverySessionError(error)
            ? 'This recovery link is invalid, expired or has already been used. Request a new link to continue.'
            : "We couldn't update your password. Check your connection and try again.";
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            "We couldn't update your password. Check your connection and try again.";
      });
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Enter a new password.';
    if (value.length < 8) return 'Use at least 8 characters.';
    return null;
  }

  String? _validateConfirmation(String? value) {
    if (value == null || value.isEmpty) return 'Confirm your new password.';
    if (value != _passwordController.text) {
      return 'The passwords do not match.';
    }
    return null;
  }

  bool _isRecoverySessionError(AuthException error) {
    const recoveryErrorCodes = {
      'flow_state_expired',
      'invalid_grant',
      'invalid_jwt',
      'otp_expired',
      'session_not_found',
    };

    return error is AuthSessionMissingException ||
        error.statusCode == '401' ||
        recoveryErrorCodes.contains(error.code);
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Choose a new password')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSizes.screenPadding),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(
                          Icons.lock_reset_rounded,
                          color: colors.primary,
                          size: 48,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Create a new password',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Choose at least 8 characters for your account.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _passwordController,
                          enabled: !_isUpdating,
                          obscureText: _obscurePassword,
                          autofillHints: const [AutofillHints.newPassword],
                          validator: _validatePassword,
                          decoration: InputDecoration(
                            labelText: 'New password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Show password'
                                  : 'Hide password',
                              onPressed: _isUpdating
                                  ? null
                                  : () {
                                      setState(() {
                                        _obscurePassword = !_obscurePassword;
                                      });
                                    },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _confirmationController,
                          enabled: !_isUpdating,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          validator: _validateConfirmation,
                          decoration: const InputDecoration(
                            labelText: 'Confirm new password',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.error),
                          ),
                        ],
                        const SizedBox(height: 22),
                        ElevatedButton(
                          onPressed: _isUpdating ? null : _updatePassword,
                          child: _isUpdating
                              ? SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: colors.onPrimaryContainer,
                                  ),
                                )
                              : const Text('Update password'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
