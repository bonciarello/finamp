import 'dart:async';

import 'package:finamp/components/spotify_search_results.dart';
import 'package:finamp/components/spotify_skeleton.dart';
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

/// An album of the genre, used as artwork for genres that have no image of their own.
final _genreCoverProvider = FutureProvider.family<BaseItemDto?, BaseItemId>((ref, genreId) async {
  await Future<void>.delayed(Duration.zero); // leave the current frame before calling the server
  final api = GetIt.instance<JellyfinApiHelper>();
  final albums = await api.getItems(
    includeItemTypes: "MusicAlbum",
    genreFilter: genreId,
    recursive: true,
    sortBy: "Random",
    limit: 1,
  );
  return albums?.firstOrNull;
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

/// Spotify-style Search tab: white search field and a "Browse all" grid of
/// colored genre tiles. While the field is focused it shows recent searches,
/// and as soon as something is typed a single mixed list of results.
class SpotifySearchPage extends ConsumerStatefulWidget {
  const SpotifySearchPage({super.key});

  @override
  ConsumerState<SpotifySearchPage> createState() => _SpotifySearchPageState();
}

class _SpotifySearchPageState extends ConsumerState<SpotifySearchPage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _query = "";

  bool get _active => _focus.hasFocus || _controller.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _close() {
    _controller.clear();
    _focus.unfocus();
    setState(() => _query = "");
  }

  @override
  Widget build(BuildContext context) {
    final field = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: _active ? SpotifyColors.highlight : Colors.white,
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 48,
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  textInputAction: TextInputAction.search,
                  cursorColor: SpotifyColors.green,
                  style: TextStyle(
                    color: _active ? Colors.white : Colors.black,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  onChanged: (value) {
                    setState(() {}); // update the clear button
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 350), () {
                      if (mounted) setState(() => _query = value);
                    });
                  },
                  onSubmitted: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    hintText: context.l10n.searchWhatToListen,
                    hintStyle: TextStyle(
                      color: _active ? SpotifyColors.textSecondary : const Color(0xFF535353),
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    prefixIcon: Icon(TablerIcons.search, color: _active ? Colors.white : Colors.black, size: 24),
                    suffixIcon: _controller.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(TablerIcons.x, color: Colors.white, size: 20),
                            onPressed: () {
                              _controller.clear();
                              setState(() => _query = "");
                            },
                          ),
                  ),
                ),
              ),
            ),
          ),
          if (_active) TextButton(onPressed: _close, child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
        ],
      ),
    );

    return PopScope(
      canPop: !_active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      // keep the field at the same place in the tree so it keeps focus and keyboard
      child: Column(
        children: [
          field,
          Expanded(child: _active ? SpotifySearchResultsView(query: _query) : _buildBrowse(context)),
        ],
      ),
    );
  }

  Widget _buildBrowse(BuildContext context) {
    final genres = ref.watch(spotifyBrowseGenresProvider);
    return CustomScrollView(
      slivers: [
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
          loading: () => const SliverToBoxAdapter(child: SpotifyTileGridSkeleton()),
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

class _GenreTile extends ConsumerWidget {
  const _GenreTile({required this.genre, required this.color});

  final BaseItemDto genre;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artwork = genre.imageId != null ? genre : ref.watch(_genreCoverProvider(genre.id)).valueOrNull;
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).pushNamed(GenreScreen.routeName, arguments: genre),
        child: Stack(
          children: [
            // tilted artwork in the bottom-right corner, like Spotify's category cards
            if (artwork != null)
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
                    child: AlbumImage(item: artwork, borderRadius: BorderRadius.circular(4)),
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

/// Round profile picture of the current user, like the one in Spotify's top bars.
/// Tapping it opens the side menu.
class SpotifyProfileAvatar extends ConsumerWidget {
  const SpotifyProfileAvatar({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(UserInfoProviders.currentUserInfoProvider).valueOrNull?.jellyfinUser;
    final finampUser = GetIt.instance<FinampUserHelper>().currentUser;
    final Widget image = (user?.primaryImageTag != null && finampUser != null)
        ? Image.network(
            GetIt.instance<JellyfinApiHelper>()
                .getUserImageUrl(baseUrl: Uri.parse(finampUser.baseURL), user: user!)
                .toString(),
            width: size,
            height: size,
            fit: BoxFit.cover,
          )
        : Container(
            width: size,
            height: size,
            color: SpotifyColors.highlight,
            alignment: Alignment.center,
            child: Text(
              (user?.name ?? "?").characters.first.toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.black),
            ),
          );
    return GestureDetector(
      onTap: () => Scaffold.maybeOf(context)?.openDrawer(),
      child: ClipOval(child: image),
    );
  }
}
