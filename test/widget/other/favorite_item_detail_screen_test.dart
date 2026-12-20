import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/other/favorite_item_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../helpers/fake_webview_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const contentAsset = 'resources/test/favorite_content.json';

  final deity = DeityConfig.fromJson(<String, dynamic>{
    'id': 'gajanan',
    'name_en': 'Gajanan Maharaj',
    'name_mr': 'गजानन महाराज',
    'imagePath': 'resources/images/gajanan.png',
    'configFile': 'resources/config/gajanan.json',
    'about_file': 'resources/config/about_gajanan.json',
    'about_title_key': 'aboutGajanan',
    'nityopasana': <String, dynamic>{},
    'social_media_links': <dynamic>[],
  });

  /// Serves a bilingual content item for [contentAsset], since the screen
  /// reads its content straight from rootBundle.
  void mockContentAsset() {
    final payload = utf8.encode(
      jsonEncode({'content_en': 'English body', 'content_mr': 'मराठी मजकूर'}),
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final key = utf8.decode(message!.buffer.asUint8List());
      return key == contentAsset
          ? ByteData.sublistView(Uint8List.fromList(payload))
          : null;
    });
    addTearDown(() {
      // rootBundle caches the load future, which is tied to this test's
      // fake-async zone; evict so the next test loads afresh.
      rootBundle.evict(contentAsset);
      messenger.setMockMessageHandler('flutter/assets', null);
    });
  }

  Widget buildScreen(
    Locale locale, {
    List<Map<String, String>>? items,
    PlaybackMode mode = PlaybackMode.reading,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<FontProvider>(create: (_) => FontProvider()),
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ChangeNotifierProvider<FestivalProvider>(
          create: (_) => FestivalProvider(),
        ),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FavoriteItemDetailScreen(
          deity: deity,
          contentList:
              items ??
              const [
                {
                  'title_en': 'Gajanan Bavanni',
                  'title_mr': 'गजानन बावनन्नी',
                  'assetPath': contentAsset,
                },
              ],
          initialIndex: 0,
          playlistName: 'Favorites',
          mode: mode,
        ),
      ),
    );
  }

  Future<void> pumpScreen(WidgetTester tester, Locale locale) async {
    mockContentAsset();
    await tester.pumpWidget(buildScreen(locale));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  setUpAll(() => WebViewPlatform.instance = FakeWebViewPlatform());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('en_MR shows the Marathi title and body', (tester) async {
    await pumpScreen(tester, const Locale('en', 'MR'));

    expect(find.text('गजानन बावनन्नी'), findsWidgets);
    expect(find.text('मराठी मजकूर'), findsOneWidget);
    expect(find.text('Gajanan Bavanni'), findsNothing);
    expect(find.text('English body'), findsNothing);
  });

  testWidgets('mr shows the Marathi title and body', (tester) async {
    await pumpScreen(tester, const Locale('mr'));

    expect(find.text('गजानन बावनन्नी'), findsWidgets);
    expect(find.text('मराठी मजकूर'), findsOneWidget);
  });

  testWidgets('en shows the English title and body', (tester) async {
    await pumpScreen(tester, const Locale('en'));

    expect(find.text('Gajanan Bavanni'), findsWidgets);
    expect(find.text('English body'), findsOneWidget);
    expect(find.text('गजानन बावनन्नी'), findsNothing);
  });

  testWidgets('offers to share the text, above the size buttons', (
    tester,
  ) async {
    await pumpScreen(tester, const Locale('en'));

    final share = find.byTooltip('Share');
    expect(share, findsOneWidget);
    expect(
      tester.getBottomLeft(share).dy,
      lessThan(tester.getTopLeft(find.byIcon(Icons.add)).dy),
    );
  });

  testWidgets('does not share the last text for one that will not load', (
    tester,
  ) async {
    mockContentAsset();
    await tester.pumpWidget(
      buildScreen(
        const Locale('en'),
        items: const [
          {'title_en': 'One', 'title_mr': 'One', 'assetPath': contentAsset},
          {'title_en': 'Two', 'title_mr': 'Two', 'assetPath': 'missing.json'},
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byIcon(Icons.arrow_forward_ios));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('No content available.'), findsOneWidget);
    expect(find.byTooltip('Share'), findsNothing);
  });

  // The playlist moves on in place, so it need not be the screen on top.
  testWidgets('plays on to the next text while another screen covers it', (
    tester,
  ) async {
    const assets = [
      'resources/test/video_1.json',
      'resources/test/video_2.json',
    ];
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      'flutter/assets',
      (message) async {
        final key = utf8.decode(message!.buffer.asUint8List());
        if (assets.contains(key)) {
          return ByteData.sublistView(
            utf8.encode(jsonEncode({'youtube_video_id': 'dQw4w9WgXcQ'})),
          );
        }
        // The player's own page comes from the build.
        final file = File('build/unit_test_assets/${Uri.decodeFull(key)}');
        return file.existsSync()
            ? ByteData.sublistView(file.readAsBytesSync())
            : null;
      },
    );
    addTearDown(() {
      assets.forEach(rootBundle.evict);
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        null,
      );
    });
    await tester.pumpWidget(
      buildScreen(
        const Locale('en'),
        mode: PlaybackMode.video,
        items: const [
          {
            'title_en': 'One',
            'title_mr': 'One',
            'assetPath': 'resources/test/video_1.json',
          },
          {
            'title_en': 'Two',
            'title_mr': 'Two',
            'assetPath': 'resources/test/video_2.json',
          },
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final controller = tester
        .widget<YoutubePlayer>(find.byType(YoutubePlayer))
        .controller;
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();

    controller.update(playerState: PlayerState.ended);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    navigator.pop();
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Two'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 31));
  });
}
