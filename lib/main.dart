import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'services/auth_service.dart';
import 'theme/app_theme.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/password_recovery_screen.dart';
import 'controllers/theme_controller.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://ezklvuygkwjjrctenjtq.supabase.co',

    // ⬇️ IMPORTANT:
    // Paste your COMPLETE anon key here from Supabase.
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImV6a2x2dXlna3dqanJjdGVuanRxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzkyMTkwMDUsImV4cCI6MjA5NDc5NTAwNX0.-FH08jaU8tTKrt6I5d0UT-XmAolyn8L7nI_K3epcAB4',
    debug: false,
  );

  runApp(const MindfulSpaceApp());
}

class MindfulSpaceApp extends StatefulWidget {
  const MindfulSpaceApp({super.key});

  @override
  State<MindfulSpaceApp> createState() => _MindfulSpaceAppState();
}

class _MindfulSpaceAppState extends State<MindfulSpaceApp> {
  final ThemeController themeController = ThemeController();
  final DailyReminderService notificationService = DailyReminderService();

  @override
  void dispose() {
    themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'MindfulSpace',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeController.themeMode,
          home: HomeWrapper(
            themeController: themeController,
            notificationService: notificationService,
          ),
        );
      },
    );
  }
}

class HomeWrapper extends StatelessWidget {
  final ThemeController themeController;
  final DailyReminderService notificationService;

  const HomeWrapper({
    super.key,
    required this.themeController,
    required this.notificationService,
  });

  @override
  Widget build(BuildContext context) {
    return AuthGate(
      themeController: themeController,
      notificationService: notificationService,
    );
  }
}

class AuthGate extends StatelessWidget {
  final ThemeController? themeController;
  final AuthService? authService;
  final DailyReminderService? notificationService;

  const AuthGate({
    super.key,
    this.themeController,
    this.authService,
    this.notificationService,
  });

  @override
  Widget build(BuildContext context) {
    return _AuthGateContent(
      themeController: themeController,
      authService: authService,
      notificationService: notificationService,
    );
  }
}

class _AuthGateContent extends StatefulWidget {
  final ThemeController? themeController;
  final AuthService? authService;
  final DailyReminderService? notificationService;

  const _AuthGateContent({
    required this.themeController,
    required this.authService,
    this.notificationService,
  });

  @override
  State<_AuthGateContent> createState() => _AuthGateContentState();
}

class _AuthGateContentState extends State<_AuthGateContent>
    with WidgetsBindingObserver {
  late final AuthService _authService;
  late final ThemeController _themeController;
  late final bool _ownsThemeController;
  late final DailyReminderService _notificationService;
  late final bool _hasInjectedNotificationService;
  String? _activeUserId;
  StreamSubscription<AuthState>? _authSubscription;

  AuthState? _authState;
  bool _isLoading = true;
  bool _hasAuthError = false;
  bool _isPasswordRecovery = false;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? SupabaseAuthService();
    _ownsThemeController = widget.themeController == null;
    _themeController = widget.themeController ?? ThemeController();
    _notificationService = widget.notificationService ?? DailyReminderService();
    _hasInjectedNotificationService = widget.notificationService != null;
    _authState = AuthState(
      AuthChangeEvent.initialSession,
      _authService.currentSession,
    );
    WidgetsBinding.instance.addObserver(this);
    _syncReminders(_authService.currentSession?.user.id);
    _isLoading = false;
    _listenToAuthChanges();
  }

  void _syncReminders(String? userId) {
    _activeUserId = userId;
    if (!_hasInjectedNotificationService) return;
    _notificationService.setActiveAccount(userId);
    unawaited(_reconcileReminders(userId));
  }

  Future<void> _reconcileReminders(String? userId) async {
    try {
      await _notificationService
          .reconcileAccount(userId)
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      if (!mounted || userId != _activeUserId) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            userId == null
                ? 'Reminder cancellation could not be confirmed. Check Android notification settings.'
                : 'Reminder status could not be confirmed. Check notification settings.',
          ),
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncReminders(_authService.currentSession?.user.id);
    }
  }

  void _continueAfterAuthError() {
    if (!mounted) return;
    setState(() {
      _hasAuthError = false;
      _authState = AuthState(
        AuthChangeEvent.initialSession,
        _authService.currentSession,
      );
    });
  }

  void _listenToAuthChanges() {
    _authSubscription = _authService.authStateChanges.listen(
      _handleAuthState,
      onError: (Object error, StackTrace stackTrace) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _hasAuthError = true;
        });
      },
    );
  }

  void _handleAuthState(AuthState state) {
    if (!mounted) return;
    final newUserId = state.session?.user.id;
    if (newUserId != _activeUserId || state.event == AuthChangeEvent.signedIn) {
      _syncReminders(newUserId);
    }

    setState(() {
      _authState = state;
      _isLoading = false;
      _hasAuthError = false;

      if (state.event == AuthChangeEvent.passwordRecovery) {
        _isPasswordRecovery = state.session != null;
        if (state.session == null) {
          _hasAuthError = true;
        }
      } else if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.signedOut ||
          state.session == null) {
        _isPasswordRecovery = false;
      }
    });
  }

  void _finishPasswordRecovery() {
    if (!mounted || !_isPasswordRecovery) return;

    setState(() {
      _isPasswordRecovery = false;
    });
    _showPasswordUpdatedMessage();
  }

  void _showPasswordUpdatedMessage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Your password has been updated.')),
      );
    });
  }

  Future<void> _retryAuthState() async {
    await _authSubscription?.cancel();
    if (!mounted) return;
    _syncReminders(_authService.currentSession?.user.id);

    setState(() {
      _isLoading = false;
      _hasAuthError = false;
      _authState = AuthState(
        AuthChangeEvent.initialSession,
        _authService.currentSession,
      );
    });
    _listenToAuthChanges();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    if (_ownsThemeController) {
      _themeController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_hasAuthError) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_clock_outlined,
                  size: 40,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  "We couldn't validate your session or recovery link.",
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'The link may have expired or already been used. Return to sign in and request a new recovery link if needed.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _retryAuthState,
                  child: const Text('Retry'),
                ),
                TextButton(
                  onPressed: _continueAfterAuthError,
                  child: Text(
                    _authService.currentSession == null
                        ? 'Return to sign in'
                        : 'Return to the app',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final state = _authState;
    if (state == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final user = state.session?.user;
    final isRecoveringPassword = user != null && _isPasswordRecovery;
    final navigatorKey = ValueKey(
      '${user?.id ?? 'signed-out'}:'
      '${isRecoveringPassword ? 'password-recovery' : 'app'}',
    );

    return Navigator(
      key: navigatorKey,
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) {
          if (user == null) {
            return AuthScreen(authService: _authService);
          }

          if (isRecoveringPassword) {
            return PasswordRecoveryScreen(
              authService: _authService,
              onPasswordUpdated: _finishPasswordRecovery,
            );
          }

          return HomeScreen(
            key: ValueKey(user.id),
            themeController: _themeController,
            userId: user.id,
            authService: _authService,
            notificationService: _notificationService,
          );
        },
      ),
    );
  }
}
