import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../onboarding/labels.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: ExerciseCategory.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Exercise library'),
          bottom: TabBar(
            isScrollable: true,
            tabs: [for (final c in ExerciseCategory.values) Tab(text: categoryLabel(c))],
          ),
        ),
        body: TabBarView(
          children: [
            for (final c in ExerciseCategory.values)
              ListView(
                children: [
                  for (final e in exerciseLibrary.where((e) => e.category == c))
                    ListTile(
                      title: Text(e.name),
                      subtitle: Text(
                        [e.dose, if (e.areas.isNotEmpty) e.areas.map(areaLabel).join(', ')].join(' · '),
                      ),
                      trailing: e.formCheck != null ? const Icon(Icons.videocam_outlined) : null,
                      onTap: () => context.push('/exercise/${e.id}'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
