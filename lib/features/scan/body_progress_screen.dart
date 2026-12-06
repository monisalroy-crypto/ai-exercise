import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../pose/body_scan.dart';
import '../../state/providers.dart';

/// Latest scan findings and a before/after comparison with the first scan.
class BodyProgressScreen extends ConsumerWidget {
  const BodyProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scans = [...ref.watch(bodyScanProvider)]..sort((a, b) => a.date.compareTo(b.date));
    final text = Theme.of(context).textTheme;
    final fmt = DateFormat.yMMMd();

    return Scaffold(
      appBar: AppBar(title: const Text('Body progress')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.photo_camera),
        label: Text(scans.isEmpty ? 'Do my first scan' : 'New scan'),
        onPressed: () => context.push('/body-scan'),
      ),
      body: scans.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No scans yet. Do your first scan to see where you start.'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                if (scans.length >= 2) ...[
                  Text('Before and after', style: text.titleLarge),
                  Text('${fmt.format(scans.first.date)} to ${fmt.format(scans.last.date)}'),
                  const SizedBox(height: 8),
                  _PhotoPair(first: scans.first, latest: scans.last),
                  const SizedBox(height: 8),
                  for (final line in compareScans(scans.first, scans.last))
                    ListTile(dense: true, leading: const Icon(Icons.trending_flat), title: Text(line)),
                  const Divider(),
                ] else
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('This is your starting point. Scan again in about 4 weeks to see your before and after.'),
                    ),
                  ),
                Text('Latest scan: ${fmt.format(scans.last.date)}', style: text.titleLarge),
                for (final f in scans.last.findings)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.title, style: text.titleMedium),
                          const SizedBox(height: 4),
                          Text(f.detail),
                          if (f.exerciseIds.isNotEmpty)
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final id in f.exerciseIds)
                                  if (exercisesById[id] case final e?)
                                    ActionChip(label: Text(e.name), onPressed: () => context.push('/exercise/$id')),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                for (final m in scans.last.measurements.entries)
                  if (m.value != null) ListTile(dense: true, title: Text(m.key), trailing: Text('${m.value!.toStringAsFixed(1)} cm')),
                const SizedBox(height: 8),
                Text(
                  'Estimates from body points, not medical measurements. Tape measurements are the most reliable way to see change.',
                  style: text.bodySmall,
                ),
                const Divider(),
                Text('All scans', style: text.titleMedium),
                for (final s in scans.reversed)
                  ListTile(
                    title: Text(fmt.format(s.date)),
                    subtitle: Text(s.frameLabel ?? 'No front photo result'),
                  ),
              ],
            ),
    );
  }
}

class _PhotoPair extends StatelessWidget {
  const _PhotoPair({required this.first, required this.latest});
  final BodyScanResult first;
  final BodyScanResult latest;

  Widget _photo(String? path, String label) => Expanded(
    child: Column(
      children: [
        AspectRatio(
          aspectRatio: 3 / 4,
          child: path != null && File(path).existsSync()
              ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(File(path), fit: BoxFit.cover))
              : Container(
                  decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
                  alignment: Alignment.center,
                  child: const Text('No photo kept', textAlign: TextAlign.center),
                ),
        ),
        const SizedBox(height: 4),
        Text(label),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      Row(spacing: 8, children: [_photo(first.frontPhoto, 'Before (front)'), _photo(latest.frontPhoto, 'Now (front)')]),
      Row(spacing: 8, children: [_photo(first.sidePhoto, 'Before (side)'), _photo(latest.sidePhoto, 'Now (side)')]),
    ],
  );
}
