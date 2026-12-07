import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/screens/password_recovery_screen.dart';
import 'package:mindfulspace_app/services/auth_service.dart';
import 'package:mindfulspace_app/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('password confirmation prevents an update until it matches', (
    tester,
  ) async {
    final service = _FakeAuthService();

    await tester.pumpWidget(_app(service));
    await tester.enterText(find.byType(TextFormField).at(0), 'password123');
    await tester.enterText(find.byType(TextFormField).at(1), 'password456');
    await tester.tap(find.text('Update password'));
    await tester.pumpAndSettle();

    expect(find.text('The passwords do not match.'), findsOneWidget);
    expect(service.updateCalls, 0);
  });

  testWidgets('successful update calls completion only after the request', (
    tester,
  ) async {
    final completer = Completer<void>();
    final service = _FakeAuthService(updatePassword: (_) => completer.future);
    var completionCalls = 0;

    await tester.pumpWidget(
      _app(service, onPasswordUpdated: () => completionCalls++),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'password123');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.text('Update password'));
    await tester.pump();

    expect(service.updateCalls, 1);
    expect(completionCalls, 0);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField).first).enabled,
      isFalse,
    );

    completer.complete();
    await tester.pumpAndSettle();

    expect(completionCalls, 1);
  });

  testWidgets('expired recovery errors are actionable and sanitized', (
    tester,
  ) async {
    final service = _FakeAuthService(
      updatePassword: (_) => Future<void>.error(
        AuthApiException(
          'private auth URL and token',
          statusCode: '400',
          code: 'otp_expired',
        ),
      ),
    );

    await tester.pumpWidget(_app(service));
    await tester.enterText(find.byType(TextFormField).at(0), 'password123');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.text('Update password'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'This recovery link is invalid, expired or has already been used. Request a new link to continue.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('private auth URL'), findsNothing);
  });

  testWidgets(
    'recovery form stays scrollable on a small screen with a keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: PasswordRecoveryScreen(
            authService: _FakeAuthService(),
            onPasswordUpdated: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Update password'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );
}

Widget _app(_FakeAuthService service, {VoidCallback? onPasswordUpdated}) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: PasswordRecoveryScreen(
      authService: service,
      onPasswordUpdated: onPasswordUpdated ?? () {},
    ),
  );
}

class _FakeAuthService implements AuthService {
  _FakeAuthService({Future<void> Function(String password)? updatePassword})
    : _updatePassword = updatePassword;

  final Future<void> Function(String password)? _updatePassword;
  int updateCalls = 0;

  @override
  Stream<AuthState> get authStateChanges => const Stream<AuthState>.empty();

  @override
  Session? get currentSession => null;

  @override
  Future<String?> getCurrentUserName() async => null;

  @override
  Future<AuthProfile?> getProfile() async => null;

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
  Future<void> updatePassword(String password) {
    updateCalls++;
    return _updatePassword?.call(password) ?? Future<void>.value();
  }

  @override
  Future<void> signOut() async {}
}
