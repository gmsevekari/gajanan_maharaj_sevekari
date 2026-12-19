import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/utils/content_link.dart';
import 'package:gajanan_maharaj_sevekari/utils/locale_extensions.dart';
import 'package:share_plus/share_plus.dart';

/// Shares a text as it is shown on screen, with a link that opens it in the app.
class ContentShareButton extends StatelessWidget {
  /// The loaded content file; null while it is still loading.
  final Map<String, dynamic>? content;
  final String assetPath;

  const ContentShareButton({
    super.key,
    required this.content,
    required this.assetPath,
  });

  void _share(BuildContext context) {
    final data = content;
    if (data == null) return;

    final locale = Localizations.localeOf(context);
    // iPad anchors the share sheet to the button.
    final box = context.findRenderObject()! as RenderBox;

    unawaited(
      SharePlus.instance.share(
        ShareParams(
          text: contentShareText(
            title: locale.localizedContent(
              data['title_en'] ?? '',
              data['title_mr'] ?? '',
            ),
            body: locale.localizedContent(
              data['content_en'] ?? '',
              data['content_mr'] ?? '',
            ),
            link: contentLinkFor(assetPath),
          ),
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FloatingActionButton(
      heroTag: 'share',
      mini: true,
      backgroundColor: theme.appColors.primarySwatch.withValues(alpha: 0.7),
      foregroundColor: theme.colorScheme.onPrimary,
      tooltip: AppLocalizations.of(context)!.share,
      onPressed: () => _share(context),
      child: const Icon(Icons.share, size: 20),
    );
  }
}
