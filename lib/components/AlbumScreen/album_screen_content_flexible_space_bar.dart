import 'package:finamp/components/PlayerScreen/artist_chip.dart';
import 'package:finamp/components/print_duration.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/services/datetime_helper.dart';
import 'package:finamp/services/queue_service.dart';
import 'package:finamp/services/theme_provider.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';
import 'package:finamp/components/MusicScreen/sort_and_filter_row.dart';
import 'package:finamp/components/album_image.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AlbumMenuItems {
  addFavorite,
  removeFavorite,
  addToMixList,
  removeFromMixList,
  playNext,
  addToNextUp,
  shuffleNext,
  shuffleToNextUp,
  addToQueue,
  shuffleToQueue,
}

class AlbumScreenContentFlexibleSpaceBar extends ConsumerWidget {
  const AlbumScreenContentFlexibleSpaceBar({
    super.key,
    required this.parentItem,
    required this.items,
    required this.controller,
    this.leadingActions = const [],
  });

  /// Spotify-style action icons left of shuffle/play (save, download, menu).
  final List<Widget> leadingActions;
  final BaseItemDto parentItem;
  final List<BaseItemDto>? items;
  final SortAndFilterController controller;

  static const double artSize = 230;
  static const double _artistRowHeight = 30;

  /// artwork + gap + title + (artists) + meta line + gap + actions row
  static double headerContentHeight({required bool isPlaylist}) =>
      artSize + 16 + 33 + (isPlaylist ? 0 : _artistRowHeight) + 2 + 18 + 6 + 60;

  Future<void> _play(FinampPlaybackOrder order) => GetIt.instance<QueueService>().startPlayback(
    items: items!,
    source: QueueItemSource.fromBaseItem(parentItem),
    order: order,
  );

  /// "Album • 1999 • 5 tracks (18:18)", like Spotify's grey subtitle line.
  String _metaLine(BuildContext context) {
    final isPlaylist = BaseItemDtoType.fromItem(parentItem) == BaseItemDtoType.playlist;
    final count = items?.length ?? parentItem.childCount ?? 0;
    final duration = items == null
        ? parentItem.runTimeTicksDuration()
        : items!
              .map((t) => t.runTimeTicksDuration())
              .whereType<Duration>()
              .fold<Duration>(Duration.zero, (a, b) => a + b);
    return [
      isPlaylist ? "Playlist" : context.l10n.album,
      if (!isPlaylist) ReleaseDateHelper.autoFormat(parentItem),
      "${context.l10n.trackCount(count)}${duration == null ? "" : " (${printDuration(duration)})"}",
    ].whereType<String>().join(" • ");
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = ColorScheme.of(context);
    final isPlaylist = BaseItemDtoType.fromItem(parentItem) == BaseItemDtoType.playlist;
    // Spotify-style header: album-tinted gradient fading into the background,
    // big centered artwork, bold left-aligned title, metadata, then actions.
    final albumColor = ref.watch(finampThemeProvider(ThemeInfo(parentItem))).primary;
    final gradientTop = Color.lerp(albumColor, Colors.black, 0.35)!;

    return FlexibleSpaceBar(
      background: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [gradientTop, scheme.surface],
            stops: const [0.0, 0.75],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 8))],
                      ),
                      child: SizedBox(
                        height: AlbumScreenContentFlexibleSpaceBar.artSize,
                        width: AlbumScreenContentFlexibleSpaceBar.artSize,
                        child: AlbumImage(item: parentItem, tapToZoom: true, borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    parentItem.name ?? "",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 26,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: Colors.white,
                    ),
                  ),
                  // Spotify: artist (with picture) under the title, then the grey meta line
                  if (!isPlaylist)
                    SizedBox(
                      height: AlbumScreenContentFlexibleSpaceBar._artistRowHeight,
                      child: Transform.translate(
                        offset: const Offset(-6, 0),
                        child: ArtistChips(
                          baseItem: parentItem,
                          artistType: ArtistType.albumArtist,
                          backgroundColor: Colors.transparent,
                          color: SpotifyColors.textPrimary,
                        ),
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    _metaLine(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: SpotifyColors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 60,
                    child: Row(
                      children: [
                        // icons start on the text edge (IconButton glyphs sit 8–12dp inside)
                        Transform.translate(
                          offset: const Offset(-10, 0),
                          child: Row(mainAxisSize: MainAxisSize.min, children: leadingActions),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: context.l10n.shuffleAll,
                          iconSize: 28,
                          color: SpotifyColors.textSecondary,
                          icon: const Icon(TablerIcons.arrows_shuffle),
                          onPressed: items == null || items!.isEmpty ? null : () => _play(FinampPlaybackOrder.shuffled),
                        ),
                        const SizedBox(width: 8),
                        // Spotify's signature big green play button
                        Material(
                          color: SpotifyColors.green,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: items == null || items!.isEmpty ? null : () => _play(FinampPlaybackOrder.linear),
                            child: const SizedBox(
                              width: 56,
                              height: 56,
                              child: Icon(TablerIcons.player_play_filled, color: Colors.black, size: 28),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isPlaylist) ...[
                    const SizedBox(height: 10),
                    SortAndFilterRow(contentType: ContentType.inPlaylistOrAlbum, controller: controller),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
