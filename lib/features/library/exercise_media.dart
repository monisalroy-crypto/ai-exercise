import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import 'exercise_demo.dart';

/// Real exercise videos, when someone has added them, with the drawn
/// animation as the fallback. A video is a file in assets/videos/ named after
/// the exercise id, for example assets/videos/squat.mp4. See docs/VIDEOS.md.
Set<String> _videoIds = {};

String videoAssetFor(String exerciseId) => 'assets/videos/$exerciseId.mp4';

/// Ids of exercises that have a video, from a list of asset paths.
Set<String> videoIdsFrom(Iterable<String> assets) => {
  for (final a in assets)
    if (a.startsWith('assets/videos/') && a.endsWith('.mp4')) a.substring(14, a.length - 4),
};

/// Finds which exercises have a video in the app. Safe to call more than once.
Future<void> loadExerciseVideos() async {
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    _videoIds = videoIdsFrom(manifest.listAssets());
  } catch (_) {
    _videoIds = {};
  }
}

/// For tests.
@visibleForTesting
set debugVideoIds(Set<String> ids) => _videoIds = ids;

bool hasVideo(String exerciseId) => _videoIds.contains(exerciseId);

bool hasMedia(String exerciseId) => hasVideo(exerciseId) || hasDemo(exerciseId);

/// Shows the exercise's video if there is one, otherwise the animation.
class ExerciseMedia extends StatefulWidget {
  const ExerciseMedia({super.key, required this.exerciseId, this.height = 220});
  final String exerciseId;
  final double height;

  @override
  State<ExerciseMedia> createState() => _ExerciseMediaState();
}

class _ExerciseMediaState extends State<ExerciseMedia> {
  bool _showAnimation = false;

  @override
  Widget build(BuildContext context) {
    final video = hasVideo(widget.exerciseId);
    if (!video || _showAnimation) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExerciseDemo(exerciseId: widget.exerciseId, height: widget.height),
          if (video)
            TextButton.icon(
              icon: const Icon(Icons.videocam_outlined),
              label: const Text('Show video'),
              onPressed: () => setState(() => _showAnimation = false),
            ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _VideoBox(asset: videoAssetFor(widget.exerciseId), height: widget.height),
        if (hasDemo(widget.exerciseId))
          TextButton.icon(
            icon: const Icon(Icons.accessibility_new),
            label: const Text('Show animation'),
            onPressed: () => setState(() => _showAnimation = true),
          ),
      ],
    );
  }
}

class _VideoBox extends StatefulWidget {
  const _VideoBox({required this.asset, required this.height});
  final String asset;
  final double height;

  @override
  State<_VideoBox> createState() => _VideoBoxState();
}

class _VideoBoxState extends State<_VideoBox> {
  late final VideoPlayerController _c = VideoPlayerController.asset(widget.asset);
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _c
        .initialize()
        .then((_) async {
          await _c.setVolume(0);
          await _c.setLooping(true);
          if (!mounted) return;
          final reduce = MediaQuery.of(context).disableAnimations;
          if (!reduce) await _c.play();
          if (mounted) setState(() {});
        })
        .catchError((_) {
          if (mounted) setState(() => _failed = true);
        });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_failed) return const SizedBox.shrink();
    return Semantics(
      label: 'Exercise video. Tap to pause or play.',
      button: true,
      child: GestureDetector(
        onTap: () => setState(() => _c.value.isPlaying ? _c.pause() : _c.play()),
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: _c.value.isInitialized
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    AspectRatio(aspectRatio: _c.value.aspectRatio, child: VideoPlayer(_c)),
                    if (!_c.value.isPlaying) Icon(Icons.play_circle_outline, size: 56, color: scheme.onSurface),
                  ],
                )
              : const CircularProgressIndicator(),
        ),
      ),
    );
  }
}
