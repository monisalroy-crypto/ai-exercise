import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../pose/rep_replay.dart';
import 'form_check_screen.dart' show SkeletonPainter;

/// Plays back a rep as a moving skeleton, in slow motion if wanted. Nothing is saved.
class RepReplayScreen extends StatefulWidget {
  const RepReplayScreen({super.key, required this.clips, this.start, required this.mirror, required this.imageSize});
  final List<RepClip> clips;
  final RepClip? start;
  final bool mirror;
  final Size imageSize;

  @override
  State<RepReplayScreen> createState() => _RepReplayScreenState();
}

class _RepReplayScreenState extends State<RepReplayScreen> {
  late RepClip _clip = widget.start ?? widget.clips.last;
  bool _slow = true;
  int _t = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (!mounted) return;
      setState(() {
        _t += _slow ? 16 : 40;
        if (_t > _clip.millis + 600) _t = 0;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final size = widget.imageSize == Size.zero ? const Size(480, 640) : widget.imageSize;
    return Scaffold(
      appBar: AppBar(title: Text('Rep ${_clip.number}')),
      body: Column(
        children: [
          Expanded(
            child: Container(
              color: DemoPalette.backgroundEdge,
              width: double.infinity,
              child: AspectRatio(
                aspectRatio: size.width / size.height,
                child: Semantics(
                  label: 'Your movement in rep ${_clip.number}, drawn as a skeleton',
                  child: CustomPaint(
                    painter: SkeletonPainter(frameAt(_clip, _t), size, mirror: widget.mirror, color: DemoPalette.bone),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text(
                  _clip.flagged ? 'Heard during this rep: ${_clip.cues.join('; ')}' : 'No form cues in this rep.',
                  style: text.titleMedium?.copyWith(color: _clip.flagged ? scheme.tertiary : null),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Slow motion'),
                  value: _slow,
                  onChanged: (v) => setState(() => _slow = v),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in widget.clips)
                      ChoiceChip(
                        label: Text('${c.number}${c.flagged ? ' !' : ''}'),
                        tooltip: c.flagged ? 'Rep ${c.number}, had form cues' : 'Rep ${c.number}',
                        selected: c == _clip,
                        onSelected: (_) => setState(() {
                          _clip = c;
                          _t = 0;
                        }),
                      ),
                  ],
                ),
                Text(
                  'Only the skeleton points are kept, in memory, until you close the camera check. No video is saved.',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
