import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import 'secondary_button.dart';

/// Buka link pertemuan daring (Meet/Zoom/Discord) di aplikasi atau browser luar.
Future<bool> openMeetingUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return false;
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Tombol "Buka link pertemuan" + host link sebagai keterangan; pesan bila gagal dibuka.
class MeetingLinkButton extends StatelessWidget {
  final String url;
  const MeetingLinkButton({super.key, required this.url});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    SecondaryButton(
      label: 'Buka link pertemuan',
      icon: Icons.videocam_outlined,
      onPressed: () async {
        final opened = await openMeetingUrl(url);
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link pertemuan tidak dapat dibuka.')));
        }
      },
    ),
    const SizedBox(height: AppSpacing.s4),
    Text(Uri.tryParse(url)?.host ?? url, style: AppText.caption, overflow: TextOverflow.ellipsis),
  ]);
}
