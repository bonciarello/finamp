import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:finamp/components/PlayerScreen/player_buttons.dart';
import 'package:finamp/components/album_image.dart';
import 'package:finamp/components/global_snackbar.dart';
import 'package:finamp/components/now_playing_bar.dart';
import 'package:finamp/components/spotify_bottom_nav_bar.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/menus/output_menu.dart';
import 'package:finamp/screens/lyrics_screen.dart';
import 'package:finamp/screens/music_screen.dart';
import 'package:finamp/screens/player_screen.dart';
import 'package:finamp/services/current_album_image_provider.dart';
import 'package:finamp/services/feedback_helper.dart';
import 'package:finamp/services/music_player_background_task.dart';
import 'package:finamp/services/process_artist.dart';
import 'package:finamp/services/queue_service.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';

/// Minimum width (dp) for Spotify's large-screen layout (unfolded foldables, tablets, landscape).
const double spotifyWideBreakpoint = 840;

/// Width of the left navigation column.
const double _sideNavWidth = 264;

/// True while the full-screen player (or lyrics) is on top: the side column then hides,
/// like on Spotify where the player covers the whole screen.
final ValueNotifier<bool> spotifyPlayerRouteOpen = ValueNotifier(false);

/// Tracks the player routes to drive [spotifyPlayerRouteOpen].
class SpotifyPlayerRouteObserver extends NavigatorObserver {
  final _open = <Route<dynamic>>{};

  bool _isPlayerRoute(Route<dynamic>? route) =>
      route?.settings.name == PlayerScreen.routeName || route?.settings.name == LyricsScreen.routeName;

  void _update() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => spotifyPlayerRouteOpen.value = _open.isNotEmpty);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isPlayerRoute(route)) _open.add(route);
    _update();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _open.remove(route);
    _update();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _open.remove(route);
    _update();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _open.remove(oldRoute);
    if (_isPlayerRoute(newRoute)) _open.add(newRoute!);
    _update();
  }
}

