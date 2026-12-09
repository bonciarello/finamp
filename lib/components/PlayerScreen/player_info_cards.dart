import 'package:finamp/components/PlayerScreen/artist_chip.dart';
import 'package:finamp/components/PlayerScreen/queue_list.dart';
import 'package:finamp/components/album_image.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/screens/artist_screen.dart';
import 'package:finamp/screens/lyrics_screen.dart';
import 'package:finamp/services/current_track_metadata_provider.dart';
import 'package:finamp/services/queue_service.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:finamp/services/process_artist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Spotify-style cards below the player controls: a lyrics preview, the
/// "About the artist" card and the next tracks in the queue.
class PlayerInfoCards extends ConsumerWidget {
  const PlayerInfoCards({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(QueueService.queueProvider);
    final track = queue?.currentTrack?.baseItem;
    if (track == null) return const SizedBox.shrink();
    final artistId = (track.albumArtists?.isNotEmpty ?? false)
        ? track.albumArtists!.first.id
        : track.artistItems?.firstOrNull?.id;
    final nextTracks = [...queue!.nextUp, ...queue.queue].take(4).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        children: [
          const _LyricsCard(),
          if (artistId != null) _ArtistCard(artistId: artistId),
          if (nextTracks.isNotEmpty)
            _Card(
              color: SpotifyColors.elevated,
              title: context.l10n.nextInQueue,
              onTap: () => showQueueBottomSheet(context, ref),
              child: Column(
                children: [
                  for (final item in nextTracks)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        children: [
                          SizedBox.square(
                            dimension: 44,
                            child: AlbumImage(item: item.baseItem, borderRadius: BorderRadius.circular(3)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 15, color: SpotifyColors.textPrimary),
                                ),
                                Text(
                                  formatArtistNames(item.item.artist ?? ""),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, color: SpotifyColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.color, required this.title, required this.child, this.onTap, this.header});

  final Color color;
  final String title;
  final Widget child;
  final VoidCallback? onTap;

  /// Optional full-width artwork shown above the title.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (header != null) header!,
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    child,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LyricsCard extends ConsumerWidget {
  const _LyricsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metadata = ref.watch(currentTrackMetadataProvider).unwrapPrevious().valueOrNull;
    final lines = (metadata?.lyrics?.lyrics ?? const <LyricLine>[])
        .map((l) => l.text?.trim() ?? "")
        .where((t) => t.isNotEmpty)
        .take(6)
        .toList();
    if (lines.isEmpty) return const SizedBox.shrink();

    return _Card(
      // Spotify tints the lyrics card with the cover color
      color: Color.lerp(ColorScheme.of(context).primary, Colors.black, 0.3)!,
      title: context.l10n.lyricsScreenButtonTitle,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const LyricsScreen(),
          settings: const RouteSettings(name: LyricsScreen.routeName),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  line,
                  style: const TextStyle(fontSize: 21, height: 1.25, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ArtistCard extends ConsumerWidget {
  const _ArtistCard({required this.artistId});

  final BaseItemId artistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artist = ref.watch(artistItemProvider(artistId)).valueOrNull;
    if (artist == null) return const SizedBox.shrink();
    final overview = artist.overview?.trim();

    return _Card(
      color: SpotifyColors.elevated,
      title: context.l10n.aboutTheArtist,
      onTap: () => Navigator.of(context).pushNamed(ArtistScreen.routeName, arguments: artist),
      header: artist.imageId == null
          ? null
          : AspectRatio(
              aspectRatio: 16 / 10,
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox.square(
                  dimension: 500,
                  child: AlbumImage(item: artist, borderRadius: BorderRadius.zero),
                ),
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              artist.name ?? "",
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
            ),
            if (overview != null && overview.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  overview,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, height: 1.35, color: SpotifyColors.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
