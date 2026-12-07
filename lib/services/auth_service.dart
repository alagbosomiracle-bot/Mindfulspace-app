import 'dart:convert';

// The HTTP transport is already locked through supabase_flutter.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum SignUpResult { authenticated, emailVerificationRequired }

class AuthProfile {
  final String id;
  final String? name;
  final String email;

  const AuthProfile({
    required this.id,
    required this.name,
    required this.email,
  });
}

abstract interface class AuthService {
  Stream<AuthState> get authStateChanges;
  Session? get currentSession;
  Future<String?> getCurrentUserName();
  Future<AuthProfile?> getProfile();
  Future<String> updateProfileName(String name);

  Future<void> signIn({required String email, required String password});

  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<void> sendPasswordRecovery(String email);
  Future<void> updatePassword(String password);
  Future<void> signOut();
}

abstract interface class AccountPasswordService {
  Future<void> requestPasswordCode(String expectedUserId);
  Future<void> changePassword({
    required String expectedUserId,
    required String currentPassword,
    required String code,
    required String newPassword,
  });
}

class SupabaseAuthService implements AuthService, AccountPasswordService {
  static const redirectUrl = 'mindfulspace://auth-callback/';

  final SupabaseClient _client;
  final http.Client Function() _passwordTransport;

  SupabaseAuthService({
    SupabaseClient? client,
    http.Client Function()? passwordTransport,
  }) : _client = client ?? Supabase.instance.client,
       _passwordTransport = passwordTransport ?? http.Client.new;

  @override
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  @override
  Session? get currentSession => _client.auth.currentSession;

  @override
  Future<String?> getCurrentUserName() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    try {
      final data = await _client
          .from('profiles')
          .select('name')
          .eq('id', user.id)
          .maybeSingle();

      if (_client.auth.currentUser?.id != user.id) return null;
      final profileName = data?['name']?.toString().trim();
      if (profileName != null && profileName.isNotEmpty) {
        return profileName;
      }
    } catch (error) {
      debugPrint('Profile name lookup failed (${error.runtimeType}).');
    }

