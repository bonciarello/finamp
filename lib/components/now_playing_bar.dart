import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:finamp/color_schemes.g.dart';
import 'package:finamp/components/AddToPlaylistScreen/add_to_playlist_button.dart';
import 'package:finamp/components/audio_fade_progress_visualizer_container.dart';
import 'package:finamp/components/global_snackbar.dart';
import 'package:finamp/components/one_line_marquee_helper.dart';
import 'package:finamp/l10n/app_localizations.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/services/current_track_metadata_provider.dart';
import 'package:finamp/services/feedback_helper.dart';
import 'package:finamp/services/queue_service.dart';
import 'package:finamp/services/theme_provider.dart';
import 'package:finamp/services/widget_bindings_observer_provider.dart';
import 'package:finamp/menus/output_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:simple_gesture_detector/simple_gesture_detector.dart';

import '../extensions/localizations.dart';
import '../models/jellyfin_models.dart' as jellyfin_models;
import '../screens/player_screen.dart';
import '../services/current_album_image_provider.dart';
import '../services/finamp_settings_helper.dart';
import '../services/music_player_background_task.dart';
import '../services/process_artist.dart';
import 'PlayerScreen/player_buttons.dart';
import 'PlayerScreen/player_split_screen_scaffold.dart';
import 'album_image.dart';

class NowPlayingBar extends ConsumerWidget {
  const NowPlayingBar({super.key, this.safeAreaBottom = true});

  /// Set to false when something below the bar (e.g. the bottom navigation) already handles the bottom inset.
  final bool safeAreaBottom;

  static const horizontalPadding = 8.0;
  static const albumImageSize = 64.0;
  static const showPlayButtonAtEnd = false;

  BoxDecoration? getShadow(BuildContext context) => BoxDecoration(
    borderRadius: const BorderRadius.all(Radius.circular(12.0)),
    boxShadow: [
      BoxShadow(
        blurRadius: 12.0,
        spreadRadius: 8.0,
        color: Theme.brightnessOf(context) == Brightness.light
            ? darkColorScheme.surface.withValues(alpha: 0.15)
            : darkColorScheme.surface.withValues(alpha: 0.7),
      ),
    ],
  );

  Color getProgressForegroundColor(WidgetRef ref) {
    return ColorScheme.of(ref.context).primary;
  }

  Color getProgressBackgroundColor(WidgetRef ref) {
    return Color.alphaBlend(
      getProgressForegroundColor(ref).withValues(alpha: 0.75),
      // this is an approximation, the actual background has the blurred cover image
      ref.watch(brightnessProvider) == Brightness.dark ? Colors.black : Colors.white,
    );
  }

