import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/models/gratitude_entry.dart';
import 'package:mindfulspace_app/services/gratitude_service.dart';

void main() {
  test('gratitude request IDs are valid unique UUID v4 values', () {
    final requestIds = List.generate(
      100,
      (_) => generateGratitudeClientRequestId(),
    );
    final uuidV4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );

    expect(requestIds.every(uuidV4.hasMatch), isTrue);
    expect(requestIds.toSet(), hasLength(requestIds.length));
  });

  test('gratitude entries parse server timestamps as UTC instants', () {
    final entry = GratitudeEntry.fromMap({
      'id': '6b2cf065-827d-40ac-99b0-60b0f575f322',
      'content': 'A quiet moment',
      'created_at': '2026-12-02T08:30:00+00:00',
      'client_request_id': 'f8ba29c3-8df0-405d-b2d0-2150ed26bf2f',
    });

    expect(entry.content, 'A quiet moment');
    expect(entry.createdAt.isUtc, isTrue);
    expect(entry.createdAt, DateTime.utc(2026, 12, 2, 8, 30));
  });

  test(
    'gratitude entry parsing rejects malformed rows without exposing data',
    () {
      expect(
        () => GratitudeEntry.fromMap({
          'id': 'not-an-id',
          'content': 'private gratitude text',
          'created_at': 'not-a-date',
          'client_request_id': 'not-a-request-id',
        }),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'Invalid gratitude entry record.',
          ),
        ),
      );
    },
  );
}
