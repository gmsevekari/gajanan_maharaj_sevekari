import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/utils/content_link.dart';
import 'package:gajanan_maharaj_sevekari/utils/locale_extensions.dart';
import 'package:gajanan_maharaj_sevekari/utils/share_origin.dart';
import 'package:share_plus/share_plus.dart';

/// Shares a text as it is shown on screen, with a link that opens it in the app.
class ContentShareButton extends StatelessWidget {
  /// The loaded content file; null while it is still loading.
  final Map<String, dynamic>? content;
  final String assetPath;

  /// Replaces the platform share sheet in tests.
  final SharePlus? sharing;

  const ContentShareButton({
    super.key,
    required this.content,
    required this.assetPath,
    this.sharing,
  });

  /// The message to share; empty when there is no title or text to send.
  String _message(Locale locale) {
    final data = content;
    if (data == null) return '';

    final title = locale.localizedContent(
      data['title_en'] ?? '',
      data['title_mr'] ?? '',
    );
    final body = locale.localizedContent(
      data['content_en'] ?? '',
      data['content_mr'] ?? '',
    );
    if (title.trim().isEmpty && body.trim().isEmpty) return '';
    return contentShareText(
      title: title,
      body: body,
      link: contentLinkFor(assetPath),
    );
  }

  Future<void> _share(BuildContext context, String text) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = AppLocalizations.of(context)!.textCopiedToClipboard;
    try {
      await (sharing ?? SharePlus.instance).share(
        ShareParams(
          text: text,
          sharePositionOrigin: shareOriginOf(context),
          // A whole text is far too long for an email link.
          mailToFallbackEnabled: false,
        ),
      );
    } on Exception catch (e) {
      // Some browsers cannot share at all.
      debugPrint('Could not share the text: $e');
      await Clipboard.setData(ClipboardData(text: text));
      messenger.showSnackBar(SnackBar(content: Text(copied)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = _message(Localizations.localeOf(context));
    if (text.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return FloatingActionButton(
      heroTag: 'share',
      mini: true,
      backgroundColor: theme.appColors.primarySwatch.withValues(alpha: 0.7),
      foregroundColor: theme.colorScheme.onPrimary,
      tooltip: AppLocalizations.of(context)!.share,
      onPressed: () => unawaited(_share(context, text)),
      child: const Icon(Icons.share, size: 20),
    );
  }
}
