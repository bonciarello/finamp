import 'package:finamp/components/spotify_skeleton.dart';
import 'package:flutter/material.dart';

/// First-page loading state of paged lists: Spotify-style skeleton rows instead of a spinner.
class FirstPageProgressIndicator extends StatelessWidget {
  const FirstPageProgressIndicator({super.key, this.grid = false, this.libraryRows = false});

  /// Library collection rows (bigger) instead of track rows.
  final bool libraryRows;

  /// Show square tiles instead of rows (grid view).
  final bool grid;

  @override
  Widget build(BuildContext context) => grid
      ? const Padding(padding: EdgeInsets.only(top: 8), child: SpotifyTileGridSkeleton(count: 6, aspectRatio: 0.8))
      : SpotifyListSkeleton(libraryRows: libraryRows);
}
