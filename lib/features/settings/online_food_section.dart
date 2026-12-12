import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/online_food.dart';
import '../../state/providers.dart';

/// Opt-in online food checks. Off by default; keys stay in the encrypted storage on this phone.
class OnlineFoodSection extends ConsumerWidget {
  const OnlineFoodSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final adult = (ref.watch(activeProfileProvider)?.age ?? 0) >= 18;
    final region = ref.watch(regionCodeProvider);
    final paidOnly = !geminiRegionAllowed(region, paidKey: false);
    return Column(
      children: [
        SwitchListTile(
          title: const Text('Search foods online (USDA)'),
          subtitle: const Text(
            'Free US government food database with many cooked dishes. Only your search words are sent.',
          ),
          value: s.onlineFoodSearch,
          onChanged: (v) => n.update(s.copyWith(onlineFoodSearch: v)),
        ),
        if (s.onlineFoodSearch)
          ListTile(
            leading: const Icon(Icons.key_outlined),
            title: const Text('Your own USDA key (optional)'),
            subtitle: Text(
              s.usdaKey.isEmpty
                  ? 'Not added: about 10 online searches an hour. Tap to add a free key for many more.'
                  : 'Added (ends ${_tail(s.usdaKey)}). Tap to change or remove.',
            ),
            onTap: () async {
              final key = await _keyDialog(
                context,
                title: 'USDA key',
                steps: const [
                  'On any browser, open fdc.nal.usda.gov/api-key-signup',
                  'Type your name and email, then tap Sign up. It\'s free.',
                  'Copy the key from the email you get, and paste it here.',
                ],
                current: s.usdaKey,
              );
              if (key != null) await n.update(s.copyWith(usdaKey: key));
            },
          ),
        if (!adult)
          const ListTile(
            enabled: false,
            title: Text('Ask Gemini about food photos'),
            subtitle: Text('For adults (18+) only, because of Google\'s rules for its free service.'),
          )
        else ...[
          if (paidOnly)
            SwitchListTile(
              title: const Text('My Gemini key has billing turned on'),
              subtitle: const Text(
                'Your phone is set to a country in Europe or the UK, where Google allows only paid keys '
                'in apps. Turn this on only if you added billing to your key.',
              ),
              value: s.geminiPaidKey,
              onChanged: (v) => n.update(s.copyWith(geminiPaidKey: v, onlinePhoto: v && s.onlinePhoto)),
            ),
          SwitchListTile(
            title: const Text('Ask Gemini about food photos'),
            subtitle: Text(
              paidOnly && !s.geminiPaidKey
                  ? 'Not available with a free key in your country (Google\'s rule).'
                  : 'Uses your own Google key. A photo is sent only when you tap "Send photo to Gemini", '
                        'with its hidden location data removed. $geminiFreeTierWarning',
            ),
            value: s.onlinePhoto && (!paidOnly || s.geminiPaidKey),
            onChanged: paidOnly && !s.geminiPaidKey
                ? null
                : (v) async {
                    if (v && !await _confirmGemini(context)) return;
                    if (v && s.geminiKey.isEmpty) {
                      if (!context.mounted) return;
                      final key = await _geminiKey(context, s.geminiKey);
                      if (key == null || key.isEmpty) return;
                      await n.update(s.copyWith(onlinePhoto: true, geminiKey: key));
                    } else {
                      await n.update(s.copyWith(onlinePhoto: v));
                    }
                  },
          ),
          if (s.onlinePhoto)
            ListTile(
              leading: const Icon(Icons.key_outlined),
              title: const Text('Your Gemini key'),
              subtitle: Text(
                s.geminiKey.isEmpty ? 'Not added' : 'Added (ends ${_tail(s.geminiKey)}). Tap to change or remove.',
              ),
              onTap: () async {
                final key = await _geminiKey(context, s.geminiKey);
                if (key == null) return;
                await n.update(s.copyWith(geminiKey: key, onlinePhoto: key.isNotEmpty));
              },
            ),
        ],
      ],
    );
  }
}

Future<bool> _confirmGemini(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Before you turn this on'),
        content: const Text(
          '$geminiFreeTierWarning\n\nGoogle\'s rules: adults only, and not for medical advice. '
          'The app never sends your name, age or health details with the photo.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('I understand')),
        ],
      ),
    ) ??
    false;

String _tail(String k) => k.length <= 4 ? '****' : '...${k.substring(k.length - 4)}';

Future<String?> _geminiKey(BuildContext context, String current) => _keyDialog(
  context,
  title: 'Gemini key',
  steps: const [
    'On any browser, open aistudio.google.com and sign in with your Google account.',
    'Tap "Get API key", then "Create API key". Don\'t add billing, so it stays free.',
    'Copy the key and paste it here.',
  ],
  current: current,
);

/// Returns the new key ('' = removed), or null if cancelled.
Future<String?> _keyDialog(
  BuildContext context, {
  required String title,
  required List<String> steps,
  required String current,
}) {
  final c = TextEditingController(text: current);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            for (var i = 0; i < steps.length; i++) Text('${i + 1}. ${steps[i]}'),
            const Text('The key is kept encrypted on this phone only. Don\'t share it with anyone.'),
            TextField(
              controller: c,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Paste key',
                suffixIcon: IconButton(
                  tooltip: 'Paste',
                  icon: const Icon(Icons.content_paste),
                  onPressed: () async {
                    final d = await Clipboard.getData(Clipboard.kTextPlain);
                    if (d?.text != null) c.text = d!.text!.trim();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (current.isNotEmpty) TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Remove')),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save')),
      ],
    ),
  );
}
