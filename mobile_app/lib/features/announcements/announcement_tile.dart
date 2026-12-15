import 'package:flutter/material.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';

/// Satu baris pengumuman: pin bila disematkan, judul, sasaran · pembuat · tanggal.
class AnnouncementTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final VoidCallback? onTap;
  const AnnouncementTile({super.key, required this.item, this.onTap});

  @override
  Widget build(BuildContext context) {
    final created = DateTime.tryParse(item['createdAt']?.toString() ?? '')?.toLocal();
    return ListRow(
      onTap: onTap,
      crossAxisAlignment: CrossAxisAlignment.start,
      leading: Icon(
        item['pinned'] == true ? Icons.push_pin_rounded : Icons.campaign_outlined,
        color: item['pinned'] == true ? AppColors.amber : AppColors.inkMuted,
      ),
      title: Text(item['title']?.toString() ?? '-', maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${item['targetLabel'] ?? ''} · ${item['authorName'] ?? ''} · ${formatDate(created)}',
        style: AppText.caption,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
