import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/pin.dart';
import '../../state/providers.dart';
import '../safety/recovery_widgets.dart';

/// Asks for the active profile's PIN. Other people can switch to their own profile.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _pin = TextEditingController();
  String? _error;
  bool _checking = false;

  Future<void> _check() async {
    final p = ref.read(activeProfileProvider);
    if (p?.pin == null) return;
    setState(() => _checking = true);
    final ok = await checkPin(_pin.text, p!.pin!);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _error = ok ? null : 'That PIN isn\'t right. Try again.';
    });
    if (ok) {
      ref.read(unlockedProvider.notifier).unlock(p.id);
    } else {
      _pin.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(activeProfileProvider);
    final others = ref.watch(profilesProvider).where((x) => x.id != p?.id).toList();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 40),
            const Icon(Icons.lock_outline, size: 56),
            const SizedBox(height: 16),
            Text('Hi ${p?.name ?? ''}', style: text.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            const Text('Enter your PIN to open your profile.', textAlign: TextAlign.center),
            const SizedBox(height: 24),
            TextField(
              controller: _pin,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
              textAlign: TextAlign.center,
              style: text.headlineSmall,
              decoration: InputDecoration(labelText: 'PIN', errorText: _error),
              onSubmitted: (_) => _check(),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _checking ? null : _check, child: const Text('Open')),
            if (others.isNotEmpty) ...[
              const SizedBox(height: 32),
              Text('Not ${p?.name}?', style: text.titleMedium, textAlign: TextAlign.center),
              for (final o in others)
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text('Switch to ${o.name}'),
                  onTap: () => ref.read(activeProfileIdProvider.notifier).set(o.id),
                ),
            ],
            const SizedBox(height: 24),
            const EmergencyCallButton(),
            if (p != null)
              if (readEmergencyInfo(ref, p.id) case final info when info.onLock && hasEmergencyInfo(info))
                TextButton.icon(
                  icon: const Icon(Icons.medical_information_outlined),
                  label: Text('Emergency info for ${p.name}'),
                  onPressed: () => showEmergencyInfo(context, p.name, info),
                ),
            const SizedBox(height: 24),
            Text(
              'Forgot the PIN? Restore from a backup, or delete the app\'s data in phone settings. '
              'There is no way to recover a PIN.',
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Set, change or remove the active profile's PIN.
Future<void> editPin(BuildContext context, WidgetRef ref) async {
  final p = ref.read(activeProfileProvider);
  if (p == null) return;
  final a = TextEditingController(), b = TextEditingController();
  final form = GlobalKey<FormState>();
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(p.pin == null ? 'Set a PIN for ${p.name}' : 'Change ${p.name}\'s PIN'),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('4 to 8 digits. Asked when the app opens on this profile.'),
            TextFormField(
              controller: a,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
              decoration: const InputDecoration(labelText: 'New PIN'),
              validator: (v) => (v ?? '').length < 4 ? 'Use at least 4 digits' : null,
            ),
            TextFormField(
              controller: b,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
              decoration: const InputDecoration(labelText: 'Type it again'),
              validator: (v) => v != a.text ? 'The PINs don\'t match' : null,
            ),
          ],
        ),
      ),
      actions: [
        if (p.pin != null) TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Remove PIN')),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) Navigator.pop(ctx, a.text);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  if (result == null) return;
  final hash = result.isEmpty ? null : await hashPin(result);
  await ref.read(profilesProvider.notifier).upsert(p.copyWith(pin: () => hash));
  ref.read(unlockedProvider.notifier).unlock(p.id);
}
