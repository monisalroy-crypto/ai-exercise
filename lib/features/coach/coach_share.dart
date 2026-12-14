import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/sealed_file.dart';
import '../../domain/coach.dart';

String _safeName(String s) {
  final t = s.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  return t.isEmpty ? 'client' : t;
}

/// Shows the plan as a QR code to scan, with a button to send it as a message and file instead.
/// With a password, the plan is locked and goes only as a message or file (a locked plan is too big for a QR code).
Future<void> showSendPlan(BuildContext context, CoachPlan plan) {
  final code = planToCode(plan);
  final fits = fitsInQr(code);
  final who = plan.clientName.isEmpty ? 'your client' : plan.clientName;
  final from = plan.coachName.isEmpty ? 'your coach' : plan.coachName;
  final pass = TextEditingController();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final locked = pass.text.isNotEmpty;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(
              spacing: 12,
              children: [
                Text('Send the plan to $who', style: Theme.of(ctx).textTheme.titleLarge),
                if (fits && !locked) ...[
                  Text(
                    'In person: $who opens Progress > My coach or physio > Scan QR code.',
                    textAlign: TextAlign.center,
                  ),
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(12),
                    child: QrImageView(data: code, size: 260, semanticsLabel: 'QR code with the plan for $who'),
                  ),
                ] else if (!fits)
                  const Text('This plan is too big for one QR code, so send it as a message or file.'),
                Text(
                  'Or send it in WhatsApp, email or any app. $who opens the file, or copies the message and taps '
                  '"Paste a code".',
                  textAlign: TextAlign.center,
                ),
                TextField(
                  controller: pass,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: (_) => set(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Password (optional)',
                    helperText:
                        'Locks the plan. Tell your client the password in person or by phone, not in the '
                        'same message.',
                    helperMaxLines: 3,
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: Icon(locked ? Icons.lock_outline : Icons.share),
                    label: Text(locked ? 'Send locked plan' : 'Send as message and file'),
                    onPressed: () async {
                      final body = locked
                          ? await sealText(jsonEncode(plan.toJson()), pass.text)
                          : jsonEncode(plan.toJson());
                      await SharePlus.instance.share(
                        ShareParams(
                          text: locked
                              ? 'Your exercise plan from $from, locked with a password. Open AI Exercise > Progress '
                                    '> My coach or physio, then "Paste a code" or open the attached file.\n\n$body'
                              : 'Your exercise plan from $from. '
                                    'Open AI Exercise > Progress > My coach or physio, then "Paste a code" or open '
                                    'the attached file.\n\n$code',
                          files: [
                            XFile.fromData(
                              Uint8List.fromList(utf8.encode(body)),
                              name: 'plan-${_safeName(plan.clientName)}.json',
                              mimeType: 'application/json',
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Shows exactly what a progress file will hold, lets the person leave parts out and add a password,
/// then sends it. Returns false if they cancelled.
Future<bool> sendProgressWithChoices(BuildContext context, ProgressReport r, String coachName) async {
  var pain = r.pain.isNotEmpty;
  var form = true;
  var loads = true;
  final pass = TextEditingController();
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('What will be sent'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Always: your first name and ${r.sessions.length} sessions (date, minutes, exercises, sets, reps '
                'and effort). Never: food, photos, body measurements, conditions or other health details.',
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Weights lifted'),
                value: loads,
                onChanged: (v) => set(() => loads = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Camera form scores'),
                value: form,
                onChanged: (v) => set(() => form = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Pain check-ins (${r.pain.length})'),
                value: pain,
                onChanged: r.pain.isEmpty ? null : (v) => set(() => pain = v),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: pass,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Password (optional)',
                  helperText: 'Tell your coach the password in person or by phone, not in the same message.',
                  helperMaxLines: 3,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
        ],
      ),
    ),
  );
  if (go != true) return false;
  await shareProgress(
    r.without(pain: !pain, form: !form, loads: !loads),
    coachName,
    password: pass.text,
  );
  return true;
}

/// Sends a progress report as a file the coach's app can open, with a short summary in the message.
/// With a [password], the file is locked and the message holds no numbers.
Future<void> shareProgress(ProgressReport r, String coachName, {String password = ''}) async {
  final plain = jsonEncode(r.toJson());
  final locked = password.isNotEmpty;
  final body = locked ? await sealText(plain, password) : plain;
  final who = r.clientName.isEmpty ? 'your client' : r.clientName;
  await SharePlus.instance.share(
    ShareParams(
      text:
          'Progress from $who for ${coachName.isEmpty ? 'my coach' : coachName}'
          '${locked ? ' (password protected)' : ': ${r.sessions.length} sessions'}. '
          'Open the attached file in AI Exercise > Settings > Coach mode.',
      files: [
        XFile.fromData(
          Uint8List.fromList(utf8.encode(body)),
          name: 'progress-${_safeName(r.clientName)}-${DateFormat('yyyy-MM-dd').format(r.made)}.json',
          mimeType: 'application/json',
        ),
      ],
    ),
  );
}
