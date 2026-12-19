import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_share_button.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:gajanan_maharaj_sevekari/shared/cross_platform_youtube_player.dart';
import 'package:gajanan_maharaj_sevekari/providers/playlist_provider.dart';
import 'package:gajanan_maharaj_sevekari/widgets/add_to_playlist_modal.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/shared/typo_report_dialog.dart';
import 'package:gajanan_maharaj_sevekari/utils/unique_id_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/locale_extensions.dart';

enum _MenuAction { favorite, home, settings }

enum ContentType { granth, aarti, bhajan, stotra, namavali, song, story }

extension ContentTypeExtension on ContentType {
  static ContentType fromString(String contentType) {
    switch (contentType) {
      case 'granth':
        return ContentType.granth;
      case 'stotra':
        return ContentType.stotra;
      case 'bhajan':
        return ContentType.bhajan;
      case 'aarti':
        return ContentType.aarti;
      case 'namavali':
        return ContentType.namavali;
      case 'song':
        return ContentType.song;
      case 'story':
        return ContentType.story;
      default:
        return ContentType.granth;
    }
  }
}

class ContentDetailScreen extends StatefulWidget {
  final DeityConfig deity;
  final ContentType contentType;
  final List<Map<String, String>> contentList;
  final int currentIndex;
  final String assetPath;
  final int initialTabIndex;
  final bool autoPlay;
  final String imagePath;

  const ContentDetailScreen({
    super.key,
    required this.deity,
    required this.contentType,
    required this.contentList,
    required this.currentIndex,
    required this.assetPath,
    required this.imagePath,
    this.initialTabIndex = 0,
    this.autoPlay = false,
  });

  @override
  State<ContentDetailScreen> createState() => _ContentDetailScreenState();
}

