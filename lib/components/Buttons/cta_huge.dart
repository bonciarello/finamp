import 'package:finamp/services/feedback_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';

class CTAHuge extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool vertical;
  final void Function() onPressed;
  final bool disabled;

  const CTAHuge({
    super.key,
    required this.text,
    required this.icon,
    this.vertical = false,
    required this.onPressed,
    this.disabled = false,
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
        padding: WidgetStateProperty.all<EdgeInsetsGeometry>(const EdgeInsets.symmetric(horizontal: 24, vertical: 20)),
        backgroundColor: WidgetStateProperty.all<Color>(disabled ? SpotifyColors.highlight : SpotifyColors.green),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        direction: vertical ? Axis.vertical : Axis.horizontal,
        alignment: vertical ? WrapAlignment.center : WrapAlignment.start,
        children: [
          Icon(icon, size: 28, color: accentColor, weight: 1.5),
          const SizedBox(width: 12),
          Text(
            text,
            style: TextStyle(color: accentColor, fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
