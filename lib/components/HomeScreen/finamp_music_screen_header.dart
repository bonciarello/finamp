import 'dart:async';
import 'dart:io';

import 'package:finamp/components/spotify_bottom_nav_bar.dart';
import 'package:finamp/components/spotify_download_button.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:finamp/components/MusicScreen/item_wrapper.dart';
import 'package:finamp/components/finamp_app_bar_back_button.dart';
import 'package:finamp/components/finamp_icon.dart';
import 'package:finamp/l10n/app_localizations.dart';
import 'package:finamp/menus/components/icon_button_with_semantics.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/models/music_models.dart';
import 'package:finamp/screens/downloads_screen.dart';
import 'package:finamp/screens/quick_settings_screen.dart';
import 'package:finamp/screens/settings_screen.dart';
import 'package:finamp/screens/tabs_settings_screen.dart';
import 'package:finamp/services/downloads_service.dart';
import 'package:finamp/services/feedback_helper.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/services/finamp_user_helper.dart';
import 'package:finamp/services/item_by_id_provider.dart';
import 'package:finamp/services/jellyfin_api_helper.dart';
import 'package:finamp/services/music_providers.dart';
import 'package:finamp/utils/platform_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../extensions/localizations.dart';
import '../../menus/home_section_menu.dart';
import '../../screens/album_screen.dart';
import '../../screens/artist_screen.dart';
import '../../screens/genre_screen.dart';

class FinampMusicScreenHeader extends ConsumerWidget implements PreferredSizeWidget {
  final List<ContentType> sortedTabs;
  final TabController? tabController;
  final VoidCallback? onSearch;
  final VoidCallback? onStopSearch;
  final TextEditingController textEditingController;
  final bool isSearching;
  final void Function(String)? onUpdateSearchQuery;
  final void Function() refreshTab;
  final HomeScreenSectionConfiguration? singleTabConfig;

  FinampMusicScreenHeader({
    super.key,
    required this.sortedTabs,
    required this.tabController,
    required this.textEditingController,
    required this.isSearching,
    required this.refreshTab,
    this.onSearch,
    this.onStopSearch,
    this.onUpdateSearchQuery,
    this.singleTabConfig,
  });

  final finampUserHelper = GetIt.instance<FinampUserHelper>();
  final jellyfinApiHelper = GetIt.instance<JellyfinApiHelper>();

  double get _upperToolbarHeight => kToolbarHeight - 12;

  bool get backButtonInsteadOfTabs => singleTabConfig != null;

  /// Height of the top row (profile picture + chips or title). Home, Search and Your Library share it,
  /// so the profile picture stays in exactly the same place on all three.
  static const double _homeRowHeight = spotifyTopRowHeight;

  double get _libraryRowHeight => backButtonInsteadOfTabs ? _upperToolbarHeight : _homeRowHeight;

  bool get _isHomeRow =>
      !isSearching &&
      !backButtonInsteadOfTabs &&
      tabController != null &&
      tabController!.index < sortedTabs.length &&
      sortedTabs[tabController!.index] == ContentType.home;

  @override
  Size get preferredSize => Size.fromHeight(
    (_isHomeRow
            ? _homeRowHeight
            : _libraryRowHeight +
                  ((Platform.isLinux || Platform.isWindows || Platform.isMacOS) ? 12.0 : 0) +
                  (backButtonInsteadOfTabs ? 0 : 42)) +
        // We cannot make this reactive ourselves because it is the surrounding scaffold that needs to rebuild, not
        // the appbar.  So the music screen must watch this setting itself to keep the sizing correct.
        (FinampSettingsHelper.finampSettings.showQuickActionsBanner ? (isDesktop ? 44.0 : 50.0) : 0),
  ); // Standard height

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Timer? debounce;

    // Spotify-style filter chips: green pill when selected, grey pill otherwise.
    const activeTabBackgroundColor = SpotifyColors.green;
    const inactiveTabBackgroundColor = SpotifyColors.chip;
    const activeTabTextColor = Colors.black;
    const inactiveTabTextColor = SpotifyColors.textPrimary;

    final statusIcon = ref.watch(finampSettingsProvider.isOffline)
        ? TablerIcons.cloud_off
        : ref.watch(FinampUserHelper.finampCurrentUserProvider)?.isLocal ?? false
        ? TablerIcons.wifi
        : null; // hide icon by default (remote connection)

