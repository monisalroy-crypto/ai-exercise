import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/health_service.dart';
import '../../core/notifications.dart';
import '../../domain/progression.dart';
import '../../domain/exercise_library.dart';
import '../../domain/gym.dart';
import '../../domain/models.dart' show AppLook, Profile, ProfileLook;
import '../../core/update_check.dart';
import '../../state/extra_providers.dart';
import '../../state/providers.dart';
import '../safety/recovery_widgets.dart';
import 'backup_section.dart';
import 'feedback.dart';
import 'lock_screen.dart';
import 'online_food_section.dart';
import '../../state/reminder_sync.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(lockedProvider)) return const LockScreen();
    final settings = ref.watch(settingsProvider);
    final profiles = ref.watch(profilesProvider);
    final active = ref.watch(activeProfileProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _Header('Profiles'),
          RadioGroup<String>(
            groupValue: active?.id,
            onChanged: (id) => ref.read(activeProfileIdProvider.notifier).set(id!),
            child: Column(
              children: [
                for (final p in profiles)
                  RadioListTile<String>(
                    value: p.id,
                    title: Text(p.name),
                    subtitle: Text('Age ${p.age}${p.parentManaged ? ' · managed by parent' : ''}'),
                    secondary: IconButton(
                      tooltip: 'Edit ${p.name}',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => context.push('/setup?edit=${p.id}'),
                    ),
                  ),
              ],
            ),
          ),
          if (active != null)
            ListTile(
              leading: const Icon(Icons.pin_outlined),
              title: Text(
                active.pin == null ? 'Set a PIN for ${active.name}' : 'Change or remove ${active.name}\'s PIN',
              ),
              subtitle: const Text('Keeps family members out of each other\'s profiles on a shared phone.'),
              onTap: () => editPin(context, ref),
            ),
          ListTile(
            leading: const Icon(Icons.child_care),
            title: const Text('Add a child profile'),
            subtitle: const Text('Other adults should use the app on their own phone.'),
            onTap: () => context.push('/setup?child=1'),
          ),
          const _Header('Display'),
          if (active != null) _LookPicker(profile: active),
          ListTile(
            title: const Text('Theme'),
            // Below the title, not beside it, so it still fits at the largest text size.
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Auto')),
                  ButtonSegment(value: 1, label: Text('Light')),
                  ButtonSegment(value: 2, label: Text('Dark')),
                ],
                selected: {
                  switch (settings.darkMode) {
                    null => 0,
                    false => 1,
                    true => 2,
                  },
                },
                onSelectionChanged: (s) => notifier.update(
                  settings.copyWith(
                    darkMode: () => switch (s.first) {
                      1 => false,
                      2 => true,
                      _ => null,
                    },
                  ),
                ),
              ),
            ),
          ),
          ListTile(
            title: const Text('Text size'),
            subtitle: Slider(
              value: settings.textScale,
              min: 1.0,
              max: 2.0,
              divisions: 5,
              label: '${(settings.textScale * 100).round()}%',
              onChanged: (v) => notifier.update(settings.copyWith(textScale: v)),
            ),
            trailing: Text('${(settings.textScale * 100).round()}%'),
          ),
          SwitchListTile(
            title: const Text('High contrast'),
            subtitle: const Text('Stronger colours and edges, easier to see.'),
            value: settings.highContrast,
            onChanged: (v) => notifier.update(settings.copyWith(highContrast: v)),
          ),
          SwitchListTile(
            title: const Text('Read exercises aloud'),
            subtitle: const Text(
              'Says the name and steps of each exercise during a workout. Always on in simple mode.',
            ),
            value: settings.readAloud || (active?.simpleMode ?? false),
            onChanged: (active?.simpleMode ?? false) ? null : (v) => notifier.update(settings.copyWith(readAloud: v)),
          ),
          if (active != null && powerAllowedFor(active)) _PowerSwitch(profileId: active.id),
          SwitchListTile(
            title: const Text('Voice coaching'),
            subtitle: const Text('Spoken cues during the camera form check'),
            value: settings.voiceCues,
            onChanged: (v) => notifier.update(settings.copyWith(voiceCues: v)),
          ),
          SwitchListTile(
            title: const Text('Never use the camera'),
            subtitle: const Text('Hides camera form check and body scan. You can still count reps yourself.'),
            value: settings.noCamera,
            onChanged: (v) => notifier.update(settings.copyWith(noCamera: v)),
          ),
          if (active != null && active.pausedExercises.isNotEmpty) ...[
            const _Header('Paused after sharp pain'),
            for (final id in active.pausedExercises)
              ListTile(
                leading: const Icon(Icons.pause_circle_outline),
                title: Text(exercisesById[id]?.name ?? id),
                subtitle: const Text('Unpause only after a doctor or physio has checked it.'),
                trailing: TextButton(
                  onPressed: () => ref
                      .read(profilesProvider.notifier)
                      .upsert(active.copyWith(pausedExercises: {...active.pausedExercises}..remove(id))),
                  child: const Text('Unpause'),
                ),
              ),
          ],
          const _Header('Reminders'),
          SwitchListTile(
            title: const Text('Daily reminder'),
            subtitle: const Text('At most one a day, with your own reason for exercising. Never shaming.'),
            value: settings.remindersOn,
            onChanged: (v) async {
              if (v && !await Reminders.instance.requestPermission()) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Notifications are off for this app. You can allow them in phone Settings.'),
                    ),
                  );
                }
                return;
              }
              await notifier.update(settings.copyWith(remindersOn: v));
              await syncReminder(ref);
            },
          ),
          if (settings.remindersOn)
            FutureBuilder<bool?>(
              future: Reminders.instance.enabled(),
              builder: (context, snap) => ListTile(
                leading: Icon(snap.data == false ? Icons.notifications_off_outlined : Icons.check_circle_outline),
                title: Text(snap.data == false ? 'Reminders are blocked' : 'Reminder health'),
                subtitle: Text(
                  snap.data == false
                      ? 'Notifications are turned off for this app. Tap to allow them.'
                      : 'Notifications are allowed. If a reminder doesn\'t arrive, set battery use for AI Exercise '
                            'to "Unrestricted" in phone Settings > Apps.',
                ),
                onTap: snap.data == false
                    ? () async {
                        await Reminders.instance.requestPermission();
                        await syncReminder(ref);
                        (context as Element).markNeedsBuild();
                      }
                    : null,
              ),
            ),
          if (settings.remindersOn)
            ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('Reminder time'),
              subtitle: Text(
                settings.reminderMinutes == null
                    ? 'Automatic: ${_fmt(context, reminderMinutesFor(ref))}, half an hour before you usually exercise'
                    : _fmt(context, settings.reminderMinutes!),
              ),
              trailing: settings.reminderMinutes == null
                  ? null
                  : TextButton(
                      onPressed: () async {
                        await notifier.update(settings.copyWith(reminderMinutes: () => null));
                        await syncReminder(ref);
                      },
                      child: const Text('Automatic'),
                    ),
              onTap: () async {
                final m = reminderMinutesFor(ref);
                final t = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
                );
                if (t == null) return;
                await notifier.update(settings.copyWith(reminderMinutes: () => t.hour * 60 + t.minute));
                await syncReminder(ref);
              },
            ),
          ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: const Text('Swap scrolling for moves'),
            subtitle: const Text('Scroll-break nudge and reminders at the times you usually pick up your phone'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/scroll-swap'),
          ),
          const _Header('Watch and Health Connect'),
          if (active != null && active.age < healthConnectMinAge)
            const ListTile(
              enabled: false,
              leading: Icon(Icons.watch_outlined),
              title: Text('Use my watch data'),
              subtitle: Text('For adults (18+) only. Children\'s health data never goes to Health Connect.'),
            ),
          if (active != null && active.age >= healthConnectMinAge)
            SwitchListTile(
              secondary: const Icon(Icons.watch_outlined),
              title: const Text('Use my watch data'),
              subtitle: Text(
                settings.healthProfileId != null && settings.healthProfileId != active.id
                    ? 'Connected for another profile. Watch data belongs to this phone\'s owner.'
                    : 'Reads steps, resting heart rate and workouts from Health Connect, where your Pixel Watch '
                          'syncs through the Google Health app. Saves your app sessions there too. Stays on this phone.',
              ),
              value: settings.healthProfileId == active.id,
              onChanged: settings.healthProfileId != null && settings.healthProfileId != active.id
                  ? null
                  : (v) async {
                      if (!v) {
                        await notifier.update(settings.copyWith(healthProfileId: () => null));
                        ref.read(healthProvider.notifier).clear();
                        return;
                      }
                      final svc = HealthService.instance;
                      final status = await svc.availability();
                      if (status == HealthAvailability.needsInstall) {
                        await svc.install();
                        return;
                      }
                      if (status == HealthAvailability.unavailable) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Health Connect isn\'t available on this phone.')),
                          );
                        }
                        return;
                      }
                      final ok = await svc.connect();
                      if (!ok) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('No permission given. You can change this in Health Connect.'),
                            ),
                          );
                        }
                        return;
                      }
                      await notifier.update(settings.copyWith(healthProfileId: () => active.id));
                      await ref.read(healthProvider.notifier).refresh();
                    },
            ),
          const _Header('Safety'),
          ListTile(
            leading: const Icon(Icons.medical_information_outlined),
            title: const Text('Emergency info'),
            subtitle: const Text('Who to call, conditions, medicines. Shown on the "Stop and get help" screen.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EmergencyInfoScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.person_pin_circle_outlined),
            title: const Text('Exercising alone'),
            subtitle: Text(
              ref.watch(aloneCheckPrefsProvider).on
                  ? 'On: asks "Are you OK?" if a session runs much longer than planned'
                  : 'Off. The phone can check on you and text someone if you don\'t answer',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/alone-check'),
          ),
          if ((ref.watch(activeProfileProvider)?.age ?? 18) >= 13)
            ListTile(
              leading: const Icon(Icons.nightlight_outlined),
              title: const Text('Fasting mode'),
              subtitle: Text(
                ref.watch(fastingProvider).activeAt(DateTime.now())
                    ? 'On: lighter sessions, best times after breaking the fast'
                    : 'For religious fasts such as Ramadan',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/fasting'),
            ),
          SwitchListTile(
            secondary: const Icon(Icons.battery_3_bar_outlined),
            title: const Text('Pacing mode'),
            subtitle: const Text(
              'For people who feel much worse a day or two after doing too much (for example long COVID). '
              'The plan stops getting harder by itself, sessions stay short, and the app checks on you the next day.',
            ),
            value: ref.watch(pacingProvider).on,
            onChanged: (v) => ref.read(pacingProvider.notifier).setOn(v),
          ),
          if (active != null && gymToolsAllowed(active)) ...[
            const _Header('Gym'),
            SwitchListTile(
              secondary: const Icon(Icons.fitness_center),
              title: const Text('Gym tools in workouts'),
              subtitle: const Text(
                'Asks how many more reps you could have done, and offers warm-up sets, drop sets, '
                'pairs (supersets) and circuits.',
              ),
              value: gymToolsOn(active, ref.watch(gymPrefsProvider)),
              onChanged: (v) => ref.read(gymPrefsProvider.notifier).setTools(v),
            ),
            ListTile(
              leading: const Icon(Icons.spa_outlined),
              title: const Text('Planned easy weeks'),
              subtitle: Text(
                'Fewer sets and a little lighter, so your body can catch up.'
                '${ref.watch(easyWeekProvider) ? ' This is an easy week.' : ''}',
              ),
              trailing: DropdownButton<int>(
                value: ref.watch(gymPrefsProvider).easyWeekEvery ?? defaultEasyWeekEvery(active),
                items: [for (final v in easyWeekChoices) DropdownMenuItem(value: v, child: Text(easyWeekLabel(v)))],
                onChanged: (v) => v == null ? null : ref.read(gymPrefsProvider.notifier).setEasyWeekEvery(v),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: const Text('My exercises'),
              subtitle: const Text('Add moves the app doesn\'t have, like a machine at your gym'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/my-exercises'),
            ),
          ],
          const _Header('For coaches, physios and family helpers'),
          ListTile(
            leading: const Icon(Icons.groups_outlined),
            title: const Text('Coach mode'),
            subtitle: const Text('Make plans for clients or a relative you help, and see their progress'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/coach'),
          ),
          const _Header('Online food checks (optional)'),
          const OnlineFoodSection(),
          const _Header('Weather (optional)'),
          ListTile(
            leading: const Icon(Icons.wb_sunny_outlined),
            title: const Text('Weather and air tips'),
            subtitle: Text(
              ref.watch(weatherPrefsProvider).on
                  ? 'On for ${ref.watch(weatherPrefsProvider).place}'
                  : 'Off. Heat, sun, air quality and pollen tips on Today (uses the internet)',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/weather'),
          ),
          const _Header('Testing'),
          ListTile(
            leading: const Icon(Icons.feedback_outlined),
            title: const Text('Send feedback'),
            subtitle: const Text('Report a problem or share an idea, using your own WhatsApp or email.'),
            onTap: () => showFeedbackSheet(context),
          ),
          const ListTile(leading: Icon(Icons.info_outline), title: Text('App build'), subtitle: Text(appBuild)),
          ListTile(
            leading: const Icon(Icons.system_update_outlined),
            title: const Text('Check for updates'),
            subtitle: const Text('Asks GitHub for the newest version. Nothing about you is sent.'),
            onTap: () => _checkUpdates(context),
          ),
          const _Header('Backup and restore'),
          const BackupSection(),
          ListTile(
            leading: const Icon(Icons.table_chart_outlined),
            title: const Text('Spreadsheets'),
            subtitle: const Text('Save your records as spreadsheet files, or bring in workouts from another app'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/spreadsheets'),
          ),
          const _Header('Privacy'),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Your data stays on this phone'),
            subtitle: Text(
              'Profiles, food and workouts are stored encrypted on this phone. '
              'Camera video is analysed live and never saved or uploaded.'
              '${settings.onlineFoodSearch ? ' Online food search sends only your search words to USDA.' : ''}'
              '${settings.onlinePhoto ? ' Food photos go to Google only when you tap "Send photo to Gemini".' : ''}',
            ),
          ),
          if (active != null)
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text('Delete ${active.name}\'s profile'),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete profile?'),
                    content: Text(
                      'This permanently deletes ${active.name}\'s profile and all of their workouts, food, '
                      'pain and mood check-ins, scans and photos from this phone. It can\'t be undone '
                      'unless you have a backup.',
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                    ],
                  ),
                );
                if (ok == true) {
                  await ref.read(profilesProvider.notifier).remove(active.id);
                  if (context.mounted) context.go('/');
                }
              },
            ),
          const _Header('About'),
          const ListTile(
            title: Text('Not medical advice'),
            subtitle: Text(
              'This app gives general fitness guidance. Follow your doctor\'s or '
              'physiotherapist\'s advice first.',
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

String _fmt(BuildContext context, int minutes) => TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

Future<void> _checkUpdates(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(const SnackBar(content: Text('Checking...')));
  final newer = await newerBuildThan(appBuild);
  messenger.hideCurrentSnackBar();
  if (!context.mounted) return;
  if (newer == null) {
    messenger.showSnackBar(const SnackBar(content: Text('Couldn\'t check. Are you online?')));
    return;
  }
  if (newer == 0) {
    messenger.showSnackBar(const SnackBar(content: Text('You have the newest version.')));
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Version $newer is ready'),
      content: const Text(
        'Make a backup first (Settings > Backup and restore). Then download the APK from the page that opens '
        'and install it over this one. Your data stays.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            launchUrl(Uri.parse(releasesPage), mode: LaunchMode.externalApplication);
          },
          child: const Text('Open download page'),
        ),
      ],
    ),
  );
}

/// Power option (ACSM 2026): a cue to lift fast and lower slowly on strength moves. Per person, adults only.
class _PowerSwitch extends ConsumerStatefulWidget {
  const _PowerSwitch({required this.profileId});
  final String profileId;

  @override
  ConsumerState<_PowerSwitch> createState() => _PowerSwitchState();
}

class _PowerSwitchState extends ConsumerState<_PowerSwitch> {
  @override
  Widget build(BuildContext context) {
    final storage = ref.watch(storageProvider);
    final key = 'powerCues:${widget.profileId}';
    return SwitchListTile(
      title: const Text('Power training cue'),
      subtitle: const Text('Lift up fast, lower slowly (ACSM 2026). Power helps everyday moves like climbing stairs.'),
      value: storage.read<bool>(key) ?? false,
      onChanged: (v) async {
        await storage.write(key, v);
        if (mounted) setState(() {});
      },
    );
  }
}

/// The person's look: picked from their age unless they choose one (DESIGN.md section 2).
class _LookPicker extends ConsumerWidget {
  const _LookPicker({required this.profile});
  final Profile profile;

  static String _name(AppLook l) => switch (l) {
    AppLook.auto => 'Match my age',
    AppLook.kids => 'Kids',
    AppLook.standard => 'Standard',
    AppLook.easyRead => 'Easy to read',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = profile.effectiveLook;
    return ListTile(
      title: const Text('Look'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            profile.look == AppLook.auto
                ? 'Now showing: ${_name(shown).toLowerCase()}, picked from ${profile.name}\'s age.'
                : 'Kids: playful and bright. Easy to read: bigger text and stronger contrast.',
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final l in AppLook.values)
                ChoiceChip(
                  label: Text(_name(l)),
                  selected: profile.look == l,
                  onSelected: (_) => ref.read(profilesProvider.notifier).upsert(profile.copyWith(look: l)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
