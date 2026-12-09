import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:balanced_text/balanced_text.dart';
import 'package:finamp/components/Buttons/simple_button.dart';
import 'package:finamp/components/PlayerScreen/control_area.dart';
import 'package:finamp/components/PlayerScreen/player_screen_album_image.dart';
import 'package:finamp/components/PlayerScreen/player_screen_appbar_title.dart';
import 'package:finamp/components/PlayerScreen/player_split_screen_scaffold.dart';
import 'package:finamp/components/PlayerScreen/queue_list.dart';
import 'package:finamp/components/PlayerScreen/track_name_content.dart';
import 'package:finamp/components/finamp_app_bar_back_button.dart';
import 'package:finamp/components/global_snackbar.dart';
import 'package:finamp/extensions/text_scaler.dart';
import 'package:finamp/l10n/app_localizations.dart';
import 'package:finamp/menus/output_menu.dart';
import 'package:finamp/menus/playlist_actions_menu.dart';
import 'package:finamp/menus/track_menu.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/screens/lyrics_screen.dart';
import 'package:finamp/services/current_track_metadata_provider.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/services/music_player_background_task.dart';
import 'package:finamp/services/queue_service.dart';
import 'package:finamp/services/theme_provider.dart';
import 'package:finamp/utils/platform_helper.dart';
import 'package:finamp/components/PlayerScreen/player_buttons_more.dart';
import 'package:finamp/components/PlayerScreen/player_info_cards.dart';
import 'package:finamp/components/AddToPlaylistScreen/add_to_playlist_button.dart';
import 'package:finamp/components/PlayerScreen/player_buttons.dart';
import 'package:finamp/services/process_artist.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';
import 'package:simple_gesture_detector/simple_gesture_detector.dart';

import '../extensions/localizations.dart';
import '../menus/components/icon_button_with_semantics.dart';

