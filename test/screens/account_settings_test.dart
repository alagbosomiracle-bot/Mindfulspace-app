import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/controllers/theme_controller.dart';
import 'package:mindfulspace_app/screens/change_password_screen.dart';
import 'package:mindfulspace_app/screens/delete_account_screen.dart';
import 'package:mindfulspace_app/screens/settings_screen.dart';
import 'package:mindfulspace_app/services/account_deletion_service.dart';
import 'package:mindfulspace_app/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets(
    'password validates input and confirms a single successful request',
    (tester) async {
      final auth = _PasswordService();
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => ChangePasswordScreen(
                      service: auth,
                      isCurrentAccount: () => true,
                      userId: 'synthetic-a',
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send verification code'));
      await tester.pumpAndSettle();
      await _tapVisible(tester, 'Update password');
      await tester.pumpAndSettle();
      expect(auth.calls, 0);

      final fields = find.byType(TextFormField);
      for (final (index, value) in [
        (0, '123456'),
        (1, ' current '),
        (2, ' new secret '),
        (3, ' new secret '),
      ]) {
        await tester.ensureVisible(fields.at(index));
        await tester.enterText(fields.at(index), value);
      }
      await _tapVisible(tester, 'Update password');
      await tester.pump();
      expect(auth.calls, 1);
      expect(auth.current, ' current ');
      expect(auth.next, ' new secret ');
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Update password'),
            )
            .onPressed,
        isNull,
      );
      auth.pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('Password changed.'), findsOneWidget);
    },
  );

  testWidgets(
    'deletion requires confirmation and preserves sign-in on failure',
    (tester) async {
      final auth = _Auth();
      final deletion = _DeletionService();
      await tester.pumpWidget(
        MaterialApp(
          home: DeleteAccountScreen(
            auth: auth,
            userId: 'synthetic-a',
            reminders: null,
            service: deletion,
          ),
        ),
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.tap(find.byType(CheckboxListTile));
      await tester.enterText(find.byType(TextFormField), ' current ');
      await _tapVisible(tester, 'Permanently delete account');
      await tester.pumpAndSettle();
      expect(deletion.calls, 1);
      expect(auth.currentSession?.user.id, 'synthetic-a');
      expect(
        find.textContaining('Identity could not be confirmed'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        isEmpty,
      );
    },
  );

  testWidgets(
    'confirmed profile edits notify Settings to refresh the dashboard',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final controller = ThemeController();
      addTearDown(controller.dispose);
      var updates = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            themeController: controller,
            authService: _Auth(),
            onProfileUpdated: () => updates++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, 'Profile');
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Updated Name');
      await _tapVisible(tester, 'Save');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
      expect(updates, 1);
    },
  );

  testWidgets(
    'settings opens privacy, legal, and unavailable deletion on a narrow enlarged layout',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(340, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = ThemeController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.6)),
            child: child!,
          ),
          home: SettingsScreen(
            themeController: controller,
            authService: _Auth(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Privacy'), 180);
      await _tapVisible(tester, 'Privacy');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Delete account'), 180);
      await _tapVisible(tester, 'Delete account');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Delete account'), findsOneWidget);
      final unavailable = find.text(
        'Account deletion is temporarily unavailable.',
      );
      await tester.scrollUntilVisible(unavailable, 180);
      expect(unavailable, findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Privacy policy'), 180);
      await _tapVisible(tester, 'Privacy policy');
      await tester.pumpAndSettle();
      expect(find.text('Draft for review'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _tapVisible(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target.hitTestable());
}

class _PasswordService implements AccountPasswordService {
  final pending = Completer<void>();
  int calls = 0;
  String? current;
  String? next;

  @override
  Future<void> requestPasswordCode(String expectedUserId) async {
    expect(expectedUserId, 'synthetic-a');
  }

  @override
  Future<void> changePassword({
    required String expectedUserId,
    required String currentPassword,
    required String code,
    required String newPassword,
  }) {
    expect(expectedUserId, 'synthetic-a');
    expect(code, '123456');
    calls++;
    current = currentPassword;
    next = newPassword;
    return pending.future;
  }
}

class _DeletionService implements AccountDeletionService {
  int calls = 0;
  @override
  Future<void> deleteAccount(String userId, String password) async {
    expect(userId, 'synthetic-a');
    expect(password, ' current ');
    calls++;
    throw const FunctionException(status: 403);
  }
}

class _Auth implements AuthService {
  @override
  Session? currentSession = Session(
    accessToken: 'synthetic-token',
    tokenType: 'bearer',
    user: const User(
      id: 'synthetic-a',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '',
    ),
  );

  @override
  Future<AuthProfile?> getProfile() async => const AuthProfile(
    id: 'synthetic-a',
    name: 'Original Name',
    email: 'a@example.invalid',
  );

  @override
  Future<String> updateProfileName(String name) async => name;

  @override
  Future<void> signOut() async => currentSession = null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
