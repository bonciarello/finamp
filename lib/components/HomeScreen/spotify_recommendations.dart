import 'package:finamp/components/HomeScreen/spotify_shortcut_grid.dart';
import 'package:finamp/components/album_image.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/services/audio_service_helper.dart';
import 'package:finamp/services/feedback_helper.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/services/finamp_user_helper.dart';
import 'package:finamp/services/item_helper.dart';
import 'package:finamp/services/jellyfin_api_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:finamp/components/spotify_skeleton.dart';
import 'package:finamp/services/process_artist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:logging/logging.dart';

final _recsLogger = Logger("SpotifyRecommendations");

/// One horizontal row of recommendations on Home.
class SpotifyRecSection {
  const SpotifyRecSection.because({required this.seed, required this.items})
    : isMixes = false,
      covers = const {},
      downloadedType = null;
  const SpotifyRecSection.mixes({required this.items, this.covers = const {}})
    : seed = null,
      isMixes = true,
      downloadedType = null;

  /// Offline Home: a row of the downloaded albums or playlists ([downloadedType]).
  const SpotifyRecSection.downloaded({required this.downloadedType, required this.items})
    : seed = null,
      isMixes = false,
      covers = const {};

  final BaseItemDtoType? downloadedType;

  /// For mixes: an item whose artwork stands in for artists without a photo.
  final Map<BaseItemId, BaseItemDto> covers;

  /// The playlist/album the recommendations are based on ("Because you listened to …").
  final BaseItemDto? seed;
  final List<BaseItemDto> items;

  /// True for the "Your mixes" row (artist instant mixes).
  final bool isMixes;
}

/// Recommendations built from what the user listens to:
/// - "Because you listened to X": albums Jellyfin considers similar to the
///   recently played albums (or to the main album of a recently played playlist);
/// - "Your mixes": instant mixes of the artists heard most in recent plays.
final spotifyRecommendationsProvider = FutureProvider<List<SpotifyRecSection>>((ref) async {
  if (ref.watch(finampSettingsProvider.isOffline)) {
    // offline: rows of what is downloaded (the server cannot suggest anything)
    final downloaded = await ref.watch(spotifyOfflineDownloadsProvider.future);
    final albums = downloaded.where((item) => BaseItemDtoType.fromItem(item) == BaseItemDtoType.album).toList();
    final playlists = downloaded.where((item) => BaseItemDtoType.fromItem(item) == BaseItemDtoType.playlist).toList();
    return [
      if (albums.isNotEmpty) SpotifyRecSection.downloaded(downloadedType: BaseItemDtoType.album, items: albums),
      if (playlists.isNotEmpty)
        SpotifyRecSection.downloaded(downloadedType: BaseItemDtoType.playlist, items: playlists),
    ];
  }
  final api = GetIt.instance<JellyfinApiHelper>();
  final view = GetIt.instance<FinampUserHelper>().currentUser?.currentView;
  final recents = await ref.watch(spotifyShortcutItemsProvider.future);
  // leave the current frame before calling the server (JellyfinApiHelper refuses calls made mid-build)
  await Future<void>.delayed(Duration.zero);
  final sections = <SpotifyRecSection>[];
  final alreadyShown = <BaseItemId>{for (final item in recents) item.id};

  // "Because you listened to …" for up to 3 recent albums/playlists
  var seeds = 0;
  for (final seed in recents) {
    if (seeds >= 3) break;
    final type = BaseItemDtoType.fromItem(seed);
    if (type != BaseItemDtoType.album && type != BaseItemDtoType.playlist) continue;
    try {
      BaseItemId? albumId = type == BaseItemDtoType.album ? seed.id : null;
      if (albumId == null) {
        // use the album that appears most often in the playlist
        final tracks = await api.getItems(parentItem: seed, includeItemTypes: "Audio", limit: 100) ?? [];
        final counts = <BaseItemId, int>{};
        for (final t in tracks) {
          if (t.albumId != null) counts[t.albumId!] = (counts[t.albumId!] ?? 0) + 1;
        }
        if (counts.isNotEmpty) {
          albumId = (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
        }
      }
      if (albumId == null) continue;
      final similar = (await api.getSimilarAlbums(albumId, limit: 16) ?? [])
          .where((a) => !alreadyShown.contains(a.id) && a.id != albumId)
          .take(10)
          .toList();
      if (similar.length < 3) continue;
      alreadyShown.addAll(similar.map((a) => a.id));
      sections.add(SpotifyRecSection.because(seed: seed, items: similar));
      seeds++;
    } catch (e) {
      _recsLogger.warning("Could not load recommendations for ${seed.name}: $e");
    }
  }

  // "Your mixes": most played artists among recent plays
  try {
    final recentTracks =
        await api.getItems(
          parentItem: view,
          includeItemTypes: "Audio",
          sortBy: "DatePlayed",
          sortOrder: "Descending",
          filters: "IsPlayed",
          recursive: true,
          limit: 200,
        ) ??
        [];
    final counts = <BaseItemId, int>{};
    final covers = <BaseItemId, BaseItemDto>{};
    for (final track in recentTracks) {
      for (final artist in track.albumArtists ?? const <NameIdPair>[]) {
        counts[artist.id] = (counts[artist.id] ?? 0) + 1;
        covers.putIfAbsent(artist.id, () => track);
      }
    }
    final topIds = (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
        .take(8)
        .map((e) => e.key)
        .toList();
    if (topIds.isNotEmpty) {
      final artists = await api.getItems(itemIds: topIds) ?? [];
      final ordered = [for (final id in topIds) ...artists.where((a) => a.id == id)];
      if (ordered.isNotEmpty) sections.insert(0, SpotifyRecSection.mixes(items: ordered, covers: covers));
    }
  } catch (e) {
    _recsLogger.warning("Could not load mixes: $e");
  }
  return sections;
});

/// Spotify-style recommendation rows shown right below the recents grid.
class SpotifyRecommendations extends ConsumerWidget {
  const SpotifyRecommendations({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(spotifyRecommendationsProvider);
    final sections = async.valueOrNull ?? const [];
    if (sections.isEmpty) {
      return async.isLoading
          ? const Column(children: [SpotifyCardRowSkeleton(), SpotifyCardRowSkeleton()])
          : const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final section in sections) _RecRow(section: section)],
    );
  }
}

class _RecRow extends StatelessWidget {
  const _RecRow({required this.section});

  final SpotifyRecSection section;

  @override
  Widget build(BuildContext context) {
    final seed = section.seed;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: seed == null
                ? Text(switch (section.downloadedType) {
                    BaseItemDtoType.album => context.l10n.spotifyDownloadedAlbums,
                    BaseItemDtoType.playlist => context.l10n.spotifyDownloadedPlaylists,
                    _ => context.l10n.yourMixes,
                  }, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.4))
                : Row(
                    children: [
                      SizedBox.square(
                        dimension: 44,
                        child: AlbumImage(item: seed, borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.becauseYouListenedTo,
                              style: const TextStyle(color: SpotifyColors.textSecondary, fontSize: 13),
                            ),
                            Text(
                              seed.name ?? "",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 212,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: section.items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, index) => section.isMixes
                  ? _MixCard(
                      artist: section.items[index],
                      cover: section.items[index].imageId == null ? section.covers[section.items[index].id] : null,
                      colorIndex: index,
                    )
                  : _AlbumCard(album: section.items[index]),
            ),
          ),
        ],
      ),
    );
  }
}

