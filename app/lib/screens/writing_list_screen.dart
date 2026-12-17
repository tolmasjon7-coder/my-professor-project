import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../widgets/common.dart';
import 'writing_practice_screen.dart';

class WritingListScreen extends StatelessWidget {
  const WritingListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.progress,
      builder: (context, _) {
        final stage = scope.progress.stage;
        final writing = scope.content.writing;
        return Scaffold(
          appBar: AppBar(title: Text('Writing · ${stage.short}')),
          body: PageBody(
            children: [
              const SectionTitle('How to move up this stage'),
              Bullets(writing.stageTips[stage.number]!,
                  icon: Icons.lightbulb_outline),
              const SectionTitle('The 4 marking criteria',
                  subtitle: 'Har biri bandning 25% ini tashkil qiladi'),
              Bullets(
                [for (final c in writing.criteria) '${c.name} · ${c.uz}'],
                icon: Icons.fact_check_outlined,
              ),
              const SectionTitle('Task 2 essays',
                  subtitle: '40 daqiqa · kamida 250 so\'z'),
              for (final prompt in scope.content.promptsFor(stage))
                Card(
                  child: ListTile(
                    title: Text(prompt.type),
                    subtitle: Text(
                      '${prompt.prompt}\n'
                      '${scope.progress.draftsFor(prompt.id).length} attempt(s)',
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => WritingPracticeScreen(prompt: prompt),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
