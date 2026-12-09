import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/tbs_chat_models.dart';

class TbsChatRepository {
  TbsChatRepository(this._client);

  final SupabaseClient _client;

  Future<List<TbsChatConversation>> fetchConversations() async {
    final response = await _client.rpc('marketplace_list_tbs_chats');
    if (response is! List) {
      throw const FormatException('Daftar percakapan TBS tidak valid.');
    }
    return response.map(TbsChatConversation.fromRpcRow).toList();
  }

  Future<String> startConversation(String vendorId) async {
    final response = await _client.rpc(
      'marketplace_start_tbs_chat',
      params: {'p_vendor_id': vendorId},
    );
    if (response is! String || response.isEmpty) {
      throw const FormatException('ID percakapan TBS tidak valid.');
    }
    return response;
  }

  Future<List<TbsChatMessage>> fetchMessages(String conversationId) async {
    final response = await _client
        .from('tbs_chat_messages')
        .select('id, conversation_id, sender_id, body, created_at')
        .eq('conversation_id', conversationId)
        .order('created_at');
    return response.map(TbsChatMessage.fromMap).toList();
  }

  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String body,
  }) async {
    await _client.from('tbs_chat_messages').insert({
      'conversation_id': conversationId,
      'sender_id': senderId,
      'body': body,
    });
  }
}
