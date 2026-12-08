import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

enum SpotifyNavDestination { home, search, library }

/// Spotify-style bottom navigation: three icon + label destinations on a
/// gradient that fades the content behind it into black.
class SpotifyBottomNavBar extends StatelessWidget {
  const SpotifyBottomNavBar({super.key, required this.selected, required this.onSelected});

  final SpotifyNavDestination selected;
  final ValueChanged<SpotifyNavDestination> onSelected;

  @override
  Widget build(BuildContext context) {
    final items = [
      (SpotifyNavDestination.home, TablerIcons.home, TablerIcons.home_filled, context.l10n.home),
      (SpotifyNavDestination.search, TablerIcons.search, TablerIcons.zoom_filled, context.l10n.navSearch),
      (SpotifyNavDestination.library, TablerIcons.books, TablerIcons.books, context.l10n.navYourLibrary),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [SpotifyColors.background.withValues(alpha: 0.85), Colors.black],
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              for (final (dest, icon, selectedIcon, label) in items)
                Expanded(
                  child: InkResponse(
                    onTap: () => onSelected(dest),
                    radius: 36,
                    child: Semantics(
                      selected: dest == selected,
                      button: true,
                      label: label,
                      excludeSemantics: true,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            dest == selected ? selectedIcon : icon,
                            size: 26,
                            color: dest == selected ? SpotifyColors.textPrimary : SpotifyColors.textSecondary,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: dest == selected ? FontWeight.w600 : FontWeight.w400,
                              color: dest == selected ? SpotifyColors.textPrimary : SpotifyColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
