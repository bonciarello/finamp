import 'package:finamp/components/now_playing_bar.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/screens/music_screen.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:finamp/components/spotify_wide_shell.dart';
import 'package:flutter/material.dart';
import 'package:finamp/components/AddToPlaylistScreen/new_playlist_dialog.dart';
import 'package:finamp/components/global_snackbar.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/services/item_helper.dart';
import 'package:finamp/services/jellyfin_api_helper.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';

enum SpotifyNavDestination {
  home,
  search,
  library,

  /// Not a page: opens the "Create" sheet (new playlist), like Spotify's fourth tab.
  create,
}

/// The "Create" tab is shown but disabled for now (greyed out, not tappable).
const bool spotifyCreateEnabled = false;

bool spotifyNavEnabled(SpotifyNavDestination destination) =>
    destination != SpotifyNavDestination.create || spotifyCreateEnabled;

/// The destination currently shown by the root [MusicScreen]; sub-pages use it
/// to highlight the tab they were opened from, like Spotify.
final ValueNotifier<SpotifyNavDestination> spotifyNavCurrent = ValueNotifier(SpotifyNavDestination.home);

/// Set by sub-pages (album, artist, …) to ask the root [MusicScreen] to switch tab
/// after they popped back to it.
final ValueNotifier<SpotifyNavDestination?> spotifyNavRequest = ValueNotifier(null);

/// Bottom chrome used on every page except the player: mini player plus the
/// Spotify-style navigation, over a gradient that fades the content into black.
/// The navigation hides while the keyboard is open.
class SpotifyBottomBar extends StatelessWidget {
  const SpotifyBottomBar({super.key, this.selected, this.onSelected});

  /// Highlighted destination; defaults to [spotifyNavCurrent].
  final SpotifyNavDestination? selected;

  /// Tap handler; defaults to popping back to the root page and switching tab there.
  final ValueChanged<SpotifyNavDestination>? onSelected;

  static void navigateFromSubpage(BuildContext context, SpotifyNavDestination destination) {
    Navigator.of(context).popUntil((route) => route.settings.name == MusicScreen.routeName || route.isFirst);
    spotifyNavRequest.value = null; // make sure listeners fire even for the same value
    spotifyNavRequest.value = destination;
  }

  @override
  Widget build(BuildContext context) {
    // large screens: navigation and mini player live in the side column
    if (SpotifyWideScope.of(context)) return const SizedBox.shrink();
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Color(0xB3000000), Color(0xF2000000), Colors.black],
          stops: [0.0, 0.3, 0.6, 1.0],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          NowPlayingBar(safeAreaBottom: keyboardOpen),
          if (!keyboardOpen)
            ValueListenableBuilder(
              valueListenable: spotifyNavCurrent,
              builder: (context, current, _) => SpotifyBottomNavBar(
                selected: selected ?? current,
                onSelected: onSelected ?? (destination) => navigateFromSubpage(context, destination),
              ),
            ),
        ],
      ),
    );
  }
}

/// Spotify-style bottom navigation: three icon + label destinations.
class SpotifyBottomNavBar extends StatelessWidget {
  const SpotifyBottomNavBar({super.key, required this.selected, required this.onSelected});

  final SpotifyNavDestination selected;
  final ValueChanged<SpotifyNavDestination> onSelected;

