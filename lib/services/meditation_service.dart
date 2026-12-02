import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class MeditationService {
  factory MeditationService({SupabaseClient? client, String? userId}) =
      SupabaseMeditationService;

  String? get activeUserId;
  Future<void> saveSession(int minutes);
  Future<int> getTotalMinutes();
  Future<List<Map<String, dynamic>>> getMeditationHistory();
}

class SupabaseMeditationService implements MeditationService {
  final SupabaseClient _client;
  final String? userId;

  SupabaseMeditationService({SupabaseClient? client, this.userId})
    : _client = client ?? Supabase.instance.client;

  String? get _ownedUserId => userId ?? _client.auth.currentUser?.id;

  @override
  String? get activeUserId => _client.auth.currentUser?.id;

  @override
  Future<void> saveSession(int minutes) async {
    final ownedUserId = _ownedUserId;
    final startingUserId = activeUserId;

    if (ownedUserId == null || startingUserId != ownedUserId) {
      throw AuthSessionMissingException();
    }

    await _client.from('meditation_sessions').insert({
      'user_id': ownedUserId,
      'minutes': minutes,
      'duration': minutes,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });

    if (startingUserId != activeUserId) {
      throw StateError('Authentication changed while saving.');
    }
  }

  @override
  Future<int> getTotalMinutes() async {
    final ownedUserId = _ownedUserId;

    if (ownedUserId == null || activeUserId != ownedUserId) return 0;

    final data = await _client
        .from('meditation_sessions')
        .select('minutes')
        .eq('user_id', ownedUserId);

    int total = 0;

    for (final row in data) {
      total += (row['minutes'] as num).toInt();
    }

    return total;
  }

  @override
  Future<List<Map<String, dynamic>>> getMeditationHistory() async {
    final ownedUserId = _ownedUserId;

    if (ownedUserId == null || activeUserId != ownedUserId) return [];

    final data = await _client
        .from('meditation_sessions')
        .select('minutes, created_at')
        .eq('user_id', ownedUserId)
        .order('created_at', ascending: false);

    final history = List<Map<String, dynamic>>.from(data);
    history.sort((a, b) {
      final aDate = DateTime.tryParse(a['created_at']?.toString() ?? '');
      final bDate = DateTime.tryParse(b['created_at']?.toString() ?? '');
      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });

    return history;
  }
}