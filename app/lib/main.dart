import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'data/content_repository.dart';
import 'data/progress_store.dart';
import 'screens/app_shell.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final content = await ContentRepository.load();
  final progress = await ProgressStore.load();
  runApp(EnglishWithMeApp(content: content, progress: progress));
}

class EnglishWithMeApp extends StatelessWidget {
  const EnglishWithMeApp({
    super.key,
    required this.content,
    required this.progress,
  });

  final ContentRepository content;
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      content: content,
      progress: progress,
      child: MaterialApp(
        title: 'English with me',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.light,
        home: const AppShell(),
      ),
    );
  }
}
