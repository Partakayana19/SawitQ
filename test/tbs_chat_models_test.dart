import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/chat/models/tbs_chat_models.dart';

void main() {
  test(
    'conversation parser handles RPC timestamps and nullable latest message',
    () {
      final conversation = TbsChatConversation.fromRpcRow({
        'conversation_id': 'conversation-1',
        'buyer_id': 'buyer-1',
        'seller_id': 'seller-1',
        'other_party_id': 'seller-1',
        'other_party_name': 'Pabrik Sawit',
        'other_party_role': 'pabrik',
        'latest_message': null,
        'latest_message_sender_id': null,
        'latest_message_at': null,
        'created_at': '2026-12-08T07:00:00Z',
        'updated_at': DateTime.utc(2026, 12, 8, 7, 5),
      });

      expect(conversation.id, 'conversation-1');
      expect(conversation.otherPartyName, 'Pabrik Sawit');
      expect(conversation.latestMessage, isNull);
      expect(conversation.latestMessageAt, isNull);
      expect(conversation.createdAt.toUtc(), DateTime.utc(2026, 12, 8, 7));
      expect(conversation.updatedAt.toUtc(), DateTime.utc(2026, 12, 8, 7, 5));
    },
  );

  test('conversation parser rejects malformed required RPC values', () {
    expect(
      () => TbsChatConversation.fromRpcRow({
        'conversation_id': 'conversation-1',
        'buyer_id': 'buyer-1',
        'seller_id': 'seller-1',
        'other_party_id': 'seller-1',
        'other_party_role': 'pabrik',
        'created_at': 'not-a-timestamp',
        'updated_at': '2026-12-08T07:05:00Z',
      }),
      throwsFormatException,
    );
    expect(
      () => TbsChatConversation.fromRpcRow('not-an-object'),
      throwsFormatException,
    );
  });

  test('message parser maps sender, body, and ISO timestamp', () {
    final message = TbsChatMessage.fromMap({
      'id': 'message-1',
      'conversation_id': 'conversation-1',
      'sender_id': 'buyer-1',
      'body': 'Berapa harga TBS hari ini?',
      'created_at': '2026-12-08T07:12:30Z',
    });

    expect(message.senderId, 'buyer-1');
    expect(message.body, 'Berapa harga TBS hari ini?');
    expect(message.createdAt.toUtc(), DateTime.utc(2026, 12, 8, 7, 12, 30));
  });
}