const double _cardSize = 150;

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album});

  final BaseItemDto album;

  @override
  Widget build(BuildContext context) {
    final rawArtist = album.albumArtists?.map((a) => a.name).whereType<String>().join(", ") ?? album.albumArtist;
    final artist = rawArtist == null ? null : formatArtistNames(rawArtist);
    return GestureDetector(
      onTap: () => openItemPage(album, Navigator.of(context)),
      child: SizedBox(
        width: _cardSize,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: _cardSize,
              child: AlbumImage(item: album, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 8),
            Text(
              album.name ?? "",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: SpotifyColors.textPrimary),
            ),
            if (artist != null)
              Text(
                artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: SpotifyColors.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}

/// Label colors of Spotify's "Mix" cards.
const _mixColors = [
  Color(0xFFD6F379),
  Color(0xFFFFC9D7),
  Color(0xFF9BD2F2),
  Color(0xFFF5B66C),
  Color(0xFFC7B9FF),
  Color(0xFFA6EFC4),
];

class _MixCard extends StatelessWidget {
  const _MixCard({required this.artist, required this.colorIndex, this.cover});

  final BaseItemDto artist;

  /// Shown instead of the artist photo when the artist has none.
  final BaseItemDto? cover;
  final int colorIndex;

  @override
  Widget build(BuildContext context) {
    final color = _mixColors[colorIndex % _mixColors.length];
    return GestureDetector(
      onTap: () async {
        FeedbackHelper.feedback(FeedbackType.selection);
        await GetIt.instance<AudioServiceHelper>().startInstantMixForItem(artist);
      },
      onLongPress: () => openItemPage(artist, Navigator.of(context)),
      child: SizedBox(
        width: _cardSize,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: _cardSize,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AlbumImage(item: cover ?? artist, borderRadius: BorderRadius.zero),
                    // colored bar with the mix name, like Spotify's mixes
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 14,
                      child: Row(
                        children: [
                          Container(width: 6, height: 28, color: color),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Container(
                              height: 28,
                              color: color,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              alignment: Alignment.centerLeft,
                              child: Text(
                                context.l10n.artistMix(artist.name ?? ""),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 13),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              artist.name ?? "",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: SpotifyColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
