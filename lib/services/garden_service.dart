import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/garden_stage.dart';

abstract interface class GardenService {
  factory GardenService({required String userId, SupabaseClient? client}) =
      SupabaseGardenService;

  String get ownerUserId;
  String? get activeUserId;
  Stream<String?> get authUserChanges;
  Future<int> getJournalCount();
  Future<GardenStage> getGardenStage();
}

class SupabaseGardenService implements GardenService {
  SupabaseGardenService({required String userId, SupabaseClient? client})
    : ownerUserId = userId,
      _client = client ?? Supabase.instance.client {
    if (userId.isEmpty) {
      throw ArgumentError.value(userId, 'userId');
    }
  }

  final SupabaseClient _client;

  @override
  final String ownerUserId;

  @override
  String? get activeUserId => _client.auth.currentUser?.id;

  @override
  Stream<String?> get authUserChanges =>
      _client.auth.onAuthStateChange.map((state) => state.session?.user.id);

  void _requireActiveOwner() {
    if (activeUserId != ownerUserId) {
      throw const GardenAccountChangedException();
    }
  }

  @override
  Future<int> getJournalCount() async {
    _requireActiveOwner();

    final data = await _client
        .from('journal_entries')
        .select('id')
        .eq('user_id', ownerUserId);

    _requireActiveOwner();
    return data.length;
  }

  @override
  Future<GardenStage> getGardenStage() async {
    final journals = await getJournalCount();
    return calculateGardenStage(journals);
  }
}

class GardenAccountChangedException implements Exception {
  const GardenAccountChangedException();
}
