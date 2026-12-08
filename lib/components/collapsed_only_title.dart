import 'package:flutter/material.dart';

/// App bar title that only appears once a Spotify-style expanded header has
/// collapsed, so the name is not displayed twice while the big header is visible.
/// Must be used as the `title` of a [SliverAppBar] with a flexible space.
class CollapsedOnlyTitle extends StatelessWidget {
  const CollapsedOnlyTitle({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final settings = context.dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    var opacity = 1.0;
    if (settings != null && settings.maxExtent > settings.minExtent) {
      final t = (settings.currentExtent - settings.minExtent) / (settings.maxExtent - settings.minExtent);
      opacity = (1.0 - t * 4).clamp(0.0, 1.0);
    }
    return Opacity(
      opacity: opacity,
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}
