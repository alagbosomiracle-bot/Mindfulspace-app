import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class AffirmationService {
  factory AffirmationService({SupabaseClient? client, String? userId}) =
      SupabaseAffirmationService;

  String? get activeUserId;
  String? get ownerUserId;
  Future<List<String>> getFavorites();
  Future<void> addFavorite(String affirmation);
  Future<void> removeFavorite(String affirmation);
}

class SupabaseAffirmationService implements AffirmationService {
  final SupabaseClient _client;
  @override
  final String? ownerUserId;

  factory SupabaseAffirmationService({
    SupabaseClient? client,
    String? userId,
  }) {
    final resolvedClient = client ?? Supabase.instance.client;
    return SupabaseAffirmationService._(
      resolvedClient,
      userId ?? resolvedClient.auth.currentUser?.id,
    );
  }

  SupabaseAffirmationService._(this._client, this.ownerUserId);

  @override
  String? get activeUserId => _client.auth.currentUser?.id;

  String _requireOwnedUser() {
    final ownedUserId = ownerUserId;
    if (ownedUserId == null || activeUserId != ownedUserId) {
      throw AuthSessionMissingException();
    }
    return ownedUserId;
  }

  @override
  Future<List<String>> getFavorites() async {
    final ownedUserId = ownerUserId;
    if (ownedUserId == null || activeUserId != ownedUserId) return [];

    final data = await _client
        .from('affirmation_favorites')
        .select('affirmation')
        .eq('user_id', ownedUserId)
        .order('created_at', ascending: false);

    if (activeUserId != ownedUserId) return [];

    return data
        .map<String>((row) => row['affirmation'] as String)
        .toSet()
        .toList();
  }

  @override
  Future<void> addFavorite(String affirmation) async {
    final ownedUserId = _requireOwnedUser();
    final existing = await _client
        .from('affirmation_favorites')
        .select('affirmation')
        .eq('user_id', ownedUserId)
        .eq('affirmation', affirmation)
        .limit(1);

    if (activeUserId != ownedUserId) {
      throw AuthSessionMissingException();
    }
    if (existing.isNotEmpty) return;

    await _client.from('affirmation_favorites').insert({
      'user_id': ownedUserId,
      'affirmation': affirmation,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });

    if (activeUserId != ownedUserId) {
      throw StateError('Authentication changed while saving favorite.');
    }
  }

  @override
  Future<void> removeFavorite(String affirmation) async {
    final ownedUserId = _requireOwnedUser();

    await _client
        .from('affirmation_favorites')
        .delete()
        .eq('user_id', ownedUserId)
        .eq('affirmation', affirmation);

    if (activeUserId != ownedUserId) {
      throw StateError('Authentication changed while removing favorite.');
    }
  }
}
