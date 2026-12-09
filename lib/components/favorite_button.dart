import 'package:finamp/l10n/app_localizations.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/favorite_provider.dart';

class FavoriteButton extends ConsumerStatefulWidget {
  const FavoriteButton({
    super.key,
    required this.item,
    this.onlyIfFav = false,
    this.inPlayer = false,
    this.color,
    this.size,
    this.visualDensity,
    this.showFavoriteIconOnlyWhenFilterDisabled = false,
  });

  final BaseItemDto? item;
  final bool onlyIfFav;
  final bool inPlayer;
  final Color? color;
  final double? size;
  final VisualDensity? visualDensity;
  final bool showFavoriteIconOnlyWhenFilterDisabled;

  @override
  ConsumerState<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends ConsumerState<FavoriteButton> {
  @override
  Widget build(BuildContext context) {
    final isOffline = ref.watch(finampSettingsProvider.isOffline);

    if (widget.item == null) {
      return const SizedBox.shrink();
    }

    bool isFav = ref.watch(isFavoriteProvider(widget.item));
    if (widget.onlyIfFav) {
      if (isFav &&
          (!widget.showFavoriteIconOnlyWhenFilterDisabled || !ref.watch(finampSettingsProvider.onlyShowFavorites))) {
        // Spotify marks saved items with a small green check
        return Icon(
          TablerIcons.circle_check_filled,
          color: SpotifyColors.green,
          size: widget.size ?? 24.0,
          semanticLabel: AppLocalizations.of(context)!.favorite,
        );
      } else {
        return const SizedBox.shrink();
      }
    } else {
      return IconButton(
        icon: Icon(isFav ? Icons.favorite : Icons.favorite_outline, size: widget.size ?? 24.0),
        color: widget.color ?? IconTheme.of(context).color,
        disabledColor: (widget.color ?? IconTheme.of(context).color)!.withValues(alpha: 0.3),
        visualDensity: widget.visualDensity ?? VisualDensity.compact,
        tooltip: AppLocalizations.of(context)!.favorite,
        onPressed: isOffline
            ? null
            : () {
                ref.read(isFavoriteProvider(widget.item).notifier).updateFavorite(!isFav);
              },
      );
    }
  }
}

/// Spotify-style "Follow" / "Following" pill, backed by Jellyfin favorites.
class SpotifyFollowButton extends ConsumerWidget {
  const SpotifyFollowButton({super.key, required this.item});

  final BaseItemDto item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFav = ref.watch(isFavoriteProvider(item));
    final isOffline = ref.watch(finampSettingsProvider.isOffline);
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: BorderSide(color: isFav ? Colors.white : SpotifyColors.textSecondary),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        minimumSize: const Size(0, 34),
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
      ),
      onPressed: isOffline ? null : () => ref.read(isFavoriteProvider(item).notifier).updateFavorite(!isFav),
      child: Text(isFav ? AppLocalizations.of(context)!.following : AppLocalizations.of(context)!.follow),
    );
  }
}

/// Spotify-style "save to library" toggle: outlined "+" circle, green check once saved
/// (backed by Jellyfin favorites).
class SpotifySaveButton extends ConsumerWidget {
  const SpotifySaveButton({super.key, required this.item, this.size = 28});

  final BaseItemDto item;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFav = ref.watch(isFavoriteProvider(item));
    final isOffline = ref.watch(finampSettingsProvider.isOffline);
    return IconButton(
      tooltip: AppLocalizations.of(context)!.favorite,
      icon: Icon(
        isFav ? TablerIcons.circle_check_filled : TablerIcons.circle_plus,
        size: size,
        color: isFav ? SpotifyColors.green : SpotifyColors.textSecondary,
      ),
      onPressed: isOffline ? null : () => ref.read(isFavoriteProvider(item).notifier).updateFavorite(!isFav),
    );
  }
}
