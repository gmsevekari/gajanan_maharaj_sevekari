import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_screen.dart';

/// Where a text sits in the app's content.
class ContentLocation {
  final DeityConfig deity;
  final ContentType contentType;
  final ContentContainer container;
  final int index;

  const ContentLocation({
    required this.deity,
    required this.contentType,
    required this.container,
    required this.index,
  });
}

/// The text file of each item in [container], in list order.
List<String> textPathsOf(ContentContainer container) => [
  for (final item in container.files)
    '${item.textResourceDirectory ?? container.textResourceDirectory}/'
        '${item.file}',
];

/// Every list of texts a deity has, with the kind of text it holds.
List<(ContentType, ContentContainer)> contentContainersOf(DeityConfig deity) {
  final nityopasana = deity.nityopasana;
  final aartis = nityopasana.aartis;
  return [
    if (nityopasana.granth case final granth?) (ContentType.granth, granth),
    if (nityopasana.stotras case final stotras?) (ContentType.stotra, stotras),
    if (nityopasana.bhajans case final bhajans?) (ContentType.bhajan, bhajans),
    if (aartis is AartiContent)
      for (final category in aartis.categories) (ContentType.aarti, category),
    if (aartis is NityopasanaContent) (ContentType.aarti, aartis),
    if (deity.songs case final songs?) (ContentType.song, songs),
  ];
}

/// Finds the text at [assetPath]; null when the app has no such text.
ContentLocation? findContent(Iterable<DeityConfig> deities, String assetPath) {
  for (final deity in deities) {
    for (final (contentType, container) in contentContainersOf(deity)) {
      final index = textPathsOf(container).indexOf(assetPath);
      if (index != -1) {
        return ContentLocation(
          deity: deity,
          contentType: contentType,
          container: container,
          index: index,
        );
      }
    }
  }
  return null;
}

/// The items of [container] as the list and detail screens expect them. A file
/// that cannot be read is left out, so that it does not take the rest with it.
Future<List<Map<String, String>>> loadContentList(
  ContentContainer container, {
  AssetBundle? bundle,
}) async {
  final assets = bundle ?? rootBundle;
  final textPaths = textPathsOf(container);
  final items = <Map<String, String>>[];

  for (var i = 0; i < container.files.length; i++) {
    final item = container.files[i];
    final imageDir =
        item.imageResourceDirectory ?? container.imageResourceDirectory;
    // Everything that reads the file is in here, wrong field types included.
    try {
      final data =
          json.decode(await assets.loadString(textPaths[i]))
              as Map<String, dynamic>;
      items.add({
        'title_mr': data['title_mr'] as String? ?? '',
        'title_en': data['title_en'] as String? ?? '',
        'fileName': item.file,
        'imagePath': '$imageDir/${item.image}',
        'assetPath': textPaths[i],
        'youtube_video_id': data['youtube_video_id'] as String? ?? '',
      });
    } catch (e) {
      debugPrint('Left out of the list, ${textPaths[i]}: $e');
    }
  }
  return items;
}
