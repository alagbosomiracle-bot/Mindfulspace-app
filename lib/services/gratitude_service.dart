import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/client_request_id.dart';
import '../models/gratitude_entry.dart';

abstract interface class GratitudeService {
  factory GratitudeService({required String userId, SupabaseClient? client}) =
      SupabaseGratitudeService;

  String get ownerUserId;
  String? get activeUserId;
  Stream<String?> get authUserChanges;

  String createClientRequestId();
  Future<List<GratitudeEntry>> getEntries();
  Future<void> saveEntry({
    required String content,
    required String clientRequestId,
  });
  Future<void> deleteEntry(String id);
}

class SupabaseGratitudeService implements GratitudeService {
  SupabaseGratitudeService({required String userId, SupabaseClient? client})
    : ownerUserId = userId,
      _client = client ?? Supabase.instance.client {
    if (userId.isEmpty) {
      throw ArgumentError.value(userId, 'userId', 'Must not be empty.');
    }
  }

  final SupabaseClient _client;

  @override
  final String ownerUserId;

  static final _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  @override
  String? get activeUserId => _client.auth.currentUser?.id;

  @override
  Stream<String?> get authUserChanges =>
      _client.auth.onAuthStateChange.map((state) => state.session?.user.id);

  @override
  String createClientRequestId() {
    return generateGratitudeClientRequestId();
  }

  void _requireActiveOwner() {
    if (activeUserId != ownerUserId) {
      throw const GratitudeAccountChangedException();
    }
  }

  @override
  Future<List<GratitudeEntry>> getEntries() async {
    _requireActiveOwner();

    final List<dynamic> rows;
    try {
      rows = await _client
          .from('gratitude_entries')
          .select('id, content, created_at, client_request_id')
          .eq('user_id', ownerUserId)
          .order('created_at', ascending: false)
          .order('id', ascending: false);
    } on Exception catch (error) {
      debugPrint('Gratitude history query failed (${error.runtimeType}).');
      _requireActiveOwner();
      throw const GratitudeLoadException();
    }

    _requireActiveOwner();
    try {
      return rows
          .map(
            (row) =>
                GratitudeEntry.fromMap(Map<String, dynamic>.from(row as Map)),
          )
          .toList(growable: false);
    } on FormatException catch (error) {
      debugPrint('Gratitude history parsing failed (${error.runtimeType}).');
      throw const GratitudeLoadException();
    } on TypeError catch (error) {
      debugPrint('Gratitude history parsing failed (${error.runtimeType}).');
      throw const GratitudeLoadException();
    }
  }

  @override
  Future<void> saveEntry({
    required String content,
    required String clientRequestId,
  }) async {
    _requireActiveOwner();
    if (content.trim().isEmpty || !_uuidPattern.hasMatch(clientRequestId)) {
      throw const GratitudeSaveException();
    }

    try {
      await _insert(content, clientRequestId);
      _requireActiveOwner();
      return;
    } on GratitudeAccountChangedException {
      rethrow;
    } on Exception catch (error) {
      debugPrint('Gratitude insert failed (${error.runtimeType}).');
      _requireActiveOwner();
    }

    final firstReconciliation = await _findByRequestId(clientRequestId);
    if (firstReconciliation != null) {
      _ensureSameSubmission(firstReconciliation, content);
      return;
    }

    try {
      await _insert(content, clientRequestId);
      _requireActiveOwner();
      return;
    } on GratitudeAccountChangedException {
      rethrow;
    } on Exception catch (error) {
      debugPrint('Gratitude retry insert failed (${error.runtimeType}).');
      _requireActiveOwner();
    }

    final retryReconciliation = await _findByRequestId(clientRequestId);
    if (retryReconciliation != null) {
      _ensureSameSubmission(retryReconciliation, content);
      return;
    }

    throw const GratitudeSaveException();
  }

  Future<void> _insert(String content, String clientRequestId) async {
    await _client.from('gratitude_entries').insert({
      'user_id': ownerUserId,
      'content': content,
      'client_request_id': clientRequestId,
    });
    _requireActiveOwner();
  }

  Future<GratitudeEntry?> _findByRequestId(String clientRequestId) async {
    _requireActiveOwner();

    final Map<String, dynamic>? row;
    try {
      row = await _client
          .from('gratitude_entries')
          .select('id, content, created_at, client_request_id')
          .eq('user_id', ownerUserId)
          .eq('client_request_id', clientRequestId)
          .maybeSingle();
    } on Exception catch (error) {
      debugPrint(
        'Gratitude save reconciliation failed (${error.runtimeType}).',
      );
      _requireActiveOwner();
      throw const GratitudeSaveException();
    }

    _requireActiveOwner();
    if (row == null) return null;

    try {
      return GratitudeEntry.fromMap(row);
    } on FormatException catch (error) {
      debugPrint(
        'Gratitude reconciliation parsing failed (${error.runtimeType}).',
      );
      throw const GratitudeSaveException();
    } on TypeError catch (error) {
      debugPrint(
        'Gratitude reconciliation parsing failed (${error.runtimeType}).',
      );
      throw const GratitudeSaveException();
    }
  }

  void _ensureSameSubmission(GratitudeEntry entry, String content) {
    if (entry.content != content) {
      throw const GratitudeRequestIdConflictException();
    }
  }

  @override
  Future<void> deleteEntry(String id) async {
    _requireActiveOwner();

    final List<dynamic> deleted;
    try {
      deleted = await _client
          .from('gratitude_entries')
          .delete()
          .eq('id', id)
          .eq('user_id', ownerUserId)
          .select('id');
    } on Exception catch (error) {
      debugPrint('Gratitude deletion failed (${error.runtimeType}).');
      _requireActiveOwner();
      throw const GratitudeDeleteException();
    }

    _requireActiveOwner();
    if (deleted.isEmpty) {
      throw const GratitudeEntryNotFoundException();
    }
  }
}

class GratitudeAccountChangedException implements Exception {
  const GratitudeAccountChangedException();
}

class GratitudeLoadException implements Exception {
  const GratitudeLoadException();
}

class GratitudeSaveException implements Exception {
  const GratitudeSaveException();
}

class GratitudeRequestIdConflictException implements Exception {
  const GratitudeRequestIdConflictException();
}

class GratitudeDeleteException implements Exception {
  const GratitudeDeleteException();
}

class GratitudeEntryNotFoundException implements Exception {
  const GratitudeEntryNotFoundException();
}

String generateGratitudeClientRequestId() => generateClientRequestId();
