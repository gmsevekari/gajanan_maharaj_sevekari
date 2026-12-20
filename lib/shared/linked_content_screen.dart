import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/providers/app_config_provider.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_lookup.dart';
import 'package:gajanan_maharaj_sevekari/widgets/themed_loading_indicator.dart';
import 'package:provider/provider.dart';

/// Opens the text a shared link points to, with its neighbours in the list so
/// that previous and next work as they do when browsing to it.
class LinkedContentScreen extends StatefulWidget {
  final String assetPath;
  final AssetBundle? bundle;

  const LinkedContentScreen({super.key, required this.assetPath, this.bundle});

  @override
  State<LinkedContentScreen> createState() => _LinkedContentScreenState();
}

class _LinkedContentScreenState extends State<LinkedContentScreen> {
  ContentLocation? _location;
  Future<List<Map<String, String>>>? _contentList;

  @override
  void initState() {
    super.initState();
    final config = context.read<AppConfigProvider>().appConfig;
    final location = config == null
        ? null
        : findContent(config.deities, widget.assetPath);
    if (location != null) {
      _location = location;
      _contentList = loadContentList(location.container, bundle: widget.bundle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = _location;
    if (location == null) return const _Unavailable();

    return FutureBuilder<List<Map<String, String>>>(
      future: _contentList,
      builder: (context, snapshot) {
        final items = snapshot.data;
        if (items == null) {
          return const Scaffold(body: Center(child: ThemedLoadingIndicator()));
        }
        // Found by path: files that could not be read are not in the list.
        final index = items.indexWhere(
          (item) => item['assetPath'] == widget.assetPath,
        );
        if (index == -1) return const _Unavailable();
        return ContentDetailScreen(
          deity: location.deity,
          contentType: location.contentType,
          contentList: items,
          currentIndex: index,
          assetPath: widget.assetPath,
          imagePath: items[index]['imagePath']!,
        );
      },
    );
  }
}

/// For a link to a text this version of the app does not have.
class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: Center(child: Text(AppLocalizations.of(context)!.noDataAvailable)),
  );
}
