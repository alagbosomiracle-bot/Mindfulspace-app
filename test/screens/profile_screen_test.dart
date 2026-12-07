import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/screens/profile_screen.dart';
import 'package:mindfulspace_app/services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('profile loads and validates an updated display name', (
    tester,
  ) async {
    final service = _FakeAuthService(
      profile: const AuthProfile(
        id: 'test-user',
        name: 'Taylor',
        email: 'taylor@example.com',
      ),
    );

    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();

    expect(find.text('Taylor'), findsWidgets);
    expect(find.text('taylor@example.com'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a display name.'), findsOneWidget);
    expect(service.updateCalls, 0);

    await tester.enterText(find.byType(TextField), 'Taylor Green');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(service.updatedName, 'Taylor Green');
  });

  testWidgets('failed update preserves the confirmed profile name', (
    tester,
  ) async {
    final service = _FakeAuthService(
      profile: const AuthProfile(
        id: 'test-user',
        name: 'Taylor',
        email: 'taylor@example.com',
      ),
      updateError: true,
    );

    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Taylor Green');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Taylor'), findsWidgets);
    expect(
      find.text("We couldn't update your display name. Please try again."),
      findsOneWidget,
    );
  });

  testWidgets('duplicate submissions are blocked while saving', (tester) async {
    final completer = Completer<String>();
    final service = _FakeAuthService(
      profile: const AuthProfile(
        id: 'test-user',
        name: 'Taylor',
        email: 'taylor@example.com',
      ),
      updateCompleter: completer,
    );

    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Taylor Green');
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.tap(find.byType(ElevatedButton).last);
    await tester.pump();

    expect(service.updateCalls, 1);
    completer.complete('Taylor Green');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('missing profile is truthful and can be retried', (tester) async {
    final service = _FakeAuthService(profile: null);
    await tester.pumpWidget(_app(service));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Your profile could not be found.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump(const Duration(seconds: 1));
    expect(service.loadCalls, 2);
  });

  testWidgets('stale account response is discarded', (tester) async {
    final completer = Completer<AuthProfile?>();
    final service = _FakeAuthService(profileCompleter: completer);
    await tester.pumpWidget(_app(service));

    service.currentSessionValue = _session('another-user');
    completer.complete(
      const AuthProfile(
        id: 'test-user',
        name: 'Taylor',
        email: 'taylor@example.com',
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Taylor'), findsNothing);
  });
}

Widget _app(AuthService service) {
  return MaterialApp(
    theme: ThemeData.light(),
    home: ProfileScreen(authService: service, userId: 'test-user'),
  );
}

Session _session(String id) {
  return Session(
    accessToken: 'test-access-token',
    refreshToken: 'test-refresh-token',
    tokenType: 'bearer',
    user: User(
      id: id,
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: DateTime.utc(2026).toIso8601String(),
      email: 'person@example.com',
    ),
  );
}

class _FakeAuthService implements AuthService {
  final AuthProfile? profile;
  final Completer<AuthProfile?>? profileCompleter;
  final Completer<String>? updateCompleter;
  final bool updateError;

  _FakeAuthService({
    this.profile,
    this.profileCompleter,
    this.updateCompleter,
    this.updateError = false,
  }) {
    currentSessionValue = _session('test-user');
  }

  Session? currentSessionValue;
  int loadCalls = 0;
  int updateCalls = 0;
  String? updatedName;

  @override
  Stream<AuthState> get authStateChanges => const Stream<AuthState>.empty();

  @override
  Session? get currentSession => currentSessionValue;

  @override
  Future<String?> getCurrentUserName() async => profile?.name;

  @override
  Future<AuthProfile?> getProfile() {
    loadCalls++;
    if (profileCompleter != null) return profileCompleter!.future;
    return Future<AuthProfile?>.value(profile);
  }

  @override
  Future<String> updateProfileName(String name) {
    updateCalls++;
    if (updateCompleter != null) return updateCompleter!.future;
    if (updateError) return Future<String>.error(Exception('update failed'));
    updatedName = name;
    return Future<String>.value(name);
  }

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
