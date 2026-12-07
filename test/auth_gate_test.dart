import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/controllers/theme_controller.dart';
import 'package:mindfulspace_app/main.dart' show AuthGate;
import 'package:mindfulspace_app/screens/auth_screen.dart';
import 'package:mindfulspace_app/screens/password_recovery_screen.dart';
import 'package:mindfulspace_app/services/auth_service.dart';
import 'package:mindfulspace_app/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('user update does not replace recovery before completion', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = _FakeAuthService();
    final themeController = ThemeController();

    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(authService: service, themeController: themeController),
      ),
    );

    final session = _session();
    service.currentSessionValue = session;
    service.emit(AuthChangeEvent.passwordRecovery, session);
    await tester.pumpAndSettle();
    expect(find.byType(PasswordRecoveryScreen), findsOneWidget);

    service.emit(AuthChangeEvent.userUpdated, session);
    await tester.pumpAndSettle();
    expect(find.byType(PasswordRecoveryScreen), findsOneWidget);
    expect(find.byType(AuthScreen), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await service.dispose();
    themeController.dispose();
  });

  testWidgets(
    'reminder cancellation failure does not hold the signed-out gate',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = _FakeAuthService();
      final reminders = _LifecycleReminders();
      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(authService: auth, notificationService: reminders),
        ),
      );
      await tester.pumpAndSettle();
      expect(reminders.accounts, [null]);

      auth.currentSessionValue = _session();
      auth.emit(AuthChangeEvent.passwordRecovery, auth.currentSessionValue);
      await tester.pumpAndSettle();
      expect(find.byType(PasswordRecoveryScreen), findsOneWidget);
      expect(reminders.accounts, [null, 'test-user']);

      auth.currentSessionValue = null;
      auth.emit(AuthChangeEvent.signedOut, null);
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(reminders.accounts, [null, 'test-user', null]);

      reminders.cancellation.completeError(
        StateError('Synthetic cancellation failure'),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Reminder cancellation could not be confirmed'),
        findsOneWidget,
      );
      expect(find.byType(AuthScreen), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await auth.dispose();
    },
  );

  testWidgets('auth callback errors offer a safe return to sign in', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = _FakeAuthService();
    final themeController = ThemeController();

    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(authService: service, themeController: themeController),
      ),
    );
    service.emitError(Exception('private token and callback URL'));
    await tester.pumpAndSettle();

    expect(find.textContaining('expired or already been used'), findsOneWidget);
    expect(find.textContaining('private token'), findsNothing);

    await tester.tap(find.text('Return to sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(AuthScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await service.dispose();
    themeController.dispose();
  });
}

Session _session() {
  return Session(
    accessToken: 'test-access-token',
    refreshToken: 'test-refresh-token',
    tokenType: 'bearer',
    user: User(
      id: 'test-user',
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: DateTime.utc(2026).toIso8601String(),
    ),
  );
}

class _FakeAuthService implements AuthService {
  final _authChanges = StreamController<AuthState>.broadcast();
  Session? currentSessionValue;

  void emit(AuthChangeEvent event, Session? session) {
    _authChanges.add(AuthState(event, session));
  }

  void emitError(Object error) => _authChanges.addError(error);

  Future<void> dispose() => _authChanges.close();

  @override
  Stream<AuthState> get authStateChanges => _authChanges.stream;

  @override
  Session? get currentSession => currentSessionValue;

  @override
  Future<String?> getCurrentUserName() async => 'Taylor';

  @override
  Future<AuthProfile?> getProfile() async => const AuthProfile(
    id: 'test-user',
    name: 'Taylor',
    email: 'person@example.com',
  );

  @override
  Future<String> updateProfileName(String name) async => name;

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}

  @override
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async => SignUpResult.authenticated;

  @override
  Future<void> sendPasswordRecovery(String email) async {}

  @override
  Future<void> updatePassword(String password) async {}

  @override
  Future<void> signOut() async {}
}

class _LifecycleReminders extends DailyReminderService {
  final accounts = <String?>[];
  final cancellation = Completer<void>();

  @override
  Future<void> reconcileAccount(String? userId) {
    accounts.add(userId);
    return accounts.length == 3 ? cancellation.future : Future.value();
  }
}
