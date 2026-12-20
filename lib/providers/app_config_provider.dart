import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/models/search_result.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_lookup.dart';

class AppConfigProvider extends ChangeNotifier {
  AppConfig? _appConfig;
  AppConfig? get appConfig => _appConfig;

  Future<void> loadAppConfig() async {
    // Load the main app config file
    final String appConfigResponse = await rootBundle.loadString(
      'resources/config/app_config.json',
    );
    final appConfigData = json.decode(appConfigResponse);

    // Load all deity configurations in parallel
    final List<Future<DeityConfig>> futureDeities =
        (appConfigData['deities'] as List).map((d) async {
          final deityConfigPath = d['configFile'];
          final String deityResponse = await rootBundle.loadString(
            deityConfigPath,
          );
          final deityData = json.decode(deityResponse);
          return DeityConfig.fromJson(deityData);
        }).toList();

    final loadedDeities = await Future.wait(futureDeities);
    _appConfig = AppConfig.fromJson(appConfigData, deities: loadedDeities);
    notifyListeners();
  }

  /// Texts whose title or body holds [query]; everything for a blank one.
  Future<List<SearchResult>> searchContent(
    String query,
    String localeCode,
  ) async {
    final config = _appConfig;
    if (config == null) return [];

    final lowerQuery = query.trim().toLowerCase();
    final results = <SearchResult>[];
    for (final deity in config.deities) {
      for (final (contentType, container) in contentContainersOf(deity)) {
        results.addAll(
          await _searchContainer(deity, contentType, container, lowerQuery),
        );
      }
      final namavali = await _searchNamavali(deity, lowerQuery);
      if (namavali != null) results.add(namavali);
    }
    return results;
  }

  Future<List<SearchResult>> _searchContainer(
    DeityConfig deity,
    ContentType contentType,
    ContentContainer container,
    String query,
  ) async {
    final textPaths = textPathsOf(container);
    final results = <SearchResult>[];
    for (var i = 0; i < textPaths.length; i++) {
      final item = container.files[i];
      final imageDir =
          item.imageResourceDirectory ?? container.imageResourceDirectory;
      final result = await _matchingResult(
        deity,
        contentType,
        query,
        textPath: textPaths[i],
        imagePath: '$imageDir/${item.image}',
        container: container,
      );
      if (result != null) results.add(result);
    }
    return results;
  }

  /// The namavali is one list of names, outside the other containers.
  Future<SearchResult?> _searchNamavali(DeityConfig deity, String query) async {
    final namavali = deity.nityopasana.namavali;
    if (namavali == null) return null;

    return _matchingResult(
      deity,
      ContentType.namavali,
      query,
      textPath: '${namavali.textResourceDirectory}/${namavali.file}',
      imagePath: '${namavali.imageResourceDirectory}/${namavali.image}',
    );
  }

  /// The result for the file at [textPath] when it holds [query]; null when it
  /// does not, or cannot be read.
  Future<SearchResult?> _matchingResult(
    DeityConfig deity,
    ContentType contentType,
    String query, {
    required String textPath,
    required String imagePath,
    ContentContainer? container,
  }) async {
    // Everything that reads the file is in here, wrong field types included.
    try {
      final data =
          json.decode(await rootBundle.loadString(textPath))
              as Map<String, dynamic>;
      const fields = ['title_en', 'title_mr', 'content_en', 'content_mr'];
      final matches =
          query.isEmpty ||
          fields.any(
            (field) =>
                (data[field] as String? ?? '').toLowerCase().contains(query),
          );
      if (!matches) return null;
      return SearchResult(
        deity: deity,
        contentType: contentType,
        titleEn: data['title_en'] as String? ?? '',
        titleMr: data['title_mr'] as String? ?? '',
        imagePath: imagePath,
        textResourcePath: textPath,
        youtubeVideoId: data['youtube_video_id'] as String? ?? '',
        contentContainer: container,
      );
    } catch (e) {
      debugPrint('Search skipped $textPath: $e');
      return null;
    }
  }
}
