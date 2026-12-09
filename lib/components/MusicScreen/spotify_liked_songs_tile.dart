import 'package:finamp/components/spotify_download_button.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/screens/music_screen.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

/// Spotify's pinned "Liked Songs" entry at the top of the library playlists:
/// opens the user's favorite tracks.
class SpotifyLikedSongsTile extends StatelessWidget {
  const SpotifyLikedSongsTile({super.key});

  static void open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<MusicScreen>(
        builder: (context) => MusicScreen(
          singleTabConfig: HomeScreenSectionConfiguration(
            base: TabsHomeSection(libraryId: currentLibraryPlaceholder, contentType: ContentType.tracks),
            sortConfig: SortAndFilterConfiguration.defaultSort.copyWith(favoriteFilter: true),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => open(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(spotifyRowSidePadding, 8, 4, 8),
        child: Row(
          children: [
            Container(
              width: spotifyRowArtworkSize,
              height: spotifyRowArtworkSize,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF450AF5), Color(0xFFC4EFD9)],
                ),
              ),
              child: const Icon(TablerIcons.heart_filled, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.likedSongs,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, color: SpotifyColors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(TablerIcons.pin_filled, size: 14, color: SpotifyColors.green),
                      const SizedBox(width: 4),
                      Text("Playlist", style: const TextStyle(fontSize: 13, color: SpotifyColors.textSecondary)),
                    ],
                  ),
                ],
              ),
            ),
            // Spotify lets you download Liked Songs: Finamp's "favorites" collection
            SpotifyDownloadButton(
              size: 24,
              stub: DownloadStub.fromFinampCollection(FinampCollection(type: FinampCollectionType.favorites)),
            ),
          ],
        ),
      ),
    );
  }
}
