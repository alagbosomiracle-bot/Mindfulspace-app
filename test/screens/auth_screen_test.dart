import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/controllers/theme_controller.dart';
import 'package:mindfulspace_app/screens/auth_screen.dart';
import 'package:mindfulspace_app/screens/settings_screen.dart';
import 'package:mindfulspace_app/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('invalid input does not start a sign-in request', (tester) async {
    final service = _FakeAuthService();

    await tester.pumpWidget(_authApp(service));
    await tester.tap(find.text('LOGIN'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(service.signInCalls, 0);
  });

  testWidgets(
    'sign-in errors are sanitized and duplicate requests are blocked',
    (tester) async {
      final completer = Completer<void>();
      final service = _FakeAuthService(
        signIn: ({required email, required password}) => completer.future,
      );

      await tester.pumpWidget(_authApp(service));
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'person@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.text('LOGIN'));
      await tester.pump();

      await tester.tap(find.byType(ElevatedButton));
      expect(service.signInCalls, 1);

      completer.completeError(Exception('private server detail'));
      await tester.pumpAndSettle();

      expect(find.textContaining('private server detail'), findsNothing);
      expect(
        find.text(
          "We couldn't sign you in. Check your details or reset your password.",
        ),
        findsOneWidget,
      );
      expect(service.signInCalls, 1);
    },
  );

  testWidgets('signup explains when email verification is required', (
    tester,
  ) async {
    final service = _FakeAuthService(
      signUp: ({required name, required email, required password}) async =>
          SignUpResult.emailVerificationRequired,
    );

    await tester.pumpWidget(_authApp(service));
    await tester.tap(find.text('Create a new account'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Taylor');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'person@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.tap(find.text('CREATE ACCOUNT'));
    await tester.pumpAndSettle();

    expect(
      find.text('Check your email to verify your account, then sign in.'),
      findsOneWidget,
    );
    expect(find.text('LOGIN'), findsOneWidget);
    expect(service.signUpCalls, 1);
  });

  testWidgets(
    'password recovery confirms request without revealing account status',
    (tester) async {
      final service = _FakeAuthService();

      await tester.pumpWidget(_authApp(service));
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'person@example.com',
      );
      await tester.tap(find.text('SEND RECOVERY LINK'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'If an account exists for this email, a recovery link has been sent.',
        ),
        findsOneWidget,
      );
      expect(service.recoveryCalls, 1);
    },
  );

  testWidgets('sign-out requires confirmation and can be cancelled', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final themeController = ThemeController();
    final service = _FakeAuthService();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: SettingsScreen(
          themeController: themeController,
          authService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Sign out'), 300);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,
      ThemeData.dark().colorScheme.surface,
    );
    await tester.tap(find.text('Stay signed in'));
    await tester.pumpAndSettle();
    expect(service.signOutCalls, 0);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(service.signOutCalls, 1);

    themeController.dispose();
  });
}

Widget _authApp(AuthService service) {
  return MaterialApp(home: AuthScreen(authService: service));
}

class _FakeAuthService implements AuthService {
  _FakeAuthService({
    Future<void> Function({required String email, required String password})?
    signIn,
    Future<SignUpResult> Function({
      required String name,
      required String email,
      required String password,
    })?
    signUp,
  }) : _signIn = signIn,
       _signUp = signUp;

  final Future<void> Function({
    required String email,
    required String password,
  })?
  _signIn;
  final Future<SignUpResult> Function({
    required String name,
    required String email,
    required String password,
  })?
  _signUp;

  int signInCalls = 0;
  int signUpCalls = 0;
  int recoveryCalls = 0;
  int signOutCalls = 0;

  @override
  Stream<AuthState> get authStateChanges => const Stream<AuthState>.empty();

  @override
  Session? get currentSession => null;

  @override
  Future<String?> getCurrentUserName() async => 'Taylor';

  @override
  Future<void> signIn({required String email, required String password}) {
    signInCalls++;
    return _signIn?.call(email: email, password: password) ??
        Future<void>.value();
  }

  @override
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  }) {
    signUpCalls++;
    return _signUp?.call(name: name, email: email, password: password) ??
        Future<SignUpResult>.value(SignUpResult.authenticated);
  }

  @override
  Future<void> sendPasswordRecovery(String email) async {
    recoveryCalls++;
  }

  @override
  Future<void> updatePassword(String password) async {}

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}
