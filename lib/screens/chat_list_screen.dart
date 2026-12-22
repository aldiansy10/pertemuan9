import 'dart:async';
import 'package:flutter/material.dart';
import 'package:pertemuan8/api/api_service.dart';
import 'package:pertemuan8/models/chat.dart';
import 'package:pertemuan8/screens/chat_room_screen.dart';
import 'package:pertemuan8/screens/contacts_screen.dart';
import 'package:pertemuan8/utils/chat_format.dart';
import 'package:pertemuan8/widgets/chat_widgets.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen>
    with WidgetsBindingObserver {
  List<Conversation> _items = [];
  bool _loading = true;
  String? _error;
  Timer? _timer;
  bool _inFlight = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _muat(showSpinner: true);
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) _muat(showSpinner: false);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _muat(showSpinner: false);
    }
  }

  Future<void> _muat({required bool showSpinner}) async {
    if (_inFlight) return;
    _inFlight = true;
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await ApiService.getChats();
      if (!mounted) return;
      setState(() {
        _items = res.items;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_items.isEmpty) _error = e.toString();
      });
    } finally {
      _inFlight = false;
    }
  }

  Future<void> _bukaKontak() async {
    final conv = await Navigator.push<Conversation>(
      context,
      MaterialPageRoute(builder: (_) => const ContactsScreen()),
    );
    if (conv != null && mounted) _bukaRuang(conv);
  }

  Future<void> _bukaRuang(Conversation conv) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatRoomScreen(conversation: conv)),
    );
    if (mounted) _muat(showSpinner: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      floatingActionButton: FloatingActionButton(
        onPressed: _bukaKontak,
        tooltip: 'Chat baru',
        child: const Icon(Icons.chat),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _muat(showSpinner: true),
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.forum_outlined, size: 56, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('Belum ada percakapan'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _bukaKontak,
              icon: const Icon(Icons.person_add),
              label: const Text('Mulai chat'),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _muat(showSpinner: false),
      child: ListView.separated(
        itemCount: _items.length,
        separatorBuilder: (_, __) => const Divider(height: 1, indent: 76),
        itemBuilder: (_, i) => _baris(context, _items[i]),
      ),
    );
  }

  Widget _baris(BuildContext context, Conversation c) {
    final last = c.lastMessage;
    final unread = c.unreadCount;
    final subtitleStyle = TextStyle(
      color: unread > 0 ? Colors.black87 : Colors.grey.shade600,
      fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.normal,
    );

    return ListTile(
      leading: AvatarBulat(nama: c.title, photoUrl: c.peer?.photoUrl, radius: 26),
      title: Text(
        c.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Row(
        children: [
          if (c.lastMessageStatus != null) ...[
            IkonCentang(status: c.lastMessageStatus, size: 15),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Text(
              last?.body ?? 'Belum ada pesan',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: subtitleStyle,
            ),
          ),
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (last != null)
            Text(
              formatWaktuDaftar(last.createdAt),
              style: TextStyle(
                fontSize: 12,
                color: unread > 0
                    ? Theme.of(context).colorScheme.primary
                    : Colors.grey.shade600,
                fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          const SizedBox(height: 4),
          BadgeUnread(count: unread),
        ],
      ),
      onTap: () => _bukaRuang(c),
    );
  }
}