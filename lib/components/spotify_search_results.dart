import 'dart:convert';

import 'package:finamp/components/album_image.dart';
import 'package:finamp/components/spotify_skeleton.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/menus/track_menu.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/services/item_helper.dart';
import 'package:finamp/services/jellyfin_api_helper.dart';
import 'package:finamp/services/queue_service.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:finamp/services/process_artist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_ce/hive.dart';

/// What Spotify's result chips filter on.
enum SpotifySearchFilter { all, tracks, artists, albums, playlists }

/// Results of one query, all item types at once.
class SpotifySearchResults {
  const SpotifySearchResults({
    required this.tracks,
    required this.artists,
    required this.albums,
    required this.playlists,
    this.covers = const {},
  });

  final Map<BaseItemId, BaseItemDto> covers;
  final List<BaseItemDto> tracks;
  final List<BaseItemDto> artists;
  final List<BaseItemDto> albums;
  final List<BaseItemDto> playlists;

  bool get isEmpty => tracks.isEmpty && artists.isEmpty && albums.isEmpty && playlists.isEmpty;

  /// Spotify's "top result": an artist whose name matches, else the best track, album or playlist.
  BaseItemDto? topResult(String query) {
    final q = query.trim().toLowerCase();
    final exactArtist = artists.where((a) => (a.name ?? "").toLowerCase() == q).firstOrNull;
    if (exactArtist != null) return exactArtist;
    final startsArtist = artists.where((a) => (a.name ?? "").toLowerCase().startsWith(q)).firstOrNull;
    return startsArtist ?? tracks.firstOrNull ?? albums.firstOrNull ?? artists.firstOrNull ?? playlists.firstOrNull;
  }
}

/// Searches tracks, artists, albums and playlists in parallel, like Spotify's unified search.
final spotifySearchProvider = FutureProvider.autoDispose.family<SpotifySearchResults, String>((ref, query) async {
  await Future<void>.delayed(Duration.zero); // leave the current frame before calling the server
  final api = GetIt.instance<JellyfinApiHelper>();
  Future<List<BaseItemDto>> search(String type, {int limit = 20, ArtistType? artistType}) async =>
      await api.getItems(
        includeItemTypes: type,
        searchTerm: query,
        recursive: true,
        limit: limit,
        artistType: artistType,
      ) ??
      [];
  final results = await Future.wait([
    search("Audio"),
    // album artists: clean names instead of "A/B/C" track-artist combinations
    search("MusicArtist", artistType: ArtistType.albumArtist),
    search("MusicAlbum"),
    search("Playlist"),
  ]);
  // artwork for artists without a photo: one of their albums (like Spotify always shows a picture)
  final covers = <BaseItemId, BaseItemDto>{};
  await Future.wait(
    results[1].where((a) => a.imageId == null).take(6).map((artist) async {
      try {
        final albums = await api.getItems(
          parentItem: artist,
          includeItemTypes: "MusicAlbum",
          recursive: true,
          limit: 1,
        );
        if (albums?.firstOrNull != null) covers[artist.id] = albums!.first;
      } catch (_) {}
    }),
  );
  return SpotifySearchResults(
    tracks: results[0],
    artists: results[1],
    albums: results[2],
    playlists: results[3],
    covers: covers,
  );
});

/// Artwork to show for [item]: its own image, or the stand-in album for artists without one.
BaseItemDto artworkFor(BaseItemDto item, Map<BaseItemId, BaseItemDto> covers) =>
    item.imageId == null ? (covers[item.id] ?? item) : item;

/// Items the user opened from search, most recent first (Spotify's "Recent searches").
class SpotifyRecentSearches {
  static const _boxName = "SpotifyRecentSearches";
  static const _max = 15;

  static Future<Box<String>> _box() async =>
      Hive.isBoxOpen(_boxName) ? Hive.box<String>(_boxName) : await Hive.openBox<String>(_boxName);

  static Future<List<BaseItemDto>> load() async {
    final box = await _box();
    final entries = box.toMap().entries.toList()..sort((a, b) => (b.key as String).compareTo(a.key as String));
    return [
      for (final e in entries)
        if (_decode(e.value) case final item?) item,
    ];
  }

