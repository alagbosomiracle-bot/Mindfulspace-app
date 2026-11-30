import 'package:flutter/material.dart';

import '../constants/app_sizes.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';

class AuthScreen extends StatefulWidget {
  final AuthService? authService;

  const AuthScreen({super.key, this.authService});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  late final AuthService _authService;

  bool isLogin = true;
  bool isRecovery = false;
  bool obscurePassword = true;
  bool loading = false;
  String? feedbackMessage;
  bool feedbackIsError = false;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? SupabaseAuthService();
  }

  Future<void> submit() async {
    if (loading || !(_formKey.currentState?.validate() ?? false)) return;

    final requestIsLogin = isLogin;
    final requestIsRecovery = isRecovery;

    setState(() {
      loading = true;
      feedbackMessage = null;
      feedbackIsError = false;
    });

    try {
      if (requestIsRecovery) {
        await _authService.sendPasswordRecovery(emailController.text.trim());
        if (!mounted) return;

        setState(() {
          feedbackMessage =
              'If an account exists for this email, a recovery link has been sent.';
        });
      } else if (requestIsLogin) {
        await _authService.signIn(
          email: emailController.text.trim(),
          password: passwordController.text,
        );
      } else {
        final result = await _authService.signUp(
          name: nameController.text.trim(),
          email: emailController.text.trim(),
          password: passwordController.text,
        );

        if (!mounted) return;

        if (result == SignUpResult.emailVerificationRequired) {
          passwordController.clear();
          setState(() {
            isLogin = true;
            isRecovery = false;
            feedbackMessage =
                'Check your email to verify your account, then sign in.';
          });
        }
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        feedbackIsError = true;
        feedbackMessage = requestIsRecovery
            ? "We couldn't send a recovery email. Check your connection and try again."
            : requestIsLogin
            ? "We couldn't sign you in. Check your details or reset your password."
            : "We couldn't create your account. Please check your details and try again.";
      });
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter your name.';
    }
    return null;
  }

  String? validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Enter your email address.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Enter your password.';
    if (!isLogin && value.length < 8) {
      return 'Use at least 8 characters.';
    }
    return null;
  }

  void changeMode({required bool login, bool recovery = false}) {
    if (loading) return;
    setState(() {
      isLogin = login;
      isRecovery = recovery;
      feedbackMessage = null;
      feedbackIsError = false;
      _formKey.currentState?.reset();
    });
  }

  Widget buildFeedback(BuildContext context) {
    if (feedbackMessage == null) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;
    final background = feedbackIsError
        ? colors.errorContainer
        : colors.secondaryContainer;
    final foreground = feedbackIsError
        ? colors.onErrorContainer
        : colors.onSecondaryContainer;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        feedbackMessage!,
        textAlign: TextAlign.center,
        style: TextStyle(color: foreground, height: 1.4),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = isRecovery
        ? 'Reset your password'
        : isLogin
        ? 'Welcome Back 🌿'
        : 'Create Account';
    final actionLabel = isRecovery
        ? 'SEND RECOVERY LINK'
        : isLogin
        ? 'LOGIN'
        : 'CREATE ACCOUNT';

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSizes.screenPadding),
              child: Card(
                elevation: 12,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSizes.cardRadius),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(25),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(
                          Icons.self_improvement,
                          size: 75,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 15),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isRecovery
                              ? 'We’ll send a secure link to your email.'
                              : 'Your peaceful space begins here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 30),
                        if (!isLogin && !isRecovery) ...[
                          TextFormField(
                            controller: nameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            validator: validateName,
                            decoration: const InputDecoration(
                              labelText: 'Full Name',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        TextFormField(
                          controller: emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: isRecovery
                              ? TextInputAction.done
                              : TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          validator: validateEmail,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                        ),
                        if (!isRecovery) ...[
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: passwordController,
                            obscureText: obscurePassword,
                            textInputAction: TextInputAction.done,
                            autofillHints: [
                              isLogin
                                  ? AutofillHints.password
                                  : AutofillHints.newPassword,
                            ],
                            validator: validatePassword,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                tooltip: obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                icon: Icon(
                                  obscurePassword
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),
                                onPressed: loading
                                    ? null
                                    : () {
                                        setState(() {
                                          obscurePassword = !obscurePassword;
                                        });
                                      },
                              ),
                            ),
                          ),
                        ],
                        if (isLogin && !isRecovery)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: loading
                                  ? null
                                  : () => changeMode(
                                      login: false,
                                      recovery: true,
                                    ),
                              child: const Text('Forgot password?'),
                            ),
                          ),
                        const SizedBox(height: 16),
                        buildFeedback(context),
                        ElevatedButton(
                          onPressed: loading ? null : submit,
                          child: loading
                              ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(actionLabel),
                        ),
                        const SizedBox(height: 15),
                        TextButton(
                          onPressed: loading
                              ? null
                              : isRecovery
                              ? () => changeMode(login: true)
                              : () => changeMode(login: !isLogin),
                          child: Text(
                            isRecovery
                                ? 'Back to sign in'
                                : isLogin
                                ? 'Create a new account'
                                : 'Already have an account?',
                          ),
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
