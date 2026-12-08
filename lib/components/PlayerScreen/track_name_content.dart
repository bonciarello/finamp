import 'package:finamp/components/AddToPlaylistScreen/add_to_playlist_button.dart';
import 'package:finamp/components/PlayerScreen/artist_chip.dart';
import 'package:finamp/components/PlayerScreen/player_buttons_more.dart';
import 'package:finamp/extensions/text_scaler.dart';
import 'package:finamp/l10n/app_localizations.dart';
import 'package:finamp/models/jellyfin_models.dart' as jellyfin_models;
import 'package:finamp/screens/player_screen.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/services/queue_service.dart';
import 'package:finamp/services/scrolling_text_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TrackNameContent extends ConsumerWidget {
  const TrackNameContent(this.controller, {super.key});

  final PlayerHideableController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(QueueService.queueProvider);

    if (queue?.currentTrack == null) {
      return const CircularProgressIndicator();
    }
    final currentTrack = queue!.currentTrack!;

    final jellyfin_models.BaseItemDto trackBaseItemDto = currentTrack.baseItem;

    // Spotify-style: big bold left-aligned title, artists below in grey,
    // "add to playlist" (and the overflow menu) on the right.
    Widget getContent(BoxConstraints constraints, double padding) {
      const actionsWidth = 96.0;
      final titleMaxWidth = constraints.maxWidth - padding - actionsWidth;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics.fromProperties(
                  properties: SemanticsProperties(
                    label: "${currentTrack.item.title} (${AppLocalizations.of(context)!.title})",
                  ),
                  excludeSemantics: true,
                  container: true,
                  child: Consumer(
                    builder: (context, ref, _) {
                      final text = currentTrack.item.title;
                      final isTwoLineMode = controller.shouldShow(PlayerHideable.twoLineTitle);

                      const textStyle = TextStyle(
                        fontSize: 22,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: Colors.white,
                      );

                      final textPainter = TextPainter(
                        text: TextSpan(text: text, style: textStyle),
                        textDirection: TextDirection.ltr,
                        maxLines: isTwoLineMode ? 2 : 1,
                        textScaler: MediaQuery.textScalerOf(context),
                      )..layout(maxWidth: titleMaxWidth);
                      final wouldOverflow = textPainter.didExceedMaxLines;
                      textPainter.dispose();

                      if (wouldOverflow &&
                          (ref.watch(finampSettingsProvider.preferMarqueeOverOverflowingTwoLine) || !isTwoLineMode)) {
                        return SizedBox(
                          width: titleMaxWidth,
                          height: 30 + MediaQuery.textScalerOf(context).heightAdjustment(22, heightFactor: 1.2),
                          child: ScrollingTextHelper(
                            id: ValueKey(currentTrack.item.id),
                            text: text,
                            style: textStyle,
                            alignment: TextAlign.start,
                          ),
                        );
                      }
                      return Text(
                        text,
                        style: textStyle,
                        maxLines: isTwoLineMode ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.start,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 2),
                ArtistChips(baseItem: trackBaseItemDto, backgroundColor: Colors.transparent, color: Colors.white70),
              ],
            ),
          ),
          // Spotify: plain white action icons next to the title
          IconTheme.merge(
            data: const IconThemeData(color: Colors.white),
            child: PlayerButtonsMore(
              item: trackBaseItemDto,
              queueItem: currentTrack,
              showHiddenPlayerActions: !controller.shouldShow(PlayerHideable.bottomActions),
            ),
          ),
          AddToPlaylistButton(item: trackBaseItemDto, queueItem: currentTrack, size: 30, color: Colors.white),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        double padding = ((constraints.maxWidth - 260) / 4).clamp(0, 20);
        return Padding(
          padding: EdgeInsets.only(left: padding, right: padding, bottom: 4.0),
          child: getContent(constraints, padding),
        );
      },
    );
  }
}