class _ContentDetailScreenState extends State<ContentDetailScreen>
    with SingleTickerProviderStateMixin {
  late Future<Map<String, dynamic>> _contentFuture;
  double _fontSize = 18.0;
  TabController? _tabController;
  int _currentIndex = 0;
  double _readTabProgress = 0.0;
  double _listenTabProgress = 0.0;
  String _selectedText = '';
  String _deviceId = '';

  @override
  void initState() {
    super.initState();
    _contentFuture = _loadContent();
    _initDeviceId();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex,
    );
    _currentIndex = widget.initialTabIndex;
    _tabController!.addListener(() {
      if (mounted && _tabController!.indexIsChanging) {
        setState(() {
          _currentIndex = _tabController!.index;
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _loadContent() async {
    final String response = await rootBundle.loadString(widget.assetPath);
    final data = await json.decode(response);
    return data;
  }

  void _changeFontSize(double delta) {
    setState(() {
      _fontSize = (_fontSize + delta).clamp(10.0, 40.0);
    });
  }

  Future<void> _initDeviceId() async {
    final id = await UniqueIdService.getUniqueId();
    setState(() {
      _deviceId = id;
    });
  }

  void _showReportDialog(String typo, String title, String path) {
    showDialog(
      context: context,
      builder: (context) => TypoReportDialog(
        initialTypoText: typo,
        contentPath: path,
        contentTitle: title,
        contentType: widget.contentType.name,
        deityId: widget.deity.id,
        deviceId: _deviceId,
      ),
    );
  }

  void _navigateToItem(int index, {bool isNext = true}) {
    final item = widget.contentList[index];
    final newAssetPath = item['assetPath']!;

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            ContentDetailScreen(
              deity: widget.deity,
              contentType: widget.contentType,
              contentList: widget.contentList,
              currentIndex: index,
              assetPath: newAssetPath,
              initialTabIndex: _currentIndex,
              autoPlay: false,
              imagePath: widget.contentList[index]['imagePath']!,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final begin = Offset(isNext ? 1.0 : -1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.ease;

          var tween = Tween(
            begin: begin,
            end: end,
          ).chain(CurveTween(curve: curve));

          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  Future<void> _launchYoutube(String videoId) async {
    final Uri url = Uri.parse('https://www.youtube.com/watch?v=$videoId');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      // Could not launch URL
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (widget.currentIndex > 0)
              IconButton(
                icon: const Icon(Icons.arrow_back_ios, size: 20),
                color: theme.colorScheme.onPrimary,
                onPressed: () =>
                    _navigateToItem(widget.currentIndex - 1, isNext: false),
              )
            else
              const SizedBox(width: 40),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: _contentFuture,
                builder: (context, snapshot) {
                  if (snapshot.hasData) {
                    final item = snapshot.data!;
                    final title = locale.localizedContent(
                      item['title_en'] ?? '',
                      item['title_mr'] ?? '',
                    );
                    return Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onPrimary,
                      ),
                    );
                  } else {
                    return const Text('');
                  }
                },
              ),
            ),
            if (widget.currentIndex < widget.contentList.length - 1)
              IconButton(
                icon: const Icon(Icons.arrow_forward_ios, size: 20),
                color: theme.colorScheme.onPrimary,
                onPressed: () =>
                    _navigateToItem(widget.currentIndex + 1, isNext: true),
              )
            else
              const SizedBox(width: 40),
          ],
        ),
        centerTitle: true,
        actions: [
          Consumer<PlaylistProvider>(
            builder: (context, playlistProvider, child) {
              final isFavorite = playlistProvider.isFavorite(widget.assetPath);
              return PopupMenuButton<_MenuAction>(
                icon: const Icon(Icons.more_vert),
                color: theme.cardTheme.color,
                shape: theme.cardTheme.shape,
                elevation: theme.cardTheme.elevation,
                onSelected: (action) async {
                  switch (action) {
                    case _MenuAction.favorite:
                      final playlists = playlistProvider.playlists;
                      if (playlists.length == 1) {
                        final defaultPl = playlists.first;
                        if (isFavorite) {
                          await playlistProvider.removeAarti(
                            defaultPl.id,
                            widget.assetPath,
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  localizations.removedFromPlaylist,
                                ),
                              ),
                            );
                          }
                        } else {
                          await playlistProvider.addAarti(
                            defaultPl.id,
                            widget.assetPath,
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(localizations.addedToPlaylist),
                              ),
                            );
                          }
                        }
                      } else {
                        showAddToPlaylistModal(context, widget.assetPath);
                      }
                      break;
                    case _MenuAction.home:
                      Navigator.pushNamedAndRemoveUntil(
                        context,
                        Routes.home,
                        (route) => false,
                      );
                      break;
                    case _MenuAction.settings:
                      Navigator.pushNamed(context, Routes.settings);
                      break;
                  }
                },
                itemBuilder: (context) {
                  return [
                    PopupMenuItem(
                      value: _MenuAction.favorite,
                      child: ListTile(
                        leading: Icon(
                          isFavorite ? Icons.favorite : Icons.favorite_border,
                          color: isFavorite ? theme.colorScheme.error : null,
                          size: 18,
                        ),
                        title: Text(
                          isFavorite
                              ? localizations.removedFromPlaylist
                              : localizations.addToPlaylist,
                          style: TextStyle(color: theme.colorScheme.onSurface),
                        ),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: _MenuAction.home,
                      child: ListTile(
                        leading: Icon(
                          Icons.home,
                          size: 18,
                          color: theme.colorScheme.onSurface,
                        ),
                        title: Text(
                          localizations.home,
                          style: TextStyle(color: theme.colorScheme.onSurface),
                        ),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: _MenuAction.settings,
                      child: ListTile(
                        leading: Icon(
                          Icons.settings,
                          size: 18,
                          color: theme.colorScheme.onSurface,
                        ),
                        title: Text(
                          localizations.settings,
                          style: TextStyle(color: theme.colorScheme.onSurface),
                        ),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                    ),
                  ];
                },
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          _buildReadingProgressIndicator(context),
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 8.0,
              horizontal: 16.0,
            ),
            child: _buildSegmentedControl(context, localizations),
          ),
          Expanded(
            child: GestureDetector(
              onHorizontalDragEnd: (details) {
                // Adjust sensitivity as needed
                int sensitivity = 8;
                if (details.primaryVelocity! > sensitivity) {
                  // Swipe Right (Go to previous item)
                  if (widget.currentIndex > 0) {
                    _navigateToItem(widget.currentIndex - 1, isNext: false);
                  }
                } else if (details.primaryVelocity! < -sensitivity) {
                  // Swipe Left (Go to next item)
                  if (widget.currentIndex < widget.contentList.length - 1) {
                    _navigateToItem(widget.currentIndex + 1, isNext: true);
                  }
                }
              },
              child: TabBarView(
                controller: _tabController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildReadTab(locale),
                  _buildListenTab(context, locale, localizations),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _currentIndex == 0
          ? Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FutureBuilder<Map<String, dynamic>>(
                  future: _contentFuture,
                  builder: (context, snapshot) => ContentShareButton(
                    content: snapshot.data,
                    assetPath: widget.assetPath,
                  ),
                ),
                const SizedBox(height: 8),
                FutureBuilder<Map<String, dynamic>>(
                  future: _contentFuture,
                  builder: (context, snapshot) {
                    final title = snapshot.hasData
                        ? locale.localizedContent(
                            snapshot.data!['title_en'] ?? '',
                            snapshot.data!['title_mr'] ?? '',
                          )
                        : '';
                    return FloatingActionButton(
                      heroTag: 'report',
                      mini: true,
                      backgroundColor: theme.appColors.primarySwatch.withValues(
                        alpha: 0.7,
                      ),
                      foregroundColor: theme.colorScheme.onPrimary,
                      tooltip: localizations.reportTypoTitle,
                      onPressed: () {
                        if (_selectedText.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                localizations.selectTextToReportHint,
                              ),
                            ),
                          );
                        } else {
                          _showReportDialog(
                            _selectedText,
                            title,
                            widget.assetPath,
                          );
                        }
                      },
                      child: const Icon(Icons.flag_outlined, size: 20),
                    );
                  },
                ),
                const SizedBox(height: 16),
                FloatingActionButton(
                  heroTag: 'add',
                  mini: true,
                  backgroundColor: theme.appColors.primarySwatch.withValues(
                    alpha: 0.7,
                  ),
                  foregroundColor: theme.colorScheme.onPrimary,
                  onPressed: () => _changeFontSize(2.0),
                  child: const Icon(Icons.add, size: 20),
                ),
                const SizedBox(height: 8),
                FloatingActionButton(
                  heroTag: 'remove',
                  mini: true,
                  backgroundColor: theme.appColors.primarySwatch.withValues(
                    alpha: 0.7,
                  ),
                  foregroundColor: theme.colorScheme.onPrimary,
                  onPressed: () => _changeFontSize(-2.0),
                  child: const Icon(Icons.remove, size: 20),
                ),
              ],
            )
          : null,
    );
  }

  Widget _buildReadingProgressIndicator(BuildContext context) {
    final theme = Theme.of(context);
    final double progress = _currentIndex == 0
        ? _readTabProgress
        : _listenTabProgress;

    return Container(
      height: 3.0,
      width: double.infinity,
      color: theme.colorScheme.primary.withValues(alpha: 0.05),
      alignment: Alignment.centerLeft,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        width: MediaQuery.of(context).size.width * progress.clamp(0.0, 1.0),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary,
          gradient: LinearGradient(
            colors: [
              theme.colorScheme.primary.withValues(alpha: 0.8),
              theme.colorScheme.primary,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedControl(
    BuildContext context,
    AppLocalizations localizations,
  ) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(25.0),
        border: Border.all(color: theme.colorScheme.outline, width: 1.5),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildSegment(context, localizations.read, 0),
          _buildSegment(context, localizations.listen, 1),
        ],
      ),
    );
  }

  Widget _buildSegment(BuildContext context, String text, int index) {
    final isSelected = _currentIndex == index;
    final theme = Theme.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: () {
          _tabController?.animateTo(index);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(25.0),
          ),
          padding: const EdgeInsets.symmetric(vertical: 12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (index == 0) // Read tab
                Icon(
                  Icons.queue_music,
                  color: isSelected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurfaceVariant,
                  size: 20,
                ),
              if (index == 0) const SizedBox(width: 8),
              if (index == 1) // Listen tab
                Icon(
                  Icons.play_arrow,
                  color: isSelected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurfaceVariant,
                  size: 20,
                ),
              if (index == 1) const SizedBox(width: 8),
              Text(
                text,
                style: TextStyle(
                  color: isSelected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurface,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReadTab(Locale locale) {
    final fontProvider = Provider.of<FontProvider>(context);

    return FutureBuilder<Map<String, dynamic>>(
      future: _contentFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        } else if (snapshot.hasData) {
          final data = snapshot.data!;
          final text = locale.localizedContent(
            data['content_en'] ?? '',
            data['content_mr'] ?? '',
          );

          return NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollUpdateNotification) {
                setState(() {
                  _readTabProgress =
                      notification.metrics.pixels /
                      notification.metrics.maxScrollExtent;
                });
              }
              return false;
            },
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
              child: FutureBuilder<Map<String, dynamic>>(
                future: _contentFuture,
                builder: (context, titleSnapshot) {
                  final title = titleSnapshot.hasData
                      ? locale.localizedContent(
                          titleSnapshot.data!['title_en'] ?? '',
                          titleSnapshot.data!['title_mr'] ?? '',
                        )
                      : '';
                  return SelectableText(
                    text,
                    textAlign: TextAlign.center,
                    style: fontProvider.marathiTextStyle.copyWith(
                      fontSize: _fontSize,
                      height: 1.6,
                    ),
                    onSelectionChanged: (selection, cause) {
                      if (selection.start >= 0 &&
                          selection.end <= text.length &&
                          selection.start < selection.end) {
                        _selectedText = text.substring(
                          selection.start,
                          selection.end,
                        );
                      } else {
                        _selectedText = '';
                      }
                    },
                    contextMenuBuilder: (context, editableTextState) {
                      final localizations = AppLocalizations.of(context)!;
                      final List<ContextMenuButtonItem> buttonItems =
                          editableTextState.contextMenuButtonItems;
                      buttonItems.insert(
                        0,
                        ContextMenuButtonItem(
                          label: localizations.reportTypoTitle,
                          onPressed: () {
                            _showReportDialog(
                              _selectedText,
                              title,
                              widget.assetPath,
                            );
                            editableTextState.hideToolbar();
                          },
                        ),
                      );
                      return AdaptiveTextSelectionToolbar.buttonItems(
                        anchors: editableTextState.contextMenuAnchors,
                        buttonItems: buttonItems,
                      );
                    },
                  );
                },
              ),
            ),
          );
        } else {
          return const Center(child: Text('No data'));
        }
      },
    );
  }

  Widget _buildListenTab(
    BuildContext context,
    Locale locale,
    AppLocalizations localizations,
  ) {
    final theme = Theme.of(context);

    return FutureBuilder<Map<String, dynamic>>(
      future: _contentFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        } else if (snapshot.hasData) {
          final data = snapshot.data!;
          final videoId = data['youtube_video_id'];
          final title = locale.localizedContent(
            data['title_en'] ?? '',
            data['title_mr'] ?? '',
          );

          return NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollUpdateNotification) {
                setState(() {
                  _listenTabProgress =
                      notification.metrics.pixels /
                      notification.metrics.maxScrollExtent;
                });
              }
              return false;
            },
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (widget.imagePath.isEmpty ||
                      widget.imagePath.endsWith('/') ||
                      widget.imagePath.endsWith('.json'))
                    Card(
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
                                  widget.deity.imagePath,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Icon(Icons.image, size: 80);
                                  },
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                child: Text(
                                  title,
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(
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
                    )
                  else
                    Card(
                      elevation: theme.cardTheme.elevation,
                      shape: theme.cardTheme.shape,
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        widget.imagePath,
                        fit: BoxFit
                            .cover, // Ensures the image covers the card area
                        width: double.infinity,
                        errorBuilder: (context, error, stackTrace) {
                          return Image.asset(
                            widget.deity.imagePath,
                            fit: BoxFit.cover,
                            width: double.infinity,
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  if (videoId != null && videoId.isNotEmpty) ...[
                    Card(
                      elevation: 4.0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: CrossPlatformYoutubePlayer(
                        videoId: videoId,
                        autoPlay: widget.autoPlay,
                        onLaunchYoutube: () => _launchYoutube(videoId),
                        onEnded: () {
                          if (widget.currentIndex <
                              widget.contentList.length - 1) {
                            _navigateToItem(
                              widget.currentIndex + 1,
                              isNext: true,
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.center,
                      child: TextButton.icon(
                        icon: const Icon(Icons.open_in_new, size: 16),
                        label: const Text('Open in YouTube'),
                        onPressed: () => _launchYoutube(videoId),
                      ),
                    ),
                  ] else
                    Card(
                      elevation: 4.0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                      child: SizedBox(
                        height: 200,
                        child: Center(
                          child: Text(localizations.videoUnavailable),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  if (widget.imagePath.isNotEmpty &&
                      !widget.imagePath.endsWith('/') &&
                      !widget.imagePath.endsWith('.json')) ...[
                    Text(
                      title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.secondary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  _buildDecorativeDivider(context),
                  const SizedBox(height: 24),
                  if (videoId != null && videoId.isNotEmpty)
                    Center(
                      child: Column(
                        children: [
                          Container(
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
                            child: IconButton(
                              icon: Icon(
                                Icons.share,
                                color: theme.colorScheme.primary,
                              ),
                              onPressed: () {
                                SharePlus.instance.share(
                                  ShareParams(
                                    text: localizations.contentShareMessage(
                                      'https://www.youtube.com/watch?v=$videoId',
                                    ),
                                  ),
                                );
                              },
                              iconSize: 32.0,
                              padding: const EdgeInsets.all(16.0),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            localizations.share,
                            style: TextStyle(color: theme.colorScheme.primary),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 12.0,
                    ),
                    decoration: BoxDecoration(
                      color: theme.appColors.primarySwatch.withValues(
                        alpha: 0.1,
                      ),
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.wifi, color: theme.colorScheme.secondary),
                        const SizedBox(width: 8),
                        Text(
                          localizations.internetRequired,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        } else {
          return Center(child: Text(localizations.noDataAvailable));
        }
      },
    );
  }

  Widget _buildDecorativeDivider(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          height: 1,
          width: 50,
          color: theme.appColors.primarySwatch[200],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Icon(
            Icons.music_note,
            color: theme.appColors.primarySwatch[400],
          ),
        ),
        Container(
          height: 1,
          width: 50,
          color: theme.appColors.primarySwatch[200],
        ),
      ],
    );
  }
}
