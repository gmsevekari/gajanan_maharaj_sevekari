import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/shared/cross_platform_youtube_player.dart';
import 'package:gajanan_maharaj_sevekari/utils/share_origin.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// The picture and video of a text, with a way to share the video.
class ContentListenTab extends StatelessWidget {
  final String title;
  final String? videoId;
  final String imagePath;

  /// Shown when the text has no picture of its own.
  final String deityImagePath;
  final bool autoPlay;
  final VoidCallback onVideoEnded;

  const ContentListenTab({
    super.key,
    required this.title,
    required this.videoId,
    required this.imagePath,
    required this.deityImagePath,
    required this.autoPlay,
    required this.onVideoEnded,
  });

  bool get _hasPicture =>
      imagePath.isNotEmpty &&
      !imagePath.endsWith('/') &&
      !imagePath.endsWith('.json');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final id = videoId == null || videoId!.isEmpty ? null : videoId;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _hasPicture ? _picture(theme) : _titleCard(theme),
          const SizedBox(height: 16),
          if (id != null) ..._player(id) else _noVideo(context),
          const SizedBox(height: 16),
          if (_hasPicture) ...[
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.secondary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
          ],
          const _MusicDivider(),
          const SizedBox(height: 24),
          if (id != null) _ShareVideoButton(videoId: id),
          const SizedBox(height: 32),
          const _InternetNotice(),
        ],
      ),
    );
  }

  Widget _picture(ThemeData theme) => Card(
    elevation: theme.cardTheme.elevation,
    shape: theme.cardTheme.shape,
    clipBehavior: Clip.antiAlias,
    child: Image.asset(
      imagePath,
      fit: BoxFit.cover, // Ensures the image covers the card area
      width: double.infinity,
      errorBuilder: (context, error, stackTrace) => Image.asset(
        deityImagePath,
        fit: BoxFit.cover,
        width: double.infinity,
      ),
    ),
  );

  Widget _titleCard(ThemeData theme) => Card(
    elevation: theme.cardTheme.elevation,
    shape: theme.cardTheme.shape,
    color: theme.cardTheme.color,
    child: AspectRatio(
      aspectRatio: 16 / 9,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Row(
          children: [
            SizedBox(
              width: 180,
              height: 180,
              child: Image.asset(
                deityImagePath,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.image, size: 80),
              ),
            ),
            const SizedBox(width: 24),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  List<Widget> _player(String id) => [
    Card(
      elevation: 4.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
      clipBehavior: Clip.antiAlias,
      child: CrossPlatformYoutubePlayer(
        videoId: id,
        autoPlay: autoPlay,
        onLaunchYoutube: () => _launchYoutube(id),
        onEnded: onVideoEnded,
      ),
    ),
    const SizedBox(height: 8),
    Align(
      alignment: Alignment.center,
      child: TextButton.icon(
        icon: const Icon(Icons.open_in_new, size: 16),
        label: const Text('Open in YouTube'),
        onPressed: () => _launchYoutube(id),
      ),
    ),
  ];

  Widget _noVideo(BuildContext context) => Card(
    elevation: 4.0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
    child: SizedBox(
      height: 200,
      child: Center(
        child: Text(AppLocalizations.of(context)!.videoUnavailable),
      ),
    ),
  );

  Future<void> _launchYoutube(String id) async {
    final url = Uri.parse('https://www.youtube.com/watch?v=$id');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      debugPrint('Could not open YouTube');
    }
  }
}

class _ShareVideoButton extends StatelessWidget {
  final String videoId;

  const _ShareVideoButton({required this.videoId});

  void _share(BuildContext context) {
    final text = AppLocalizations.of(
      context,
    )!.contentShareMessage('https://www.youtube.com/watch?v=$videoId');
    unawaited(
      SharePlus.instance.share(
        ShareParams(text: text, sharePositionOrigin: shareOriginOf(context)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(12.0),
              boxShadow: [
                BoxShadow(
                  color: theme.appColors.surfaceSubtle,
                  spreadRadius: 1,
                  blurRadius: 5,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Builder(
              builder: (buttonContext) => IconButton(
                icon: Icon(Icons.share, color: theme.colorScheme.primary),
                onPressed: () => _share(buttonContext),
                iconSize: 32.0,
                padding: const EdgeInsets.all(16.0),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context)!.share,
            style: TextStyle(color: theme.colorScheme.primary),
          ),
        ],
      ),
    );
  }
}

class _MusicDivider extends StatelessWidget {
  const _MusicDivider();

  @override
  Widget build(BuildContext context) {
    final swatch = Theme.of(context).appColors.primarySwatch;
    final line = Container(height: 1, width: 50, color: swatch[200]);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Icon(Icons.music_note, color: swatch[400]),
        ),
        line,
      ],
    );
  }
}

class _InternetNotice extends StatelessWidget {
  const _InternetNotice();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: BoxDecoration(
        color: theme.appColors.primarySwatch.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12.0),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.wifi, color: theme.colorScheme.secondary),
          const SizedBox(width: 8),
          Text(
            AppLocalizations.of(context)!.internetRequired,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.secondary,
            ),
          ),
        ],
      ),
    );
  }
}
