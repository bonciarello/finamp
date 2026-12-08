import 'package:finamp/components/MusicScreen/sort_and_filter_row.dart';
import 'package:finamp/components/PlayerScreen/artist_chip.dart';
import 'package:finamp/components/PlayerScreen/genre_chip.dart';
import 'package:finamp/l10n/app_localizations.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/services/datetime_helper.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../extensions/localizations.dart';
import '../../models/jellyfin_models.dart';
import '../icon_and_text.dart';
import '../print_duration.dart';

class ItemInfo extends ConsumerWidget {
  const ItemInfo({super.key, required this.item, required this.itemTracks, this.sortConfigController});

  final BaseItemDto item;
  final List<BaseItemDto>? itemTracks;
  final SortAndFilterController? sortConfigController;

  // TODO: see if there's a way to expand this column to the row that it's in
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(finampSettingsProvider.isOffline);
    final tracks = itemTracks ?? [];
    final itemTracksCount = tracks.length;
    final trackCountString = (tracks.length == item.childCount || !isOffline)
        ? AppLocalizations.of(context)!.trackCount(itemTracksCount)
        : AppLocalizations.of(context)!.offlineTrackCount(item.childCount!, itemTracksCount);
    final trackDurationString = tracks.length == item.childCount
        ? "$trackCountString (${printDuration(item.runTimeTicksDuration())})"
        : "$trackCountString (${printDuration(tracks.map((t) => t.runTimeTicksDuration()).whereType<Duration>().fold<Duration>(Duration.zero, (sum, dur) => sum + dur))})";

    final isPlaylist = BaseItemDtoType.fromItem(item) == BaseItemDtoType.playlist;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // The title is shown in the Spotify-style header above.
        if (!isPlaylist) ArtistChips(baseItem: item, artistType: ArtistType.albumArtist),
        IconAndText(
          iconData: Icons.music_note,
          textSpan: TextSpan(text: itemTracks == null ? context.l10n.loading : trackDurationString),
        ),
        if (!isPlaylist)
          IconAndText(
            iconData: Icons.event,
            textSpan: TextSpan(text: ReleaseDateHelper.autoFormat(item) ?? AppLocalizations.of(context)!.noReleaseDate),
          ),
        Row(
          children: [
            Expanded(
              child: GenreIconAndText(parent: item, sortConfigController: sortConfigController),
            ),
          ],
        ),
      ],
    );
  }
}
