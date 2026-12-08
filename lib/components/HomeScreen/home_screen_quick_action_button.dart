import 'package:finamp/services/feedback_helper.dart';
import 'package:finamp/utils/platform_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';

class HomeScreenQuickActionButton extends StatelessWidget {
  final String text;
  final String? label;
  final IconData icon;
  final double width;
  final bool vertical;
  final void Function() onPressed;
  final void Function()? onSecondaryPressed;
  final bool disabled;

  const HomeScreenQuickActionButton({
    super.key,
    required this.text,
    this.label,
    required this.icon,
    required this.width,
    this.vertical = false,
    required this.onPressed,
    this.onSecondaryPressed,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final accentColor = disabled
        ? ColorScheme.of(context).primary.withValues(alpha: 0.5)
        : ColorScheme.of(context).primary;

    final buttonChildren = [
      Icon(icon, size: vertical ? 16 : 20, color: accentColor, weight: 1.0, applyTextScaling: true),
      Text(
        text,
        style: TextStyle(
          color:
              (Theme.brightnessOf(context) == Brightness.light
                      ? Color.alphaBlend(accentColor.withValues(alpha: 0.33), Colors.black)
                      : Colors.white)
                  .withValues(alpha: disabled ? 0.5 : 1.0),
          fontSize: 13,
          height: 1.15,
          fontWeight: FontWeight.w700,
        ),
        textAlign: vertical ? TextAlign.center : TextAlign.start,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    ];

    final buttonContent = vertical
        ? Column(mainAxisAlignment: MainAxisAlignment.center, spacing: isDesktop ? 4.0 : 6.0, children: buttonChildren)
        // Spotify-style shortcut tile: icon on the left, bold label left-aligned.
        : Row(
            spacing: 10.0,
            children: [
              buttonChildren[0],
              Expanded(child: buttonChildren[1]),
            ],
          );

    return Semantics(
      label: text,
      tooltip: label,
      button: true,
      focusable: true,
      onLongPressHint: label,
      excludeSemantics: true, // replace child semantics with custom semantics
      container: true,
      child: SizedBox(
        width: width,
        child: GestureDetector(
          onLongPress: disabled || onSecondaryPressed == null
              ? null
              : () {
                  FeedbackHelper.feedback(FeedbackType.selection);
                  onSecondaryPressed!();
                },
          onSecondaryTap: disabled || onSecondaryPressed == null
              ? null
              : () {
                  FeedbackHelper.feedback(FeedbackType.selection);
                  onSecondaryPressed!();
                },
          child: FilledButton(
            onPressed: disabled
                ? null
                : () {
                    FeedbackHelper.feedback(FeedbackType.selection);
                    onPressed();
                  },

            style: ButtonStyle(
              shape: WidgetStateProperty.all<RoundedRectangleBorder>(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
              ),
              padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
                EdgeInsets.symmetric(horizontal: 12, vertical: isDesktop ? 16 : 8),
              ),
              backgroundColor: WidgetStateProperty.all<Color>(
                SpotifyColors.card.withValues(alpha: disabled ? 0.5 : 1.0),
              ),
            ),
            child: buttonContent,
          ),
        ),
      ),
    );
  }
}
