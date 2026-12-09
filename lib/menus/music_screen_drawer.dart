import 'dart:io';
import 'dart:math';

import 'package:finamp/components/HomeScreen/finamp_music_screen_header.dart';
import 'package:finamp/components/MusicScreen/offline_mode_status_label.dart';
import 'package:finamp/components/MusicScreen/view_list_tile.dart' show getViewIcon;
import 'package:finamp/components/spotify_download_button.dart';
import 'package:finamp/components/spotify_search_page.dart' show SpotifyProfileAvatar;
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/services/music_player_background_task.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/screens/downloads_screen.dart';
import 'package:finamp/screens/logs_screen.dart';
import 'package:finamp/screens/playback_history_screen.dart';
import 'package:finamp/screens/queue_restore_screen.dart';
import 'package:finamp/screens/settings_screen.dart';
import 'package:finamp/services/downloads_service.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/services/finamp_user_helper.dart';
import 'package:finamp/services/server_info_provider.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../extensions/localizations.dart';

/// Spotify's profile menu: a grey card with the profile picture, the user and the server,
/// then plain rows with outlined icons, and the libraries as their own section.
class MusicScreenDrawer extends ConsumerWidget {
  const MusicScreenDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finampUserHelper = GetIt.instance<FinampUserHelper>();
    final downloadsService = GetIt.instance<DownloadsService>();
    final isOffline = ref.watch(finampSettingsProvider.isOffline);
    final serverInfo = ref.watch(currentServerInfoProvider).value?.publicServerInfo;
    final userName =
        ref.watch(UserInfoProviders.currentUserInfoProvider).valueOrNull?.jellyfinUser?.name ??
        (ref.watch(packageNameProvider).valueOrNull ?? context.l10n.finamp);

    void setOffline(bool value) {
      if (FinampSettingsHelper.finampSettings.autoOffline != AutoOfflineOption.disabled) {
        // a manual change pauses the automatic offline mode
        FinampSetters.setAutoOfflineListenerActive(false);
      }
      FinampSetters.setIsOffline(value);
      GetIt.instance<MusicPlayerBackgroundTask>().refreshPlaybackStateAndMediaNotification();
    }

    void open(String routeName) => Navigator.of(context).pushNamed(routeName);

    String? syncState;
    if (ref.watch(isDownloadingOrSyncingPollingProvider)) {
      syncState = context.l10n.connectionStateInfoString(
        ((ref.watch(FinampUserHelper.finampCurrentUserProvider)?.isLocal ?? false)
                ? switch (true) {
                    _ when downloadsService.syncBuffer.isRunning => ConnectionStateInfo.syncingLocal,
                    _ when downloadsService.downloadTaskQueue.isRunning => ConnectionStateInfo.downloadingLocal,
                    _ when downloadsService.deleteBuffer.isRunning => ConnectionStateInfo.deleting,
                    _ => ConnectionStateInfo.connectedLocal,
                  }
                : switch (true) {
                    _ when downloadsService.syncBuffer.isRunning => ConnectionStateInfo.syncing,
                    _ when downloadsService.downloadTaskQueue.isRunning => ConnectionStateInfo.downloading,
                    _ when downloadsService.deleteBuffer.isRunning => ConnectionStateInfo.deleting,
                    _ => ConnectionStateInfo.other,
                  })
            .name,
      );
    }

    // until the server answers, show its address instead of "unknown"
    final serverName =
        serverInfo?.serverName ??
        Uri.tryParse(finampUserHelper.currentUser?.baseURL ?? "")?.host ??
        context.l10n.unknown;
    final serverLine = isOffline
        ? context.l10n.offlineMode
        : "${context.l10n.connectedTo} $serverName"
              "${serverInfo?.version != null ? " (v${serverInfo!.version})" : ""}";