  static BaseItemDto? _decode(String value) {
    try {
      return BaseItemDto.fromJson(jsonDecode(value) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<void> add(BaseItemDto item) async {
    final box = await _box();
    // one entry per item, keyed by time so the newest comes first
    for (final e in box.toMap().entries.toList()) {
      if (_decode(e.value)?.id == item.id) await box.delete(e.key);
    }
    await box.put(DateTime.now().millisecondsSinceEpoch.toString().padLeft(16, "0"), jsonEncode(item.toJson()));
    final keys = box.keys.cast<String>().toList()..sort();
    while (keys.length > _max) {
      await box.delete(keys.removeAt(0));
    }
  }

  static Future<void> remove(BaseItemDto item) async {
    final box = await _box();
    for (final e in box.toMap().entries.toList()) {
      if (_decode(e.value)?.id == item.id) await box.delete(e.key);
    }
  }

  static Future<void> clear() async => (await _box()).clear();
}

final spotifyRecentSearchesProvider = FutureProvider.autoDispose<List<BaseItemDto>>(
  (ref) => SpotifyRecentSearches.load(),
);

/// Body of the Search tab while typing: result chips plus a single mixed list,
/// or the recent searches when the field is still empty.
class SpotifySearchResultsView extends ConsumerStatefulWidget {
  const SpotifySearchResultsView({super.key, required this.query});

  final String query;

  @override
  ConsumerState<SpotifySearchResultsView> createState() => _SpotifySearchResultsViewState();
}

class _SpotifySearchResultsViewState extends ConsumerState<SpotifySearchResultsView> {
  SpotifySearchFilter filter = SpotifySearchFilter.all;

  Future<void> _open(BaseItemDto item, {List<BaseItemDto>? trackContext}) async {
    await SpotifyRecentSearches.add(item);
    ref.invalidate(spotifyRecentSearchesProvider);
    if (!mounted) return;
    if (BaseItemDtoType.fromItem(item) == BaseItemDtoType.track) {
      // Spotify plays the tapped song right away
      final tracks = trackContext ?? [item];
      await GetIt.instance<QueueService>().startPlayback(
        items: tracks,
        startingIndex: tracks.indexWhere((t) => t.id == item.id).clamp(0, tracks.length - 1),
        source: QueueItemSource.rawId(
          type: QueueItemSourceType.filteredList,
          name: QueueItemSourceName(type: QueueItemSourceNameType.preTranslated, pretranslatedName: widget.query),
          id: "spotify-search",
        ),
      );
    } else {
      openItemPage(item, Navigator.of(context));
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = widget.query.trim();
    if (query.isEmpty) return _buildRecents(context);

    final async = ref.watch(spotifySearchProvider(query));
    return Column(
      children: [
        _buildChips(context),
        Expanded(
          child: async.when(
            loading: () => const SpotifyListSkeleton(),
            error: (e, _) => Center(child: Text(context.l10n.errorLoadingItems)),
            data: (results) {
              _covers = results.covers;
              if (results.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    context.l10n.searchNoResults(query),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                );
              }
              final rows = <Widget>[];
              switch (filter) {
                case SpotifySearchFilter.all:
                  final top = results.topResult(query);
                  if (top != null)
                    rows.add(
                      _TopResult(
                        item: top,
                        artwork: artworkFor(top, results.covers),
                        onTap: () => _open(top, trackContext: results.tracks),
                      ),
                    );
                  for (final t in results.tracks.where((t) => t.id != top?.id).take(4)) {
                    rows.add(_row(t, trackContext: results.tracks));
                  }
                  for (final a in results.artists.where((a) => a.id != top?.id).take(3)) {
                    rows.add(_row(a));
                  }
                  for (final a in results.albums.where((a) => a.id != top?.id).take(3)) {
                    rows.add(_row(a));
                  }
                  for (final p in results.playlists.where((p) => p.id != top?.id).take(3)) {
                    rows.add(_row(p));
                  }
                case SpotifySearchFilter.tracks:
                  rows.addAll(results.tracks.map((t) => _row(t, trackContext: results.tracks)));
                case SpotifySearchFilter.artists:
                  rows.addAll(results.artists.map(_row));
                case SpotifySearchFilter.albums:
                  rows.addAll(results.albums.map(_row));
                case SpotifySearchFilter.playlists:
                  rows.addAll(results.playlists.map(_row));
              }
              return ListView(padding: const EdgeInsets.only(bottom: 180), children: rows);
            },
          ),
        ),
      ],
    );
  }

  /// Stand-in artwork for artists without a photo, from the latest results.
  Map<BaseItemId, BaseItemDto> _covers = const {};

  Widget _row(BaseItemDto item, {List<BaseItemDto>? trackContext}) => _ResultRow(
    item: item,
    artwork: artworkFor(item, _covers),
    onTap: () => _open(item, trackContext: trackContext),
  );

  Widget _buildChips(BuildContext context) {
    final labels = {
      SpotifySearchFilter.all: context.l10n.searchFilterAll,
      SpotifySearchFilter.tracks: context.l10n.tracks,
      SpotifySearchFilter.artists: context.l10n.artists,
      SpotifySearchFilter.albums: context.l10n.albums,
      SpotifySearchFilter.playlists: context.l10n.playlists,
    };
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        children: [
          for (final entry in labels.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(entry.value),
                selected: filter == entry.key,
                onSelected: (_) => setState(() => filter = entry.key),
                labelStyle: TextStyle(
                  color: filter == entry.key ? Colors.black : SpotifyColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecents(BuildContext context) {
    final recents = ref.watch(spotifyRecentSearchesProvider).valueOrNull ?? const [];
    if (recents.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(32, 80, 32, 0),
        child: Column(
          children: [
            Text(
              context.l10n.searchEmptyTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.searchEmptySubtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: SpotifyColors.textSecondary),
            ),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 180),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(context.l10n.recentSearches, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ),
        for (final item in recents)
          _ResultRow(
            item: item,
            onTap: () => _open(item),
            trailing: IconButton(
              icon: const Icon(TablerIcons.x, size: 20, color: SpotifyColors.textSecondary),
              onPressed: () async {
                await SpotifyRecentSearches.remove(item);
                ref.invalidate(spotifyRecentSearchesProvider);
              },
            ),
          ),
        Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: OutlinedButton(
              onPressed: () async {
                await SpotifyRecentSearches.clear();
                ref.invalidate(spotifyRecentSearchesProvider);
              },
              child: Text(context.l10n.clearRecentSearches),
            ),
          ),
        ),
      ],
    );
  }
}

String _typeLabel(BuildContext context, BaseItemDto item) => switch (BaseItemDtoType.fromItem(item)) {
  BaseItemDtoType.track => context.l10n.searchTypeTrack,
  BaseItemDtoType.album => context.l10n.album,
  BaseItemDtoType.artist => context.l10n.artist,
  BaseItemDtoType.playlist => "Playlist",
  BaseItemDtoType.genre => context.l10n.genres,
  _ => "",
};

String? _artistsOf(BaseItemDto item) {
  final names = (item.artists?.isNotEmpty ?? false)
      ? item.artists!
      : item.albumArtists?.map((a) => a.name).whereType<String>().toList() ?? const <String>[];
  final joined = names.isEmpty ? item.albumArtist : names.join(", ");
  return joined == null ? null : formatArtistNames(joined);
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.item, required this.onTap, this.trailing, this.artwork});

  final BaseItemDto item;
  final BaseItemDto? artwork;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final type = BaseItemDtoType.fromItem(item);
    final isArtist = type == BaseItemDtoType.artist;
    final subtitle = [
      _typeLabel(context, item),
      if (!isArtist && type != BaseItemDtoType.playlist) _artistsOf(item),
    ].whereType<String>().where((s) => s.isNotEmpty).join(" • ");
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 52,
              child: AlbumImage(item: item, borderRadius: BorderRadius.circular(isArtist ? 999 : 3)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _displayName(item),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, color: SpotifyColors.textPrimary),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: SpotifyColors.textSecondary),
                  ),
                ],
              ),
            ),
            trailing ??
                (type == BaseItemDtoType.track
                    ? IconButton(
                        icon: const Icon(TablerIcons.dots_vertical, color: SpotifyColors.textSecondary),
                        onPressed: () => showModalTrackMenu(context: context, item: item),
                      )
                    : const SizedBox(width: 12)),
          ],
        ),
      ),
    );
  }
}

class _TopResult extends StatelessWidget {
  const _TopResult({required this.item, required this.onTap, this.artwork});

  final BaseItemDto item;
  final BaseItemDto? artwork;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isArtist = BaseItemDtoType.fromItem(item) == BaseItemDtoType.artist;
    final artists = isArtist ? null : _artistsOf(item);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Material(
        color: SpotifyColors.elevated,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox.square(
                  dimension: 92,
                  child: AlbumImage(item: artwork ?? item, borderRadius: BorderRadius.circular(isArtist ? 999 : 4)),
                ),
                const SizedBox(height: 14),
                Text(
                  _displayName(item),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                ),
                const SizedBox(height: 4),
                Text(
                  [_typeLabel(context, item), artists].whereType<String>().where((s) => s.isNotEmpty).join(" • "),
                  style: const TextStyle(fontSize: 13, color: SpotifyColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Item name as shown in results; artist entities named "A/B" read "A, B".
String _displayName(BaseItemDto item) =>
    BaseItemDtoType.fromItem(item) == BaseItemDtoType.artist ? formatArtistNames(item.name ?? "") : (item.name ?? "");
