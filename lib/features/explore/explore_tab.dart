import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart' show exerciseLibrary;
import '../../domain/explore.dart';
import '../../domain/micro_workouts.dart';
import '../../domain/plan_builder.dart' show suitsPerson;
import '../../domain/stretching.dart';
import '../../state/providers.dart';
import '../home/week_tools.dart';
import '../safety/recovery_widgets.dart' show MoveBreakButton;
import '../safety/safety_widgets.dart';
import '../workout/snack_screen.dart';

const _icons = <String, IconData>{
  'library': Icons.menu_book_outlined,
  'programs': Icons.view_timeline_outlined,
  'cardio': Icons.directions_walk,
  'stretch': Icons.self_improvement,
  'quick': Icons.bolt_outlined,
  'camera': Icons.videocam_outlined,
  'skills': Icons.route_outlined,
  'my-exercises': Icons.add_circle_outline,
  'move-workout': Icons.event_repeat_outlined,
  'where': Icons.place_outlined,
  'breathe': Icons.air,
  'physio': Icons.healing_outlined,
  'symptoms': Icons.edit_note_outlined,
  'lessons': Icons.school_outlined,
  'body': Icons.accessibility_new,
  'fitness-check': Icons.fact_check_outlined,
  'fasting': Icons.nightlight_outlined,
  'meal-plan': Icons.restaurant_menu_outlined,
  'tools': Icons.calculate_outlined,
  'watch': Icons.watch_outlined,
  'history': Icons.history,
  'trends': Icons.show_chart,
  'timeline': Icons.timeline,
  'week-story': Icons.auto_stories_outlined,
  'reports': Icons.picture_as_pdf_outlined,
  'spreadsheets': Icons.table_chart_outlined,
  'family': Icons.groups_outlined,
  'my-coach': Icons.sports_outlined,
  'coach': Icons.assignment_ind_outlined,
  'help': Icons.health_and_safety_outlined,
  'alone': Icons.person_pin_circle_outlined,
  'weather': Icons.wb_sunny_outlined,
  'kids-games': Icons.bubble_chart_outlined,
  'settings': Icons.settings_outlined,
  'tour': Icons.waving_hand_outlined,
};

/// Everything the app can do, in plain groups, with a search box (DESIGN.md section 5, "Finding things").
class ExploreTab extends ConsumerStatefulWidget {
  const ExploreTab({super.key});