  @override
  Widget build(BuildContext context) {
    final items = [
      (SpotifyNavDestination.home, context.l10n.home),
      (SpotifyNavDestination.search, context.l10n.navSearch),
      (SpotifyNavDestination.library, context.l10n.navYourLibrary),
      (SpotifyNavDestination.create, context.l10n.navCreate),
    ];

    return SafeArea(
      top: false,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            for (final (dest, label) in items)
              Expanded(
                child: Opacity(
                  opacity: spotifyNavEnabled(dest) ? 1 : 0.4,
                  child: InkResponse(
                    onTap: !spotifyNavEnabled(dest)
                        ? null
                        : () =>
                              dest == SpotifyNavDestination.create ? showSpotifyCreateSheet(context) : onSelected(dest),
                    radius: 36,
                    highlightShape: BoxShape.circle,
                    child: Semantics(
                      selected: dest == selected,
                      button: true,
                      enabled: spotifyNavEnabled(dest),
                      label: label,
                      excludeSemantics: true,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SpotifyNavIcon(
                            destination: dest,
                            active: dest == selected,
                            color: dest == selected ? SpotifyColors.textPrimary : SpotifyColors.textSecondary,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              letterSpacing: 0.1,
                              fontWeight: dest == selected ? FontWeight.w700 : FontWeight.w400,
                              color: dest == selected ? SpotifyColors.textPrimary : SpotifyColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Hand-drawn versions of Spotify's navigation glyphs: outlined when idle,
/// filled (home, library) or bolder (search) when active.
class SpotifyNavIcon extends StatelessWidget {
  const SpotifyNavIcon({
    super.key,
    required this.destination,
    required this.active,
    required this.color,
    this.size = 26,
  });

  final SpotifyNavDestination destination;
  final bool active;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _SpotifyNavIconPainter(destination, active, color)),
    );
  }
}

class _SpotifyNavIconPainter extends CustomPainter {
  _SpotifyNavIconPainter(this.destination, this.active, this.color);

  final SpotifyNavDestination destination;
  final bool active;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // All glyphs are designed on a 24×24 grid.
    final s = size.width / 24.0;
    canvas.scale(s, s);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (destination) {
      case SpotifyNavDestination.home:
        // House with a pitched roof and a door.
        final house = Path()
          ..moveTo(3.5, 10.2)
          ..lineTo(12, 3.2)
          ..lineTo(20.5, 10.2)
          ..lineTo(20.5, 20.8)
          ..lineTo(14.6, 20.8)
          ..lineTo(14.6, 14.6)
          ..lineTo(9.4, 14.6)
          ..lineTo(9.4, 20.8)
          ..lineTo(3.5, 20.8)
          ..close();
        if (active) {
          canvas.drawPath(house, fill);
          canvas.drawPath(house, stroke..strokeWidth = 1.0);
        } else {
          canvas.drawPath(house, stroke);
        }
      case SpotifyNavDestination.search:
        // Magnifying glass; the active state is drawn with a heavier stroke.
        final w = active ? 3.0 : 2.0;
        stroke.strokeWidth = w;
        canvas.drawCircle(const Offset(10.4, 10.4), 6.6, stroke);
        canvas.drawLine(const Offset(15.3, 15.3), const Offset(20.6, 20.6), stroke);
      case SpotifyNavDestination.create:
        // Plus sign
        stroke.strokeWidth = active ? 3.0 : 2.0;
        canvas.drawLine(const Offset(12, 3.5), const Offset(12, 20.5), stroke);
        canvas.drawLine(const Offset(3.5, 12), const Offset(20.5, 12), stroke);
      case SpotifyNavDestination.library:
        // Two upright books and a leaning one.
        if (active) {
          canvas.drawRRect(RRect.fromLTRBR(3.0, 3.0, 6.6, 21.0, const Radius.circular(0.8)), fill);
          canvas.drawRRect(RRect.fromLTRBR(9.0, 3.0, 12.6, 21.0, const Radius.circular(0.8)), fill);
          final leaning = Path()
            ..moveTo(14.4, 4.4)
            ..lineTo(17.7, 3.1)
            ..lineTo(22.0, 19.7)
            ..lineTo(18.7, 21.0)
            ..close();
          canvas.drawPath(leaning, fill);
        } else {
          canvas.drawLine(const Offset(4.6, 3.6), const Offset(4.6, 20.4), stroke);
          canvas.drawLine(const Offset(10.6, 3.6), const Offset(10.6, 20.4), stroke);
          canvas.drawLine(const Offset(15.8, 4.2), const Offset(20.2, 20.0), stroke);
        }
    }
  }

  @override
  bool shouldRepaint(_SpotifyNavIconPainter old) =>
      old.destination != destination || old.active != active || old.color != color;
}

/// Spotify's "Create" sheet: currently one entry, a new (empty) playlist,
/// which is opened right after it has been created.
Future<void> showSpotifyCreateSheet(BuildContext context) async {
  final navigator = Navigator.of(context);
  final create = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          leading: Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(color: SpotifyColors.card, shape: BoxShape.circle),
            child: const Icon(TablerIcons.music, color: SpotifyColors.textSecondary, size: 26),
          ),
          title: Text(
            sheetContext.l10n.createPlaylistTitle,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(sheetContext.l10n.createPlaylistSubtitle),
          onTap: () => Navigator.of(sheetContext).pop(true),
        ),
      ),
    ),
  );
  if (create != true || !navigator.mounted) return;
  final result = await showDialog<(Future<BaseItemId>, String?)?>(
    context: navigator.context,
    builder: (_) => const NewPlaylistDialog(itemsToAdd: []),
  );
  if (result == null) return;
  try {
    final newId = await result.$1;
    final playlist = await GetIt.instance<JellyfinApiHelper>().getItemById(newId);
    if (navigator.mounted) openItemPage(playlist, navigator);
  } catch (e) {
    GlobalSnackbar.error(e);
  }
}
