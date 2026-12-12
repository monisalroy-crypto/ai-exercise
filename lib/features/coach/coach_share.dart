import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/coach.dart';

String _safeName(String s) {
  final t = s.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  return t.isEmpty ? 'client' : t;
}

/// Shows the plan as a QR code to scan, with a button to send it as a message and file instead.
Future<void> showSendPlan(BuildContext context, CoachPlan plan) {
  final code = planToCode(plan);
  final fits = fitsInQr(code);
  final who = plan.clientName.isEmpty ? 'your client' : plan.clientName;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          spacing: 12,
          children: [
            Text('Send the plan to $who', style: Theme.of(ctx).textTheme.titleLarge),
            if (fits) ...[
              Text('In person: $who opens Progress > My coach or physio > Scan QR code.', textAlign: TextAlign.center),
              Container(
                color: Colors.white,
                padding: const EdgeInsets.all(12),
                child: QrImageView(data: code, size: 260, semanticsLabel: 'QR code with the plan for $who'),
              ),
            ] else
              const Text('This plan is too big for one QR code, so send it as a message or file.'),
            Text(
              'Or send it in WhatsApp, email or any app. $who opens the file, or copies the message and taps '
              '"Paste a code".',
              textAlign: TextAlign.center,
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.share),
                label: const Text('Send as message and file'),
                onPressed: () => SharePlus.instance.share(
                  ShareParams(
                    text:
                        'Your exercise plan from ${plan.coachName.isEmpty ? 'your coach' : plan.coachName}. '
                        'Open AI Exercise > Progress > My coach or physio, then "Paste a code" or open the attached file.\n\n$code',
                    files: [
                      XFile.fromData(
                        Uint8List.fromList(utf8.encode(jsonEncode(plan.toJson()))),
                        name: 'plan-${_safeName(plan.clientName)}.json',
                        mimeType: 'application/json',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Sends a progress report as a file the coach's app can open, with a short summary in the message.
Future<void> shareProgress(ProgressReport r, String coachName) => SharePlus.instance.share(
  ShareParams(
    text:
        'Progress from ${r.clientName.isEmpty ? 'your client' : r.clientName} for ${coachName.isEmpty ? 'my coach' : coachName}: '
        '${r.sessions.length} sessions. Open the attached file in AI Exercise > Settings > Coach mode.',
    files: [
      XFile.fromData(
        Uint8List.fromList(utf8.encode(jsonEncode(r.toJson()))),
        name: 'progress-${_safeName(r.clientName)}-${DateFormat('yyyy-MM-dd').format(r.made)}.json',
        mimeType: 'application/json',
      ),
    ],
  ),
);
