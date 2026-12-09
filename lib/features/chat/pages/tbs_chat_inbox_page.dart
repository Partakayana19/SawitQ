import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/models/user_profile.dart';
import '../../../theme/sawitq_theme.dart';
import '../data/tbs_chat_repository.dart';
import '../models/tbs_chat_models.dart';
import 'tbs_chat_thread_page.dart';

class TbsChatInboxPage extends StatefulWidget {
  const TbsChatInboxPage({required this.profile, super.key});

  final UserProfile profile;

  @override
  State<TbsChatInboxPage> createState() => _TbsChatInboxPageState();
}

class _TbsChatInboxPageState extends State<TbsChatInboxPage> {
  late final TbsChatRepository _repository;
  late final Timer _refreshTimer;
  List<TbsChatConversation> _conversations = const [];
  bool _loading = true;
  bool _fetching = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = TbsChatRepository(Supabase.instance.client);
    _load();
    _refreshTimer = Timer.periodic(const Duration(seconds: 4), (_) => _load());
  }

  @override
  void dispose() {
    _refreshTimer.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final conversations = await _repository.fetchConversations();
      if (!mounted) return;
      setState(() {
        _conversations = conversations;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Percakapan belum dapat dimuat. Tarik untuk mencoba lagi.';
        _loading = false;
      });
    } finally {
      _fetching = false;
    }
  }

  Future<void> _open(TbsChatConversation conversation) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TbsChatThreadPage(
          profile: widget.profile,
          vendorId: conversation.otherPartyId,
          conversationId: conversation.id,
        ),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Pesan harga TBS'),
      actions: [
        IconButton(
          tooltip: 'Muat ulang',
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: _conversations.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 100),
                      Icon(
                        Icons.forum_outlined,
                        size: 54,
                        color: SawitQColors.leaf.withValues(alpha: 0.65),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Belum ada percakapan',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: SawitQColors.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _error ?? 'Mulai percakapan dari daftar harga TBS untuk bertanya langsung kepada Pabrik atau Lapak.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          height: 1.45,
                          color: SawitQColors.mutedText,
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    itemCount: _conversations.length + (_error == null ? 0 : 1),
                    separatorBuilder: (_, _) => const SizedBox(height: 9),
                    itemBuilder: (context, index) {
                      if (_error != null && index == 0) {
                        return _ErrorBanner(message: _error!);
                      }
                      final offset = _error == null ? 0 : 1;
                      final conversation = _conversations[index - offset];
                      return _ConversationCard(
                        conversation: conversation,
                        currentUserId: widget.profile.id,
                        onTap: () => _open(conversation),
                      );
                    },
                  ),
          ),
  );
}

class _ConversationCard extends StatelessWidget {
  const _ConversationCard({
    required this.conversation,
    required this.currentUserId,
    required this.onTap,
  });

  final TbsChatConversation conversation;
  final String currentUserId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLatestFromMe = conversation.latestMessageSenderId == currentUserId;
    final preview = conversation.latestMessage == null
        ? 'Percakapan dimulai — kirim pesan pertama.'
        : '${isLatestFromMe ? 'Anda: ' : ''}${conversation.latestMessage}';
    final timestamp = conversation.latestMessageAt ?? conversation.updatedAt;
    return Material(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: SawitQColors.paleGreen,
                child: Icon(
                  conversation.otherPartyRole == 'pabrik'
                      ? Icons.factory_rounded
                      : conversation.otherPartyRole == 'lapak'
                      ? Icons.storefront_rounded
                      : Icons.person_rounded,
                  color: SawitQColors.forest,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.otherPartyName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: SawitQColors.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _shortTime(timestamp),
                          style: const TextStyle(
                            fontSize: 11,
                            color: SawitQColors.mutedText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        _RoleBadge(role: conversation.otherPartyRole),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: SawitQColors.mutedText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                color: SawitQColors.mutedText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.role});
  final String role;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: SawitQColors.paleGreen,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      switch (role) {
        'pabrik' => 'Pabrik',
        'lapak' => 'Lapak',
        'petani_mandiri' => 'Petani',
        'kelompok' => 'Kelompok',
        'kud' => 'KUD',
        _ => 'Pengguna',
      },
      style: const TextStyle(
        color: SawitQColors.forest,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      message,
      style: const TextStyle(color: Color(0xFF9B2C2C), fontSize: 12),
    ),
  );
}

String _shortTime(DateTime value) {
  final local = value.toLocal();
  final now = DateTime.now();
  final sameDay =
      local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  if (sameDay) return '$hour:$minute';
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}';
}