    return null;
  }

  @override
  Future<AuthProfile?> getProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    final data = await _client
        .from('profiles')
        .select('name')
        .eq('id', user.id)
        .maybeSingle();

    if (data == null || _client.auth.currentUser?.id != user.id) return null;

    final name = data['name']?.toString().trim();
    return AuthProfile(
      id: user.id,
      name: name != null && name.isNotEmpty ? name : null,
      email: user.email ?? '',
    );
  }

  @override
  Future<String> updateProfileName(String name) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw AuthException('No authenticated user is available.');
    }

    final data = await _client
        .from('profiles')
        .update({'name': name})
        .eq('id', user.id)
        .select('name')
        .maybeSingle();

    if (_client.auth.currentUser?.id != user.id) {
      throw AuthSessionMissingException();
    }
    final confirmedName = data?['name']?.toString().trim();
    if (confirmedName != name) {
      throw AuthException('The profile update could not be confirmed.');
    }

    return confirmedName!;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    await _client.auth.signInWithPassword(email: email, password: password);
  }

  @override
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: redirectUrl,
      data: {'name': name},
    );

    if (response.session == null) {
      return SignUpResult.emailVerificationRequired;
    }

    final user = response.user;
    if (user != null) {
      await _client.from('profiles').upsert({
        'id': user.id,
        'name': name,
        'email': email,
      });
    }

    return SignUpResult.authenticated;
  }

  @override
  Future<void> sendPasswordRecovery(String email) {
    return _client.auth.resetPasswordForEmail(email, redirectTo: redirectUrl);
  }

  @override
  Future<void> updatePassword(String password) async {
    final userId = currentSession?.user.id;
    if (userId == null) throw AuthSessionMissingException();
    final response = await _passwordRequest(
      userId,
      attributes: UserAttributes(password: password).toJson(),
    );
    _confirmPasswordChange(response, userId);
  }

  Session _requireSession(String expectedUserId) {
    final session = currentSession;
    if (session == null ||
        session.isExpired ||
        session.user.id != expectedUserId) {
      throw AuthSessionMissingException();
    }
    return session;
  }

  String get _authBase =>
      '${_client.rest.url.replaceFirst(RegExp(r'/rest/v1/?$'), '')}/auth/v1';

  Map<String, String> _authHeaders([String? token]) => {
    'apikey': _client.auth.headers['apikey']!,
    if (token != null) 'Authorization': 'Bearer $token',
    'Content-Type': 'application/json',
  };

  // A password grant through the shared SDK would replace the active session.
  // Keep the verification session in this request and retire it immediately.
  Future<void> _verifyCurrentPassword(Session session, String password) async {
    final email = session.user.email;
    if (email == null) throw AuthSessionMissingException();
    final client = _passwordTransport();
    try {
      final verification = await client
          .post(
            Uri.parse('$_authBase/token?grant_type=password'),
            headers: _authHeaders(),
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 15));
      _checkPasswordResponse(verification);
      final body = jsonDecode(verification.body);
      if (body is! Map || body['access_token'] is! String) {
        throw const AuthException(
          'Identity verification could not be confirmed.',
        );
      }
      final logout = await client
          .post(
            Uri.parse('$_authBase/logout?scope=local'),
            headers: _authHeaders(body['access_token'] as String),
          )
          .timeout(const Duration(seconds: 10));
      _checkPasswordResponse(logout);
      final verifiedUser = body['user'];
      if (verifiedUser is! Map ||
          verifiedUser['id'] != session.user.id ||
          _requireSession(session.user.id).accessToken != session.accessToken) {
        throw AuthSessionMissingException();
      }
    } finally {
      client.close();
    }
  }

  void _checkPasswordResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    Object? body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      // A proxy can return a non-JSON error.
    }
    final code = body is Map ? body['code'] ?? body['error_code'] : null;
    throw AuthException(
      'Password request rejected.',
      code: code is String ? code : null,
      statusCode: response.statusCode.toString(),
    );
  }

  // Bind each request to the captured bearer token. GoTrueClient.updateUser
  // updates its current in-memory session on response, which can race sign-in.
  Future<http.Response> _passwordRequest(
    String expectedUserId, {
    Map<String, dynamic>? attributes,
    Session? verifiedSession,
  }) async {
    final session = _requireSession(expectedUserId);
    if (verifiedSession != null &&
        verifiedSession.accessToken != session.accessToken) {
      throw AuthSessionMissingException();
    }
    final headers = _authHeaders(session.accessToken);
    final transport = _passwordTransport();
    try {
      final request = attributes == null
          ? transport.get(
              Uri.parse('$_authBase/reauthenticate'),
              headers: headers,
            )
          : transport.put(
              Uri.parse('$_authBase/user'),
              headers: headers,
              body: jsonEncode(attributes),
            );
      final response = await request.timeout(const Duration(seconds: 20));
      if (_requireSession(expectedUserId).accessToken != session.accessToken) {
        throw AuthSessionMissingException();
      }
      _checkPasswordResponse(response);
      return response;
    } finally {
      transport.close();
    }
  }

  @override
  Future<void> requestPasswordCode(String expectedUserId) async {
    await _passwordRequest(expectedUserId);
  }

  @override
  Future<void> changePassword({
    required String expectedUserId,
    required String currentPassword,
    required String code,
    required String newPassword,
  }) async {
    if (newPassword.length < 8 || code.isEmpty || currentPassword.isEmpty) {
      throw const AuthException('Password or verification code is invalid.');
    }
    final session = _requireSession(expectedUserId);
    await _verifyCurrentPassword(session, currentPassword);
    final response = await _passwordRequest(
      expectedUserId,
      verifiedSession: session,
      attributes: {
        ...UserAttributes(password: newPassword, nonce: code).toJson(),
        'current_password': currentPassword,
      },
    );
    _confirmPasswordChange(response, expectedUserId);
  }

  void _confirmPasswordChange(http.Response response, String expectedUserId) {
    final body = jsonDecode(response.body);
    if (body is! Map || body['id'] != expectedUserId) {
      throw const AuthException('Password change could not be confirmed.');
    }
  }

  @override
  Future<void> signOut() {
    return _client.auth.signOut();
  }
}
