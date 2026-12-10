import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';

class FinampExtendedFloatingActionButton extends StatelessWidget {
  const FinampExtendedFloatingActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.backgroundColor,
  });

  final IconData icon;
  final String label;
  final Color? backgroundColor;
  final void Function() onTap;

  @override
  Widget build(BuildContext context) {
    // Spotify-style floating pill: white with a black label
    const actualBackgroundColor = SpotifyColors.textPrimary;
    const textColor = Colors.black;

    return SizedBox(
      height: 48.0,
      child: FittedBox(
        child: FloatingActionButton.extended(
          onPressed: onTap,
          backgroundColor: actualBackgroundColor,
          shape: const StadiumBorder(),
          icon: Icon(icon, size: 20.0, color: textColor),
          label: Text(
            label,
            style: TextTheme.of(context).bodyMedium?.copyWith(color: textColor, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}
