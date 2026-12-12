import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/providers.dart';

/// Shows a kept photo, decrypting it in memory. Nothing decrypted is written to disk.
class VaultImage extends ConsumerStatefulWidget {
  const VaultImage(this.path, {super.key});
  final String path;

  @override
  ConsumerState<VaultImage> createState() => _VaultImageState();
}

class _VaultImageState extends ConsumerState<VaultImage> {
  late Future<Uint8List?> _bytes = ref.read(storageProvider).loadPhoto(widget.path);

  @override
  void didUpdateWidget(VaultImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _bytes = ref.read(storageProvider).loadPhoto(widget.path);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _bytes,
    builder: (context, snap) {
      final b = snap.data;
      if (b == null) {
        return snap.connectionState == ConnectionState.done
            ? const Center(child: Text('Photo unavailable'))
            : const Center(child: CircularProgressIndicator());
      }
      return Image.memory(b, fit: BoxFit.cover, gaplessPlayback: true, semanticLabel: 'Progress photo');
    },
  );
}
