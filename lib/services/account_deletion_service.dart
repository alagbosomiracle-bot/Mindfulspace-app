import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_service.dart';

abstract interface class AccountDeletionService {
  Future<void> deleteAccount(String userId, String password);
}

class SupabaseAccountDeletionService implements AccountDeletionService {
  SupabaseAccountDeletionService(this.auth, this.client);

  static const enabled = bool.fromEnvironment('ACCOUNT_DELETION_ENABLED');
  final AuthService auth;
  final SupabaseClient client;

  @override
  Future<void> deleteAccount(String userId, String password) async {
    final session = auth.currentSession;
    if (session == null || session.isExpired || session.user.id != userId) {
      throw AuthSessionMissingException();
    }
    final response = await client.functions
        .invoke(
          'delete-account',
          headers: {'Authorization': 'Bearer ${session.accessToken}'},
          body: {'password': password},
        )
        .timeout(const Duration(seconds: 25));
    if (response.status != 200 ||
        response.data is! Map ||
        (response.data as Map)['deleted'] != true) {
      throw StateError('Account deletion was not confirmed.');
    }
  }
}
