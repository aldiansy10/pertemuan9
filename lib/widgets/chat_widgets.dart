import 'package:flutter/material.dart';
import 'package:pertemuan8/models/chat.dart';
import 'package:pertemuan8/utils/chat_format.dart';

class AvatarBulat extends StatelessWidget {
  final String nama;
  final String? photoUrl;
  final double radius;

  const AvatarBulat({
    super.key,
    required this.nama,
    this.photoUrl,
    this.radius = 24,
  });

  String get _inisial {
    final parts = nama.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Color _warnaLatar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = [
      scheme.primary,
      scheme.secondary,
      scheme.tertiary,
      const Color(0xFF0F766E),
      const Color(0xFFB45309),
      const Color(0xFF4338CA),
    ];
    final hash = nama.runes.fold<int>(0, (acc, r) => acc + r);
    return palette[hash.abs() % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final bg = _warnaLatar(context);
    final url = photoUrl?.trim();

    return CircleAvatar(
      radius: radius,
      backgroundColor: bg,
      foregroundImage: (url != null && url.isNotEmpty) ? NetworkImage(url) : null,
      child: Text(
        _inisial,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: radius * 0.72,
        ),
      ),
    );
  }
}

class BadgeUnread extends StatelessWidget {
  final int count;

  const BadgeUnread({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final label = count > 99 ? '99+' : count.toString();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class IkonCentang extends StatelessWidget {
  final MessageStatus? status;
  final double size;

  const IkonCentang({super.key, required this.status, this.size = 15});

  @override
  Widget build(BuildContext context) {
    if (status == null) return const SizedBox.shrink();

    switch (status!) {
      case MessageStatus.sending:
        return Icon(Icons.access_time, size: size, color: Colors.black54);
      case MessageStatus.failed:
        return Icon(Icons.error_outline, size: size, color: Colors.red.shade700);
      case MessageStatus.sent:
        return Icon(Icons.check, size: size, color: Colors.black54);
      case MessageStatus.delivered:
        return Icon(Icons.done_all, size: size, color: Colors.black54);
      case MessageStatus.read:
        return Icon(Icons.done_all, size: size, color: const Color(0xFF0284C7));
    }
  }
}

class PemisahTanggal extends StatelessWidget {
  final DateTime tanggal;

  const PemisahTanggal({super.key, required this.tanggal});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            formatLabelTanggal(tanggal),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.black87,
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      ),
    );
  }
}

class GelembungPesan extends StatelessWidget {
  final ChatMessage message;
  final MessageStatus? status;
  final bool showSenderName;
  final VoidCallback? onRetry;

  const GelembungPesan({
    super.key,
    required this.message,
    this.status,
    this.showSenderName = false,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final isMine = message.isMine;
    final bubbleColor = isMine
        ? const Color(0xFFD9FDD3)
        : Theme.of(context).colorScheme.surfaceContainerHighest;

    final radius = BorderRadius.only(
      topLeft: const Radius.circular(14),
      topRight: const Radius.circular(14),
      bottomLeft: Radius.circular(isMine ? 14 : 4),
      bottomRight: Radius.circular(isMine ? 4 : 14),
    );

    final content = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.76,
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      decoration: BoxDecoration(
        color: bubbleColor,
        borderRadius: radius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isMine && showSenderName && (message.senderName?.isNotEmpty ?? false))
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                message.senderName!,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
            ),
          Text(
            message.body,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.black87,
                ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                formatJam(message.createdAt),
                style: const TextStyle(fontSize: 11, color: Colors.black54),
              ),
              if (isMine) ...[
                const SizedBox(width: 4),
                IkonCentang(status: status ?? message.localStatus),
              ],
            ],
          ),
        ],
      ),
    );

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        child: (isMine && (status == MessageStatus.failed || message.localStatus == MessageStatus.failed) && onRetry != null)
            ? InkWell(
                borderRadius: radius,
                onTap: onRetry,
                child: content,
              )
            : content,
      ),
    );
  }
}