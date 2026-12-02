import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class MoodService {
  factory MoodService({SupabaseClient? client, String? userId}) =
      SupabaseMoodService;

  String? get activeUserId;

  Future<void> saveMood(String mood);
  Future<String?> getLatestMood();
  Future<List<Map<String, dynamic>>> getMoodHistory();
  Future<Map<String, int>> getMoodCounts();
}

class SupabaseMoodService implements MoodService {
  final SupabaseClient _client;
  final String? userId;

  SupabaseMoodService({SupabaseClient? client, this.userId})
    : _client = client ?? Supabase.instance.client;

  String? get _ownedUserId => userId ?? _client.auth.currentUser?.id;

  @override
  String? get activeUserId => _client.auth.currentUser?.id;

  @override
  Future<void> saveMood(String mood) async {
    final ownedUserId = _ownedUserId;
    final startingUserId = activeUserId;

    if (ownedUserId == null || startingUserId != ownedUserId) {
      throw AuthSessionMissingException();
    }

    await _client.from('moods').insert({
      'user_id': ownedUserId,
      'mood': mood,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });

    if (startingUserId != activeUserId) {
      throw StateError('Authentication changed while saving.');
    }
  }

  @override
  Future<String?> getLatestMood() async {
    final ownedUserId = _ownedUserId;

    if (ownedUserId == null || activeUserId != ownedUserId) return null;

    final data = await _client
        .from('moods')
        .select('mood')
        .eq('user_id', ownedUserId)
        .order('created_at', ascending: false)
        .limit(1);

    if (data.isEmpty) return null;

    return data.first['mood'] as String?;
  }

  @override
  Future<List<Map<String, dynamic>>> getMoodHistory() async {
    final ownedUserId = _ownedUserId;

    if (ownedUserId == null || activeUserId != ownedUserId) return [];

    final data = await _client
        .from('moods')
        .select('mood, created_at')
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

  @override
  Future<Map<String, int>> getMoodCounts() async {
    final history = await getMoodHistory();

    final counts = <String, int>{};
    for (final record in history) {
      final mood = record['mood']?.toString();
      if (mood == null || mood.isEmpty) continue;
      counts[mood] = (counts[mood] ?? 0) + 1;
    }

    return counts;
  }
}