  @override
  ConsumerState<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends ConsumerState<ExploreTab> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(activeProfileProvider);
    final settings = ref.watch(settingsProvider);
    final items = exploreFor(
      profile,
      noCamera: settings.noCamera,
      watchAllowed: healthConnectAllowed(profile, settings.healthProfileId),
    );
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final q = _query.text.trim();
    final kid = (profile?.age ?? 18) < 13;
    final groups = [
      if (kid) ExploreGroup.kids,
      for (final g in ExploreGroup.values)
        if (!(kid && g == ExploreGroup.kids)) g,
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        SearchBar(
          controller: _query,
          hintText: 'What do you want to do?',
          leading: const Icon(Icons.search),
          trailing: [
            if (q.isNotEmpty)
              IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.close),
                onPressed: () => setState(_query.clear),
              ),
          ],
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLowest),
          side: WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
          constraints: const BoxConstraints(minHeight: 56),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        if (q.isEmpty) const MoveBreakButton(),
        if (q.isNotEmpty)
          ..._results(context, items, q)
        else
          for (final g in groups)
            if (items.where((i) => i.group == g).toList() case final list when list.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                child: Semantics(
                  header: true,
                  child: Text(g.title, style: text.titleMedium?.copyWith(color: scheme.primary)),
                ),
              ),
              _TileGrid(items: list, onTap: (i) => openExploreItem(context, ref, i)),
            ],
      ],
    );
  }

  List<Widget> _results(BuildContext context, List<ExploreItem> items, String q) {
    final hits = searchExplore(items, q);
    final words = q.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final profile = ref.read(activeProfileProvider);
    final suits = profile == null ? null : suitsPerson(profile);
    final moves = [
      for (final e in exerciseLibrary)
        if (words.every((w) => e.name.toLowerCase().contains(w)) && (suits == null || suits(e))) e,
    ].take(8).toList();
    if (hits.isEmpty && moves.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Nothing found for "$q". Try a simpler word, like "knee", "walk" or "doctor".',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ];
    }
    return [
      for (final i in hits)
        Card(
          child: ListTile(
            leading: Icon(_icons[i.id] ?? Icons.apps),
            title: Text(i.title),
            subtitle: Text(i.subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openExploreItem(context, ref, i),
          ),
        ),
      for (final e in moves)
        Card(
          child: ListTile(
            leading: const Icon(Icons.fitness_center),
            title: Text('Exercise: ${e.name}'),
            subtitle: const Text('See how to do it'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/exercise/${e.id}'),
          ),
        ),
    ];
  }
}

/// Tiles in rows of 2 or 3 (fewer when the text is large), each row as tall as its tallest tile.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.items, required this.onTap});
  final List<ExploreItem> items;
  final void Function(ExploreItem) onTap;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, box) {
        final perRow = (box.maxWidth / (112 * scale)).floor().clamp(1, 3);
        final rows = <List<ExploreItem>>[
          for (var i = 0; i < items.length; i += perRow) items.sublist(i, (i + perRow).clamp(0, items.length)),
        ];
        return Column(
          spacing: 8,
          children: [
            for (final row in rows)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    for (var k = 0; k < perRow; k++)
                      Expanded(child: k < row.length ? _Tile(item: row[k], onTap: onTap) : const SizedBox()),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.item, required this.onTap});
  final ExploreItem item;
  final void Function(ExploreItem) onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final safety = item.action == ExploreAction.getHelp;
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => onTap(item),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: safety ? scheme.errorContainer : scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _icons[item.id] ?? Icons.apps,
                    color: safety ? scheme.onErrorContainer : scheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens an Explore item: a screen, or a short sheet for the items that are lists of choices.
Future<void> openExploreItem(BuildContext context, WidgetRef ref, ExploreItem i) async {
  switch (i.action) {
    case ExploreAction.route:
      await context.push(i.route!);
    case ExploreAction.getHelp:
      await showGetHelp(context, ref);
    case ExploreAction.moveWorkout:
      await showMoveWorkout(context);
    case ExploreAction.whereITrain:
      await showEquipmentSetups(context);
    case ExploreAction.stretchSheet:
      final p = ref.read(activeProfileProvider);
      final routines = [
        for (final r in stretchRoutines)
          if (p == null || routineFits(r, suitsPerson(p))) r,
      ];
      await _choose(context, 'Stretch and loosen up', 'Move slowly and never stretch into pain.', [
        for (final r in routines) ('${r.title} · ${r.minutes} min', r.blurb, '/workout?stretch=${r.id}'),
      ]);
    case ExploreAction.cameraSheet:
      final plan = ref.read(planProvider);
      final moves = {
        for (final d in plan?.days ?? const [])
          for (final p in d.all)
            if (p.exercise.formCheck != null) p.exercise.id: p.exercise.name,
      };
      await _choose(context, 'Check my form with the camera', 'Lean your phone against something 2 to 3 metres away.', [
        ('Just move, it guesses', 'Start any common move and the camera works out which one it is', '/form-check/auto'),
        for (final MapEntry(:key, :value) in moves.entries) (value, 'Counts reps and gives tips', '/form-check/$key'),
      ]);
    case ExploreAction.quickMovesSheet:
      final p = ref.read(activeProfileProvider);
      await _choose(context, 'Quick 1 and 2 minute moves', 'Busy day? Tap one. Even a minute counts.', [
        for (final w in microWorkouts)
          if (p == null || microFits(w, suitsPerson(p))) (w.title, w.blurb, '/micro/${w.id}'),
        for (final s in snacks) (s.title, s.how, '/snack/${s.id}'),
      ]);
  }
}

Future<void> _choose(BuildContext context, String title, String intro, List<(String, String, String)> options) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(title, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(intro),
            const SizedBox(height: 8),
            for (final (name, about, route) in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(name),
                subtitle: Text(about, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(ctx);
                  context.push(route);
                },
              ),
          ],
        ),
      ),
    );
