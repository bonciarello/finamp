import 'package:flutter/material.dart';
import 'package:finamp/l10n/app_localizations.dart';

String processArtist(String? artist, BuildContext context) {
  if (artist == null) {
    return AppLocalizations.of(context)!.unknownArtist;
  } else {
    return formatArtistNames(artist);
  }
}

final _artistSeparator = RegExp(r'\s*/\s*');

/// Spotify lists multiple artists as "A, B, C". Many tags store them as "A/B/C"
/// in a single name, so the slashes become ", " — unless a part is one or two
/// characters long, which keeps band names like "AC/DC" intact.
String formatArtistNames(String names) {
  if (!names.contains('/')) return names;
  final parts = names.split(_artistSeparator);
  if (parts.length < 2 || parts.any((part) => part.trim().length <= 2)) return names;
  return parts.map((part) => part.trim()).join(", ");
}