    void openMenu() async {
      final config = singleTabConfig;
      if (config != null) {
        FinampDisplayable playable = await GetIt.instance<ProviderContainer>().read(
          resolveSectionProvider(config).future,
        );
        if (!context.mounted) return;
        switch (playable) {
          case FinampPlayableDto itemPlayable:
            openItemMenu(context: context, item: itemPlayable.item);
          case _:
            await showModalHomeSectionMenu(context: context, section: config);
        }
      } else {
        FeedbackHelper.feedback(FeedbackType.light);
        Scaffold.of(context).openDrawer();
        //await showFinampMainMenu(context: context);
      }
    }

    final homeRow = _isHomeRow;
    final avatarButton = Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: Padding(
        padding: const EdgeInsets.all(2.0),
        child: Semantics(
          label: context.l10n.globalMenu,
          button: true,
          enabled: true,
          onTap: openMenu,
          excludeSemantics: true,
          container: true,
          child: GestureDetector(
            onTap: openMenu,
            onSecondaryTap: ref.watch(isDownloadingOrSyncingPollingProvider)
                ? () {
                    if (ref.read(isDownloadingOrSyncingPollingProvider)) {
                      Navigator.of(context).pushNamed(DownloadsScreen.routeName);
                    }
                  }
                : null,
            onLongPress: ref.watch(isDownloadingOrSyncingPollingProvider)
                ? () {
                    if (ref.read(isDownloadingOrSyncingPollingProvider)) {
                      Navigator.of(context).pushNamed(DownloadsScreen.routeName);
                    }
                  }
                : null,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Consumer(
                  builder: (context, ref, _) {
                    final userInfo = ref.watch(UserInfoProviders.currentUserInfoProvider).valueOrNull;
                    final user = userInfo?.jellyfinUser;
                    if (!ref.watch(finampSettingsProvider.isOffline) && user?.primaryImageTag != null) {
                      return ClipOval(
                        child: Image.network(
                          GetIt.instance<JellyfinApiHelper>()
                              .getUserImageUrl(baseUrl: Uri.parse(finampUserHelper.currentUser!.baseURL), user: user!)
                              .toString(),
                          width: 34,
                          height: 34,
                          fit: BoxFit.cover,
                        ),
                      );
                    }
                    return FinampIcon(
                      34,
                      34,
                      overrideColor: ref.watch(finampSettingsProvider.isOffline)
                          ? TextTheme.of(context).bodyMedium?.color?.withValues(alpha: 0.6)
                          : null,
                    );
                  },
                ),
                Positioned(bottom: -4, right: -2, child: Icon(statusIcon, size: 16)),
                if (ref.watch(isDownloadingOrSyncingPollingProvider))
                  Positioned(
                    bottom: statusIcon != null ? -6 : 1,
                    right: statusIcon != null ? -4 : 3,
                    child: SizedBox.square(
                      dimension: statusIcon != null ? 20.0 : 10.0,
                      child: CircularProgressIndicator(
                        strokeWidth: 1,
                        valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.onSurface),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final quickActionsBanner = SizedBox(
      height: isDesktop ? 34.0 : 40.0,
      child: Material(
        color: ColorScheme.of(context).primaryContainer,
        child: InkWell(
          onTap: () {
            Navigator.of(context).pushNamed(QuickSettingsScreen.routeName);
            // Permanently hide quick settings banner if it is clicked once
            FinampSetters.setShowQuickActionsBanner(false);
          },
          child: Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: 8.0,
              children: [
                Icon(TablerIcons.bulb, size: 22.0, color: ColorScheme.of(context).onPrimaryContainer),
                Expanded(
                  child: Text(
                    context.l10n.quickActionBanner,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: ColorScheme.of(context).onPrimaryContainer),
                  ),
                ),
                IconButtonWithSemantics(
                  label: context.l10n.close,
                  icon: TablerIcons.x,
                  iconSize: 22.0,
                  color: ColorScheme.of(context).onPrimaryContainer,
                  onPressed: () {
                    FinampSetters.setShowQuickActionsBanner(false);
                  },
                  visualDensity: VisualDensity(horizontal: 0, vertical: -4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final tabBar = TabBar(
      controller: tabController,
      indicator: BoxDecoration(borderRadius: BorderRadius.circular(999.0), color: activeTabBackgroundColor),
      indicatorPadding: EdgeInsets.zero,
      splashBorderRadius: BorderRadius.circular(999.0),
      labelColor: activeTabTextColor,
      // unselectedLabelColor: Colors.red, //!!! the label color is specified below, along with the font
      labelPadding: EdgeInsets.symmetric(horizontal: 4.0),
      labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      unselectedLabelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      dividerHeight: 0.0,
      dividerColor: Colors.transparent,
      padding: homeRow
          ? const EdgeInsets.only(left: 4.0, right: 6.0)
          : const EdgeInsets.only(top: 4.0, bottom: 0.0, left: 10.0, right: 6.0),
      tabs: sortedTabs.map((tabType) {
        final textStyle = tabController?.index == sortedTabs.indexOf(tabType)
            ? null
            : const TextStyle(color: inactiveTabTextColor, fontSize: 14, fontWeight: FontWeight.w500);
        return Tab(
          height: 32.0,
          child: GestureDetector(
            onLongPress: () {
              Navigator.pushNamed(context, TabsSettingsScreen.routeName);
            },
            onSecondaryTap: () {
              Navigator.pushNamed(context, TabsSettingsScreen.routeName);
            },
            child: Container(
              decoration: BoxDecoration(
                color: tabController?.index == sortedTabs.indexOf(tabType)
                    ? Colors.transparent
                    : inactiveTabBackgroundColor,
                borderRadius: BorderRadius.circular(999.0),
              ),
              /*decoration: ShapeDecoration(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.0),
                          side: BorderSide(
                            color: tabController?.index == sortedTabs.indexOf(tabType)
                                ? Theme.of(context).colorScheme.primaryContainer
                                : ColorScheme.of(context).outlineVariant,
                            strokeAlign: 1.0,
                            width: 1.5,
                          ),
                        ),
                      ),*/
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              constraints: const BoxConstraints(minWidth: 50),
              alignment: Alignment.center,
              // The profile picture lives in the top bar, like Spotify.
              child: Text(tabType.toLocalisedString(context.l10n), style: textStyle),
            ),
          ),
        );
      }).toList(),
      isScrollable: true,
      tabAlignment: TabAlignment.start,
    );

    // Spotify Home: profile picture with the filter chips right next to it.
    if (homeRow) {
      // Drawn over the scrolling content: solid background behind the status bar and the chips,
      // then a fade into transparent just below, like the gradient behind the bottom navigation.
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: ColoredBox(color: SpotifyColors.background)),
          Positioned(
            left: 0,
            right: 0,
            bottom: -27,
            height: 28,
            child: IgnorePointer(
              // like Spotify: no fade while the list is at the top, it appears once content scrolls under
              child: ValueListenableBuilder(
                valueListenable: spotifyHomeHeaderFade,
                builder: (context, fade, child) => Opacity(opacity: fade, child: child),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        SpotifyColors.background,
                        SpotifyColors.background.withValues(alpha: 0.6),
                        SpotifyColors.background.withValues(alpha: 0),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Column(
            children: [
              SafeArea(
                child: SizedBox(
                  height: _homeRowHeight,
                  child: Row(
                    children: [
                      const SizedBox(width: spotifyTopRowAvatarInset - 2.0),
                      avatarButton,
                      const SizedBox(width: 4.0),
                      Expanded(child: tabBar),
                    ],
                  ),
                ),
              ),
              if (ref.watch(finampSettingsProvider.showQuickActionsBanner)) quickActionsBanner,
            ],
          ),
        ],
      );
    }

    return Column(
      spacing: 5.0,
      children: [
        SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: backButtonInsteadOfTabs ? 14.0 : spotifyTopRowAvatarInset - 2.0,
              right: 6.0,
              top: (Platform.isLinux || Platform.isWindows || Platform.isMacOS) ? 9.0 : 0.0,
            ),
            child: SizedBox(
              height: _libraryRowHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                mainAxisSize: MainAxisSize.max,
                children: [
                  if (backButtonInsteadOfTabs)
                    SizedBox(
                      width: _upperToolbarHeight + 6,
                      height: _upperToolbarHeight,
                      child: FinampAppBarBackButton(),
                    )
                  else
                    avatarButton,
                  SizedBox(width: backButtonInsteadOfTabs ? 9.0 : spotifyTopRowTitleGap - 2.0),
                  if (isSearching) ...[
                    Expanded(
                      child: TextField(
                        controller: textEditingController,
                        autocorrect: false, // avoid autocorrect
                        enableSuggestions: true, // keep suggestions which can be manually selected
                        autofocus: true,
                        keyboardType: TextInputType.text,
                        textInputAction: TextInputAction.search,
                        onChanged: (value) {
                          if (debounce?.isActive ?? false) debounce!.cancel();
                          debounce = Timer(const Duration(milliseconds: 400), () {
                            onUpdateSearchQuery?.call(value);
                          });
                        },
                        onSubmitted: (value) => onUpdateSearchQuery?.call(value),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: MaterialLocalizations.of(context).searchFieldLabel,
                          contentPadding: EdgeInsets.only(left: 4.0, top: 8.0, bottom: 8.0),
                          isDense: true,
                        ),
                      ),
                    ),
                    IconButtonWithSemantics(
                      icon: TablerIcons.x,
                      label: AppLocalizations.of(context)!.clear,
                      onPressed: () {
                        onStopSearch?.call();
                      },
                      visualDensity: VisualDensity(horizontal: 0, vertical: -4),
                    ),
                  ] else ...[
                    Expanded(
                      child: GestureDetector(
                        onTap: openMenu,
                        child: FutureBuilder(
                          future: PackageInfo.fromPlatform(),
                          builder: (context, asyncSnapshot) {
                            final onHome =
                                tabController != null &&
                                tabController!.index < sortedTabs.length &&
                                sortedTabs[tabController!.index] == ContentType.home;
                            // Spotify: no title on Home, "Your Library" elsewhere.
                            return Text(
                              singleTabConfig?.getTitle(context.l10n) ?? (onHome ? "" : context.l10n.navYourLibrary),
                              style: spotifyTopRowTitleStyle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            );
                          },
                        ),
                      ),
                    ),
                    if (!Platform.isIOS && !Platform.isAndroid)
                      IconButtonWithSemantics(
                        label: context.l10n.refresh,
                        icon: TablerIcons.refresh,
                        iconSize: 28.0,
                        onPressed: () {
                          refreshTab();
                        },
                      ),
                    if (singleTabConfig == null || singleTabConfig?.base is TabsHomeSection)
                      IconButtonWithSemantics(
                        label: context.l10n.search,
                        icon: TablerIcons.search,
                        iconSize: 28.0,
                        onPressed: () {
                          if (onSearch != null) {
                            onSearch!();
                          }
                        },
                      ),
                    // download everything in the current music library at once
                    if (singleTabConfig == null && finampUserHelper.currentUser?.currentView != null)
                      SpotifyDownloadButton(
                        size: 26,
                        visualDensity: const VisualDensity(horizontal: -2, vertical: -4),
                        stub: DownloadStub.fromItem(
                          item: finampUserHelper.currentUser!.currentView!,
                          type: DownloadItemType.collection,
                        ),
                        confirmTitle: context.l10n.spotifyDownloadLibraryTitle,
                        confirmMessage: context.l10n.spotifyDownloadLibraryBody(
                          finampUserHelper.currentUser!.currentView!.name ?? "",
                        ),
                      ),
                    // Spotify's library header has a "+" to create a playlist
                    if (singleTabConfig == null)
                      IconButtonWithSemantics(
                        label: context.l10n.navCreate,
                        icon: TablerIcons.plus,
                        iconSize: 28.0,
                        onPressed: () => showSpotifyCreateSheet(context),
                      ),
                    if (singleTabConfig?.base case CollectionHomeSection collection)
                      IconButtonWithSemantics(
                        label: singleTabConfig!.getTitle(context.l10n),
                        icon: TablerIcons.external_link,
                        iconSize: 28.0,
                        onPressed: () async {
                          final item = await ref.read(itemByIdProvider(collection.itemId).future);
                          if (item == null || !context.mounted) return;
                          if (BaseItemDtoType.fromItem(item) == BaseItemDtoType.track) {
                            return;
                          } else if (BaseItemDtoType.fromItem(item) == BaseItemDtoType.collection) {
                            // nop, we're already there
                            return;
                          }
                          await Navigator.pushNamed(context, switch (BaseItemDtoType.fromItem(item)) {
                            BaseItemDtoType.album => AlbumScreen.routeName,
                            BaseItemDtoType.playlist => AlbumScreen.routeName,
                            BaseItemDtoType.genre => GenreScreen.routeName,
                            BaseItemDtoType.artist => ArtistScreen.routeName,
                            _ => AlbumScreen.routeName,
                          }, arguments: item);
                        },
                      ),
                  ],
                  Builder(
                    builder: (context) => MediaQuery.widthOf(context) > 600
                        ? IconButtonWithSemantics(
                            label: context.l10n.settings,
                            icon: TablerIcons.settings,
                            iconSize: 28.0,
                            onPressed: () => Navigator.pushNamed(context, SettingsScreen.routeName),
                          )
                        : SizedBox.shrink(),
                  ),
                  if (singleTabConfig != null)
                    IconButtonWithSemantics(
                      label: context.l10n.globalMenu,
                      icon: TablerIcons.dots,
                      iconSize: 28.0,
                      onPressed: openMenu,
                      onLongPress: singleTabConfig != null
                          ? null
                          : () {
                              Navigator.pushNamed(context, SettingsScreen.routeName);
                            },
                    ),
                ],
              ),
            ),
          ),
        ),
        if (ref.watch(finampSettingsProvider.showQuickActionsBanner)) quickActionsBanner,
        // Spotify's library chips (Playlist, Album, Artists…) don't include Home
        if (!backButtonInsteadOfTabs) _LibraryChips(tabController: tabController, sortedTabs: sortedTabs),
      ],
    );
  }
}

/// How much of the Home header's bottom fade is shown: 0 at the top of the list, 1 once
/// content has scrolled under the header. Updated by HomeScreenContent.
final spotifyHomeHeaderFade = ValueNotifier<double>(0);

final isDownloadingOrSyncingPollingProvider = Provider((Ref ref) {
  final downloadsService = GetIt.instance<DownloadsService>();
  // Schedule this provider to be re-polled in 4 seconds
  Timer(Duration(seconds: 4), ref.invalidateSelf);
  // TODO do we want to show downloading separate from syncing?
  return downloadsService.syncBuffer.isRunning ||
      downloadsService.deleteBuffer.isRunning ||
      downloadsService.downloadTaskQueue.isRunning;
});

// Potential drawer button shape.  Currently unused.
class DrawerOpenBorder extends ShapeBorder {
  const DrawerOpenBorder({required this.leftOffset});

  final double leftOffset;

  final double verticalOverdraw = 5.0;
  // TODO we only have this space on desktop
  final double leftEdgeHeight = 15.0;
  final double horizontalOverdraw = 5.0;
  final double curveTune1 = -6;
  double get curveTune2 => curveTune1 * leftEdgeHeight / 18.0;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path();

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    //return Path()
    //..addOval(rect.inflate(5))
    //..addRRect(RRect.fromRectAndRadius(rect.inflate(5), Radius.circular(10)))
    //..close();
    final r1 = Rect.fromLTRB(
      rect.left - leftOffset,
      rect.top - leftEdgeHeight,
      rect.left - leftOffset + leftEdgeHeight,
      rect.bottom + leftEdgeHeight,
    );
    final r2 = Rect.fromLTRB(
      rect.left - leftOffset,
      rect.top - verticalOverdraw,
      rect.left - leftOffset + leftEdgeHeight,
      rect.bottom + verticalOverdraw,
    );
    final r3 = Rect.fromLTRB(
      rect.center.dx + horizontalOverdraw,
      rect.top - verticalOverdraw,
      rect.right + horizontalOverdraw,
      rect.bottom + verticalOverdraw,
    );
    return Path()
      ..moveTo(r1.topLeft.dx, r1.topLeft.dy)
      ..cubicToPoints(r2.topLeft + Offset(0, curveTune2), r2.topLeft + Offset(-curveTune2, 0), r2.topRight)
      ..lineToPoint(r3.topLeft)
      ..cubicToPoints(r3.topRight + Offset(curveTune1, 0), r3.topRight + Offset(0, -curveTune1), r3.centerRight)
      ..cubicToPoints(r3.bottomRight + Offset(0, curveTune1), r3.bottomRight + Offset(curveTune1, 0), r3.bottomLeft)
      ..lineToPoint(r2.bottomRight)
      ..cubicToPoints(r2.bottomLeft + Offset(-curveTune2, 0), r2.bottomLeft + Offset(0, -curveTune2), r1.bottomLeft)
      ..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}

extension on Path {
  void cubicToPoints(Offset p1, Offset p2, Offset p3) => cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy);
  void lineToPoint(Offset p1) => lineTo(p1.dx, p1.dy);
}

/// Filter chips of "Your Library": every tab except Home, left-aligned, the
/// selected one green — like Spotify's library chips.
class _LibraryChips extends StatelessWidget {
  const _LibraryChips({required this.tabController, required this.sortedTabs});

  /// Fits the header's preferred height (toolbar + 5dp spacing + chips).
  static const double _height = 37;

  final TabController? tabController;
  final List<ContentType> sortedTabs;

  @override
  Widget build(BuildContext context) {
    final controller = tabController;
    if (controller == null) return const SizedBox(height: _height);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => SizedBox(
        height: _height,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(left: 12, right: 12, top: 2),
          children: [
            for (final (index, tab) in sortedTabs.indexed)
              if (tab != ContentType.home)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onLongPress: () => Navigator.pushNamed(context, TabsSettingsScreen.routeName),
                    child: ChoiceChip(
                      label: Text(tab.toLocalisedString(context.l10n)),
                      selected: controller.index == index,
                      onSelected: (_) => controller.animateTo(index),
                      labelStyle: TextStyle(
                        color: controller.index == index ? Colors.black : SpotifyColors.textPrimary,
                        fontWeight: controller.index == index ? FontWeight.w600 : FontWeight.w500,
                        fontSize: 14,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
