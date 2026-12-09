import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/models/user_profile.dart';
import '../../../theme/sawitq_theme.dart';
import '../data/tbs_chat_repository.dart';
import '../models/tbs_chat_models.dart';

class TbsChatThreadPage extends StatefulWidget {
  const TbsChatThreadPage({
    required this.profile,
    required this.vendorId,
    this.initialMessage,
    this.conversationId,
    super.key,
  });

  final UserProfile profile;
  final String vendorId;
  final String? initialMessage;
  final String? conversationId;

  @override
  State<TbsChatThreadPage> createState() => _TbsChatThreadPageState();
}

class _TbsChatThreadPageState extends State<TbsChatThreadPage> {
  static const _defaultInquiry =
      'Halo, saya ingin menanyakan harga TBS terbaru. Berapa harga per kilogram saat ini dan wilayah mana yang dilayani?';

  late final TbsChatRepository _repository;
  late final TextEditingController _composer;
  late final ScrollController _scrollController;
  late final Timer _refreshTimer;
  String? _conversationId;
  String _otherPartyName = 'Pabrik / Lapak';
  List<TbsChatMessage> _messages = const [];
  bool _loading = true;
  bool _fetching = false;
  bool _sending = false;
  String? _error;

  bool get _canStartConversation => const {
    SawitQRole.petaniMandiri,
    SawitQRole.kelompok,
    SawitQRole.kud,
  }.contains(widget.profile.role);

  @override
  void initState() {
    super.initState();
    _conversationId = widget.conversationId;
    _composer = TextEditingController(
      text:
          widget.initialMessage ??
          (_conversationId == null ? _defaultInquiry : ''),
    );
    _scrollController = ScrollController();
    _repository = TbsChatRepository(Supabase.instance.client);
    _load();
    _refreshTimer = Timer.periodic(const Duration(seconds: 4), (_) => _load());
  }

  @override
  void dispose() {
    _refreshTimer.cancel();
    _composer.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final conversationId = _conversationId;
    if (_fetching || conversationId == null) {
      if (conversationId == null && mounted && _loading) {
        setState(() => _loading = false);
      }
      return;
    }
    _fetching = true;
    try {
      final results = await Future.wait([
        _repository.fetchMessages(conversationId),
        _repository.fetchConversations(),
      ]);
      if (!mounted || conversationId != _conversationId) return;
      final messages = results[0] as List<TbsChatMessage>;
      final conversations = results[1] as List<TbsChatConversation>;
      final conversation = conversations
          .where((item) => item.id == conversationId)
          .firstOrNull;
      final wasNearBottom =
          !_scrollController.hasClients ||
          _scrollController.position.maxScrollExtent -
                  _scrollController.position.pixels <
              140;
      setState(() {
        _messages = messages;
        if (conversation != null) _otherPartyName = conversation.otherPartyName;
        _error = null;
        _loading = false;
      });
      if (wasNearBottom) _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Pesan belum dapat dimuat. Periksa koneksi lalu tarik untuk mencoba lagi.';
        _loading = false;
      });
    } finally {
      _fetching = false;
    }
  }

  Future<void> _send() async {
    final body = _composer.text.trim();
    if (_sending || body.isEmpty) return;
    if (_conversationId == null && !_canStartConversation) {
      _showMessage('Buka percakapan dari kotak masuk untuk membalas.');
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      var conversationId = _conversationId;
      if (conversationId == null) {
        conversationId = await _repository.startConversation(widget.vendorId);
        if (!mounted) return;
        setState(() => _conversationId = conversationId);
      }
      await _repository.sendMessage(
        conversationId: conversationId,
        senderId: widget.profile.id,
        body: body,
      );
      if (!mounted) return;
      _composer.clear();
      await _load();
      _scrollToBottom();
    } catch (error) {
      if (mounted) _showMessage(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _friendlyError(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('only farmer') || text.contains('cannot receive')) {
      return 'Percakapan hanya dapat dimulai petani dengan akun Pabrik atau Lapak.';
    }
    if (text.contains('authentication') || text.contains('jwt')) {
      return 'Sesi login berakhir. Silakan masuk kembali.';
    }
    return 'Pesan belum terkirim. Periksa koneksi lalu coba lagi.';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_otherPartyName, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          const Text(
            'Konsultasi harga TBS',
            style: TextStyle(
              color: SawitQColors.mutedText,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
    body: Column(
      children: [
        if (_error != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            color: const Color(0xFFFFF0E2),
            child: Text(
              _error!,
              style: const TextStyle(
                color: SawitQColors.orangeDark,
                fontSize: 12,
              ),
            ),
          ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _messages.isEmpty
                      ? ListView(
                          controller: _scrollController,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(20),
                          children: [
                            const SizedBox(height: 90),
                            const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 44,
                              color: SawitQColors.leaf,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _conversationId == null
                                  ? 'Tinjau pertanyaan Anda sebelum mengirim.'
                                  : 'Belum ada pesan di percakapan ini.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: SawitQColors.mutedText,
                                height: 1.4,
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(14, 18, 14, 20),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) => _MessageBubble(
                            message: _messages[index],
                            isMine:
                                _messages[index].senderId == widget.profile.id,
                          ),
                        ),
                ),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: const BoxDecoration(
          color: SawitQColors.surface,
          border: Border(top: BorderSide(color: SawitQColors.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _composer,
                minLines: 1,
                maxLines: 5,
                maxLength: 4000,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: 'Tulis pesan…',
                  counterText: '',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(color: SawitQColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(color: SawitQColors.border),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            SizedBox(
              height: 50,
              width: 50,
              child: IconButton.filled(
                tooltip: 'Kirim pesan',
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox.square(
                        dimension: 19,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.isMine});

  final TbsChatMessage message;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final bubbleColor = isMine ? SawitQColors.forest : SawitQColors.surface;
    final textColor = isMine ? Colors.white : SawitQColors.text;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.80,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(17),
              topRight: const Radius.circular(17),
              bottomLeft: Radius.circular(isMine ? 17 : 5),
              bottomRight: Radius.circular(isMine ? 5 : 17),
            ),
            boxShadow: isMine
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x0C173A27),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  message.body,
                  style: TextStyle(color: textColor, height: 1.35),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                _messageTime(message.createdAt),
                style: TextStyle(
                  color: isMine
                      ? const Color(0xFFD8E6DD)
                      : SawitQColors.mutedText,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _messageTime(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  final date =
      '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}';
  return '$date $hour:$minute';
}
