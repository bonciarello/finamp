import 'package:flutter/material.dart';
import 'package:marquee/marquee.dart';

class ScrollingTextHelper extends StatelessWidget {
  const ScrollingTextHelper({
    super.key,
    required this.id,
    required this.text,
    this.style,
    this.alignment = TextAlign.start,
  });

  final Key id;
  final String text;
  final TextStyle? style;
  final TextAlign alignment;

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = (style ?? Theme.of(context).textTheme.bodyMedium)?.copyWith(
      height: 1.0, // Force single line height
    );

    final fontSize = effectiveStyle?.fontSize ?? 14.0;
    // Spotify-style marquee: waits at the aligned start, scrolls slowly, fades at the edges while moving.
    return SizedBox(
      height: fontSize * 1.3,
      child: Marquee(
        key: id,
        text: text,
        style: effectiveStyle,
        scrollAxis: Axis.horizontal,
        crossAxisAlignment: CrossAxisAlignment.center,
        blankSpace: 48.0,
        velocity: 32.0,
        startAfter: const Duration(milliseconds: 2500),
        pauseAfterRound: const Duration(milliseconds: 2500),
        accelerationDuration: const Duration(milliseconds: 600),
        accelerationCurve: Curves.easeIn,
        decelerationDuration: const Duration(milliseconds: 600),
        decelerationCurve: Curves.easeOut,
        fadingEdgeStartFraction: 0.06,
        fadingEdgeEndFraction: 0.06,
        showFadingOnlyWhenScrolling: true,
      ),
    );
  }
}
