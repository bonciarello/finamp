import 'package:finamp/components/album_image.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/services/current_album_image_provider.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/services/finamp_user_helper.dart';
import 'package:finamp/services/item_helper.dart';
import 'package:finamp/services/jellyfin_api_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:finamp/components/spotify_skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_ce/hive.dart';

/// The user's playlists and, for every track, the playlists that contain it.
/// Cached for the session (refreshed with pull-to-refresh on Home): it costs
/// one request per playlist.
final spotifyPlaylistMembershipProvider =
    FutureProvider<({List<BaseItemDto> playlists, Map<BaseItemId, Set<BaseItemId>> trackToPlaylists})>((ref) async {
      final api = GetIt.instance<JellyfinApiHelper>();
      await Future<void>.delayed(Duration.zero); // leave the current frame before calling the server
      final playlists =
          await api.getItems(includeItemTypes: "Playlist", recursive: true, sortBy: "SortName", limit: 100) ?? [];
      final trackToPlaylists = <BaseItemId, Set<BaseItemId>>{};
      await Future.wait(
        playlists.map((playlist) async {
          try {
            final tracks = await api.getItems(parentItem: playlist, includeItemTypes: "Audio") ?? [];
            for (final track in tracks) {
              trackToPlaylists.putIfAbsent(track.id, () => {}).add(playlist.id);
            }
          } catch (_) {
            // a broken playlist must not hide the others
          }
        }),
      );
      return (playlists: playlists, trackToPlaylists: trackToPlaylists);
    });

/// Up to 8 recently played playlists/albums/artists for the Spotify-style grid.
///
/// Jellyfin only records when each *track* was played (by any client), so the
/// collection is inferred: a recently played track that belongs to a playlist
/// together with other recently played tracks counts as a play of that
/// playlist, otherwise of its album. Sources of queues started in this app are
/// merged in, and recently added albums fill any remaining slots.
final spotifyShortcutItemsProvider = FutureProvider.autoDispose<List<BaseItemDto>>((ref) async {
  if (ref.watch(finampSettingsProvider.isOffline)) return [];
  // refresh whenever playback switches to another source
  ref.watch(currentTrackProvider.select((track) => track.valueOrNull?.source.id));
  final api = GetIt.instance<JellyfinApiHelper>();
  final view = GetIt.instance<FinampUserHelper>().currentUser?.currentView;
  const maxItems = 8;
  await Future<void>.delayed(Duration.zero); // leave the current frame before calling the server

  /// collection id -> most recent play
  final lastPlayed = <BaseItemId, DateTime>{};
  void played(BaseItemId id, DateTime when) {
    final previous = lastPlayed[id];
    if (previous == null || when.isAfter(previous)) lastPlayed[id] = when;
  }

  // 1. sources of queues started in this app
  const collectionSources = {QueueItemSourceType.playlist, QueueItemSourceType.album, QueueItemSourceType.artist};
  for (final queue in Hive.box<FinampStorableQueueInfo>("Queues").values) {
    if (queue.sourceIndex < 0 || queue.sourceIndex >= queue.sourceList.length) continue;
    final source = queue.sourceList[queue.sourceIndex];
    if (!collectionSources.contains(source.type) || source.id.isEmpty) continue;
    played(BaseItemId(source.id), DateTime.fromMillisecondsSinceEpoch(queue.creation));
  }

  // 2. server-side plays from every client, grouped into playlists or albums
  final recentTracks =
      await api.getItems(
        parentItem: view,
        includeItemTypes: "Audio",
        sortBy: "DatePlayed",
        sortOrder: "Descending",
        filters: "IsPlayed",
        recursive: true,
        limit: 150,
      ) ??
      [];
  // Don't wait for the (slow) playlist scan: show albums first, upgrade to playlists once it is done.
  final membershipAsync = ref.watch(spotifyPlaylistMembershipProvider);
  if (membershipAsync.hasError && !membershipAsync.isLoading) {
    // e.g. server not reachable yet at startup: scan again a bit later
    Future<void>.delayed(const Duration(seconds: 20), () => ref.invalidate(spotifyPlaylistMembershipProvider));
  }
  final membership =
      membershipAsync.valueOrNull ??
      (playlists: const <BaseItemDto>[], trackToPlaylists: const <BaseItemId, Set<BaseItemId>>{});
  // how many of the recent tracks each playlist explains
  final playlistScore = <BaseItemId, int>{};
  for (final track in recentTracks) {
    for (final playlistId in membership.trackToPlaylists[track.id] ?? const <BaseItemId>{}) {
      playlistScore[playlistId] = (playlistScore[playlistId] ?? 0) + 1;
    }
  }
  for (final track in recentTracks) {
    final when = DateTime.tryParse(track.userData?.lastPlayedDate ?? "");
    if (when == null) continue;
    final candidates = (membership.trackToPlaylists[track.id] ?? const <BaseItemId>{})
        .where((id) => (playlistScore[id] ?? 0) >= 2)
        .toList();
    if (candidates.isNotEmpty) {
      candidates.sort((a, b) => playlistScore[b]!.compareTo(playlistScore[a]!));
      played(candidates.first, when);
    } else if (track.albumId != null) {
      played(track.albumId!, when);
    }
  }

  final ids = (lastPlayed.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
      .map((e) => e.key)
      .take(maxItems)
      .toList();

  final known = {for (final p in membership.playlists) p.id: p};
  final missing = ids.where((id) => !known.containsKey(id)).toList();
  if (missing.isNotEmpty) {
    for (final item in await api.getItems(itemIds: missing, recursive: true) ?? <BaseItemDto>[]) {
      known[item.id] = item;
    }
  }
  final result = [for (final id in ids) ?known[id]];

  // 3. recently added albums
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
    final async = ref.watch(spotifyShortcutItemsProvider);
    if (async.hasError && !async.isLoading) {
      // e.g. the server was not reachable yet at startup: try again shortly
      Future<void>.delayed(const Duration(seconds: 10), () {
        if (!context.mounted) return;
        ref.invalidate(spotifyPlaylistMembershipProvider);
        ref.invalidate(spotifyShortcutItemsProvider);
      });
    }
    final items = async.valueOrNull ?? const [];
    if (items.isEmpty) {
      return async.isLoading ? const SpotifyShortcutGridSkeleton() : const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // 2 columns on phones, up to 4 on large screens (like Spotify)
        final columns = (constraints.maxWidth / 165).floor().clamp(2, 4);
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 56,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) => _ShortcutTile(item: items[index]),
          ),
        );
      },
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
              child: item.isArtist
                  ? Padding(
                      padding: const EdgeInsets.all(4),
                      child: AlbumImage(item: item, borderRadius: BorderRadius.circular(999)),
                    )
                  : AlbumImage(item: item, borderRadius: BorderRadius.zero),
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
