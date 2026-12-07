class GratitudeEntry {
  const GratitudeEntry({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.clientRequestId,
  });

  final String id;
  final String content;
  final DateTime createdAt;
  final String clientRequestId;

  factory GratitudeEntry.fromMap(Map<String, dynamic> row) {
    final id = row['id'];
    final content = row['content'];
    final createdAt = row['created_at'];
    final clientRequestId = row['client_request_id'];

    if (id is! String ||
        content is! String ||
        createdAt is! String ||
        clientRequestId is! String) {
      throw const FormatException('Invalid gratitude entry record.');
    }

    try {
      return GratitudeEntry(
        id: id,
        content: content,
        createdAt: DateTime.parse(createdAt).toUtc(),
        clientRequestId: clientRequestId,
      );
    } on FormatException {
      throw const FormatException('Invalid gratitude entry record.');
    }
  }
}
