import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_lookup.dart';
import 'package:gajanan_maharaj_sevekari/utils/content_link.dart';

Map<String, dynamic> _readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// The deities exactly as the app ships them.
List<DeityConfig> _shippedDeities() => [
  for (final deity
      in _readJson('resources/config/app_config.json')['deities'] as List)
    DeityConfig.fromJson(_readJson(deity['configFile'] as String)),
];

class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

class _MapBundle extends CachingAssetBundle {
  _MapBundle(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final text = files[key];
    if (text == null) throw FlutterError('No asset $key');
    return ByteData.sublistView(utf8.encode(text));
  }
}

const _adhyay3 = 'resources/texts/gajanan_maharaj/granth/adhyay_3.json';

void main() {
  final deities = _shippedDeities();

  group('findContent', () {
    test('finds a text with its deity, kind and place in the list', () {
      final found = findContent(deities, _adhyay3)!;

      expect(found.deity.id, 'gajanan_maharaj');
      expect(found.contentType, ContentType.granth);
      expect(textPathsOf(found.container)[found.index], _adhyay3);
    });

    test('has nothing for a text the app does not have', () {
      expect(findContent(deities, 'resources/texts/a/b/c.json'), isNull);
    });

    test('every text in the app can be shared and opened from its link', () {
      final paths = [
        for (final deity in deities)
          for (final (_, container) in contentContainersOf(deity))
            ...textPathsOf(container),
      ];

      expect(paths.length, greaterThan(80));
      for (final path in paths) {
        final link = contentLinkFor(path);
        expect(link, isNotNull, reason: path);
        expect(assetPathFromContentLink(link!), path, reason: path);
        expect(findContent(deities, path), isNotNull, reason: path);
      }
    });
  });

  group('loadContentList', () {
    test('gives the detail screen every item of the list', () async {
      final found = findContent(deities, _adhyay3)!;

      final items = await loadContentList(
        found.container,
        bundle: _FileBundle(),
      );

      expect(items.length, 21);
      expect(items[found.index]['assetPath'], _adhyay3);
      expect(items[found.index]['title_en'], isNotEmpty);
      expect(items[found.index]['imagePath'], contains('granth'));
    });

    test('keeps an item with a missing field and drops a broken one', () async {
      final container = NityopasanaContent(
        titleKey: '',
        contentType: 'song',
        regions: const [],
        icon: '',
        textResourceDirectory: 'texts',
        imageResourceDirectory: 'images',
        files: [
          for (final name in ['whole', 'bare', 'broken', 'odd', 'absent'])
            ContentItem(file: '$name.json', image: '$name.png'),
        ],
      );

      final items = await loadContentList(
        container,
        bundle: _MapBundle({
          'texts/whole.json': '{"title_en": "Whole", "youtube_video_id": "v"}',
          'texts/bare.json': '{}',
          'texts/broken.json': 'not json',
          'texts/odd.json': '{"title_en": 108}',
        }),
      );

      expect(items.map((i) => i['assetPath']), [
        'texts/whole.json',
        'texts/bare.json',
      ]);
      expect(items.first['title_en'], 'Whole');
      expect(items.last['title_en'], '');
      expect(items.last['youtube_video_id'], '');
    });
  });
}
