import 'package:dio/dio.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/meeting_link.dart';
import '../../core/widgets/secondary_button.dart';
import '../../services/announcement_service.dart';
import 'announcement_viewer.dart';

final _httpsLink = RegExp(r'https://[^\s<>"]+');

/// Isi pengumuman sebagai teks polos; hanya tautan https:// yang bisa diketuk (tanpa HTML/markdown).
TextSpan linkifiedBody(String text, TextStyle style, TextStyle linkStyle) {
  final spans = <InlineSpan>[];
  var last = 0;
  for (final match in _httpsLink.allMatches(text)) {
    if (match.start > last) spans.add(TextSpan(text: text.substring(last, match.start)));
    final url = match.group(0)!;
    spans.add(TextSpan(text: url, style: linkStyle, recognizer: TapGestureRecognizer()..onTap = () => openMeetingUrl(url)));
    last = match.end;
  }
  if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  return TextSpan(style: style, children: spans);
}

class AnnouncementDetailScreen extends StatefulWidget {
  final Map<String, dynamic> announcement;
  final AnnouncementService? service;
  final AnnouncementViewer? viewer;
  const AnnouncementDetailScreen({super.key, required this.announcement, this.service, this.viewer});
  @override
  State<AnnouncementDetailScreen> createState() => _AnnouncementDetailScreenState();
}

class _AnnouncementDetailScreenState extends State<AnnouncementDetailScreen> {
  late final service = widget.service ?? AnnouncementService();
  late final viewer = widget.viewer ?? AnnouncementViewer.of(context);
  late Map<String, dynamic> item = widget.announcement;

  Future<void> _edit() async {
    final updated = await context.push<Map<String, dynamic>>('/announcements/new', extra: {'initial': item});
    if (updated != null && mounted) setState(() => item = updated);
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(
      context, title: 'Hapus pengumuman', content: 'Pengumuman ini hilang untuk semua penerima.', actionLabel: 'Hapus', destructive: true,
    );
    if (!confirmed) return;
    try {
      await service.delete(item['id'].toString());
      if (mounted) Navigator.of(context).maybePop(true);
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final created = DateTime.tryParse(item['createdAt']?.toString() ?? '')?.toLocal();
    final expires = DateTime.tryParse(item['expiresAt']?.toString() ?? '')?.toLocal();
    return Scaffold(
      appBar: AppBar(title: const Text('Pengumuman'), actions: [
        if (viewer.canEdit(item)) IconButton(tooltip: 'Ubah', icon: const Icon(Icons.edit_outlined), onPressed: _edit),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
        children: [
          if (item['pinned'] == true)
            const Row(children: [Icon(Icons.push_pin_rounded, size: 16, color: AppColors.amber), SizedBox(width: 4), Text('Disematkan')]),
          const SizedBox(height: AppSpacing.s4),
          Text(item['title']?.toString() ?? '-', style: AppText.title),
          const SizedBox(height: AppSpacing.s8),
          Text('${item['targetLabel'] ?? ''} · ${item['authorName'] ?? ''} · ${formatDateTime(created)}', style: AppText.caption),
          if (expires != null) Text('Berlaku sampai ${formatDate(expires)}', style: AppText.caption),
          const SizedBox(height: AppSpacing.section),
          Text.rich(
            linkifiedBody(
              item['body']?.toString() ?? '',
              AppText.body,
              AppText.body.copyWith(color: AppColors.navy, decoration: TextDecoration.underline),
            ),
            key: const Key('announcementBody'),
          ),
          if (viewer.canDelete(item)) ...[
            const SizedBox(height: AppSpacing.section),
            SecondaryButton(label: 'Hapus', icon: Icons.delete_outline_rounded, destructive: true, onPressed: _delete),
          ],
        ],
      ),
    );
  }
}