    return LayoutBuilder(
      builder: (context, constraints) {
        // Spotify's menu covers almost the whole screen, leaving a strip of the page visible
        final targetWidth = min(constraints.maxWidth - 44.0, 450.0);
        return Drawer(
          backgroundColor: SpotifyColors.elevated,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(),
          width: targetWidth,
          child: SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverList(
                  delegate: SliverChildListDelegate.fixed([
                    // profile card
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                      child: Material(
                        color: SpotifyColors.card,
                        borderRadius: BorderRadius.circular(8),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                              child: Row(
                                children: [
                                  IgnorePointer(child: SpotifyProfileAvatar(size: 56)),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          userName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.4,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          serverLine,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 14, color: SpotifyColors.textSecondary),
                                        ),
                                        if (syncState != null)
                                          Text(
                                            syncState,
                                            style: const TextStyle(fontSize: 13, color: SpotifyColors.green),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1, thickness: 1, color: SpotifyColors.textSubdued),
                            InkWell(
                              onTap: () => setOffline(!isOffline),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 56,
                                      child: Icon(
                                        TablerIcons.cloud_off,
                                        size: 26,
                                        color: isOffline ? SpotifyColors.green : SpotifyColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Text(context.l10n.offlineMode, style: const TextStyle(fontSize: 17)),
                                    ),
                                    Switch(value: isOffline, onChanged: setOffline),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const OfflineModeStatusLabel(),
                    _DrawerRow(
                      icon: TablerIcons.circle_arrow_down,
                      title: context.l10n.downloads,
                      onTap: () => open(DownloadsScreen.routeName),
                    ),
                    _DrawerRow(
                      icon: TablerIcons.history,
                      title: context.l10n.playbackHistory,
                      onTap: () => open(PlaybackHistoryScreen.routeName),
                    ),
                    _DrawerRow(
                      icon: TablerIcons.restore,
                      title: context.l10n.queuesScreen,
                      onTap: () => open(QueueRestoreScreen.routeName),
                    ),
                    _DrawerRow(
                      icon: TablerIcons.file_text,
                      title: context.l10n.logs,
                      onTap: () => open(LogsScreen.routeName),
                    ),
                    _DrawerRow(
                      icon: TablerIcons.settings,
                      title: context.l10n.settings,
                      onTap: () => open(SettingsScreen.routeName),
                    ),
                  ]),
                ),
                // This causes an error when logging out if we show this widget
                if (finampUserHelper.currentUser != null) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                      child: Text(
                        context.l10n.activeLibraries,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4),
                      ),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) =>
                          _LibraryRow(view: finampUserHelper.currentUser!.views.values.elementAt(index)),
                      childCount: finampUserHelper.currentUser!.views.length,
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A plain Spotify menu row: outlined white icon and a title.
class _DrawerRow extends StatelessWidget {
  const _DrawerRow({required this.icon, required this.title, required this.onTap});

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 28, color: SpotifyColors.textPrimary),
            const SizedBox(width: 18),
            Expanded(
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A library to switch to: green when it is the active one, with Spotify's download button.
class _LibraryRow extends ConsumerWidget {
  const _LibraryRow({required this.view});

  final BaseItemDto view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finampUserHelper = GetIt.instance<FinampUserHelper>();
    final currentViewId = ref.watch(FinampUserHelper.finampCurrentUserProvider.select((value) => value?.currentViewId));
    final active = currentViewId == view.id;
    final color = active ? SpotifyColors.green : SpotifyColors.textPrimary;
    return Semantics(
      selected: active,
      child: InkWell(
        onTap: () async {
          finampUserHelper.setCurrentUserCurrentViewId(view.id);
          await Future<void>.delayed(const Duration(milliseconds: 300));
          // update state first to give visual feedback, then close menu
          if (!context.mounted) return;
          Navigator.of(context).pop();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Icon(getViewIcon(view.collectionType), size: 28, color: color),
              const SizedBox(width: 18),
              Expanded(
                child: Text(
                  view.name ?? context.l10n.unknownName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, color: color, fontWeight: active ? FontWeight.w700 : FontWeight.w400),
                ),
              ),
              SpotifyDownloadButton(
                size: 26,
                stub: DownloadStub.fromItem(item: view, type: DownloadItemType.collection),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final packageNameProvider = FutureProvider((Ref ref) async {
  final info = await PackageInfo.fromPlatform();
  if (Platform.isLinux) {
    return info.appName.capitalize;
  }
  return info.appName;
});

enum ConnectionStateInfo { syncing, downloading, deleting, connectedLocal, syncingLocal, downloadingLocal, other }
