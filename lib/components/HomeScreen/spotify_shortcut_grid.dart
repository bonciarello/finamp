import 'package:finamp/components/album_image.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/services/finamp_user_helper.dart';
import 'package:finamp/services/item_helper.dart';
import 'package:finamp/services/jellyfin_api_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';

/// Up to 8 albums for the Spotify-style shortcut grid: the albums of the most
/// recently played tracks, topped up with recently added albums.
final spotifyShortcutItemsProvider = FutureProvider.autoDispose<List<BaseItemDto>>((ref) async {
  if (ref.watch(finampSettingsProvider.isOffline)) return [];
  final api = GetIt.instance<JellyfinApiHelper>();
  final view = GetIt.instance<FinampUserHelper>().currentUser?.currentView;
  const maxItems = 8;

  final recentTracks =
      await api.getItems(
        parentItem: view,
        includeItemTypes: "Audio",
        sortBy: "DatePlayed",
        sortOrder: "Descending",
        filters: "IsPlayed",
        recursive: true,
        limit: 80,
      ) ??
      [];
  final albumIds = <BaseItemId>[];
  for (final track in recentTracks) {
    final id = track.albumId;
    if (id != null && !albumIds.contains(id)) albumIds.add(id);
    if (albumIds.length >= maxItems) break;
  }

  final result = <BaseItemDto>[];
  if (albumIds.isNotEmpty) {
    final albums = await api.getItems(itemIds: albumIds, includeItemTypes: "MusicAlbum", recursive: true) ?? [];
    // keep "most recently played first" order
    for (final id in albumIds) {
      final album = albums.where((a) => a.id == id).firstOrNull;
      if (album != null) result.add(album);
    }
  }

  if (result.length < maxItems) {
    final recentlyAdded =
        await api.getItems(
          parentItem: view,
          includeItemTypes: "MusicAlbum",
          sortBy: "DateCreated",
          sortOrder: "Descending",
          recursive: true,
          limit: maxItems * 2,
        ) ??
        [];
    for (final album in recentlyAdded) {
      if (result.length >= maxItems) break;
      if (!result.any((a) => a.id == album.id)) result.add(album);
    }
  }
  return result;
});

/// Spotify's two-column grid of recent items at the top of Home:
/// small artwork on the left, bold title on a grey tile.
class SpotifyShortcutGrid extends ConsumerWidget {
  const SpotifyShortcutGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(spotifyShortcutItemsProvider).valueOrNull ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          mainAxisExtent: 56,
        ),
        itemCount: items.length,
        itemBuilder: (context, index) => _ShortcutTile(item: items[index]),
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({required this.item});

  final BaseItemDto item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SpotifyColors.card,
      borderRadius: BorderRadius.circular(4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openItemPage(item, Navigator.of(context)),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: AlbumImage(item: item, borderRadius: BorderRadius.zero),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                item.name ?? "",
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SpotifyColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
