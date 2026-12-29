import 'dart:async';
import 'package:flutter/material.dart';
import 'package:pertemuan8/api/api_service.dart';
import 'package:pertemuan8/models/chat.dart';
import 'package:pertemuan8/widgets/chat_widgets.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final _searchCtrl = TextEditingController();
  List<ChatUser> _users = [];
  bool _loading = true;
  String? _error;
  int? _openingId;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _cari('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _cari(q.trim()));
  }

  Future<void> _cari(String q) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ApiService.getContacts(search: q);
      if (!mounted) return;
      setState(() {
        _users = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _pilih(ChatUser u) async {
    if (_openingId != null) return;
    setState(() => _openingId = u.id);
    try {
      final conv = await ApiService.openPrivateChat(u.id);
      if (!mounted) return;
      Navigator.pop(context, conv);
    } catch (e) {
      if (!mounted) return;
      setState(() => _openingId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuka chat: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pilih kontak'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Cari nama, NIM, atau email...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          _cari('');
                        },
                      ),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    if (_users.isEmpty) return const Center(child: Text('Tidak ada kontak'));

    return ListView.separated(
      itemCount: _users.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (_, i) {
        final u = _users[i];
        final info = [
          if (u.nim != null && u.nim!.isNotEmpty) u.nim!,
          if (u.prodi != null && u.prodi!.isNotEmpty) u.prodi!,
          if ((u.nim == null || u.nim!.isEmpty) &&
              (u.prodi == null || u.prodi!.isEmpty))
            u.email,
        ].join(' · ');

        return ListTile(
          leading: AvatarBulat(nama: u.displayName, photoUrl: u.photoUrl),
          title: Text(u.displayName),
          subtitle: Text(info, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: _openingId == u.id
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
          onTap: () => _pilih(u),
        );
      },
    );
  }
}