  Widget buildLoadingQueueBar(WidgetRef ref, SavedQueueState state) {
    assert(state.isRestoring);
    final progressBackgroundColor = getProgressBackgroundColor(ref).withValues(alpha: 0.5);
    var context = ref.context;
    final queueService = GetIt.instance<QueueService>();
    final retryCallback = switch (state) {
      SavedQueueState.failed => queueService.retryQueueLoad,
      SavedQueueState.failedOversized => openPlayerScreen,
      _ => null,
    };

    return SimpleGestureDetector(
      onTap: retryCallback,
      child: Dismissible(
        key: const Key("NowPlayingBar"),
        direction: retryCallback == null ? DismissDirection.down : DismissDirection.vertical,
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.down) {
            FeedbackHelper.feedback(FeedbackType.light);
            await queueService.cancelQueueLoad();
          } else if (retryCallback != null && direction == DismissDirection.up) {
            FeedbackHelper.feedback(FeedbackType.light);
            await retryCallback();
          }
          return false;
        },
        child: Padding(
          padding: const EdgeInsets.only(left: 12.0, bottom: 12.0, right: 12.0),
          child: Container(
            decoration: getShadow(ref.context),
            child: Material(
              shadowColor: ColorScheme.of(
                context,
              ).primary.withValues(alpha: Theme.brightnessOf(context) == Brightness.light ? 0.75 : 0.3),
              borderRadius: BorderRadius.circular(12.0),
              clipBehavior: Clip.antiAlias,
              color: Theme.brightnessOf(context) == Brightness.dark
                  ? IconTheme.of(context).color!.withValues(alpha: 0.1)
                  : Theme.of(context).cardColor,
              elevation: 8.0,
              child: Container(
                width: MediaQuery.widthOf(context),
                height: albumImageSize,
                padding: EdgeInsets.zero,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: ShapeDecoration(
                    color: progressBackgroundColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: albumImageSize,
                        height: albumImageSize,
                        decoration: const ShapeDecoration(shape: Border(), color: Color.fromRGBO(0, 0, 0, 0.3)),
                        child: (retryCallback != null)
                            ? const Icon(Icons.refresh, size: albumImageSize)
                            : const Center(child: CircularProgressIndicator.adaptive()),
                      ),
                      Expanded(
                        child: Container(
                          height: albumImageSize,
                          padding: const EdgeInsets.only(left: 12, right: 4),
                          alignment: Alignment.centerLeft,
                          child: Text(switch (state) {
                            SavedQueueState.loading => context.l10n.queueLoadingMessage,
                            SavedQueueState.failed => context.l10n.queueRetryMessage,
                            SavedQueueState.failedOversized => context.l10n.queueAutorestoreOversized,
                            _ => "ERROR",
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> openPlayerScreen() async {
    minimizeSplitScreen.value = false;
    await GlobalSnackbar.navigatorState?.push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (context, animation, secondaryAnimation) => const PlayerScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) {
            return child;
          }
          // Spotify: the player slides up to open and slides back down to close.
          final offsetAnimation = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ).drive(Tween(begin: const Offset(0.0, 1.0), end: Offset.zero));
          return SlideTransition(position: offsetAnimation, child: child);
        },
        settings: const RouteSettings(name: PlayerScreen.routeName),
      ),
    );
  }

  Widget buildNowPlayingBar(WidgetRef ref, FinampQueueItem currentTrack) {
    final audioHandler = GetIt.instance<MusicPlayerBackgroundTask>();
    final queueService = GetIt.instance<QueueService>();

    Duration? playbackPosition;

    final currentTrackBaseItem = currentTrack.item.extras?["itemJson"] != null
        ? jellyfin_models.BaseItemDto.fromJson(currentTrack.item.extras!["itemJson"] as Map<String, dynamic>)
        : null;
    var context = ref.context;

    // Spotify-style mini player: compact rounded card tinted with the album color,
    // small artwork, title + artist, "add" and play/pause on the right and a
    // thin progress line along the bottom edge.
    final scheme = ColorScheme.of(context);
    final barColor = Color.alphaBlend(Colors.black.withValues(alpha: 0.55), scheme.primaryContainer);
    const textColor = Colors.white;
    const miniHeight = 56.0;
    const artSize = 40.0;

    return Padding(
      padding: const EdgeInsets.only(left: 8.0, bottom: 6.0, right: 8.0),
      child: Semantics.fromProperties(
        properties: SemanticsProperties(label: AppLocalizations.of(context)!.nowPlayingBarTooltip, button: true),
        child: SimpleGestureDetector(
          onTap: () async => await openPlayerScreen(),
          child: Dismissible(
            key: const Key("NowPlayingBarDismiss"),
            direction: ref.watch(finampSettingsProvider.disableGesture)
                ? DismissDirection.none
                : DismissDirection.vertical,
            confirmDismiss: (direction) async {
              if (direction == DismissDirection.down) {
                FeedbackHelper.feedback(FeedbackType.success);
                await queueService.stopAndClearQueue();
              } else {
                await openPlayerScreen();
              }
              return false;
            },
            dismissThresholds: const {DismissDirection.up: 0.15, DismissDirection.down: 0.7},
            child: Dismissible(
              key: const Key("NowPlayingBar"),
              direction: ref.watch(finampSettingsProvider.disableGesture)
                  ? DismissDirection.none
                  : DismissDirection.horizontal,
              confirmDismiss: (direction) async {
                FeedbackHelper.feedback(FeedbackType.light);
                if (direction == DismissDirection.endToStart) {
                  await audioHandler.skipToNext();
                } else {
                  await audioHandler.skipToPrevious(forceSkip: true);
                }
                return false;
              },
              child: Material(
                color: barColor,
                borderRadius: BorderRadius.circular(8.0),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  width: MediaQuery.widthOf(context),
                  height: miniHeight,
                  child: Stack(
                    children: [
                      Row(
                        children: [
                          const SizedBox(width: 8),
                          SizedBox(
                            width: artSize,
                            height: artSize,
                            child: AlbumImage(
                              placeholderBuilder: (_) => const SizedBox.shrink(),
                              imageListenable: currentAlbumImageProvider,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                OneLineMarqueeHelper(
                                  key: ValueKey(currentTrack.item.id),
                                  text: currentTrack.item.title,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    height: 1.3,
                                    color: textColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  processArtist(currentTrack.item.artist, context),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: textColor.withValues(alpha: 0.72),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Spotify's "connect to a device" button
                          IconButton(
                            tooltip: context.l10n.outputMenuButtonTitle,
                            visualDensity: const VisualDensity(horizontal: -4),
                            color: textColor,
                            iconSize: 24,
                            icon: const Icon(TablerIcons.devices),
                            onPressed: () => showOutputMenu(context: context),
                          ),
                          AddToPlaylistButton(
                            item: currentTrackBaseItem,
                            queueItem: currentTrack,
                            color: textColor,
                            size: 26,
                            visualDensity: const VisualDensity(horizontal: -4),
                          ),
                          AudioFadeProgressVisualizerContainer(
                            key: const Key("AlbumArtAudioFadeProgressVisualizer"),
                            width: 48,
                            height: miniHeight,
                            borderRadius: BorderRadius.circular(8.0),
                            child: IconButton(
                              tooltip: AppLocalizations.of(context)!.togglePlaybackButtonTooltip,
                              onPressed: () {
                                FeedbackHelper.feedback(FeedbackType.light);
                                unawaited(audioHandler.togglePlayback());
                              },
                              color: textColor,
                              iconSize: 30,
                              icon: PlayerButtons.buildPlayPauseIcon(ref, shadow: false),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                      ),
                      // thin progress line, inset like Spotify's
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 0,
                        height: 2,
                        child: StreamBuilder<Duration>(
                          stream: AudioService.position,
                          initialData: audioHandler.playbackState.value.position,
                          builder: (context, snapshot) {
                            playbackPosition = snapshot.data;
                            final itemLength = currentTrack.item.duration;
                            final progress = (itemLength == null || itemLength.inMilliseconds == 0)
                                ? 0.0
                                : (playbackPosition?.inMilliseconds ?? 0) / itemLength.inMilliseconds;
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(1),
                              child: LinearProgressIndicator(
                                value: progress.clamp(0.0, 1.0),
                                minHeight: 2,
                                color: textColor,
                                backgroundColor: textColor.withValues(alpha: 0.25),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueService = GetIt.instance<QueueService>();

    return Hero(
      tag: "nowplaying",
      createRectTween: (from, to) => RectTween(begin: from, end: from),
      child: PlayerScreenTheme(
        // The now playing bar must be enclosed in a SafeArea at all times so that the enclosing scaffold properly adds
        // bottom padding, even if the now playing bar itself is empty.
        child: SafeArea(
          bottom: safeAreaBottom,
          // use consumer to obtain ref of correct (player screen theme) ProviderContainer
          child: Consumer(
            builder: (context, ref, child) {
              ref.listen(currentTrackMetadataProvider, (metadataOrNull, metadata) {}); // keep provider alive
              return StreamBuilder<FinampQueueInfo?>(
                stream: queueService.getQueueStream(),
                initialData: queueService.getQueue(),
                builder: (context, snapshot) {
                  // Like Spotify, no mini player until there is a track: a queue that is still restoring
                  // or failed to restore shows nothing instead of a status bar.
                  if (snapshot.hasData &&
                      !snapshot.data!.saveState.isRestoring &&
                      snapshot.data!.currentTrack != null &&
                      !usingPlayerSplitScreen) {
                    return buildNowPlayingBar(ref, snapshot.data!.currentTrack!);
                  } else {
                    return const SizedBox.shrink();
                  }
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
