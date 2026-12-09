import 'package:finamp/components/SettingsScreen/logout_list_tile.dart';
import 'package:finamp/components/finamp_app_bar_back_button.dart';
import 'package:finamp/components/finamp_icon.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/services/finamp_user_helper.dart';
import 'package:finamp/services/music_player_background_task.dart';
import 'package:finamp/services/spotify_update_service.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:get_it/get_it.dart';
import 'package:finamp/l10n/app_localizations.dart';
import 'package:finamp/menus/client_certificate_authentication_menu.dart';
import 'package:finamp/menus/quick_connect_authorization_menu.dart';
import 'package:finamp/menus/server_sharing_menu.dart';
import 'package:finamp/screens/accessibility_settings_screen.dart';
import 'package:finamp/screens/audio_service_settings_screen.dart';
import 'package:finamp/screens/downloads_settings_screen.dart';
import 'package:finamp/screens/home_screen_settings_screen.dart';
import 'package:finamp/screens/interaction_settings_screen.dart';
import 'package:finamp/screens/language_selection_screen.dart';
import 'package:finamp/screens/layout_settings_screen.dart';
import 'package:finamp/screens/network_settings_screen.dart';
import 'package:finamp/screens/playback_reporting_settings_screen.dart';
import 'package:finamp/screens/quick_settings_screen.dart';
import 'package:finamp/screens/transcoding_settings_screen.dart';
import 'package:finamp/screens/view_selector.dart';
import 'package:finamp/screens/volume_normalization_settings_screen.dart';
import 'package:finamp/services/client_certificate_installer.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:locale_names/locale_names.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  static const routeName = "/settings";

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const repoLink = "https://github.com/finamp-app/finamp";
  static const releaseNotesLink = "https://github.com/finamp-app/finamp/releases";
  static const translationsLink = "https://hosted.weblate.org/projects/finamp";

  Future<void> _showAbout(BuildContext context) async {
    final localizations = AppLocalizations.of(context)!;
    final applicationLegalese = AppLocalizations.of(context)!.applicationLegalese(repoLink);
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    if (!context.mounted) return;

    ThemeData theme = Theme.of(context);
    const linkStyle = TextStyle(color: Colors.blue, decoration: TextDecoration.underline);

    showAboutDialog(
      context: context,
      applicationName: packageInfo.appName,
      applicationVersion: packageInfo.version,
      applicationIcon: Padding(padding: const EdgeInsets.only(top: 8.0), child: FinampIcon(56, 56)),
      applicationLegalese: applicationLegalese,
      children: [
        const SizedBox(height: 20),
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: TextStyle(color: theme.textTheme.bodyMedium!.color),
            children: [
              TextSpan(
                text: localizations.finampTagline,
                style: const TextStyle(fontStyle: FontStyle.italic, fontWeight: FontWeight.w500),
              ),
              const TextSpan(text: '\n\n'),
              TextSpan(text: localizations.aboutContributionPrompt),
              const TextSpan(text: '\n\n'),
              TextSpan(text: '${localizations.aboutContributionLink}\n'),
              TextSpan(
                text: repoLink,
                style: linkStyle,
                recognizer: TapGestureRecognizer()..onTap = () async => await launchUrl(Uri.parse(repoLink)),
              ),
              const TextSpan(text: '\n\n'),
              TextSpan(text: '${localizations.aboutTranslations}\n'),
              TextSpan(
                text: translationsLink,
                style: linkStyle,
                recognizer: TapGestureRecognizer()..onTap = () async => await launchUrl(Uri.parse(translationsLink)),
              ),
              const TextSpan(text: '\n\n'),
              TextSpan(text: '${localizations.aboutReleaseNotes}\n'),
              TextSpan(
                text: releaseNotesLink,
                style: linkStyle,
                recognizer: TapGestureRecognizer()..onTap = () async => await launchUrl(Uri.parse(releaseNotesLink)),
              ),
              const TextSpan(text: '\n\n\n'),
              TextSpan(
                text: localizations.aboutThanks,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _setOffline(bool value) {
    if (FinampSettingsHelper.finampSettings.autoOffline != AutoOfflineOption.disabled) {
      // a manual change pauses the automatic offline mode, like the switch in the menu
      FinampSetters.setAutoOfflineListenerActive(false);
    }
    FinampSetters.setIsOffline(value);
    GetIt.instance<MusicPlayerBackgroundTask>().refreshPlaybackStateAndMediaNotification();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isOffline = ref.watch(finampSettingsProvider.isOffline);
    final shouldTranscode = ref.watch(finampSettingsProvider.shouldTranscode);
    void open(String routeName, {Object? arguments}) =>
        Navigator.of(context).pushNamed(routeName, arguments: arguments);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settings),
        leading: FinampAppBarBackButton(),
        actions: [
          FinampSettingsHelper.makeSettingsResetButtonWithDialog(
            context,
            FinampSettingsHelper.resetAllSettings,
            isGlobal: true,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: 16, bottom: 120),
        children: [
          // Spotify's quick toggles at the top of the settings
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  _QuickTile(
                    icon: TablerIcons.cloud_off,
                    title: l10n.offlineMode,
                    status: isOffline ? l10n.spotifySettingsOn : l10n.spotifySettingsOff,
                    active: isOffline,
                    onTap: () => _setOffline(!isOffline),
                  ),
                  _QuickTile(
                    icon: TablerIcons.transform,
                    title: l10n.transcoding,
                    status: shouldTranscode ? l10n.spotifySettingsOn : l10n.spotifySettingsOff,
                    active: shouldTranscode,
                    onTap: () => FinampSetters.setShouldTranscode(!shouldTranscode),
                  ),
                  _QuickTile(
                    icon: TablerIcons.sparkles,
                    title: l10n.quickSettingsScreen,
                    onTap: () => open(QuickSettingsScreen.routeName, arguments: QuickSettingsScreen.fromSettingsScreen),
                  ),
                ],
              ),
            ),
          ),
          _SettingsRow(
            icon: TablerIcons.home,
            title: l10n.homeScreenSettingsTitle,
            subtitle: l10n.spotifySettingsHomeSubtitle,
            onTap: () => open(HomeScreenSettingsScreen.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.transform,
            title: l10n.transcoding,
            subtitle: l10n.spotifySettingsTranscodingSubtitle,
            onTap: () => open(TranscodingSettingsScreen.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.circle_arrow_down,
            title: l10n.downloadSettings,
            subtitle: l10n.spotifySettingsDownloadsSubtitle,
            onTap: () => open(DownloadsSettingsScreen.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.wifi,
            title: l10n.networkSettingsTitle,
            subtitle: l10n.spotifySettingsNetworkSubtitle,
            onTap: () => open(NetworkSettingsScreen.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.volume,
            title: l10n.audioService,
            subtitle: l10n.spotifySettingsAudioSubtitle,
            onTap: () => open(AudioServiceSettingsScreen.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.devices,
            title: l10n.playbackReportingSettingsTitle,
            subtitle: l10n.spotifySettingsReportingSubtitle,
            onTap: () => open(PlaybackReportingSettingsScreen.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.chart_bar,
            title: l10n.volumeNormalizationSettingsTitle,
            subtitle: l10n.spotifySettingsNormalizationSubtitle,
            onTap: () => open(VolumeNormalizationSettingsScreen.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.hand_finger,
            title: l10n.interactions,
            subtitle: l10n.spotifySettingsInteractionsSubtitle,
            onTap: () => open(InteractionSettingsScreen.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.layout_grid,
            title: l10n.layoutAndTheme,
            subtitle: l10n.spotifySettingsLayoutSubtitle,
            onTap: () => open(LayoutSettingsScreen.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.accessible,
            title: l10n.accessibility,
            subtitle: l10n.spotifySettingsAccessibilitySubtitle,
            onTap: () => open(AccessibilitySettingsScreen.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.books,
            title: l10n.selectMusicLibraries,
            subtitle: isOffline
                ? l10n.notAvailableInOfflineMode
                : GetIt.instance<FinampUserHelper>().currentUser?.currentView?.name,
            enabled: !isOffline,
            onTap: () => open(ViewSelector.routeName),
          ),
          _SettingsRow(
            icon: TablerIcons.language,
            title: l10n.language,
            subtitle: ref.watch(finampSettingsProvider.locale)?.nativeDisplayLanguage ?? l10n.system,
            onTap: () => open(LanguageSelectionScreen.routeName),
          ),
          const Divider(),
          _SettingsRow(
            icon: TablerIcons.access_point,
            title: l10n.serverSharingMenuButtonTitle,
            subtitle: l10n.spotifySettingsServerSharingSubtitle,
            onTap: () => showServerSharingPanel(context: context),
          ),
          _SettingsRow(
            icon: TablerIcons.lock_bolt,
            title: l10n.quickConnectAuthorizationMenuButtonTitle,
            subtitle: l10n.spotifySettingsQuickConnectSubtitle,
            onTap: () => showQuickConnectAuthorizationMenu(context: context),
          ),
          _SettingsRow(
            icon: TablerIcons.certificate,
            title: l10n.clientCertificate,
            subtitle: !ClientCertificateInstaller.isSupported
                ? l10n.clientCertificatesUnsupported
                : ref.watch(finampSettingsProvider.clientCertificate) != null
                ? l10n.clientCertificateInstalled
                : l10n.clientCertificateUnavailable,
            enabled: ClientCertificateInstaller.isSupported,
            onTap: () => showClientCertificateMenu(context: context),
          ),
          if (SpotifyUpdateService.isSupported)
            _SettingsRow(
              icon: TablerIcons.refresh_alert,
              title: l10n.spotifyUpdateCheckTitle,
              subtitle: l10n.spotifyUpdateCheckSubtitle,
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                messenger.showSnackBar(SnackBar(content: Text(l10n.spotifyUpdateChecking)));
                final result = await SpotifyUpdateService.checkNow(context);
                messenger.hideCurrentSnackBar();
                if (result == UpdateCheckResult.available) return;
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      result == UpdateCheckResult.upToDate ? l10n.spotifyUpdateUpToDate : l10n.spotifyUpdateCheckFailed,
                    ),
                  ),
                );
              },
            ),
          FutureBuilder(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) => _SettingsRow(
              icon: TablerIcons.info_circle,
              title: l10n.about,
              subtitle: l10n.spotifySettingsAboutSubtitle(snapshot.data?.version ?? ""),
              onTap: () => _showAbout(context),
            ),
          ),
          const SizedBox(height: 16),
          // Spotify's white "Log out" pill
          Center(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: SpotifyColors.textPrimary,
                foregroundColor: Colors.black,
                disabledBackgroundColor: SpotifyColors.highlight,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                textStyle: const TextStyle(fontFamily: spotifyFontFamily, fontSize: 15, fontWeight: FontWeight.w700),
              ),
              onPressed: isOffline ? null : () => showLogoutUserDialog(context),
              child: Text(l10n.logOut),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of Spotify's grey toggle tiles at the top of the settings.
class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.icon, required this.title, this.status, this.active = false, required this.onTap});

  final IconData icon;
  final String title;
  final String? status;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? SpotifyColors.green : SpotifyColors.textPrimary;
    return Expanded(
      child: Material(
        color: SpotifyColors.card,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(height: 8),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: SpotifyColors.textPrimary),
                ),
                if (status != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    status!,
                    style: TextStyle(fontSize: 12.5, color: active ? SpotifyColors.green : SpotifyColors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A Spotify settings category: outlined icon, title and a grey "A • B" summary.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.enabled = true,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      enabled: enabled,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minVerticalPadding: 11,
      minTileHeight: 0,
      leading: Icon(icon, size: 28, color: enabled ? SpotifyColors.textPrimary : SpotifyColors.textSubdued),
      title: Text(title, style: const TextStyle(fontSize: 17)),
      subtitle: subtitle == null || subtitle!.isEmpty ? null : Text(subtitle!),
      onTap: onTap,
    );
  }
}
