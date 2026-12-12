import 'dart:convert';
import 'dart:io';

import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

final _updateLogger = Logger("SpotifyUpdateService");

/// Repository whose GitHub releases carry the APKs built by `.github/workflows/release-spotify.yml`.
const spotifyUpdateRepository = "bonciarello/finify";

/// A newer APK published as a GitHub release.
class AppUpdate {
  const AppUpdate({
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.releaseUrl,
    required this.notes,
  });

  final String versionName;
  final int versionCode;
  final String apkUrl;
  final String releaseUrl;
  final String notes;
}

enum UpdateCheckResult { available, upToDate, failed }

/// Checks this fork's latest GitHub release and offers to install it.
class SpotifyUpdateService {
  SpotifyUpdateService._();

  static bool _checkedThisLaunch = false;

  /// Only Android APKs are published.
  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  /// Returns the latest release if it is newer than the installed build, null if not.
  /// Throws when the check itself fails.
  static Future<AppUpdate?> fetchUpdate() async {
    final response = await http
        .get(
          Uri.parse("https://api.github.com/repos/$spotifyUpdateRepository/releases/latest"),
          headers: const {"Accept": "application/vnd.github+json", "User-Agent": "Finify"},
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 404) return null; // no release yet
    if (response.statusCode != 200) {
      throw HttpException("GitHub answered ${response.statusCode}");
    }
    final release = jsonDecode(response.body) as Map<String, dynamic>;
    final body = (release["body"] as String?) ?? "";
    final versionCode = int.tryParse(RegExp(r"versionCode:\s*(\d+)").firstMatch(body)?.group(1) ?? "");
    final assets = (release["assets"] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();
    final apk = assets.where((asset) => (asset["name"] as String? ?? "").endsWith(".apk")).firstOrNull;
    if (versionCode == null || apk == null) return null;

    final installed = int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0;
    if (versionCode <= installed) return null;

    final tag = (release["tag_name"] as String? ?? "").replaceFirst(RegExp(r"^[a-z]+-v"), "");
    final notes = body
        .split("\n")
        .where((line) => !line.startsWith("<!--") && !line.startsWith("Built from"))
        .join("\n")
        .trim();
    return AppUpdate(
      versionName: tag,
      versionCode: versionCode,
      apkUrl: apk["browser_download_url"] as String,
      releaseUrl: release["html_url"] as String? ?? "https://github.com/$spotifyUpdateRepository/releases",
      notes: notes,
    );
  }

  /// Silent check once per launch, for release builds of the Spotify fork only.
  static Future<void> checkOnStartup(BuildContext context) async {
    if (_checkedThisLaunch || !isSupported || !kReleaseMode) return;
    _checkedThisLaunch = true;
    try {
      final info = await PackageInfo.fromPlatform();
      if (!info.packageName.endsWith(".spotify")) return;
      final update = await fetchUpdate();
      if (update != null && context.mounted) await showUpdateSheet(context, update);
    } catch (e) {
      _updateLogger.info("Update check failed: $e");
    }
  }

  /// Manual check from the settings.
  static Future<UpdateCheckResult> checkNow(BuildContext context) async {
    try {
      final update = await fetchUpdate();
      if (update == null) return UpdateCheckResult.upToDate;
      if (context.mounted) await showUpdateSheet(context, update);
      return UpdateCheckResult.available;
    } catch (e) {
      _updateLogger.warning("Update check failed: $e");
      return UpdateCheckResult.failed;
    }
  }

  /// Spotify-style sheet: version, release notes, green "Update" pill.
  static Future<void> showUpdateSheet(BuildContext context, AppUpdate update) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: SpotifyColors.elevated,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
      builder: (sheetContext) {
        final l10n = sheetContext.l10n;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.system_update_rounded, size: 44, color: SpotifyColors.green),
                const SizedBox(height: 16),
                Text(
                  l10n.spotifyUpdateAvailableTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.spotifyUpdateAvailableBody(update.versionName),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, color: SpotifyColors.textSecondary),
                ),
                if (update.notes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: SingleChildScrollView(
                      child: Text(
                        update.notes,
                        style: const TextStyle(fontSize: 14, color: SpotifyColors.textSecondary),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    // the browser downloads the APK; opening it installs the update
                    await launchUrl(Uri.parse(update.apkUrl), mode: LaunchMode.externalApplication);
                  },
                  child: Text(l10n.spotifyUpdateNow),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: () => Navigator.of(sheetContext).pop(), child: Text(l10n.spotifyUpdateLater)),
              ],
            ),
          ),
        );
      },
    );
  }
}
