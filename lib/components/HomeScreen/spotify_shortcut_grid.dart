import 'dart:async';
import 'dart:convert';

import 'package:finamp/components/album_image.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/services/current_album_image_provider.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/services/downloads_service.dart';
import 'package:finamp/services/finamp_user_helper.dart';
import 'package:finamp/services/item_helper.dart';
import 'package:finamp/services/jellyfin_api_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:finamp/components/spotify_skeleton.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_ce/hive.dart';

typedef SpotifyPlaylistMembership = ({List<BaseItemDto> playlists, Map<BaseItemId, Set<BaseItemId>> trackToPlaylists});

/// Reads every playlist and its tracks: one request per playlist, so it can take a while.
/// Only a few playlists are read at a time and only the track ids are asked for: reading them
/// all at once (50+ big requests) kept the server busy for ~20 s and Home waited behind them.
Future<SpotifyPlaylistMembership> _scanPlaylistMembership() async {
  const parallelRequests = 3;
  final api = GetIt.instance<JellyfinApiHelper>();
  final playlists =
      await api.getItems(includeItemTypes: "Playlist", recursive: true, sortBy: "SortName", limit: 100) ?? [];
  final trackToPlaylists = <BaseItemId, Set<BaseItemId>>{};
  final pending = [...playlists];
  Future<void> worker() async {
    while (pending.isNotEmpty) {
      final playlist = pending.removeLast();
      try {
        final tracks = await api.getItems(parentItem: playlist, includeItemTypes: "Audio", fields: "ParentId") ?? [];
        for (final track in tracks) {
          trackToPlaylists.putIfAbsent(track.id, () => {}).add(playlist.id);
        }
      } catch (_) {
        // a broken playlist must not hide the others
      }
    }
  }

  await Future.wait([for (var i = 0; i < parallelRequests; i++) worker()]);
  return (playlists: playlists, trackToPlaylists: trackToPlaylists);
}

/// The last scan, saved on the device per user and library, so Home shows the right
/// playlists straight away instead of showing albums first and swapping them later.
class _PlaylistMembershipCache {
  static const _boxName = "SpotifyPlaylistMembership";

  static String? get _key {
    final user = GetIt.instance<FinampUserHelper>().currentUser;
    return user == null ? null : "${user.id}-${user.currentViewId?.raw}";
  }

  static Future<Box<String>> _box() async =>
      Hive.isBoxOpen(_boxName) ? Hive.box<String>(_boxName) : await Hive.openBox<String>(_boxName);

  static Future<SpotifyPlaylistMembership?> read() async {
    final key = _key;
    if (key == null) return null;
    try {
      final raw = (await _box()).get(key);
      if (raw == null) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return (
        playlists: [
          for (final playlist in json["playlists"] as List<dynamic>)
            BaseItemDto.fromJson(playlist as Map<String, dynamic>),
        ],
        trackToPlaylists: {
          for (final entry in (json["tracks"] as Map<String, dynamic>).entries)
            BaseItemId(entry.key): {for (final id in entry.value as List<dynamic>) BaseItemId(id as String)},
        },
      );
    } catch (_) {
      return null; // an unreadable cache is just a cache miss
    }
  }

  /// Whether the saved scan is recent enough to skip the background re-scan.
  static Future<bool> isFresh() async {
    final key = _key;
    if (key == null) return false;
    final scannedAt = DateTime.tryParse((await _box()).get("$key-scannedAt") ?? "");
    return scannedAt != null && DateTime.now().difference(scannedAt) < const Duration(hours: 6);
  }

  static Future<void> write(SpotifyPlaylistMembership membership) async {
    final key = _key;
    if (key == null) return;
    await (await _box()).put("$key-scannedAt", DateTime.now().toIso8601String());
    await (await _box()).put(
      key,
      jsonEncode({
        "playlists": [for (final playlist in membership.playlists) playlist.toJson()],
        "tracks": {
          for (final entry in membership.trackToPlaylists.entries)
            entry.key.raw: [for (final id in entry.value) id.raw],
        },
      }),
    );
  }
}

/// Set by pull-to-refresh: the next read skips the saved scan.
bool _forcePlaylistMembershipScan = false;

/// Pull-to-refresh on Home: scan the playlists again now.
void refreshSpotifyPlaylistMembership(WidgetRef ref) {
  _forcePlaylistMembershipScan = true;
  ref.invalidate(spotifyPlaylistMembershipProvider);
}

