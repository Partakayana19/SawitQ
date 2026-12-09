class TbsChatConversation {
  const TbsChatConversation({
    required this.id,
    required this.buyerId,
    required this.sellerId,
    required this.otherPartyId,
    required this.otherPartyName,
    required this.otherPartyRole,
    required this.createdAt,
    required this.updatedAt,
    this.latestMessage,
    this.latestMessageSenderId,
    this.latestMessageAt,
  });

  final String id;
  final String buyerId;
  final String sellerId;
  final String otherPartyId;
  final String otherPartyName;
  final String otherPartyRole;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? latestMessage;
  final String? latestMessageSenderId;
  final DateTime? latestMessageAt;

  factory TbsChatConversation.fromRpcRow(Object? value) {
    final row = _asStringMap(value);
    return TbsChatConversation(
      id: _requiredString(row, 'conversation_id'),
      buyerId: _requiredString(row, 'buyer_id'),
      sellerId: _requiredString(row, 'seller_id'),
      otherPartyId: _requiredString(row, 'other_party_id'),
      otherPartyName: _optionalString(row['other_party_name']) ?? 'Pengguna',
      otherPartyRole: _requiredString(row, 'other_party_role'),
      createdAt: _requiredDateTime(row, 'created_at'),
      updatedAt: _requiredDateTime(row, 'updated_at'),
      latestMessage: _optionalString(row['latest_message']),
      latestMessageSenderId: _optionalString(row['latest_message_sender_id']),
      latestMessageAt: _optionalDateTime(row['latest_message_at']),
    );
  }
}

class TbsChatMessage {
  const TbsChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final DateTime createdAt;

  factory TbsChatMessage.fromMap(Object? value) {
    final row = _asStringMap(value);
    return TbsChatMessage(
      id: _requiredString(row, 'id'),
      conversationId: _requiredString(row, 'conversation_id'),
      senderId: _requiredString(row, 'sender_id'),
      body: _requiredString(row, 'body'),
      createdAt: _requiredDateTime(row, 'created_at'),
    );
  }
}

Map<String, dynamic> _asStringMap(Object? value) {
  if (value is! Map) {
    throw FormatException('Baris percakapan TBS tidak valid: $value');
  }
  final result = <String, dynamic>{};
  for (final entry in value.entries) {
    if (entry.key is! String) {
      throw const FormatException('Nama kolom percakapan TBS tidak valid.');
    }
    result[entry.key as String] = entry.value;
  }
  return result;
}

String _requiredString(Map<String, dynamic> row, String key) {
  final value = row[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Kolom "$key" pada chat TBS tidak valid.');
  }
  return value;
}

String? _optionalString(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  throw FormatException('Nilai teks chat TBS tidak valid: $value');
}

DateTime _requiredDateTime(Map<String, dynamic> row, String key) {
  final value = _dateTime(row[key]);
  if (value == null) {
    throw FormatException('Kolom waktu "$key" pada chat TBS tidak valid.');
  }
  return value;
}

DateTime? _optionalDateTime(Object? value) => _dateTime(value);

DateTime? _dateTime(Object? value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value == null) return null;
  throw FormatException('Nilai waktu chat TBS tidak valid: $value');
}
