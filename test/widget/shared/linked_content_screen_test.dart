import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/providers/app_config_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/playlist_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/shared/linked_content_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

class _ShippedConfigProvider extends AppConfigProvider {
  final AppConfig _config = () {
    final app = _readJson('resources/config/app_config.json');
    return AppConfig.fromJson(
      app,
      deities: [
        for (final deity in app['deities'] as List)
          DeityConfig.fromJson(_readJson(deity['configFile'] as String)),
      ],
    );
  }();

  @override
  AppConfig? get appConfig => _config;
}

/// Reads straight from disk, so large texts need no background isolate.
class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());

  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      File(key).readAsStringSync();
}

/// The shipped files, with one of them damaged.
class _BrokenFile extends _FileBundle {
  _BrokenFile(this.broken);

  final String broken;

  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      key == broken ? 'not json' : super.loadString(key, cache: cache);
}

class _EmptyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => throw FlutterError('No asset');
}

void main() {
  late PlaylistProvider playlistProvider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    playlistProvider = PlaylistProvider();
    await playlistProvider.init();
  });

  Future<void> open(
    WidgetTester tester,
    String assetPath, {
    AssetBundle? bundle,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppConfigProvider>(
            create: (_) => _ShippedConfigProvider(),
          ),
          ChangeNotifierProvider<PlaylistProvider>.value(
            value: playlistProvider,
          ),
          ChangeNotifierProvider(create: (_) => FontProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => FestivalProvider()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LinkedContentScreen(
            assetPath: assetPath,
            bundle: bundle ?? _FileBundle(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('opens the linked text in its place in the list', (tester) async {
    const path = 'resources/texts/gajanan_maharaj/granth/adhyay_3.json';

    await open(tester, path);

    final screen = tester.widget<ContentDetailScreen>(
      find.byType(ContentDetailScreen),
    );
    expect(screen.assetPath, path);
    expect(screen.deity.id, 'gajanan_maharaj');
    expect(screen.contentType, ContentType.granth);
    expect(screen.contentList.length, 21);
    expect(screen.contentList[screen.currentIndex]['assetPath'], path);
    expect(
      screen.imagePath,
      screen.contentList[screen.currentIndex]['imagePath'],
    );
  });

  testWidgets('keeps its place when an earlier text is broken', (tester) async {
    const path = 'resources/texts/gajanan_maharaj/granth/adhyay_3.json';

    await open(
      tester,
      path,
      bundle: _BrokenFile(
        'resources/texts/gajanan_maharaj/granth/adhyay_1.json',
      ),
    );

    final screen = tester.widget<ContentDetailScreen>(
      find.byType(ContentDetailScreen),
    );
    expect(screen.contentList.length, 20);
    expect(screen.contentList[screen.currentIndex]['assetPath'], path);
  });

  testWidgets('says so when the linked file cannot be read', (tester) async {
    await open(
      tester,
      'resources/texts/gajanan_maharaj/granth/adhyay_3.json',
      bundle: _EmptyBundle(),
    );

    expect(find.byType(ContentDetailScreen), findsNothing);
    expect(find.text('No data available'), findsOneWidget);
  });

  testWidgets('says so when the app does not have the text', (tester) async {
    await open(tester, 'resources/texts/other/other_stotras/missing.json');

    expect(find.byType(ContentDetailScreen), findsNothing);
    expect(find.text('No data available'), findsOneWidget);
    expect(find.byType(AppBar), findsOneWidget);
  });
}
