import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';

/// Animated shimmer applied to skeleton placeholders while content loads,
/// like the grey pulsing boxes Spotify shows.
class SpotifyShimmer extends StatefulWidget {
  const SpotifyShimmer({super.key, required this.child});

  final Widget child;

  @override
  State<SpotifyShimmer> createState() => _SpotifyShimmerState();
}

class _SpotifyShimmerState extends State<SpotifyShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value * 2 - 0.5; // sweep from left to right, past the edges
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: const [SpotifyColors.card, Color(0xFF3E3E3E), SpotifyColors.card],
            stops: [(t - 0.3).clamp(0.0, 1.0), t.clamp(0.0, 1.0), (t + 0.3).clamp(0.0, 1.0)],
          ).createShader(bounds),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// One grey placeholder block.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.radius = 4});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: SpotifyColors.card, borderRadius: BorderRadius.circular(radius)),
  );
}

/// Skeleton of a list of rows (artwork + two lines of text).
/// Built from plain columns so it works in any parent (slivers, paged lists, intrinsic layouts).
class SpotifyListSkeleton extends StatelessWidget {
  const SpotifyListSkeleton({super.key, this.rows = 8, this.roundArtwork = false, this.libraryRows = false});

  final int rows;
  final bool roundArtwork;

  /// Library geometry (12dp margin, 64dp artwork, 80dp rows) instead of track rows.
  final bool libraryRows;

  @override
  Widget build(BuildContext context) {
    // Same geometry as ItemCollectionListTile / TrackListItemTile: 8dp side padding,
    // 6dp top padding, 54dp artwork, 10dp gap, 60dp per row.
    return SpotifyShimmer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < rows; index++)
            Padding(
              // the first real row sits a few dp lower (list padding)
              padding: libraryRows
                  ? const EdgeInsets.fromLTRB(spotifyRowSidePadding, 8, 12, 8)
                  : EdgeInsets.only(left: 8, right: 8, top: index == 0 ? 9 : 6),
              child: SizedBox(
                height: libraryRows ? spotifyRowArtworkSize : 54,
                child: Row(
                  children: [
                    SkeletonBox(
                      width: libraryRows ? spotifyRowArtworkSize : 54,
                      height: libraryRows ? spotifyRowArtworkSize : 54,
                      radius: roundArtwork ? 32 : 4,
                    ),
                    SizedBox(width: libraryRows ? 12 : 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FractionallySizedBox(
                            widthFactor: index.isEven ? 0.7 : 0.55,
                            child: const SkeletonBox(height: 14),
                          ),
                          const SizedBox(height: 9),
                          FractionallySizedBox(
                            widthFactor: index.isEven ? 0.4 : 0.5,
                            child: const SkeletonBox(height: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Two-column grid of placeholder tiles, built from rows (no scrollable inside).
class _SkeletonGrid extends StatelessWidget {
  const _SkeletonGrid({required this.count, required this.aspectRatio, required this.spacing, this.radius = 4});

  final int count;
  final double aspectRatio;
  final double spacing;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < (count / 2).ceil(); row++)
          Padding(
            padding: EdgeInsets.only(bottom: spacing),
            child: Row(
              children: [
                for (var col = 0; col < 2; col++) ...[
                  if (col == 1) SizedBox(width: spacing),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: aspectRatio,
                      child: SkeletonBox(height: double.infinity, radius: radius),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Skeleton of the Home shortcut grid (2 × 4 tiles).
class SpotifyShortcutGridSkeleton extends StatelessWidget {
  const SpotifyShortcutGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: SpotifyShimmer(child: const _SkeletonGrid(count: 8, aspectRatio: 3.1, spacing: 8)),
    );
  }
}

/// Skeleton of a horizontal row of cards with a heading.
class SpotifyCardRowSkeleton extends StatelessWidget {
  const SpotifyCardRowSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SpotifyShimmer(
      child: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SkeletonBox(width: 170, height: 20)),
            const SizedBox(height: 12),
            SizedBox(
              height: 200,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: 4,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (_, _) => const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 150, height: 150),
                    SizedBox(height: 10),
                    SkeletonBox(width: 110, height: 12),
                    SizedBox(height: 6),
                    SkeletonBox(width: 80, height: 10),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton of a grid of square tiles (e.g. the genre grid on Search).
class SpotifyTileGridSkeleton extends StatelessWidget {
  const SpotifyTileGridSkeleton({super.key, this.count = 8, this.aspectRatio = 1.75});

  final int count;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    return SpotifyShimmer(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _SkeletonGrid(count: count, aspectRatio: aspectRatio, spacing: 12, radius: 6),
      ),
    );
  }
}
