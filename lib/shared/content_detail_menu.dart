import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/providers/playlist_provider.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:gajanan_maharaj_sevekari/widgets/add_to_playlist_modal.dart';
import 'package:provider/provider.dart';

enum _MenuAction { favorite, home, settings }

/// Favourites, home and settings for the text at [assetPath].
class ContentDetailMenu extends StatelessWidget {
  final String assetPath;

  const ContentDetailMenu({super.key, required this.assetPath});

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final playlists = context.watch<PlaylistProvider>();
    final isFavorite = playlists.isFavorite(assetPath);

    return PopupMenuButton<_MenuAction>(
      icon: const Icon(Icons.more_vert),
      color: theme.cardTheme.color,
      shape: theme.cardTheme.shape,
      elevation: theme.cardTheme.elevation,
      onSelected: (action) => switch (action) {
        _MenuAction.favorite => _toggleFavorite(context, playlists, isFavorite),
        _MenuAction.home => Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.home,
          (route) => false,
        ),
        _MenuAction.settings => Navigator.pushNamed(context, Routes.settings),
      },
      itemBuilder: (context) => [
        _item(
          context,
          _MenuAction.favorite,
          isFavorite ? Icons.favorite : Icons.favorite_border,
          isFavorite
              ? localizations.removedFromPlaylist
              : localizations.addToPlaylist,
          // An unset colour leaves the list tile's own.
          iconColor: isFavorite ? theme.colorScheme.error : null,
        ),
        _item(
          context,
          _MenuAction.home,
          Icons.home,
          localizations.home,
          iconColor: theme.colorScheme.onSurface,
        ),
        _item(
          context,
          _MenuAction.settings,
          Icons.settings,
          localizations.settings,
          iconColor: theme.colorScheme.onSurface,
        ),
      ],
    );
  }

  PopupMenuItem<_MenuAction> _item(
    BuildContext context,
    _MenuAction action,
    IconData icon,
    String label, {
    Color? iconColor,
  }) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return PopupMenuItem(
      value: action,
      child: ListTile(
        leading: Icon(icon, size: 18, color: iconColor),
        title: Text(label, style: TextStyle(color: onSurface)),
        contentPadding: EdgeInsets.zero,
        dense: true,
      ),
    );
  }

  /// With one list it is toggled at once; with several, the user picks.
  Future<void> _toggleFavorite(
    BuildContext context,
    PlaylistProvider playlists,
    bool isFavorite,
  ) async {
    if (playlists.playlists.length != 1) {
      showAddToPlaylistModal(context, assetPath);
      return;
    }
    final localizations = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final listId = playlists.playlists.first.id;
    if (isFavorite) {
      await playlists.removeAarti(listId, assetPath);
    } else {
      await playlists.addAarti(listId, assetPath);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          isFavorite
              ? localizations.removedFromPlaylist
              : localizations.addedToPlaylist,
        ),
      ),
    );
  }
}
