import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum SignUpResult { authenticated, emailVerificationRequired }

abstract interface class AuthService {
  Stream<AuthState> get authStateChanges;
  Session? get currentSession;
  Future<String?> getCurrentUserName();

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

class SupabaseAuthService implements AuthService {
  static const redirectUrl = 'mindfulspace://auth-callback/';

  final SupabaseClient _client;

  SupabaseAuthService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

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

      final profileName = data?['name']?.toString().trim();
      if (profileName != null && profileName.isNotEmpty) {
        return profileName;
      }
    } catch (error) {
      debugPrint('Profile name lookup failed (${error.runtimeType}).');
      // Authentication metadata is a safe fallback when profile lookup fails.
    }

    final metadataName = user.userMetadata?['name']?.toString().trim();
    if (metadataName != null && metadataName.isNotEmpty) {
      return metadataName;
    }

    return null;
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
    await _client.auth.updateUser(UserAttributes(password: password));
  }

  @override
  Future<void> signOut() {
    return _client.auth.signOut();
  }
}