/// The user's playlists and, for every track, the playlists that contain it.
/// Served from the saved scan when there is one (and re-scanned in the background for next
/// time), so the Home grid does not change under the user while they move between pages.
final spotifyPlaylistMembershipProvider = FutureProvider<SpotifyPlaylistMembership>((ref) async {
  ref.watch(FinampUserHelper.finampCurrentUserProvider.select((user) => (user?.id, user?.currentViewId)));
  await Future<void>.delayed(Duration.zero); // leave the current frame before calling the server
  final force = _forcePlaylistMembershipScan;
  _forcePlaylistMembershipScan = false;
  if (!force) {
    final cached = await _PlaylistMembershipCache.read();
    if (cached != null) {
      if (!await _PlaylistMembershipCache.isFresh()) {
        unawaited(_scanPlaylistMembership().then(_PlaylistMembershipCache.write).catchError((Object _) {}));
      }
      return cached;
    }
  }
  final fresh = await _scanPlaylistMembership();
  unawaited(_PlaylistMembershipCache.write(fresh));
  return fresh;
});

/// Up to 8 recently played playlists/albums/artists for the Spotify-style grid.
///
/// Jellyfin only records when each *track* was played (by any client), so the
/// collection is inferred: a recently played track that belongs to a playlist
/// together with other recently played tracks counts as a play of that
/// playlist, otherwise of its album. Sources of queues started in this app are
/// merged in, and recently added albums fill any remaining slots.
/// Fully downloaded albums and playlists of the current library, most recently played first.
/// Offline, Home is built from these; the list follows downloads as they finish or are removed.
final spotifyOfflineDownloadsProvider = FutureProvider<List<BaseItemDto>>((ref) async {
  final downloadsService = GetIt.instance<DownloadsService>();
  // refresh when a download is added or removed, and whenever downloads finish
  ref.watch(downloadsService.userDownloadedItemsProvider(DownloadsScreenCategory.albums));
  ref.watch(downloadsService.userDownloadedItemsProvider(DownloadsScreenCategory.playlists));
  ref.watch(_completedDownloadsCountProvider);
  ref.watch(FinampUserHelper.finampCurrentUserProvider.select((user) => (user?.id, user?.currentViewId)));
  final stubs = await downloadsService.getAllCollections(
    includeItemTypes: [BaseItemDtoType.album, BaseItemDtoType.playlist],
    fullyDownloaded: true,
    viewFilter: GetIt.instance<FinampUserHelper>().currentUser?.currentViewId,
  );
  final items = [
    for (final stub in stubs)
      if (stub.baseItem case final item?) item,
  ];
  // ISO 8601 dates sort correctly as text
  items.sort((a, b) {
    final byPlayed = (b.userData?.lastPlayedDate ?? "").compareTo(a.userData?.lastPlayedDate ?? "");
    return byPlayed != 0 ? byPlayed : (a.name ?? "").compareTo(b.name ?? "");
  });
  return items;
});

final _completedDownloadsCountProvider = StreamProvider<int>(
  (ref) => GetIt.instance<DownloadsService>().getDownloadList(DownloadItemState.complete).map((list) => list.length),
);

final spotifyShortcutItemsProvider = FutureProvider<List<BaseItemDto>>((ref) async {
  if (ref.watch(finampSettingsProvider.isOffline)) {
    // offline: the downloaded albums and playlists
    return (await ref.watch(spotifyOfflineDownloadsProvider.future)).take(8).toList();
  }
  // refresh when playback switches to another source, but not when the saved queue is restored
  // at startup (no source -> restored source), which would reshuffle the grid right after it loaded
  ref.listen(currentTrackProvider.select((track) => track.valueOrNull?.source.id), (previous, next) {
    if (previous != null && next != null && previous != next) ref.invalidateSelf();
  });
  // kept alive across pages, so reload when the user or library changes
  ref.watch(FinampUserHelper.finampCurrentUserProvider.select((user) => (user?.id, user?.currentViewId)));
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
  // Wait for the playlists (instant from the saved scan after the first launch), so the grid
  // never shows albums first and swaps them for playlists later.
  final SpotifyPlaylistMembership membership;
  try {
    membership = await ref.watch(spotifyPlaylistMembershipProvider.future);
  } catch (_) {
    // e.g. server not reachable yet at startup: albums only for now, scan again a bit later
    Future<void>.delayed(const Duration(seconds: 20), () => ref.invalidate(spotifyPlaylistMembershipProvider));
    rethrow;
  }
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
  final result = [
    for (final id in ids)
      if (known[id] != null) known[id]!,
  ];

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
      if (async.isLoading) return const SpotifyShortcutGridSkeleton();
      // offline with nothing downloaded: say so, like Spotify
      if (ref.watch(finampSettingsProvider.isOffline)) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(32, 80, 32, 0),
          child: Column(
            children: [
              const Icon(TablerIcons.cloud_off, size: 48, color: SpotifyColors.textSecondary),
              const SizedBox(height: 16),
              Text(
                context.l10n.spotifyOfflineEmptyTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.spotifyOfflineEmptyBody,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: SpotifyColors.textSecondary),
              ),
            ],
          ),
        );
      }
      return const SizedBox.shrink();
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
