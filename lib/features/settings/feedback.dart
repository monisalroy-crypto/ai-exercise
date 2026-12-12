import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Build number, set by the release build (CI). "dev" for local builds.
const appBuild = String.fromEnvironment('APP_BUILD', defaultValue: 'dev');

enum FeedbackKind { problem, idea, confusing, praise }

String feedbackKindLabel(FeedbackKind k) => switch (k) {
  FeedbackKind.problem => 'Something broke',
  FeedbackKind.idea => 'An idea',
  FeedbackKind.confusing => 'Something was confusing',
  FeedbackKind.praise => 'Something I liked',
};

/// The text a tester shares. No health data, names or photos: only what
/// they typed, the screen they name, and basic phone details.
String feedbackText({
  required FeedbackKind kind,
  required String message,
  String screen = '',
  bool includeDetails = true,
  String? osVersion,
}) {
  final b = StringBuffer('AI Exercise feedback: ${feedbackKindLabel(kind)}\n\n${message.trim()}\n');
  if (screen.trim().isNotEmpty) b.write('\nScreen: ${screen.trim()}\n');
  if (includeDetails) {
    b.write(
      '\nApp build: $appBuild\nPhone: Android ${osVersion ?? (Platform.isAndroid ? Platform.operatingSystemVersion : Platform.operatingSystem)}\n',
    );
  }
  return b.toString();
}

/// Opens a short form, then the phone's share sheet so the tester sends it
/// with their own WhatsApp, email or messages app. The app sends nothing itself.
Future<void> showFeedbackSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (ctx) => const _FeedbackSheet(),
);

class _FeedbackSheet extends StatefulWidget {
  const _FeedbackSheet();

  @override
  State<_FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<_FeedbackSheet> {
  FeedbackKind _kind = FeedbackKind.problem;
  final _message = TextEditingController();
  final _screen = TextEditingController();
  bool _details = true;

  @override
  void dispose() {
    _message.dispose();
    _screen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Text('Send feedback', style: text.titleLarge),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in FeedbackKind.values)
                  ChoiceChip(
                    label: Text(feedbackKindLabel(k)),
                    selected: _kind == k,
                    onSelected: (_) => setState(() => _kind = k),
                  ),
              ],
            ),
            TextField(
              controller: _message,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'What happened, or what would you like?',
                helperText: 'Please leave out health details, and don\'t attach screenshots that show them.',
                helperMaxLines: 2,
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _screen,
              decoration: const InputDecoration(
                labelText: 'Which screen? (optional)',
                hintText: 'For example: Food tab, workout, body scan',
                border: OutlineInputBorder(),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Add app build and Android version'),
              subtitle: const Text('Helps fix problems. No health data, names or photos are added.'),
              value: _details,
              onChanged: (v) => setState(() => _details = v),
            ),
            Text(
              'Next, your phone asks which app to send it with (WhatsApp, email and so on). '
              'Send it to the person who invited you to test. A screenshot helps too.',
              style: text.bodySmall,
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.send_outlined),
                label: const Text('Choose app and send'),
                onPressed: _message.text.trim().isEmpty
                    ? null
                    : () async {
                        final body = feedbackText(
                          kind: _kind,
                          message: _message.text,
                          screen: _screen.text,
                          includeDetails: _details,
                        );
                        await SharePlus.instance.share(ShareParams(text: body, subject: 'AI Exercise feedback'));
                        if (context.mounted) Navigator.pop(context);
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