/// Tells pages whether they are shown inside the large-screen shell
/// (then they must not draw their own bottom navigation / mini player).
class SpotifyWideScope extends InheritedWidget {
  const SpotifyWideScope({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SpotifyWideScope>() != null;

  @override
  bool updateShouldNotify(SpotifyWideScope oldWidget) => false;
}

/// Spotify's large-screen layout: navigation column on the left with the
/// now-playing card at its bottom, pages on the right. Below
/// [spotifyWideBreakpoint] the app is shown unchanged (bottom navigation).
class SpotifyWideShell extends StatelessWidget {
  const SpotifyWideShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < spotifyWideBreakpoint) return child;
        return ValueListenableBuilder(
          valueListenable: spotifyPlayerRouteOpen,
          builder: (context, playerOpen, _) {
            return ColoredBox(
              color: Colors.black,
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: playerOpen ? 0 : _sideNavWidth,
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.centerLeft,
                        minWidth: _sideNavWidth,
                        maxWidth: _sideNavWidth,
                        // the column sits outside the Navigator: give it its own Material
                        // (ink, text styles) and Overlay (tooltips)
                        child: Material(
                          color: Colors.black,
                          child: Overlay(initialEntries: [OverlayEntry(builder: (_) => const _SpotifySideNav())]),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: MediaQuery.removePadding(
                      context: context,
                      removeLeft: !playerOpen,
                      child: SpotifyWideScope(child: child),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _SpotifySideNav extends StatelessWidget {
  const _SpotifySideNav();

  void _go(SpotifyNavDestination destination) {
    final navigator = GlobalSnackbar.navigatorState;
    if (navigator == null) return;
    if (destination == SpotifyNavDestination.create) {
      unawaited(showSpotifyCreateSheet(navigator.context));
      return;
    }
    navigator.popUntil((route) => route.settings.name == MusicScreen.routeName || route.isFirst);
    spotifyNavRequest.value = null;
    spotifyNavRequest.value = destination;
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      (SpotifyNavDestination.home, context.l10n.home),
      (SpotifyNavDestination.search, context.l10n.navSearch),
      (SpotifyNavDestination.library, context.l10n.navYourLibrary),
      (SpotifyNavDestination.create, context.l10n.navCreate),
    ];
    return SafeArea(
      right: false,
      // fills the height on tall screens (card at the bottom), scrolls on short ones
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ValueListenableBuilder(
                    valueListenable: spotifyNavCurrent,
                    builder: (context, current, _) => Column(
                      children: [
                        for (final (dest, label) in items)
                          Opacity(
                            opacity: spotifyNavEnabled(dest) ? 1 : 0.4,
                            child: _SideNavItem(
                              destination: dest,
                              label: label,
                              selected: dest == current,
                              onTap: spotifyNavEnabled(dest) ? () => _go(dest) : null,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 12),
                  const _SideNowPlayingCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SideNavItem extends StatelessWidget {
  const _SideNavItem({required this.destination, required this.label, required this.selected, required this.onTap});

  final SpotifyNavDestination destination;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? SpotifyColors.textPrimary : SpotifyColors.textSecondary;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            SpotifyNavIcon(destination: destination, active: selected, color: color, size: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Spotify's now-playing card at the bottom of the side column.
class _SideNowPlayingCard extends ConsumerWidget {
  const _SideNowPlayingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(QueueService.queueProvider)?.currentTrack;
    final audioHandler = GetIt.instance<MusicPlayerBackgroundTask>();
    return Material(
      color: SpotifyColors.elevated,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: current == null ? null : () => NowPlayingBar.openPlayerScreen(),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  SizedBox.square(
                    dimension: 52,
                    child: current == null
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              color: SpotifyColors.highlight,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Icon(TablerIcons.music, color: SpotifyColors.textSecondary),
                          )
                        : AlbumImage(
                            imageListenable: currentAlbumImageProvider,
                            borderRadius: BorderRadius.circular(4),
                            placeholderBuilder: (_) => const SizedBox.shrink(),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          current?.item.title ?? context.l10n.spotifyNothingPlaying,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        if (current != null)
                          Text(
                            processArtist(current.item.artist, context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, color: SpotifyColors.textSecondary),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (current != null) ...[
                const SizedBox(height: 10),
                StreamBuilder<Duration>(
                  stream: AudioService.position,
                  initialData: audioHandler.playbackState.value.position,
                  builder: (context, snapshot) {
                    final total = current.item.duration?.inMilliseconds ?? 0;
                    final value = total == 0 ? 0.0 : (snapshot.data?.inMilliseconds ?? 0) / total;
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: value.clamp(0.0, 1.0),
                        minHeight: 3,
                        color: Colors.white,
                        backgroundColor: Colors.white24,
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: context.l10n.playerDevices,
                    color: SpotifyColors.textSecondary,
                    icon: const Icon(TablerIcons.devices),
                    onPressed: () => showOutputMenu(context: GlobalSnackbar.navigatorState?.context ?? context),
                  ),
                  Material(
                    color: current == null ? SpotifyColors.highlight : Colors.white,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: current == null
                          ? null
                          : () {
                              FeedbackHelper.feedback(FeedbackType.light);
                              unawaited(audioHandler.togglePlayback());
                            },
                      child: SizedBox.square(
                        dimension: 44,
                        child: IconTheme.merge(
                          data: IconThemeData(color: current == null ? SpotifyColors.textSecondary : Colors.black),
                          child: Center(child: PlayerButtons.buildPlayPauseIcon(ref, shadow: false)),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.skipToNextTrackButtonTooltip,
                    color: current == null ? SpotifyColors.textSubdued : Colors.white,
                    icon: const Icon(TablerIcons.player_skip_forward_filled),
                    onPressed: current == null ? null : () => audioHandler.skipToNext(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
