import 'dart:async';

import 'package:finamp/components/AlbumScreen/download_dialog.dart';
import 'package:finamp/components/global_snackbar.dart';
import 'package:finamp/extensions/localizations.dart';
import 'package:finamp/models/finamp_models.dart';
import 'package:finamp/models/jellyfin_models.dart';
import 'package:finamp/services/downloads_service.dart';
import 'package:finamp/services/feedback_helper.dart';
import 'package:finamp/services/finamp_settings_helper.dart';
import 'package:finamp/services/finamp_user_helper.dart';
import 'package:finamp/spotify_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:get_it/get_it.dart';

/// Spotify-style download toggle for albums, playlists and artists:
/// - outlined circle with an arrow: not downloaded (tap downloads right away when
///   Finamp needs no choices, otherwise its download dialog opens);
/// - green progress ring: queued / downloading;
/// - filled green circle: downloaded (tap asks to remove it from the device).
class SpotifyDownloadButton extends ConsumerWidget {
  const SpotifyDownloadButton({
    super.key,
    required this.stub,
    this.childrenCount,
    this.trackCount,
    this.disabled = false,
    this.disabledMessage,
    this.size = 28,
    this.confirmTitle,
    this.confirmMessage,
    this.visualDensity,
  });

  final VisualDensity? visualDensity;

  /// When set, a confirmation is asked before starting the download (e.g. a whole library).
  final String? confirmTitle;
  final String? confirmMessage;

  final DownloadStub stub;

  /// Children used by Finamp to compute the download status of collections.
  final int? childrenCount;

  /// Track count for the size warning of the download dialog.
  final int? trackCount;
  final bool disabled;
  final String? disabledMessage;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloads = GetIt.instance<DownloadsService>();
    final status = ref.watch(downloads.statusProvider((stub, childrenCount)));
    final state = ref.watch(downloads.stateProvider(stub)).valueOrNull;
    final isOffline = ref.watch(finampSettingsProvider.isOffline);

    final failed = state == DownloadItemState.failed || state == DownloadItemState.syncFailed;
    final complete = state == DownloadItemState.complete || state == DownloadItemState.needsRedownloadComplete;
    // requested but not finished yet (also the first moments, before the queue reports a state)
    final downloading =
        state == DownloadItemState.downloading ||
        state == DownloadItemState.enqueued ||
        state == DownloadItemState.needsRedownload ||
        (status.isRequired && !complete && !failed);
    final downloaded = !downloading && (complete || status.isIncidental);

    final Widget icon;
    if (downloading) {
      icon = SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.square(
              dimension: size - 4,
              child: const CircularProgressIndicator(strokeWidth: 2.2, color: SpotifyColors.green),
            ),
            Icon(TablerIcons.arrow_down, size: size * 0.5, color: SpotifyColors.green),
          ],
        ),
      );
    } else if (downloaded) {
      icon = Icon(TablerIcons.circle_arrow_down_filled, size: size, color: SpotifyColors.green);
    } else if (failed) {
      icon = Icon(TablerIcons.circle_arrow_down, size: size, color: SpotifyColors.error);
    } else {
      icon = Icon(TablerIcons.circle_arrow_down, size: size, color: SpotifyColors.textSecondary);
    }

    String tooltip;
    if (downloading) {
      tooltip = context.l10n.spotifyDownloading;
    } else if (downloaded) {
      tooltip = context.l10n.spotifyDownloaded;
    } else {
      tooltip = context.l10n.spotifyDownload;
    }

    return Opacity(
      opacity: disabled || (isOffline && !downloaded) ? 0.4 : 1,
      child: IconButton(
        visualDensity: visualDensity,
        tooltip: tooltip,
        icon: icon,
        onPressed: () async {
          if (disabled) {
            GlobalSnackbar.message((context) => disabledMessage ?? context.l10n.notAvailable);
            return;
          }
          if (downloaded || downloading) {
            if (!status.isRequired) {
              // downloaded as part of another item (e.g. its album): can't be removed here
              GlobalSnackbar.message((context) => context.l10n.spotifyDownloadedViaParent);
              return;
            }
            await _confirmRemove(context, downloads);
            return;
          }
          if (isOffline) return;
          FeedbackHelper.feedback(FeedbackType.selection);
          final viewId = GetIt.instance<FinampUserHelper>().currentUser?.currentViewId;
          if (failed) {
            await downloads.resync(stub, viewId);
            return;
          }
          if (confirmMessage != null) {
            final ok = await showDialog<bool>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: confirmTitle == null ? null : Text(confirmTitle!),
                content: Text(confirmMessage!),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: Text(MaterialLocalizations.of(dialogContext).cancelButtonLabel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: Text(dialogContext.l10n.spotifyDownload),
                  ),
                ],
              ),
            );
            if (ok != true || !context.mounted) return;
          }
          if (!_startDirectDownload(downloads, viewId)) {
            if (!context.mounted) return;
            // several possible storage locations: let Finamp's dialog ask where
            await DownloadDialog.show(context, stub, viewId, trackCount: trackCount);
          }
        },
      ),
    );
  }

  /// Spotify starts downloads with one tap: use the default (or only) storage
  /// location and the original quality, or the transcoding profile when Finamp is
  /// set to always transcode. Returns false when a location has to be chosen.
  bool _startDirectDownload(DownloadsService downloads, BaseItemId? viewId) {
    final settings = FinampSettingsHelper.finampSettings;
    if (viewId == null) return false;
    String? location = settings.defaultDownloadLocation;
    if (!settings.downloadLocationsMap.containsKey(location)) location = null;
    if (location == null) {
      final candidates = settings.downloadLocationsMap.values.where(
        (l) => l.baseDirectory != DownloadLocationType.internalDocuments,
      );
      if (candidates.length != 1) return false;
      location = candidates.first.id;
    }
    final profile = settings.shouldTranscodeDownloads == TranscodeDownloadsSetting.always
        ? settings.downloadTranscodingProfile
        : DownloadProfile(transcodeCodec: FinampTranscodingCodec.original);
    profile.downloadLocationId = location;
    FinampSetters.setLastUsedDownloadLocationId(location);
    unawaited(
      downloads.addDownload(stub: stub, viewId: viewId, transcodeProfile: profile).catchError((Object e) {
        GlobalSnackbar.error(e);
      }),
    );
    return true;
  }

  Future<void> _confirmRemove(BuildContext context, DownloadsService downloads) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.spotifyRemoveDownloadTitle),
        content: Text(dialogContext.l10n.spotifyRemoveDownloadBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(MaterialLocalizations.of(dialogContext).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.l10n.spotifyRemove),
          ),
        ],
      ),
    );
    if (remove != true) return;
    try {
      await downloads.deleteDownload(stub: stub);
    } catch (e) {
      GlobalSnackbar.error(e);
    }
  }
}
