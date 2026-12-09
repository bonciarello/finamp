import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/services/finamp_user_helper.dart';
import 'package:finamp/services/jellyfin_api_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';

/// Bumped whenever a favorite is added or removed, so the pinned rows follow the hearts.
final spotifyFavoritesVersionProvider = StateProvider<int>((ref) => 0);

/// Favorites (items with the heart) of a library section, shown pinned at its top like Spotify's
/// pinned items. Kept for the session; reloaded when a heart changes or the user/library changes.
final spotifyPinnedFavoritesProvider = FutureProvider.family<List<BaseItemDto>, ContentType>((ref, tab) async {
  if (ref.watch(finampSettingsProvider.isOffline)) return const [];
  ref.watch(spotifyFavoritesVersionProvider);
  ref.watch(FinampUserHelper.finampCurrentUserProvider.select((user) => (user?.id, user?.currentViewId)));
  final type = tab.itemType;
  if (type?.jellyfinName == null) return const [];
  final artistType = switch (tab) {
    ContentType.albumArtists => ArtistType.albumArtist,
    ContentType.performingArtists => ArtistType.artist,
    _ => null,
  };
  await Future<void>.delayed(Duration.zero); // leave the current frame before calling the server
  return await GetIt.instance<JellyfinApiHelper>().getItems(
        parentItem: GetIt.instance<FinampUserHelper>().currentUser?.currentView,
        includeItemTypes: type!.jellyfinName,
        recursive: true,
        isFavorite: true,
        sortBy: "SortName",
        artistType: artistType,
        limit: 500,
      ) ??
      const [];
});

/// Marks the rows below it as pinned, so list tiles show Spotify's green pin before their subtitle.
class SpotifyPinnedScope extends InheritedWidget {
  const SpotifyPinnedScope({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SpotifyPinnedScope>() != null;

  @override
  bool updateShouldNotify(SpotifyPinnedScope oldWidget) => false;
}

/// Spotify's small green pin (already drawn tilted, point down-left).
class SpotifyPinIcon extends StatelessWidget {
  const SpotifyPinIcon({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Icon(TablerIcons.pin_filled, size: size, color: SpotifyColors.green);
}
