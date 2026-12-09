import 'package:finamp/components/spotify_bottom_nav_bar.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';

/// Wraps every settings page in Spotify's settings look: a grey top bar with a centred bold title,
/// roomier rows with grey subtitles, and the bottom navigation (with the mini player) underneath.
class SpotifySettingsFrame extends StatelessWidget {
  const SpotifySettingsFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: SpotifyColors.settingsBar,
          centerTitle: true,
          titleTextStyle: const TextStyle(
            fontFamily: spotifyFontFamily,
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: SpotifyColors.textPrimary,
          ),
          actionsIconTheme: const IconThemeData(color: SpotifyColors.textPrimary),
        ),
        listTileTheme: theme.listTileTheme.copyWith(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          minVerticalPadding: 10,
          horizontalTitleGap: 20,
          iconColor: SpotifyColors.textPrimary,
        ),
        dividerTheme: const DividerThemeData(color: SpotifyColors.divider, thickness: 1, space: 32),
      ),
      child: Scaffold(body: child, bottomNavigationBar: const SpotifyBottomBar()),
    );
  }
}
