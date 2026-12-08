import 'package:finamp/components/album_image.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/screens/genre_screen.dart';
import 'package:finamp/services/finamp_user_helper.dart';
import 'package:finamp/services/jellyfin_api_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';

/// Genres of the current library, used for the "Browse all" grid.
final spotifyBrowseGenresProvider = FutureProvider.autoDispose<List<BaseItemDto>>((ref) async {
  final api = GetIt.instance<JellyfinApiHelper>();
  final view = GetIt.instance<FinampUserHelper>().currentUser?.currentView;
  final genres = await api.getItems(
    parentItem: view,
    includeItemTypes: "MusicGenre",
    sortBy: "SortName",
    sortOrder: "Ascending",
    limit: 60,
  );
  return genres ?? [];
});

/// Tile colors close to the ones Spotify uses for its browse categories.
const _tileColors = <Color>[
  Color(0xFFE13300),
  Color(0xFF1E3264),
  Color(0xFF8400E7),
  Color(0xFF148A08),
  Color(0xFFDC148C),
  Color(0xFF006450),
  Color(0xFF477D95),
  Color(0xFFE8115B),
  Color(0xFF503750),
  Color(0xFFBA5D07),
  Color(0xFF0D73EC),
  Color(0xFF8D67AB),
  Color(0xFF27856A),
  Color(0xFFAF2896),
  Color(0xFF777777),
  Color(0xFF7358FF),
];

/// Spotify-style Search tab: big "Search" title, white search field and a
/// "Browse all" grid of colored genre tiles. Tapping the field starts the
/// regular Finamp search ([onStartSearch]).
class SpotifySearchPage extends ConsumerWidget {
  const SpotifySearchPage({super.key, required this.onStartSearch});

  final VoidCallback onStartSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final genres = ref.watch(spotifyBrowseGenresProvider);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: onStartSearch,
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      const Icon(TablerIcons.search, color: Colors.black, size: 26),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.l10n.searchWhatToListen,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFF535353), fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(
              context.l10n.browseAll,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: SpotifyColors.textPrimary),
            ),
          ),
        ),
        genres.when(
          loading: () => const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (e, _) => SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.all(16), child: Text(context.l10n.errorLoadingItems)),
          ),
          data: (items) => SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.75,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _GenreTile(genre: items[index], color: _tileColors[index % _tileColors.length]),
                childCount: items.length,
              ),
            ),
          ),
        ),
        // room for the mini player and the bottom navigation
        const SliverToBoxAdapter(child: SizedBox(height: 160)),
      ],
    );
  }
}

class _GenreTile extends StatelessWidget {
  const _GenreTile({required this.genre, required this.color});

  final BaseItemDto genre;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).pushNamed(GenreScreen.routeName, arguments: genre),
        child: Stack(
          children: [
            // tilted artwork in the bottom-right corner, like Spotify's category cards
            if (genre.imageId != null)
              Positioned(
                right: -14,
                bottom: -6,
                width: 72,
                height: 72,
                child: Transform.rotate(
                  angle: 0.43,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 4))],
                    ),
                    child: AlbumImage(item: genre, borderRadius: BorderRadius.circular(4)),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 40, 10),
              child: Text(
                genre.name ?? "",
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800, height: 1.15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
