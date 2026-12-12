import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'online_food.dart' show OnlineFetch, httpFetch;

/// Tests replace this.
@visibleForTesting
OnlineFetch updateFetch = httpFetch;

/// Checks GitHub for a newer release of the app. Only runs when the person taps "Check for updates";
/// nothing about them is sent (a plain request for the latest release).
const releasesLatest = 'https://api.github.com/repos/monisalroy-crypto/ai-exercise/releases/latest';
const releasesPage = 'https://github.com/monisalroy-crypto/ai-exercise/releases/latest';

/// The build number in a release tag like "build-71".
int? buildFromTag(String? tag) => int.tryParse((tag ?? '').replaceFirst('build-', ''));

/// The newer build number available, 0 if this is the latest, or null if the check failed.
Future<int?> newerBuildThan(String currentBuild) async {
  try {
    final (code, body) = await updateFetch(
      'GET',
      Uri.parse(releasesLatest),
      headers: const {'Accept': 'application/vnd.github+json'},
    );
    if (code != 200) return null;
    final latest = buildFromTag((jsonDecode(body) as Map)['tag_name'] as String?);
    final mine = int.tryParse(currentBuild);
    if (latest == null) return null;
    if (mine == null) return latest; // a development build: offer the latest release
    return latest > mine ? latest : 0;
  } catch (_) {
    return null;
  }
}
