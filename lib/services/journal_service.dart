import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/client_request_id.dart';

class JournalSubmission {
  JournalSubmission(this.content, this.mood)
    : requestId = generateClientRequestId(),
      createdAt = DateTime.now().toUtc();

  final String content;
  final String mood;
  final String requestId;
  final DateTime createdAt;
}

class JournalService {
  final SupabaseClient supabase;
  final String? _ownerId;

  JournalService({String? userId, SupabaseClient? client})
    : supabase = client ?? Supabase.instance.client,
      _ownerId = userId;

  String _requireOwner() {
    final active = supabase.auth.currentUser?.id;
    if (active == null || (_ownerId != null && _ownerId != active)) {
      throw StateError('Authentication required.');
    }
    return active;
  }

  Future<void> addEntry(JournalSubmission submission) async {
    final owner = _requireOwner();
    try {
      await supabase.from('journal_entries').insert({
        'content': submission.content,
        'mood': submission.mood,
        'created_at': submission.createdAt.toIso8601String(),
        'user_id': owner,
        'client_request_id': submission.requestId,
      });
    } on Exception {
      if (_requireOwner() != owner) rethrow;
      final existing = await supabase
          .from('journal_entries')
          .select('content, mood')
          .eq('user_id', owner)
          .eq('client_request_id', submission.requestId)
          .maybeSingle();
      if (existing?['content'] != submission.content ||
          existing?['mood'] != submission.mood) {
        rethrow;
      }
    }
    if (_requireOwner() != owner) {
      throw StateError('The journal account changed.');
    }
  }

  Future<List<Map<String, dynamic>>> getEntries() async {
    final owner = _requireOwner();

    final data = await supabase
        .from('journal_entries')
        .select()
        .eq('user_id', owner)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> deleteEntry(int id) async {
    final owner = _requireOwner();

    final deleted = await supabase
        .from('journal_entries')
        .delete()
        .eq('id', id)
        .eq('user_id', owner)
        .select('id');

    if (deleted.isEmpty) {
      throw StateError('Unable to delete reflection.');
    }
  }
}
