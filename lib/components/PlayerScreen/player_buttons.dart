import 'dart:async';

import 'package:finamp/components/PlayerScreen/player_buttons_loop_mode.dart';
import 'package:finamp/components/PlayerScreen/player_buttons_playback_order.dart';
import 'package:finamp/components/Shortcuts/global_shortcut_manager.dart';
import 'package:finamp/components/Shortcuts/music_control_shortcuts.dart';
import 'package:finamp/components/audio_fade_progress_visualizer_container.dart';
import 'package:finamp/l10n/app_localizations.dart';
import 'package:finamp/screens/player_screen.dart';
import 'package:finamp/services/feedback_helper.dart';
import 'package:finamp/utils/locale_helper.dart';
import 'package:finamp/utils/platform_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';

import '../../services/media_state_stream.dart';
import '../../services/music_player_background_task.dart';

class PlayerButtons extends ConsumerWidget {
  const PlayerButtons(this.controller, {super.key});

  final PlayerHideableController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audioHandler = GetIt.instance<MusicPlayerBackgroundTask>();

    // Spotify-style: transport icons are always plain white.
    return IconTheme.merge(
      data: const IconThemeData(color: Colors.white),
      child: Row(
        mainAxisSize: MainAxisSize.max,
        // Spotify: shuffle and repeat glyphs sit on the artwork edges, the rest is spread evenly
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        textDirection: TextDirection.ltr,
        children: [
          if (controller.shouldShow(PlayerHideable.loopShuffleButtons))
            Transform.translate(offset: const Offset(-_iconButtonGlyphInset, 0), child: PlayerButtonsPlaybackOrder()),
          Semantics.fromProperties(
            properties: SemanticsProperties(
              label: AppLocalizations.of(context)!.skipToPreviousTrackButtonTooltip,
              button: true,
            ),
            container: true,
            excludeSemantics: true,
            child: IconButton(
              tooltip: getStringComponentsInLocaleOrder(context, [
                AppLocalizations.of(context)!.skipToPreviousTrackButtonTooltip,
                if (isDesktop) "(${GlobalShortcuts.getDisplay(SkipToPreviousIntent)})",
              ], separator: "\n"),
              icon: const Icon(TablerIcons.player_skip_back_filled, size: 36),
              onPressed: () async {
                FeedbackHelper.feedback(FeedbackType.light);
                await audioHandler.skipToPrevious();
              },
            ),
          ),
          Semantics.fromProperties(
            properties: SemanticsProperties(
              label: AppLocalizations.of(context)!.togglePlaybackButtonTooltip,
              button: true,
            ),
            container: true,
            excludeSemantics: true,
            child: _RoundedIconButton(
              // Spotify-style: big white circle with a black glyph.
              width: controller.shouldShow(PlayerHideable.bigPlayButton) ? 68 : 56,
              height: controller.shouldShow(PlayerHideable.bigPlayButton) ? 68 : 56,
              borderRadius: BorderRadius.circular(999),
              background: Colors.white,
              onTap: () {
                FeedbackHelper.feedback(FeedbackType.light);
                unawaited(audioHandler.togglePlayback());
              },
              label: AppLocalizations.of(context)!.togglePlaybackButtonTooltip,
              tooltip: getStringComponentsInLocaleOrder(context, [
                AppLocalizations.of(context)!.togglePlaybackButtonTooltip,
                if (isDesktop) "(${GlobalShortcuts.getDisplay(TogglePlaybackIntent)})",
              ], separator: "\n"),
              icon: AudioFadeProgressVisualizerContainer(
                key: const Key("PlayerButtonAudioFadeProgressVisualizer"),
                borderRadius: const BorderRadius.all(Radius.circular(999)),
                color: Colors.black.withAlpha(60),
                child: IconTheme.merge(
                  data: const IconThemeData(color: Colors.black),
                  child: PlayerButtons.buildPlayPauseIcon(ref, shadow: false),
                ),
              ),
            ),
          ),
          Semantics.fromProperties(
            properties: SemanticsProperties(
              label: AppLocalizations.of(context)!.skipToNextTrackButtonTooltip,
              button: true,
            ),
            container: true,
            excludeSemantics: true,
            child: IconButton(
              tooltip: getStringComponentsInLocaleOrder(context, [
                AppLocalizations.of(context)!.skipToNextTrackButtonTooltip,
                if (isDesktop) "(${GlobalShortcuts.getDisplay(SkipToNextIntent)})",
              ], separator: "\n"),
              icon: const Icon(TablerIcons.player_skip_forward_filled, size: 36),
              onPressed: () async {
                FeedbackHelper.feedback(FeedbackType.light);
                await audioHandler.skipToNext();
              },
            ),
          ),
          if (controller.shouldShow(PlayerHideable.loopShuffleButtons))
            Transform.translate(offset: const Offset(_iconButtonGlyphInset, 0), child: PlayerButtonsLoopMode()),
        ],
      ),
    );
  }

  static Widget buildPlayPauseIcon(WidgetRef ref, {required bool shadow}) {
    final playing = ref.watch(
      mediaStateProvider.select((x) => x.playbackState.playing && x.fadeDirection != FadeDirection.fadeOut),
    );

    // Spotify shows a plain play glyph also when the queue has finished.
    if (playing) {
      return Icon(
        TablerIcons.player_pause_filled,
        shadows: shadow ? <Shadow>[Shadow(color: Colors.black, blurRadius: 10.0)] : null,
        size: 32,
      );
    } else {
      return Icon(
        TablerIcons.player_play_filled,
        shadows: shadow ? <Shadow>[Shadow(color: Colors.black, blurRadius: 10.0)] : null,
        size: 32,
      );
    }
  }
}

/// Space between an [IconButton]'s edge and its 24dp glyph (48dp tap target),
/// used to put glyphs exactly on the artwork edges.
const double _iconButtonGlyphInset = 12;

class _RoundedIconButton extends StatelessWidget {
  const _RoundedIconButton({
    required this.icon,
    required this.label,
    this.tooltip,
    this.borderRadius,
    this.width = 48,
    this.height = 48,
    this.onTap,
    this.background,
  });

  final Color? background;
  final Widget icon;
  final String? label;
  final String? tooltip;
  final BorderRadius? borderRadius;
  final double width;
  final double height;
  final VoidCallback? onTap;

  Widget _addDropShadow(Icon icon, BuildContext context) {
    // If only Icon had a .copyWith() function lol
    return Icon(
      icon.icon,
      color: icon.color,
      key: icon.key,
      semanticLabel: icon.semanticLabel,
      size: icon.size,
      textDirection: icon.textDirection,
      shadows:
          icon.shadows ??
          [
            BoxShadow(
              blurRadius: 2,
              offset: const Offset(0, 2),
              color: (icon.color ?? IconTheme.of(context).color)!.withValues(alpha: 0.25),
            ),
          ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final actualBorderRadius = borderRadius ?? BorderRadius.circular(height);
    final actualIcon = icon is Icon ? _addDropShadow(icon as Icon, context) : icon;
    final button = SizedBox(
      width: width,
      height: height,
      child: Material(
        borderRadius: actualBorderRadius,
        color: background ?? IconTheme.of(context).color!.withValues(alpha: 0.15),
        child: InkWell(borderRadius: actualBorderRadius, onTap: onTap, child: actualIcon),
      ),
    );

    return Semantics(
      excludeSemantics: true,
      label: label,
      tooltip: tooltip,
      hint: tooltip,
      button: true,
      child: tooltip != null ? Tooltip(message: tooltip!, triggerMode: TooltipTriggerMode.tap, child: button) : button,
    );
  }
}
