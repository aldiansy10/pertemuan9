import 'package:flutter/material.dart';
import 'package:pertemuan8/api/api_service.dart';

class NotificationDetailScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  const NotificationDetailScreen({super.key, required this.data});

  @override
  State<NotificationDetailScreen> createState() =>
      _NotificationDetailScreenState();
}

class _NotificationDetailScreenState extends State<NotificationDetailScreen> {
  bool _markedRead = false;

  @override
  void initState() {
    super.initState();
    _markReadIfNeeded();
  }

  Future<void> _markReadIfNeeded() async {
    final rawId = widget.data['notification_id'];
    final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
    if (id == null) return;

    try {
      await ApiService.markAsRead(id);
      _markedRead = true;
    } on ApiException catch (e) {
      debugPrint('[API] Gagal menandai sudah dibaca: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.data['title']?.toString() ?? 'Detail Notifikasi';
    final body = widget.data['body']?.toString() ?? '-';
    final imageUrl = widget.data['image_url']?.toString();
    final extraEntries = widget.data.entries
        .where(
          (e) =>
              !const {'title', 'body', 'image_url', 'notification_id'}
                  .contains(e.key),
        )
        .toList();

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        // Menggunakan result melalui Navigator.maybePop bila diperlukan
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detail Notifikasi'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, _markedRead),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(
              body,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (imageUrl != null && imageUrl.isNotEmpty) ...[
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  imageUrl,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ],
            if (extraEntries.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text(
                'Data Tambahan',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...extraEntries.map(
                (e) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.key),
                  trailing: Text(e.value.toString()),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}