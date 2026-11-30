import 'package:flutter/material.dart';

import '../controllers/theme_controller.dart';
import '../services/auth_service.dart';

class SettingsScreen extends StatefulWidget {
  final ThemeController themeController;
  final AuthService? authService;

  const SettingsScreen({
    super.key,
    required this.themeController,
    this.authService,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final AuthService _authService;
  bool _isSigningOut = false;
  bool _isConfirmingSignOut = false;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? SupabaseAuthService();
  }

  Future<void> _confirmSignOut() async {
    if (_isSigningOut || _isConfirmingSignOut) return;

    _isConfirmingSignOut = true;
    try {
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: colors.surface,
          icon: Icon(Icons.logout_rounded, color: colors.primary),
          title: const Text('Sign out?', textAlign: TextAlign.center),
          content: const Text(
            'You can sign back in any time to continue your wellness journey.',
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Stay signed in'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: colors.error),
              child: const Text('Sign out'),
            ),
          ],
        ),
      );

      if (!mounted || confirmed != true) return;
      setState(() {
        _isSigningOut = true;
      });

      await _authService.signOut();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("We couldn't sign you out. Please try again."),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSigningOut = false;
        });
      }
      _isConfirmingSignOut = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = widget.themeController.isDark;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Text('Make it yours', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 6),
          Text(
            'Create a space that feels comfortable for you.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 30),

          _SectionLabel(title: 'APPEARANCE', theme: theme),
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    color: colors.primary,
                  ),
                ),
                title: Text(
                  isDark ? 'Dark mode' : 'Light mode',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  isDark
                      ? 'A softer, darker space for winding down.'
                      : 'A warm, gentle look for your day.',
                  style: theme.textTheme.bodyMedium,
                ),
                value: isDark,
                onChanged: (_) => widget.themeController.toggleTheme(),
              ),
            ),
          ),

          const SizedBox(height: 30),

          _SectionLabel(title: 'GENERAL', theme: theme),
          const SizedBox(height: 12),

          Card(
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.notifications_none_rounded,
                  title: 'Notifications',
                  subtitle: 'Coming soon',
                  theme: theme,
                ),
                Divider(
                  height: 1,
                  indent: 64,
                  endIndent: 16,
                  color: theme.dividerColor,
                ),
                _SettingsRow(
                  icon: Icons.person_outline_rounded,
                  title: 'Profile',
                  subtitle: 'Coming soon',
                  theme: theme,
                ),
                Divider(
                  height: 1,
                  indent: 64,
                  endIndent: 16,
                  color: theme.dividerColor,
                ),
                _SettingsRow(
                  icon: Icons.lock_outline_rounded,
                  title: 'Privacy',
                  subtitle: 'Coming soon',
                  theme: theme,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              leading: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(Icons.logout_rounded, color: colors.primary),
              ),
              title: Text('Sign out', style: theme.textTheme.titleMedium),
              subtitle: Text(
                'Sign out of your account on this device.',
                style: theme.textTheme.bodyMedium,
              ),
              trailing: _isSigningOut
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      Icons.chevron_right_rounded,
                      color: colors.onSurfaceVariant,
                    ),
              onTap: _isSigningOut ? null : _confirmSignOut,
            ),
          ),

          const SizedBox(height: 40),

          Icon(
            Icons.spa_rounded,
            color: colors.primary.withValues(alpha: 0.8),
            size: 28,
          ),
          const SizedBox(height: 8),
          Text(
            'MindfulSpace',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Take your time. You are growing.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Version 1.0',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String title;
  final ThemeData theme;

  const _SectionLabel({required this.title, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: theme.textTheme.labelMedium?.copyWith(
        letterSpacing: 1.4,
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final ThemeData theme;

  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final colors = theme.colorScheme;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Icon(icon, color: colors.primary, size: 23),
      title: Text(title, style: theme.textTheme.titleMedium),
      subtitle: Text(subtitle, style: theme.textTheme.bodyMedium),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: colors.onSurfaceVariant,
      ),
    );
  }
}
