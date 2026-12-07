import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/theme_controller.dart';
import '../services/account_deletion_service.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import 'change_password_screen.dart';
import 'delete_account_screen.dart';
import 'information_screens.dart';
import 'notifications_screen.dart';
import 'privacy_screen.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.themeController,
    this.authService,
    this.userId,
    this.notificationService,
    this.deletionService,
    this.onProfileUpdated,
  });

  final ThemeController themeController;
  final AuthService? authService;
  final String? userId;
  final DailyReminderService? notificationService;
  final AccountDeletionService? deletionService;
  final VoidCallback? onProfileUpdated;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _auth = widget.authService ?? SupabaseAuthService();
  bool _signingOut = false;
  bool _confirming = false;

  Future<void> _signOut() async {
    if (_signingOut || _confirming) return;
    final originalUser = _auth.currentSession?.user.id;
    _confirming = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          title: const Text('Sign out?'),
          content: const Text(
            'You can sign back in any time to continue your wellness journey.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Stay signed in'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sign out'),
            ),
          ],
        ),
      );
      if (!mounted ||
          confirmed != true ||
          _auth.currentSession?.user.id != originalUser) {
        return;
      }
      setState(() => _signingOut = true);
      await _auth.signOut().timeout(const Duration(seconds: 8));
    } catch (_) {
      if (mounted && _auth.currentSession?.user.id == originalUser) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("We couldn't sign you out. Please try again."),
          ),
        );
      }
    } finally {
      _confirming = false;
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _openProfile(Widget page) async {
    final changed = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute<bool>(builder: (_) => page));
    if (mounted && changed == true) widget.onProfileUpdated?.call();
  }

  Widget _link(
    String title,
    IconData icon,
    Widget page, {
    VoidCallback? onTap,
  }) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap ?? () => openSettingsPage(context, page),
  );

  @override
  Widget build(BuildContext context) {
    final userId = widget.userId ?? _auth.currentSession?.user.id;
    final reminder = widget.notificationService;
    final auth = _auth;
    const unavailable = InformationPage(
      title: 'Account settings',
      children: [Text('This account action is temporarily unavailable.')],
    );
    final profile = userId == null
        ? unavailable
        : ProfileScreen(authService: auth, userId: userId);
    final password = switch ((userId, auth)) {
      (final String id, final AccountPasswordService passwordService) =>
        ChangePasswordScreen(
          service: passwordService,
          userId: id,
          isCurrentAccount: () => auth.currentSession?.user.id == id,
        ),
      _ => unavailable,
    };
    final deletion = userId == null
        ? unavailable
        : DeleteAccountScreen(
            auth: auth,
            userId: userId,
            reminders: reminder,
            service:
                widget.deletionService ??
                (SupabaseAccountDeletionService.enabled &&
                        auth is SupabaseAuthService
                    ? SupabaseAccountDeletionService(
                        auth,
                        Supabase.instance.client,
                      )
                    : null),
          );

    return InformationPage(
      title: 'Settings',
      children: [
        Card(
          child: AnimatedBuilder(
            animation: widget.themeController,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ListTile(
                  leading: Icon(Icons.palette_outlined),
                  title: Text('Appearance'),
                ),
                for (final preference in ThemePreference.values)
                  ListTile(
                    title: Text(switch (preference) {
                      ThemePreference.light => 'Light',
                      ThemePreference.dark => 'Dark',
                      ThemePreference.system => 'System',
                    }),
                    selected: widget.themeController.preference == preference,
                    trailing: widget.themeController.preference == preference
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () async {
                      try {
                        await widget.themeController.setPreference(preference);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Appearance could not be saved.'),
                            ),
                          );
                        }
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
        Card(
          child: Column(
            children: [
              _link(
                'Profile',
                Icons.person_outline_rounded,
                profile,
                onTap: () => _openProfile(profile),
              ),
              _link('Change password', Icons.password_rounded, password),
              _link('Delete account', Icons.person_remove_outlined, deletion),
            ],
          ),
        ),
        Card(
          child: Column(
            children: [
              _link(
                'Notifications',
                Icons.notifications_outlined,
                userId == null || reminder == null
                    ? unavailable
                    : NotificationsScreen(
                        userId: userId,
                        reminderService: reminder,
                      ),
              ),
              _link(
                'Privacy',
                Icons.lock_outline_rounded,
                PrivacyScreen(
                  openProfile: () => _openProfile(profile),
                  password: password,
                  deletion: deletion,
                ),
              ),
            ],
          ),
        ),
        Card(
          child: Column(
            children: [
              ...legalLinks(context),
              _link(
                'About MindfulSpace',
                Icons.info_outline_rounded,
                const AboutScreen(),
              ),
            ],
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: const Text('Sign out'),
            trailing: _signingOut ? const CircularProgressIndicator() : null,
            onTap: _signingOut ? null : _signOut,
          ),
        ),
      ],
    );
  }
}
