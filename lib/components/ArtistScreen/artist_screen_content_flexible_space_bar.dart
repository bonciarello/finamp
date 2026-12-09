import 'package:finamp/components/MusicScreen/sort_and_filter_row.dart';
import 'package:finamp/components/favorite_button.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/services/music_providers.dart';
import 'package:finamp/services/queue_service.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/models/music_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/jellyfin_models.dart';
import '../album_image.dart';

enum ArtistMenuItems {
  playNext,
  addToNextUp,
  addToQueue,
  shuffleNext,
  shuffleToNextUp,
  shuffleToQueue,
  shuffleAlbums,
  shuffleAlbumsNext,
  shuffleAlbumsToNextUp,
  shuffleAlbumsToQueue,
}

class ArtistScreenContentFlexibleSpaceBar extends ConsumerWidget {
  const ArtistScreenContentFlexibleSpaceBar({
    super.key,
    required this.parentItem,
    required this.trackCount,
    required this.albumCount,
    required this.controller,
    this.fallbackImageItem,
    this.leadingActions = const [],
  });

  /// Extra Spotify-style action icons next to the Follow pill (download, menu).
  final List<Widget> leadingActions;

  /// Shown instead of the artist photo when the artist has none.
  final BaseItemDto? fallbackImageItem;

  final BaseItemDto parentItem;
  final AsyncValue<int> trackCount;
  final int albumCount;
  final SortAndFilterController controller;

  /// Height of the artist photo area (below the status bar).
  static const double imageHeight = 300;

  /// Height of everything under the photo: meta line, action row and gaps.
  static const double belowImageHeight = 8 + 20 + 4 + 60;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sortConfig = ref.watch(resolveSortProvider(controller));
    final scheme = ColorScheme.of(context);
    final topPadding = MediaQuery.paddingOf(context).top;
    final artist = Artist(
      parentItem,
      sortConfig: sortConfig,
      type: ArtistChildType.tracks,
      library: currentLibraryPlaceholder,
    );
    final trackCountValue = trackCount.valueOrNull;

    Future<void> play({required bool shuffle}) async {
      final slice = await ref.read(getPlayableSliceProvider(item: artist, startingOffset: 0).future);
      await GetIt.instance<QueueService>().startSlicePlayback(shuffle ? slice.shuffle() : slice);
    }

    // Spotify-style artist header: full-bleed photo with the name overlaid,
    // fading into the background, then listeners-like meta and actions.
    return FlexibleSpaceBar(
      collapseMode: CollapseMode.parallax,
      background: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: imageHeight + topPadding,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: 600,
                    height: 600,
                    child: AlbumImage(
                      item: parentItem.imageId == null ? (fallbackImageItem ?? parentItem) : parentItem,
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.35),
                        Colors.transparent,
                        scheme.surface.withValues(alpha: 0.85),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 12,
                  child: Text(
                    parentItem.name ?? "",
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 46,
                      height: 1.05,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.2,
                      color: Colors.white,
                      shadows: [Shadow(color: Colors.black45, blurRadius: 12)],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 20,
                  child: Text(
                    [
                      if (trackCountValue != null) context.l10n.trackCount(trackCountValue),
                      context.l10n.albumCount(albumCount),
                    ].join(" • "),
                    style: const TextStyle(color: SpotifyColors.textSecondary, fontSize: 13.5),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 60,
                  child: Row(
                    children: [
                      SpotifyFollowButton(item: parentItem),
                      const SizedBox(width: 4),
                      ...leadingActions,
                      const Spacer(),
                      IconButton(
                        tooltip: context.l10n.shuffleButtonLabel,
                        iconSize: 28,
                        color: SpotifyColors.textSecondary,
                        icon: const Icon(TablerIcons.arrows_shuffle),
                        onPressed: () => play(shuffle: true),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: SpotifyColors.green,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => play(shuffle: false),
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
                if (sortConfig.filters.where((x) => x.type != ItemFilterType.genreFilter).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SortAndFilterRow.removeOnly(controller: controller),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
