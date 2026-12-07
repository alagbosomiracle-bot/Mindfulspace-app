import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/account_deletion_service.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import 'change_password_screen.dart';

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({
    super.key,
    required this.auth,
    required this.userId,
    required this.reminders,
    required this.service,
  });

  final AuthService auth;
  final String userId;
  final DailyReminderService? reminders;
  final AccountDeletionService? service;

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _password = TextEditingController();
  bool _confirmed = false;
  bool _busy = false;
  bool _deleted = false;
  String? _message;

  bool get _current => widget.auth.currentSession?.user.id == widget.userId;

  Future<void> _delete() async {
    final service = widget.service;
    if (_busy || _deleted || !_confirmed || !_current || service == null) {
      return;
    }
    if (_password.text.isEmpty) {
      setState(() => _message = 'Enter your current password.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await service.deleteAccount(widget.userId, _password.text);
      _deleted = true;
      // Queue cleanup before yielding. A new account may sign in independently.
      final cleanup = widget.reminders?.clearAccountPreferences(widget.userId);
      if (cleanup != null) {
        unawaited(
          cleanup.timeout(const Duration(seconds: 5)).catchError((Object _) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Local reminder preference cleanup could not be confirmed.',
                  ),
                ),
              );
            }
          }),
        );
      }
      if (_current) await _finish();
    } catch (error) {
      if (mounted && _current) {
        setState(
          () => _message = switch (error) {
            FunctionException(status: 403) =>
              'Identity could not be confirmed. Check your current password.',
            FunctionException(status: 401) || AuthSessionMissingException() =>
              'Your session expired. Sign in again before deleting your account.',
            FunctionException(status: 404) || FunctionException(status: 503) =>
              'Account deletion is temporarily unavailable.',
            _ =>
              'Deletion could not be confirmed. Check your connection. '
                  'If you can no longer sign in, the request may have completed.',
          },
        );
      }
    } finally {
      if (mounted) {
        _password.clear();
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _finish() async {
    if (!_current) return;
    final messenger = mounted ? ScaffoldMessenger.maybeOf(context) : null;
    try {
      await widget.auth.signOut().timeout(const Duration(seconds: 8));
    } catch (_) {
      if (_current) {
        if (mounted) {
          setState(
            () => _message =
                'Account deleted. Sign out on this device to continue.',
          );
        }
        return;
      }
    }
    if (messenger != null && messenger.mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Your account was deleted.')),
      );
    }
  }

  @override
  void dispose() {
    _password.clear();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Delete account')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Permanently delete your MindfulSpace account',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const Text(
              'This removes your profile, journal and gratitude entries, mood and meditation history, and affirmation favorites. You will lose access to your account and this action cannot be undone.',
            ),
            const SizedBox(height: 12),
            if (widget.service == null)
              const Text('Account deletion is temporarily unavailable.')
            else if (!_deleted) ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('I understand that deletion is permanent.'),
                value: _confirmed,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _confirmed = value ?? false),
              ),
              PasswordInput(
                controller: _password,
                label: 'Current password',
                enabled: !_busy,
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                ),
                onPressed: _busy || !_confirmed ? null : _delete,
                child: const Text('Permanently delete account'),
              ),
            ] else
              OutlinedButton(
                onPressed: _busy ? null : _finish,
                child: const Text('Finish signing out'),
              ),
            if (_busy)
              const LinearProgressIndicator(semanticsLabel: 'Deleting account'),
            if (_message case final message?)
              Semantics(liveRegion: true, child: Text(message)),
          ],
        ),
      ),
    ),
  );
}
