import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/auto_backup.dart';
import '../../core/backup.dart';
import '../../core/storage.dart';
import '../../state/providers.dart';

/// "Backup and restore" in Settings: an encrypted file the person keeps.
class BackupSection extends ConsumerStatefulWidget {
  const BackupSection({super.key});

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<BackupSection> {
  bool _busy = false;

  void _say(String msg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<String?> _askPassword({required bool confirm}) async {
    final a = TextEditingController(), b = TextEditingController();
    final form = GlobalKey<FormState>();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(confirm ? 'Choose a backup password' : 'Backup password'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (confirm) const Text('You\'ll need this to restore. Write it down: it can\'t be recovered if lost.'),
              TextFormField(
                controller: a,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Password'),
                validator: (v) => (v ?? '').length < (confirm ? 8 : 1) ? 'Use at least 8 characters' : null,
              ),
              if (confirm)
                TextFormField(
                  controller: b,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Type it again'),
                  validator: (v) => v != a.text ? 'The passwords don\'t match' : null,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, a.text);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _backup() async {
    final pw = await _askPassword(confirm: true);
    if (pw == null) return;
    setState(() => _busy = true);
    try {
      final storage = ref.read(storageProvider);
      final bytes = await Backup().create(storage, pw);
      final name = 'ai-exercise-backup-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.aiebackup';
      final uri = await FilePicker.saveFile(fileName: name, bytes: bytes);
      if (uri == null) return;
      await storage.write('lastBackup', DateTime.now().toIso8601String());
      _say('Backup saved. Keep it somewhere safe, like Google Drive.');
    } catch (e) {
      _say('Backup failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setAuto(bool on) async {
    final auto = AutoBackup(ref.read(storageProvider));
    if (!on) {
      await auto.turnOff();
      if (mounted) setState(() {});
      return;
    }
    final pw = await _askPassword(confirm: true);
    if (pw == null || !mounted) return;
    String? tree;
    try {
      tree = await const BackupFolder().pick();
    } catch (_) {}
    if (tree == null) {
      _say('No folder picked, so automatic backup stays off.');
      return;
    }
    setState(() => _busy = true);
    try {
      await auto.turnOn(tree, pw);
      final saved = await auto.runIfDue(force: true);
      _say(saved ? 'First automatic backup saved.' : (auto.problem ?? 'Automatic backup is on.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final file = await FilePicker.pickFile();
    if (file == null) return;
    final pw = await _askPassword(confirm: false);
    if (pw == null || !mounted) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Replace everything on this phone?'),
        content: const Text('All profiles, workouts, food and photos in the app will be replaced by the backup.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore')),
        ],
      ),
    );
    if (sure != true) return;
    setState(() => _busy = true);
    try {
      final bytes = await file.xFile.readAsBytes();
      final dir = '${(await getApplicationDocumentsDirectory()).path}/scans/restored';
      final data = await Backup().open(bytes, pw, photoDir: dir, storage: ref.read(storageProvider));
      await ref.read(storageProvider).importAll(data);
      for (final p in [
        profilesProvider,
        activeProfileIdProvider,
        settingsProvider,
        foodProvider,
        workoutLogProvider,
        bodyScanProvider,
        painProvider,
        otherActivityProvider,
        moodProvider,
        swapsProvider,
        waterProvider,
        dayModeProvider,
        illnessProvider,
        pacingProvider,
      ]) {
        ref.invalidate(p);
      }
      _say('Restored.');
    } on BackupError catch (e) {
      _say(e.message);
    } on StorageProblem catch (e) {
      _say(e.message);
    } catch (e) {
      _say('Restore failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = DateTime.tryParse(ref.watch(storageProvider).read<String>('lastBackup') ?? '');
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.backup_outlined),
          title: const Text('Make a backup'),
          subtitle: Text(
            last == null
                ? 'Never backed up. Saves an encrypted file you keep, so nothing is lost if you change phones.'
                : 'Last backed up ${DateFormat.yMMMd().add_jm().format(last)}',
          ),
          trailing: _busy ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator()) : null,
          onTap: _busy ? null : _backup,
        ),
        Builder(
          builder: (context) {
            final auto = AutoBackup(ref.watch(storageProvider));
            final lastAuto = auto.last;
            return SwitchListTile(
              secondary: const Icon(Icons.event_repeat),
              title: const Text('Back up by itself every week'),
              subtitle: Text(
                !auto.on
                    ? 'Saves the same locked file into a folder you pick, once a week when you open the app. '
                          'Keeps the last $autoBackupKeep.'
                    : auto.problem ??
                          (lastAuto == null
                              ? 'On. The first one is saved next time you open the app.'
                              : 'On. Last saved ${DateFormat.yMMMd().format(lastAuto)}.'),
              ),
              value: auto.on,
              onChanged: _busy ? null : _setAuto,
            );
          },
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'If the phone is lost or broken, a folder on it is lost too. Once a month, tap "Make a backup" '
            'and choose Google Drive, so a copy is kept off the phone.',
          ),
        ),
        ListTile(
          leading: const Icon(Icons.restore),
          title: const Text('Restore from a backup'),
          subtitle: const Text('Pick a backup file and enter its password.'),
          onTap: _busy ? null : _restore,
        ),
      ],
    );
  }
}
