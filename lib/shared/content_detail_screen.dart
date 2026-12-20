import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_menu.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_listen_tab.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_share_button.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:provider/provider.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/shared/typo_report_dialog.dart';
import 'package:gajanan_maharaj_sevekari/utils/unique_id_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/locale_extensions.dart';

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
        actions: [ContentDetailMenu(assetPath: widget.assetPath)],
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
                  _buildListenTab(locale, localizations),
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

  Widget _buildListenTab(Locale locale, AppLocalizations localizations) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _contentFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        } else if (snapshot.hasData) {
          final data = snapshot.data!;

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
            child: ContentListenTab(
              title: locale.localizedContent(
                data['title_en'] ?? '',
                data['title_mr'] ?? '',
              ),
              videoId: data['youtube_video_id'],
              imagePath: widget.imagePath,
              deityImagePath: widget.deity.imagePath,
              autoPlay: widget.autoPlay,
              onVideoEnded: () {
                if (widget.currentIndex < widget.contentList.length - 1) {
                  _navigateToItem(widget.currentIndex + 1, isNext: true);
                }
              },
            ),
          );
        } else {
          return Center(child: Text(localizations.noDataAvailable));
        }
      },
    );
  }
}
