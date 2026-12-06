import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../pose/body_scan.dart';
import 'vault_image.dart';

/// Compare any two scans: pick the dates, choose front or side, then drag the
/// slider across the photo to wipe between "before" and "after".
class PhotoCompare extends StatefulWidget {
  const PhotoCompare({super.key, required this.scans});

  /// Oldest first.
  final List<BodyScanResult> scans;

  @override
  State<PhotoCompare> createState() => _PhotoCompareState();
}

class _PhotoCompareState extends State<PhotoCompare> {
  late int _before = 0;
  late int _after = widget.scans.length - 1;
  bool _side = false;
  double _split = 0.5;
  bool _sideBySide = false;

  String? _path(BodyScanResult s) {
    final p = _side ? s.sidePhoto : s.frontPhoto;
    return p != null && File(p).existsSync() ? p : null;
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat.yMMMd();
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final a = widget.scans[_before], b = widget.scans[_after];
    final pa = _path(a), pb = _path(b);

    DropdownMenu<int> picker(String label, int value, ValueChanged<int> onChanged) => DropdownMenu<int>(
      label: Text(label),
      initialSelection: value,
      expandedInsets: EdgeInsets.zero,
      onSelected: (v) => v == null ? null : setState(() => onChanged(v)),
      dropdownMenuEntries: [
        for (final (i, s) in widget.scans.indexed) DropdownMenuEntry(value: i, label: fmt.format(s.date)),
      ],
    );

    Widget photo(String? p) => p == null
        ? Container(
            color: scheme.surfaceContainerHighest,
            alignment: Alignment.center,
            child: const Text('No photo kept for this date', textAlign: TextAlign.center),
          )
        : VaultImage(p);

    final weeks = b.date.difference(a.date).inDays ~/ 7;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(child: picker('Before', _before, (v) => _before = v)),
            Expanded(child: picker('After', _after, (v) => _after = v)),
          ],
        ),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Front'), icon: Icon(Icons.person_outline)),
            ButtonSegment(value: true, label: Text('Side'), icon: Icon(Icons.accessibility_new)),
          ],
          selected: {_side},
          onSelectionChanged: (v) => setState(() => _side = v.first),
        ),
        if (_sideBySide)
          Row(
            spacing: 8,
            children: [
              for (final (p, label) in [(pa, 'Before'), (pb, 'After')])
                Expanded(
                  child: Column(
                    children: [
                      AspectRatio(
                        aspectRatio: 3 / 4,
                        child: ClipRRect(borderRadius: BorderRadius.circular(12), child: photo(p)),
                      ),
                      Text(label, style: text.labelLarge),
                    ],
                  ),
                ),
            ],
          )
        else ...[
          AspectRatio(
            aspectRatio: 3 / 4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: LayoutBuilder(
                builder: (context, box) => GestureDetector(
                  onHorizontalDragUpdate: (d) =>
                      setState(() => _split = (d.localPosition.dx / box.maxWidth).clamp(0.0, 1.0)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      photo(pb),
                      ClipRect(
                        clipper: _LeftClip(_split),
                        child: photo(pa),
                      ),
                      Positioned(
                        left: box.maxWidth * _split - 1.5,
                        top: 0,
                        bottom: 0,
                        child: Container(width: 3, color: Colors.white),
                      ),
                      Positioned(
                        left: box.maxWidth * _split - 22,
                        top: box.maxHeight / 2 - 22,
                        child: const CircleAvatar(
                          radius: 22,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.swap_horiz, color: Colors.black87),
                        ),
                      ),
                      const Positioned(left: 8, top: 8, child: _Tag('Before')),
                      const Positioned(right: 8, top: 8, child: _Tag('After')),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Text('Drag the white line left and right to compare.',
              textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
        ],
        TextButton.icon(
          icon: Icon(_sideBySide ? Icons.swap_horiz : Icons.view_column_outlined),
          label: Text(_sideBySide ? 'Use the slider instead' : 'Show side by side instead'),
          onPressed: () => setState(() => _sideBySide = !_sideBySide),
        ),
        if (_before != _after) ...[
          Text(
            weeks == 0 ? 'Less than a week apart' : '$weeks ${weeks == 1 ? 'week' : 'weeks'} apart',
            style: text.titleMedium,
          ),
          for (final line in compareScans(_before < _after ? a : b, _before < _after ? b : a))
            Padding(padding: const EdgeInsets.only(bottom: 2), child: Text('• $line')),
        ],
      ],
    );
  }
}

class _LeftClip extends CustomClipper<Rect> {
  const _LeftClip(this.split);
  final double split;
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * split, size.height);
  @override
  bool shouldReclip(_LeftClip old) => old.split != split;
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
    child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
  );
}
