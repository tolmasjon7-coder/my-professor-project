import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'data/audio_availability.dart';
import 'data/cefr_levels.dart';
import 'data/content_repository.dart';
import 'data/progress_store.dart';
import 'screens/app_shell.dart';
import 'theme.dart';
import 'zoom.dart';

Future<void> main() async {
  AppBinding.ensureInitialized();
  final content = await ContentRepository.load();
  await CefrLevels.load(content);
  // Which recordings exist; play buttons appear once it is read.
  AudioAvailability.instance.refresh();
  final progress = await ProgressStore.load();
  final zoom = await ZoomController.load();
  runApp(EnglishWithMeApp(content: content, progress: progress, zoom: zoom));
}

class EnglishWithMeApp extends StatelessWidget {
  EnglishWithMeApp({
    super.key,
    required this.content,
    required this.progress,
    ZoomController? zoom,
  }) : zoom = zoom ?? ZoomController();

  final ContentRepository content;
  final ProgressStore progress;
  final ZoomController zoom;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      content: content,
      progress: progress,
      zoom: zoom,
      child: MaterialApp(
        title: 'English with me',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.light,
        builder: (context, child) => AppZoom(controller: zoom, child: child!),
        home: const AppShell(),
      ),
    );
  }
}
