import 'package:finamp/services/feedback_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';

class CTASmall extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool vertical;
  final bool disabled;
  final void Function() onPressed;

  const CTASmall({
    super.key,
    required this.text,
    required this.icon,
    this.vertical = false,
    this.disabled = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    // Spotify's primary button: green pill, black label (grey when disabled)
    final accentColor = disabled ? SpotifyColors.textSubdued : Colors.black;
    return FilledButton(
      onPressed: disabled
          ? null
          : () {
              FeedbackHelper.feedback(FeedbackType.selection);
              onPressed();
            },
      style: ButtonStyle(
        shape: WidgetStateProperty.all<OutlinedBorder>(const StadiumBorder()),
        padding: WidgetStateProperty.all<EdgeInsetsGeometry>(const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
        backgroundColor: WidgetStateProperty.all<Color>(disabled ? SpotifyColors.highlight : SpotifyColors.green),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        direction: vertical ? Axis.vertical : Axis.horizontal,
        alignment: vertical ? WrapAlignment.center : WrapAlignment.start,
        children: [
          Icon(icon, size: 20, color: accentColor, weight: 1.0),
          const SizedBox(width: 8, height: 4),
          Text(
            text,
            style: TextStyle(color: accentColor, fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
