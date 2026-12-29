import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:pertemuan8/api/api_service.dart';
import 'package:pertemuan8/models/chat.dart';
import 'package:pertemuan8/notification_service.dart';
import 'package:pertemuan8/utils/chat_format.dart';
import 'package:pertemuan8/widgets/chat_widgets.dart';

class ChatRoomScreen extends StatefulWidget {
  final Conversation conversation;

  const ChatRoomScreen({super.key, required this.conversation});

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _rng = Random();

  final List<ChatMessage> _serverMsgs = [];
  final List<ChatMessage> _pendingMsgs = [];

  int _deliveredUpTo = 0;
  int _readUpTo = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingOlder = false;
  bool _polling = false;
  String? _error;
  Timer? _timer;

  int get _convId => widget.conversation.id;

  @override
  void initState() {
    super.initState();
    NotificationService.activeConversationId = _convId;
    _scrollCtrl.addListener(_onScroll);
    _muatAwal();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _poll());
  }

  @override
  void dispose() {
    if (NotificationService.activeConversationId == _convId) {
      NotificationService.activeConversationId = null;
    }
    _timer?.cancel();
    _scrollCtrl.dispose();
    _inputCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    if (_scrollCtrl.position.pixels <= 80 && _hasMore && !_loadingOlder) {
      _muatLebihLama();
    }
  }

  Future<void> _muatAwal() async {
    try {
      final page = await ApiService.getMessages(_convId, limit: 30);
      if (!mounted) return;
      setState(() {
        _serverMsgs
          ..clear()
          ..addAll(page.messages);
        _deliveredUpTo = page.deliveredUpTo;
        _readUpTo = page.readUpTo;
        _hasMore = page.hasMore;
        _loading = false;
        _error = null;
      });
      _tandaiDibacaJikaPerlu();
      _scrollKeBawah(delay: const Duration(milliseconds: 60));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _muatLebihLama() async {
    if (_serverMsgs.isEmpty || _loadingOlder) return;
    final oldestId = _serverMsgs.first.id;
    if (oldestId == null) return;

    setState(() => _loadingOlder = true);
    final prevExtent = _scrollCtrl.position.maxScrollExtent;
    try {
      final page = await ApiService.getMessages(
        _convId,
        beforeId: oldestId,
        limit: 30,
      );
      if (!mounted) return;
      setState(() {
        _serverMsgs.insertAll(0, page.messages);
        _hasMore = page.hasMore;
        _loadingOlder = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scrollCtrl.hasClients) return;
        final diff = _scrollCtrl.position.maxScrollExtent - prevExtent;
        _scrollCtrl.jumpTo((_scrollCtrl.offset + diff).clamp(0.0, _scrollCtrl.position.maxScrollExtent));
      });
    } catch (_) {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  Future<void> _poll() async {
    if (_polling || _loading) return;
    _polling = true;
    try {
      final lastId = _serverMsgs.isNotEmpty ? _serverMsgs.last.id : null;
      final page = await ApiService.getMessages(
        _convId,
        afterId: lastId,
        limit: 50,
      );
      if (!mounted) return;

      var adaBaru = false;
      for (final m in page.messages) {
        if (_serverMsgs.any((x) => x.id == m.id)) continue;
        _serverMsgs.add(m);
        _pendingMsgs.removeWhere((p) => p.clientId != null && p.clientId == m.clientId);
        adaBaru = true;
      }

      setState(() {
        _deliveredUpTo = max(_deliveredUpTo, page.deliveredUpTo);
        _readUpTo = max(_readUpTo, page.readUpTo);
      });

      if (adaBaru) {
        _tandaiDibacaJikaPerlu();
        _scrollKeBawah();
      }
    } catch (_) {
    } finally {
      _polling = false;
    }
  }

  void _tandaiDibacaJikaPerlu() {
    if (_serverMsgs.isEmpty) return;
    final lastId = _serverMsgs.last.id;
    if (lastId == null) return;
    ApiService.markRead(_convId, lastMessageId: lastId).catchError((_) {});
  }

  String _buatClientId() {
    final micros = DateTime.now().microsecondsSinceEpoch;
    final salt = _rng.nextInt(1 << 32).toRadixString(16);
    return '$micros-$salt';
  }

  Future<void> _kirim() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();

    final pending = ChatMessage.pending(
      conversationId: _convId,
      body: text,
      clientId: _buatClientId(),
    );
    setState(() => _pendingMsgs.add(pending));
    _scrollKeBawah();
    await _kirimPending(pending);
  }

  Future<void> _kirimPending(ChatMessage pending) async {
    try {
      final saved = await ApiService.sendMessage(
        _convId,
        body: pending.body,
        clientId: pending.clientId!,
      );
      if (!mounted) return;
      setState(() {
        _pendingMsgs.removeWhere((p) => p.clientId == pending.clientId);
        if (!_serverMsgs.any((m) => m.id == saved.id)) {
          _serverMsgs.add(saved);
        }
      });
      _scrollKeBawah();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        final idx = _pendingMsgs.indexWhere((p) => p.clientId == pending.clientId);
        if (idx != -1) {
          _pendingMsgs[idx] = pending.copyWith(localStatus: MessageStatus.failed);
        }
      });
    }
  }

  void _scrollKeBawah({Duration delay = Duration.zero}) {
    Future.delayed(delay, () {
      if (!mounted || !_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final peer = widget.conversation.peer;
    final all = [..._serverMsgs, ..._pendingMsgs];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            AvatarBulat(
              nama: widget.conversation.title,
              photoUrl: peer?.photoUrl,
              radius: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.conversation.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16),
                  ),
                  if (peer?.nim != null && peer!.nim!.isNotEmpty)
                    Text(
                      peer.nim!,
                      style: const TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _buildList(all)),
          _buildComposer(context),
        ],
      ),
    );
  }

  Widget _buildList(List<ChatMessage> all) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null && all.isEmpty) {
      return Center(child: Text(_error!));
    }
    if (all.isEmpty) {
      return const Center(child: Text('Belum ada pesan. Sapa dulu!'));
    }

    final isGroup = widget.conversation.type == 'group';

    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: all.length + (_loadingOlder ? 1 : 0),
      itemBuilder: (_, i) {
        if (_loadingOlder && i == 0) {
          return const Padding(
            padding: EdgeInsets.all(8),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final idx = _loadingOlder ? i - 1 : i;
        final msg = all[idx];
        final prev = idx > 0 ? all[idx - 1] : null;
        final perluTanggal = prev == null || !hariSama(prev.createdAt, msg.createdAt);

        final status = msg.isMine
            ? msg.statusWith(deliveredUpTo: _deliveredUpTo, readUpTo: _readUpTo)
            : null;

        return Column(
          children: [
            if (perluTanggal) PemisahTanggal(tanggal: msg.createdAt),
            GelembungPesan(
              message: msg,
              status: status,
              showSenderName: isGroup,
              onRetry: msg.localStatus == MessageStatus.failed
                  ? () {
                      setState(() {
                        final pIdx = _pendingMsgs.indexWhere((p) => p.clientId == msg.clientId);
                        if (pIdx != -1) {
                          _pendingMsgs[pIdx] = msg.copyWith(localStatus: MessageStatus.sending);
                        }
                      });
                      _kirimPending(msg.copyWith(localStatus: MessageStatus.sending));
                    }
                  : null,
            ),
          ],
        );
      },
    );
  }

  Widget _buildComposer(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(top: BorderSide(color: Colors.grey.shade300)),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _inputCtrl,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: 'Tulis pesan...',
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) => _kirim(),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              onPressed: _kirim,
              icon: const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}