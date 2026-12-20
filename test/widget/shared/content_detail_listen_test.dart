/// The Listen tab and the overflow menu of the content screen.
library;

// The platform interfaces come with plugins the app depends on.
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/playlist_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../helpers/fake_webview_platform.dart';

const _withVideo = 'resources/texts/test/listen/one.json';
const _noVideo = 'resources/texts/test/listen/two.json';
const _watchUrl = 'https://www.youtube.com/watch?v=dQw4w9WgXcQ';
const _share = MethodChannel('dev.fluttercommunity.plus/share');
const _cover = 'resources/images/logo/App_Logo.png';

class _FakeLauncher extends UrlLauncherPlatform {
  final opened = <String>[];

  @override
  Null get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}

final _deity = DeityConfig.fromJson(const <String, dynamic>{
  'id': 'd',
  'name_en': 'D',
  'name_mr': 'D',
  'imagePath': _cover,
  'nityopasana': <String, dynamic>{},
});

void main() {
  late PlaylistProvider playlists;
  late _FakeLauncher launcher;
  late List<Map<Object?, Object?>> shared;

  setUpAll(() => WebViewPlatform.instance = FakeWebViewPlatform());

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    playlists = PlaylistProvider();
    await playlists.init();
    launcher = _FakeLauncher();
    UrlLauncherPlatform.instance = launcher;
    shared = [];
  });

  void mock(WidgetTester tester) {
    final files = {
      _withVideo: {'title_en': 'One', 'youtube_video_id': 'dQw4w9WgXcQ'},
      _noVideo: {'title_en': 'Two', 'youtube_video_id': ''},
    };
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final key = utf8.decode(message!.buffer.asUint8List());
      if (files[key] case final data?) {
        return ByteData.sublistView(utf8.encode(jsonEncode(data)));
      }
      // Everything else, pictures and the manifest, comes from the build.
      final file = File('build/unit_test_assets/${Uri.decodeFull(key)}');
      return file.existsSync()
          ? ByteData.sublistView(file.readAsBytesSync())
          : null;
    });
    messenger.setMockMethodCallHandler(_share, (call) async {
      shared.add(call.arguments as Map<Object?, Object?>);
      return 'success';
    });
    addTearDown(() {
      files.keys.forEach(rootBundle.evict);
      messenger.setMockMessageHandler('flutter/assets', null);
      messenger.setMockMethodCallHandler(_share, null);
    });
  }

  Future<void> open(
    WidgetTester tester, {
    String asset = _withVideo,
    String imagePath = _cover,
    int tab = 1,
  }) async {
    mock(tester);
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final items = [
      for (final path in [_withVideo, _noVideo])
        {'assetPath': path, 'imagePath': imagePath},
    ];
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<PlaylistProvider>.value(value: playlists),
          ChangeNotifierProvider(create: (_) => FontProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => FestivalProvider()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routes: {
            Routes.home: (_) => const Scaffold(body: Text('home page')),
            Routes.settings: (_) => const Scaffold(body: Text('settings page')),
          },
          home: ContentDetailScreen(
            deity: _deity,
            contentType: ContentType.stotra,
            contentList: items,
            currentIndex: asset == _withVideo ? 0 : 1,
            assetPath: asset,
            imagePath: imagePath,
            initialTabIndex: tab,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Drops the screen and lets the player's ready-timeouts run out.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 31));
  }

  group('Listen tab', () {
    testWidgets('plays the video and opens it in YouTube', (tester) async {
      await open(tester);

      expect(find.byType(YoutubePlayer), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Open in YouTube'));
      await tester.tap(find.byTooltip('Open in YouTube'));
      await tester.pump();

      expect(launcher.opened, [_watchUrl, _watchUrl]);
      await close(tester);
    });

    testWidgets('shares the video, anchored for iPad', (tester) async {
      await open(tester);

      await tester.tap(find.widgetWithIcon(IconButton, Icons.share));
      await tester.pump();

      expect(shared.single['text'], contains(_watchUrl));
      expect(shared.single['originWidth'], greaterThan(0));
      await close(tester);
    });

    testWidgets('moves to the next text when the video ends', (tester) async {
      await open(tester);

      tester
          .widget<YoutubePlayer>(find.byType(YoutubePlayer))
          .controller
          .update(playerState: PlayerState.ended);
      await tester.pump();
      await tester.pumpAndSettle();

      final screen = tester.widget<ContentDetailScreen>(
        find.byType(ContentDetailScreen),
      );
      expect(screen.assetPath, _noVideo);
      expect(screen.initialTabIndex, 1);
      await close(tester);
    });

    testWidgets('says so when there is no video', (tester) async {
      await open(tester, asset: _noVideo);

      expect(find.byType(YoutubePlayer), findsNothing);
      expect(find.text('Video unavailable'), findsOneWidget);
      expect(find.widgetWithIcon(IconButton, Icons.share), findsNothing);
      await close(tester);
    });

    testWidgets('shows a title card when there is no picture', (tester) async {
      await open(tester, asset: _noVideo, imagePath: '');

      expect(find.text('Two'), findsNWidgets(2)); // app bar and card
      await close(tester);
    });
  });

  group('overflow menu', () {
    Future<void> choose(WidgetTester tester, IconData icon) async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(icon));
      await tester.pumpAndSettle();
    }

    testWidgets('adds to and removes from favourites', (tester) async {
      // With one list there is nothing to ask.
      for (final list in [...playlists.playlists]) {
        if (!list.isDefault) await playlists.deletePlaylist(list.id);
      }
      await open(tester, tab: 0);

      await choose(tester, Icons.favorite_border);
      expect(playlists.isFavorite(_withVideo), isTrue);

      await choose(tester, Icons.favorite);
      expect(playlists.isFavorite(_withVideo), isFalse);
      await close(tester);
    });

    testWidgets('asks which list when there are several', (tester) async {
      await playlists.createPlaylist('Morning');
      await open(tester, tab: 0);

      await choose(tester, Icons.favorite_border);
      while (tester.takeException() != null) {} // the sheet's ink warning

      expect(find.byType(BottomSheet), findsOneWidget);
      await close(tester);
    });

    for (final (icon, page) in [
      (Icons.home, 'home page'),
      (Icons.settings, 'settings page'),
    ]) {
      testWidgets('goes to the $page', (tester) async {
        await open(tester, tab: 0);

        await choose(tester, icon);

        expect(find.text(page), findsOneWidget);
        await close(tester);
      });
    }
  });
}