const double _defaultToolbarHeight = 53.0;
const int _defaultMaxToolbarLines = 2;

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  static const routeName = "/nowplaying";

  @override
  Widget build(BuildContext context) {
    final queueService = GetIt.instance<QueueService>();

    // close the player screen if the queue is empty
    StreamSubscription<FinampQueueInfo?>? listener;
    listener = queueService.getQueueStream().listen((currentQueue) {
      if (!context.mounted) {
        listener?.cancel();
        return;
      }
      if ((currentQueue == null || (currentQueue.currentTrack == null && !currentQueue.saveState.isRestoring)) &&
          context.mounted) {
        Navigator.of(context).popUntil((route) {
          return ![
            PlayerScreen.routeName,
            QueueList.routeName,
            TrackMenu.routeName,
            playlistActionsMenuRouteName,
            LyricsScreen.routeName,
          ].contains(route.settings.name);
        });
      }
    });

    return PlayerScreenTheme(
      child: StreamBuilder<FinampQueueInfo?>(
        stream: queueService.getQueueStream(),
        initialData: queueService.getQueue(),
        builder: (context, snapshot) {
          if (snapshot.hasData && snapshot.data!.saveState.isRestoring) {
            return buildLoadingScreen(context, snapshot.data!.saveState);
          } else if (snapshot.hasData && snapshot.data!.currentTrack != null) {
            return _PlayerScreenContent(playerScreen: this);
          } else {
            return const SizedBox.shrink();
          }
        },
      ),
    );
  }

  Widget buildLoadingScreen(BuildContext context, SavedQueueState state) {
    assert(state.isRestoring);
    double imageSize = min(MediaQuery.widthOf(context), MediaQuery.heightOf(context)) / 2;

    final queueService = GetIt.instance<QueueService>();

    return SimpleGestureDetector(
      onTap: state == SavedQueueState.failed ? queueService.retryQueueLoad : null,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          leading: usingPlayerSplitScreen
              ? null
              : FinampAppBarBackButton(
                  dismissDirection: AxisDirection.down,
                  onPressed: () {
                    assert(GlobalSnackbar.navigatorState == Navigator.of(context));
                    GlobalSnackbar.navigatorState?.maybePop();
                  },
                ),
          actions: [],
          titleSpacing: 0.0,
        ),
        backgroundColor: Color.alphaBlend(
          Theme.brightnessOf(context) == Brightness.dark
              ? IconTheme.of(context).color!.withValues(alpha: 0.35)
              : IconTheme.of(context).color!.withValues(alpha: 0.5),
          Theme.brightnessOf(context) == Brightness.dark ? Colors.black : Colors.white,
        ),
        // Required for sleep timer input
        resizeToAvoidBottomInset: false,
        extendBodyBehindAppBar: true,
        body: SafeArea(
          minimum: const EdgeInsets.only(top: _defaultToolbarHeight),
          child: SizedBox.expand(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Spacer(),
                state.isFailed
                    ? Icon(Icons.refresh, size: imageSize)
                    : SizedBox(width: imageSize, height: imageSize, child: const CircularProgressIndicator.adaptive()),
                const Spacer(),
                BalancedText(
                  switch (state) {
                    SavedQueueState.loading => context.l10n.queueLoadingMessage,
                    SavedQueueState.failed => context.l10n.queueRetryMessage,
                    SavedQueueState.failedOversized => context.l10n.queueAutorestoreOversized,
                    _ => "ERROR",
                  },
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, height: 26 / 20),
                ),
                SizedBox(height: 15.0),
                if (state == SavedQueueState.failedOversized) ...[
                  SimpleButton(
                    text: context.l10n.oversizedQueueTruncate(
                      FinampSettingsHelper.finampSettings.playerQueueLimit ?? DefaultSettings.playerQueueLimit,
                    ),
                    icon: TablerIcons.cut,
                    onPressed: () =>
                        queueService.retryQueueLoad(oversizeHandling: OversizedSavedQueueHandling.truncate),
                  ),
                  SizedBox(height: 5),
                  SimpleButton(
                    text: context.l10n.oversizedQueueContinue,
                    icon: TablerIcons.arrow_right,
                    onPressed: () =>
                        queueService.retryQueueLoad(oversizeHandling: OversizedSavedQueueHandling.loadFully),
                  ),
                  SizedBox(height: 5),
                ],
                SimpleButton(
                  text: context.l10n.queueRestoreCancel,
                  icon: TablerIcons.cancel,
                  onPressed: queueService.cancelQueueLoad,
                ),
                const Spacer(flex: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerScreenContent extends ConsumerWidget {
  const _PlayerScreenContent({required this.playerScreen});

  final Widget playerScreen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = PlayerHideableController();

    final screenOrientation = MediaQuery.orientationOf(context);
    final textScaler = MediaQuery.textScalerOf(context);
    double toolbarHeight = _defaultToolbarHeight;
    int maxToolbarLines = _defaultMaxToolbarLines;

    // If in landscape, only show 2 lines in toolbar instead of 3
    if (screenOrientation == Orientation.landscape || textScaler.scale(14) > 18) {
      toolbarHeight = 36.0;
      maxToolbarLines = 1;
    }
    toolbarHeight = toolbarHeight + textScaler.heightAdjustment(14) + maxToolbarLines * textScaler.heightAdjustment(16);

    final metadata = ref.watch(currentTrackMetadataProvider).unwrapPrevious();

    final isLyricsLoading = metadata.isLoading || metadata.isRefreshing;
    final isLyricsAvailable =
        (metadata.valueOrNull?.hasLyrics ?? false) &&
        (metadata.valueOrNull?.lyrics != null || metadata.isLoading) &&
        !metadata.hasError;

    return SafeArea(
      bottom: true,
      top: false,
      child: SimpleGestureDetector(
        onVerticalSwipe: (direction) {
          if (direction == SwipeDirection.down) {
            if (!FinampSettingsHelper.finampSettings.disableGesture) {
              Navigator.of(context).pop();
            }
          } else if (direction == SwipeDirection.up) {
            if (!FinampSettingsHelper.finampSettings.disableGesture) {
              showQueueBottomSheet(context, ref);
            }
          }
        },
        onHorizontalSwipe: (direction) {
          if (direction == SwipeDirection.left && isLyricsAvailable) {
            if (!FinampSettingsHelper.finampSettings.disableGesture) {
              Navigator.of(context).push(
                _buildSlideRouteTransition(
                  playerScreen,
                  const LyricsScreen(),
                  routeSettings: const RouteSettings(name: LyricsScreen.routeName),
                ),
              );
            }
          }
        },
        child: ValueListenableBuilder(
          valueListenable: splitScreenAvailable,
          builder: (context, allowSplitscreen, _) {
            final appbarActions = [
              FinampAppBarBackButton(
                dismissDirection: AxisDirection.down,
                onPressed: () {
                  if (usingPlayerSplitScreen) {
                    minimizeSplitScreen.value = true;
                  } else {
                    assert(GlobalSnackbar.navigatorState == Navigator.of(context));
                    GlobalSnackbar.navigatorState?.maybePop();
                  }
                },
              ),
              if (allowSplitscreen && usingPlayerSplitScreen)
                IconButtonWithSemantics(
                  // padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                  label: context.l10n.maximizePlayer,
                  onPressed: () {
                    // This delays the transition one frame so that the sidebar is removed on the same frame as the
                    // new player screen is built during maximization
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      FinampSetters.setAllowSplitScreen(false);
                    });
                    // If we are currently in splitscreen and want to maximize, push a copy of the player screen directly
                    // onto the main navigator.
                    GlobalSnackbar.navigatorState?.pushNamed(PlayerScreen.routeName);
                  },
                  icon: TablerIcons.arrows_diagonal_2,
                  strokeWidth: 1.5,
                  visualDensity: VisualDensity(horizontal: 0, vertical: -2),
                ),
              if (allowSplitscreen && !usingPlayerSplitScreen)
                IconButtonWithSemantics(
                  // padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                  label: context.l10n.collapsePlayer,
                  onPressed: () {
                    // This delays the transition one frame so that the sidebar is removed on the same frame as the
                    // new player screen is built during maximization
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      FinampSetters.setAllowSplitScreen(true);
                    });
                    // If we are not in splitscreen, immediately pop the player off the main navigator in the
                    // same frame we enable splitscreen, without waiting for queuePop().
                    assert(GlobalSnackbar.navigatorState == Navigator.of(context));
                    GlobalSnackbar.navigatorState?.pop();
                  },
                  icon: TablerIcons.layout_sidebar_right_collapse,
                  strokeWidth: 1.5,
                  visualDensity: VisualDensity(horizontal: 0, vertical: -2),
                ),
            ];
            return Scaffold(
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                systemOverlayStyle: SystemUiOverlayStyle(
                  // this is needed to ensure the player screen stays in full screen mode WITHOUT having contrast issues in the status bar
                  systemNavigationBarColor: Colors.transparent,
                  systemStatusBarContrastEnforced: false,
                  statusBarIconBrightness: Theme.brightnessOf(context) == Brightness.dark
                      ? Brightness.light
                      : Brightness.dark,
                ),
                elevation: 0,
                scrolledUnderElevation: 0.0, // disable tint/shadow when content is scrolled under the app bar
                centerTitle: true,
                toolbarHeight: toolbarHeight,
                title: PlayerScreenAppBarTitle(maxLines: maxToolbarLines),
                leadingWidth: (isDesktop ? 40.0 : 48.0) * appbarActions.length,
                leading: Row(children: appbarActions),
                // Spotify: track menu as "⋮" in the top-right corner
                actions: [
                  Consumer(
                    builder: (context, ref, _) {
                      final current = ref.watch(QueueService.queueProvider)?.currentTrack;
                      if (current == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: IconTheme.merge(
                          data: const IconThemeData(color: Colors.white),
                          child: PlayerButtonsMore(
                            item: current.baseItem,
                            queueItem: current,
                            icon: TablerIcons.dots_vertical,
                            showHiddenPlayerActions: true,
                          ),
                        ),
                      );
                    },
                  ),
                ],
                titleSpacing: 0.0,
              ),
              // Required for sleep timer input
              resizeToAvoidBottomInset: false,
              extendBodyBehindAppBar: true,
              body: Stack(
                children: [
                  // Spotify-style: flat album-tinted gradient instead of a blurred cover.
                  Positioned.fill(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 500),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color.lerp(ColorScheme.of(context).primary, Colors.black, 0.5)!,
                            Color.lerp(ColorScheme.of(context).primary, Colors.black, 0.82)!,
                          ],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    minimum: EdgeInsets.only(top: toolbarHeight),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        controller.setSize(Size(constraints.maxWidth, constraints.maxHeight), screenOrientation, ref);
                        if (controller.useLandscape) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: controller.albumSize.width,
                                height: controller.albumSize.height,
                                child: Padding(
                                  // TODO Why does landscape get an additional 3% on top of minAlbumPadding?
                                  padding: EdgeInsets.only(
                                    left: constraints.maxHeight * 0.03,
                                    top: constraints.maxHeight * 0.03,
                                    bottom: constraints.maxHeight * 0.03,
                                    right: max(0, constraints.maxHeight * 0.03 - 20),
                                  ),
                                  child: Hero(
                                    tag: "player",
                                    child: PlayerScreenAlbumImage(
                                      showHiddenPlayerActions: !controller.shouldShow(PlayerHideable.bottomActions),
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              SizedBox(
                                width: controller.controlsSize.width,
                                height: controller.controlsSize.height,
                                // controls no longer carry inner padding (portrait aligns them to the cover);
                                // keep a margin here so edge buttons stay on screen
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 24),
                                  child: Column(
                                    children: [
                                      const Spacer(flex: 4),
                                      TrackNameContent(controller),
                                      const Spacer(flex: 4),
                                      ControlArea(controller),
                                      if (controller.shouldShow(PlayerHideable.bottomActions)) const Spacer(flex: 10),
                                      if (controller.shouldShow(PlayerHideable.bottomActions))
                                        _buildBottomActions(
                                          context,
                                          controller,
                                          isLyricsLoading: isLyricsLoading,
                                          isLyricsAvailable: isLyricsAvailable,
                                        ),
                                      const Spacer(flex: 4),
                                    ],
                                  ),
                                ),
                              ),
                              const Spacer(),
                            ],
                          );
                        } else {
                          final playerContent = Column(
                            mainAxisAlignment: MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              SizedBox(
                                height: controller.albumSize.height,
                                width: controller.albumSize.width,
                                child: PlayerScreenAlbumImage(
                                  showHiddenPlayerActions: !controller.shouldShow(PlayerHideable.bottomActions),
                                ),
                              ),
                              SizedBox(
                                height: controller.controlsSize.height,
                                width: controller.controlsSize.width,
                                child: Padding(
                                  // Spotify: title, progress bar and buttons line up with the artwork edges
                                  padding: EdgeInsets.symmetric(horizontal: _artworkInset(controller, ref)),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      TrackNameContent(controller),
                                      ControlArea(controller),
                                      if (controller.shouldShow(PlayerHideable.bottomActions))
                                        _buildBottomActions(
                                          context,
                                          controller,
                                          isLyricsLoading: isLyricsLoading,
                                          isLyricsAvailable: isLyricsAvailable,
                                        ),
                                      if (!controller.shouldShow(PlayerHideable.bottomActions))
                                        const SizedBox(height: 5),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                          // Spotify: the player fills the screen and scrolls up into info cards;
                          // pulling down at the top closes it.
                          return _PullDownToCloseScroll(
                            onPullDown: () {
                              if (!FinampSettingsHelper.finampSettings.disableGesture) {
                                Navigator.of(context).pop();
                              }
                            },
                            child: Column(
                              children: [
                                SizedBox(height: constraints.maxHeight, child: playerContent),
                                const PlayerInfoCards(),
                              ],
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // This causes the source widget to blink if it does not have a key set.
  PageRouteBuilder<SlideTransition> _buildSlideRouteTransition(
    Widget sourceWidget,
    Widget targetWidget, {
    RouteSettings? routeSettings,
  }) {
    return PageRouteBuilder(
      settings: routeSettings,
      pageBuilder: (context, animation, secondaryAnimation) => targetWidget,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (MediaQuery.disableAnimationsOf(context)) {
          return child;
        }
        const curve = Curves.ease;
        const beginEnter = Offset(1.0, 0.0);
        const endEnter = Offset.zero;
        const beginExit = Offset(0.0, 0.0);
        const endExit = Offset(-1.0, 0.0);

        final tweenEnter = Tween(begin: beginEnter, end: endEnter);
        final tweenExit = Tween(begin: beginExit, end: endExit);
        final curvedAnimation = CurvedAnimation(parent: animation, curve: curve.flipped);

        return Stack(
          children: [
            SlideTransition(position: tweenExit.animate(curvedAnimation), child: sourceWidget),
            SlideTransition(position: tweenEnter.animate(curvedAnimation), child: child),
          ],
        );
      },
    );
  }

  Widget _buildBottomActions(
    BuildContext context,
    PlayerHideableController controller, {
    bool isLyricsLoading = true,
    bool isLyricsAvailable = false,
  }) {
    IconData getLyricsIcon() {
      if (!isLyricsLoading && !isLyricsAvailable) {
        return TablerIcons.microphone_2_off;
      } else {
        return TablerIcons.microphone_2;
      }
    }

    // Spotify-style: icons only — devices on the left, lyrics and queue on the right.
    // icon glyphs on the artwork edges (IconButton glyphs sit 12dp inside their 48dp box)
    return Padding(
      padding: EdgeInsets.zero,
      child: IconTheme.merge(
        data: const IconThemeData(color: Colors.white, size: 24),
        child: Row(
          children: [
            Transform.translate(
              offset: const Offset(-12, 0),
              child: IconButton(
                tooltip: AppLocalizations.of(context)!.playerDevices,
                icon: const Icon(TablerIcons.devices),
                onPressed: () async => await showOutputMenu(context: context),
                onLongPress: () async {
                  final audioHandler = GetIt.instance<MusicPlayerBackgroundTask>();
                  await audioHandler.openBluetoothSettings();
                },
              ),
            ),
            const Spacer(),
            IconButton(
              tooltip: AppLocalizations.of(context)!.lyricsScreenButtonTitle,
              icon: Icon(getLyricsIcon()),
              color: isLyricsAvailable ? Colors.white : Colors.white38,
              onPressed: isLyricsAvailable
                  ? () {
                      Navigator.of(context).push(
                        _buildSlideRouteTransition(
                          playerScreen,
                          const LyricsScreen(),
                          routeSettings: const RouteSettings(name: LyricsScreen.routeName),
                        ),
                      );
                    }
                  : null,
            ),
            Transform.translate(
              offset: const Offset(12, 0),
              child: Consumer(
                builder: (context, ref, _) => IconButton(
                  tooltip: AppLocalizations.of(context)!.queue,
                  icon: const Icon(TablerIcons.playlist),
                  onPressed: () => showQueueBottomSheet(context, ref),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum PlayerHideable {
  bigPlayButton(14, 14, 1, []),
  bottomActions(0, 27, 2, [14]),
  progressSlider(0, 20, 4, [11]),
  // The font size here is technically inaccurate, as I have multiplied the textHeight factor before scaling,
  // hopefully this isn't noticeable.
  twoLineTitle(0, 46, 3, [21.6]),
  features(0, 20, 3, [11]),
  loopShuffleButtons(96, 0, 0, []),
  unhideableElements(144, 165, 0, [21.6, 14, 14]),
  controlsPaddingSmall(0, 8, 2, []),
  controlsPaddingBig(0, 12, 1, []);

  // The width/height added to the overall player screen when this item is shown.
  // Calculated by shrinking player screen control area until overflow both with
  // element shown and with element hidden, and then comparing those values.  These
  // are added together to predict the size of a player screen layout before it actually
  // gets built.
  final double width;
  final double height;

  // The maximum amount to shrink the cover image, per side, in order to show this element.
  // Needs to be multiplied by finampSettings.prioritizeCoverFactor.
  final double maxShrink;

  // Font sizes of any internal text, to allow size to be updated by the textScaler.  TextScalers can theoretically be
  // nonlinear, so we take a list of the font sizes of every individual line in the hideable so the scaling height offsets
  // can be calculated separately.
  final List<double> textHeight;

  const PlayerHideable(this.width, this.height, this.maxShrink, this.textHeight);
}

/// Controls what elements of the player screen are shown/hidden.
class PlayerHideableController {
  final verticalHideOrder = [
    PlayerHideable.controlsPaddingBig,
    PlayerHideable.bigPlayButton,
    PlayerHideable.bottomActions,
    PlayerHideable.controlsPaddingSmall,
    PlayerHideable.features,
    PlayerHideable.twoLineTitle,
    PlayerHideable.progressSlider,
  ];

  List<PlayerHideable> _visible = [];
  Size? _target;
  Size? _album;
  bool? _useLandscape;
  TextScaler? _textScale;

  /// Update player screen hidden elements based on usable area in portrait mode.
  void _updateLayoutPortrait(Size size, WidgetRef ref) {
    var minAlbumPadding = ref.watch(finampSettingsProvider.playerScreenCoverMinimumPadding);
    var maxAlbumSize = min(size.width, size.height);

    var targetWidth = min(size.width, 1000.0);
    _updateLayoutFromWidth(targetWidth);

    // Update _visible based on a target height.  Removes elements in order of priority
    // until target is met.
    for (var element in verticalHideOrder) {
      // Allow shrinking album by up to (element.maxShrink)% of screen width per side beyond the user specified minimum value
      // if it allows us to show more controls.  Allow shrinking by greater amounts as album size grows.
      var maxDesiredPadding =
          minAlbumPadding +
          element.maxShrink *
              ref.watch(finampSettingsProvider.prioritizeCoverFactor) *
              ((maxAlbumSize - 300) / 300.0).clamp(1.0, 3.0);
      // Calculate max allowable control height to avoid shrinking album cover beyond maxPadding.
      var targetHeight = size.height - maxAlbumSize * (1 - (maxDesiredPadding / 100.0) * 2);
      if (_getSize().height < targetHeight) {
        break;
      }
      _visible.remove(element);
    }
    var desiredHeight = size.height - maxAlbumSize * (1 - (minAlbumPadding / 100.0) * 2);
    var paddedControlsHeight = max(_getSize().height, desiredHeight);
    _target = Size(targetWidth, _controlsInternalHeight(paddedControlsHeight));
    // 1/3 of padding goes under the controls and is added by the Column, the other
    // 2/3 should be included in the album cover region
    var controlsBottomPadding = (paddedControlsHeight - _target!.height) / 3.0;
    // Do not let album size go negative, use full width
    _album = Size(size.width, max(1.0, size.height - _target!.height - controlsBottomPadding));
  }

  /// Update player screen hidden elements based on usable area in landscape mode.
  void _updateLayoutLandscape(Size size, WidgetRef ref) {
    // We never want to allocate extra width to album covers while some controls
    // are hidden.
    var desiredControlsWidth = min(max(_getSize().width, size.width / 2), size.width - size.height);

    // Never expand the controls beyond 65% unless the remaining space is just album padding
    var widthPercent = ref.watch(finampSettingsProvider.prioritizeCoverFactor) * 2 + 49;
    var maxControlsWidth = max(size.width * (widthPercent / 100), size.width - size.height);
    _updateLayoutFromWidth(maxControlsWidth);

    var maxHeight = size.height;
    // Prevent allocating extra space between 50% and maxControlsWidth if we're just
    // going to shrink the play button anyway.
    if (_getSize().height >= maxHeight) {
      _visible.remove(PlayerHideable.bigPlayButton);
    }
    // Force controls width to always be at least 50% of screen.
    var minPercent = ref.watch(finampSettingsProvider.prioritizeCoverFactor) * 2 + 34;
    var minControlsWidth = max(_getSize().width, size.width * (minPercent / 100));
    // If the minimum and maximum sizes do not form a valid range, prioritize the minimum
    // and shrink the album to avoid the controls clipping.
    double targetWidth = desiredControlsWidth.clamp(minControlsWidth, max(minControlsWidth, maxControlsWidth));

    // Update _visible based on a target height.  Removes elements in order of priority
    // until target is met.
    for (var element in verticalHideOrder) {
      if (_getSize().height < maxHeight) {
        break;
      }
      _visible.remove(element);
    }

    _target = Size(min(targetWidth, 800.0), _controlsInternalHeight(maxHeight));
    // Do not let album size go negative, use full height & full left half
    _album = Size(max(1.0, size.width - targetWidth), size.height);
  }

  /// Update _visible based on a target width.  Only shrink player button if it would fit the constraints,
  /// otherwise only hide loop & shuffle buttons if that would fit the constraints, otherwise do both.
  void _updateLayoutFromWidth(double target) {
    var maxWidth = _getSize().width;
    if (maxWidth >= target) {
      if (maxWidth - PlayerHideable.bigPlayButton.width < target) {
        _visible.remove(PlayerHideable.bigPlayButton);
      } else if (maxWidth - PlayerHideable.loopShuffleButtons.width < target) {
        _visible.remove(PlayerHideable.loopShuffleButtons);
      } else {
        _visible.remove(PlayerHideable.bigPlayButton);
        _visible.remove(PlayerHideable.loopShuffleButtons);
      }
    }
  }

  void setSize(Size size, Orientation screenOrientation, WidgetRef ref) {
    _reset(ref);
    assert(_target == null && _album == null && _useLandscape == null);
    // Estimate control height as average of min and max
    var controlsSize = Size(
      PlayerHideable.unhideableElements.width,
      (PlayerHideable.unhideableElements.height + _getSize().height) / 2.0,
    );
    var landscapeWidth = max(controlsSize.width, size.width / 2.0);
    var landscapeAlbum = min(size.width - landscapeWidth, size.height);
    var portraitAlbum = min(size.width, size.height - controlsSize.height);
    if (Platform.isIOS || Platform.isAndroid) {
      _useLandscape = screenOrientation == Orientation.landscape;
    } else {
      _useLandscape = landscapeAlbum > portraitAlbum;
    }
    if (_useLandscape!) {
      _updateLayoutLandscape(size, ref);
    } else {
      _updateLayoutPortrait(size, ref);
    }
  }

  /// Reset controller to visibility
  void _reset(WidgetRef ref) {
    _target = null;
    _album = null;
    _useLandscape = null;
    _textScale = MediaQuery.textScalerOf(ref.context);
    _visible = List.from(PlayerHideable.values);
    if (ref.watch(finampSettingsProvider.hidePlayerBottomActions)) {
      _visible.remove(PlayerHideable.bottomActions);
    }
    if (ref.watch(finampSettingsProvider.suppressPlayerPadding)) {
      _visible.remove(PlayerHideable.controlsPaddingSmall);
      _visible.remove(PlayerHideable.controlsPaddingBig);
    }
    // Spotify-style: no technical feature chips (codec, play count, …) above the progress bar.
    _visible.remove(PlayerHideable.features);
  }

  /// If we have space for vertical padding, put 33% between control elements and
  /// the rest around them, up until controls have 40% padding internally.  Then
  /// switch to only external padding.
  double _controlsInternalHeight(double totalHeight) =>
      min((totalHeight - _getSize().height) / 3.0 + _getSize().height, _getSize().height * 1.4);

  /// Gets predicted size of player controls based on current _visible items.
  Size _getSize() {
    double height = 0;
    double width = 0;
    for (var element in _visible) {
      height += element.height;

      if (_textScale != null) {
        for (final text in element.textHeight) {
          height += _textScale!.heightAdjustment(text);
        }
      }
      width += element.width;
    }
    return Size(width, height);
  }

  /// Get player controls target size
  Size get controlsSize => _target!;

  /// Get player album target size
  Size get albumSize => _album!;

  /// Get whether a player control element should be shown or hidden based on screen size.
  bool shouldShow(PlayerHideable element) {
    assert(_target != null && _album != null);
    return _visible.contains(element);
  }

  bool get useLandscape => _useLandscape!;
}

/// Scroll view for the Spotify-style player: scrolling up reveals the info
/// cards, dragging down past the top calls [onPullDown] (close the player).
class _PullDownToCloseScroll extends StatefulWidget {
  const _PullDownToCloseScroll({required this.child, required this.onPullDown});

  final Widget child;
  final VoidCallback onPullDown;

  @override
  State<_PullDownToCloseScroll> createState() => _PullDownToCloseScrollState();
}

class _PullDownToCloseScrollState extends State<_PullDownToCloseScroll> {
  double _overscroll = 0;
  bool _closing = false;
  final _controller = ScrollController();
  final _showStickyHeader = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      // once the controls have scrolled away, pin a compact now-playing bar (like Spotify)
      final show = _controller.hasClients && _controller.offset > _controller.position.viewportDimension * 0.55;
      if (show != _showStickyHeader.value) _showStickyHeader.value = show;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _showStickyHeader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is OverscrollNotification &&
                notification.dragDetails != null &&
                notification.overscroll < 0) {
              _overscroll -= notification.overscroll;
              if (_overscroll > 70 && !_closing) {
                _closing = true;
                widget.onPullDown();
              }
            } else if (notification is ScrollEndNotification) {
              _overscroll = 0;
            }
            return false;
          },
          child: SingleChildScrollView(
            controller: _controller,
            physics: const ClampingScrollPhysics(),
            child: widget.child,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: ValueListenableBuilder(
            valueListenable: _showStickyHeader,
            builder: (context, show, child) => IgnorePointer(
              ignoring: !show,
              child: AnimatedOpacity(opacity: show ? 1 : 0, duration: const Duration(milliseconds: 180), child: child),
            ),
            child: const _PlayerStickyHeader(),
          ),
        ),
      ],
    );
  }
}

/// Compact bar pinned at the top while browsing the cards below the player.
class _PlayerStickyHeader extends ConsumerWidget {
  const _PlayerStickyHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(QueueService.queueProvider)?.currentTrack;
    if (current == null) return const SizedBox.shrink();
    final audioHandler = GetIt.instance<MusicPlayerBackgroundTask>();
    return Material(
      color: Color.lerp(ColorScheme.of(context).primary, Colors.black, 0.6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 6, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    current.item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                  Text(
                    formatArtistNames(current.item.artist ?? ""),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                ],
              ),
            ),
            AddToPlaylistButton(item: current.baseItem, queueItem: current, color: Colors.white, size: 26),
            IconButton(
              color: Colors.white,
              iconSize: 30,
              onPressed: () => audioHandler.togglePlayback(),
              icon: PlayerButtons.buildPlayPauseIcon(ref, shadow: false),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal distance between the controls area edge and the artwork edge in portrait,
/// mirroring how [PlayerScreenAlbumImage] sizes the square cover inside its box.
double _artworkInset(PlayerHideableController controller, WidgetRef ref) {
  final minPadding = max(ref.watch(finampSettingsProvider.playerScreenCoverMinimumPadding), 5.0) / 100.0;
  final album = controller.albumSize;
  final coverSide = min(album.width * (1 - 2 * minPadding), album.height * (1 - 2 * minPadding));
  return max(0.0, (controller.controlsSize.width - coverSide) / 2);
}
