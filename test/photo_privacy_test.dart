import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Private body-scan photos must never end up in anything that leaves the phone unencrypted: spreadsheets,
/// the doctor PDF, coach progress files, feedback, the watch, the home-screen widget or the app's logs.
/// These checks fail the build if code outside the few allowed files starts touching the photos.
void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
  String rel(File f) => f.path.replaceAll('\\', '/');

  // The only files allowed to read photo paths or the photo folder: the scan itself, the before/after view,
  // the private image viewer, and the backup (which encrypts everything with the person's password).
  const allowed = {
    'lib/pose/body_scan.dart',
    'lib/features/scan/body_scan_screen.dart',
    'lib/features/scan/photo_compare.dart',
    'lib/features/scan/vault_image.dart',
    'lib/core/backup.dart',
    'lib/core/storage.dart',
    'lib/features/settings/backup_section.dart',
  };
  final photoWords = RegExp(r'frontPhoto|sidePhoto|photoDir|VaultImage|readPhoto|writePhoto');

  test('only the scan, photo viewer and encrypted backup touch private photos', () {
    final offenders = [
      for (final f in files)
        if (!allowed.contains(rel(f)) && photoWords.hasMatch(f.readAsStringSync())) rel(f),
    ];
    expect(offenders, isEmpty, reason: 'These files touch private photos: $offenders');
  });

  test('files that share data never import the body scan', () {
    const sharing = [
      'lib/domain/spreadsheet.dart',
      'lib/features/export/spreadsheet_screen.dart',
      'lib/features/progress/pdf_report.dart',
      'lib/domain/report.dart',
      'lib/domain/coach.dart',
      'lib/features/coach/coach_share.dart',
      'lib/domain/week_story.dart',
      'lib/core/on_device_ai.dart',
      'lib/core/watch_link.dart',
      'lib/core/home_widget_sync.dart',
      'lib/core/online_food.dart',
    ];
    for (final path in sharing) {
      final text = File(path).readAsStringSync();
      expect(text.contains('body_scan.dart'), isFalse, reason: path);
      expect(photoWords.hasMatch(text), isFalse, reason: path);
    }
  });

  test('no log line in the photo files prints a photo or its path', () {
    final logLine = RegExp(r'(debugPrint|print|log)\((.*)\)');
    for (final f in files.where((f) => allowed.contains(rel(f)))) {
      for (final m in logLine.allMatches(f.readAsStringSync())) {
        expect(m.group(2)!.toLowerCase(), isNot(matches(RegExp('photo|path|bytes'))), reason: rel(f));
      }
    }
  });

  test('the backup stays encrypted: it never writes the photos out as plain files', () {
    final text = File('lib/core/backup.dart').readAsStringSync();
    expect(text, contains('_cipher.encrypt'));
    expect(text.contains('writeAsBytes'), isFalse);
  });
}
