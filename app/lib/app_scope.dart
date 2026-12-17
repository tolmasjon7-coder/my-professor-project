import 'package:material_ui/material_ui.dart';

import 'data/content_repository.dart';
import 'data/progress_store.dart';
import 'zoom.dart';

/// Gives every screen access to the content and the learner's progress.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.content,
    required this.progress,
    required this.zoom,
    required super.child,
  });

  final ContentRepository content;
  final ProgressStore progress;
  final ZoomController zoom;

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      content != oldWidget.content ||
      progress != oldWidget.progress ||
      zoom != oldWidget.zoom;
}
