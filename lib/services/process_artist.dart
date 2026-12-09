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
/// in a single name, so the slashes become ", ". Only names made of very short
/// parts keep their slash, so band names like "AC/DC" stay intact while
/// "Kanye West/Ye" still becomes "Kanye West, Ye".
String formatArtistNames(String names) {
  if (!names.contains('/')) return names;
  final parts = names.split(_artistSeparator).map((part) => part.trim()).where((part) => part.isNotEmpty).toList();
  if (parts.length < 2 || parts.every((part) => part.length <= 2)) return names;
  return parts.join(", ");
}
