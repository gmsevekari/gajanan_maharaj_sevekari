import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/providers/app_config_provider.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppConfigProvider provider;

  final mockAppConfigJson = {
    "deities": [
      {
        "id": "gajanan",
        "name_mr": "श्री गजानन महाराज",
        "name_en": "Gajanan Maharaj",
        "configFile": "resources/config/gajanan.json",
      },
    ],
  };

  final mockDeityJson = {
    "id": "gajanan",
    "name_mr": "श्री गजानन महाराज",
    "name_en": "Gajanan Maharaj",
    "songs": {
      "textResourceDirectory": "resources/texts/gajanan/songs",
      "files": [
        {"file": "song1.json", "title_en": "Song 1"},
      ],
    },
    "nityopasana": {
      "namavali": {
        "file": "names.json",
        "textResourceDirectory": "resources/texts/gajanan/namavali",
      },
      "stotras": {
        "textResourceDirectory": "resources/texts/gajanan/stotras",
        "files": [
          {"file": "stotra1.json", "title_en": "Stotra 1"},
        ],
      },
    },
  };

  final mockStotraContent = {
    "title_en": "Stotra 1",
    "title_mr": "स्तोत्र १",
    "content_en": "Content of Stotra 1",
    "content_mr": "स्तोत्र १ मजकूर",
  };

  var songContent = <String, Object>{"title_en": "Song 1"};

  setUp(() {
    songContent = {"title_en": "Song 1"};
    provider = AppConfigProvider();

    // Set up mock binary messenger handler for rootBundle
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (ByteData? message) async {
          final String? key = utf8.decode(message!.buffer.asUint8List());
          if (key == 'resources/config/app_config.json') {
            return ByteData.view(
              utf8.encode(json.encode(mockAppConfigJson)).buffer,
            );
          } else if (key == 'resources/config/gajanan.json') {
            return ByteData.view(
              utf8.encode(json.encode(mockDeityJson)).buffer,
            );
          } else if (key == 'resources/texts/gajanan/stotras/stotra1.json') {
            return ByteData.view(
              utf8.encode(json.encode(mockStotraContent)).buffer,
            );
          }
          if (key == 'resources/texts/gajanan/songs/song1.json') {
            return ByteData.view(utf8.encode(json.encode(songContent)).buffer);
          } else if (key == 'resources/texts/gajanan/namavali/names.json') {
            return ByteData.view(
              utf8.encode(json.encode({"names": <String>[]})).buffer,
            );
          }
          return null;
        });
  });

  group('AppConfigProvider', () {
    test('loadAppConfig should load global and deity configs', () async {
      await provider.loadAppConfig();
      expect(provider.appConfig, isNotNull);
      expect(provider.appConfig!.deities.length, 1);
      expect(provider.appConfig!.deities.first.id, 'gajanan');
      expect(
        provider.appConfig!.deities.first.nityopasana.stotras!.files.length,
        1,
      );
    });

    test('searchContent should find items in stotras', () async {
      await provider.loadAppConfig();

      final results = await provider.searchContent('stotra', 'en');
      expect(results.length, 1);
      expect(results.first.titleEn, 'Stotra 1');
    });

    // Everything a link can open must also be found by search.
    test('searchContent finds songs', () async {
      await provider.loadAppConfig();

      final results = await provider.searchContent('song', 'en');

      expect(results.single.contentType, ContentType.song);
      expect(
        results.single.textResourcePath,
        'resources/texts/gajanan/songs/song1.json',
      );
    });

    test('searchContent lists the namavali with everything', () async {
      await provider.loadAppConfig();

      final results = await provider.searchContent('', 'en');

      expect(results.map((r) => r.contentType), [
        ContentType.stotra,
        ContentType.song,
        ContentType.namavali,
      ]);
    });

    test('searchContent skips a file with a field of the wrong type', () async {
      // rootBundle keeps what it has read.
      rootBundle.evict('resources/texts/gajanan/songs/song1.json');
      songContent = {"title_en": "Song 1", "youtube_video_id": 108};
      await provider.loadAppConfig();

      final results = await provider.searchContent('', 'en');

      expect(results.map((r) => r.contentType), [
        ContentType.stotra,
        ContentType.namavali,
      ]);
      rootBundle.evict('resources/texts/gajanan/songs/song1.json');
    });

    test('searchContent should return empty if no match', () async {
      await provider.loadAppConfig();

      final results = await provider.searchContent('nonexistent', 'en');
      expect(results.length, 0);
    });
  });
}
