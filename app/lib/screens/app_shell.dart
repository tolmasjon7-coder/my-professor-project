import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../theme.dart';
import 'course_screen.dart';
import 'dictionary_screen.dart';
import 'grammar_screen.dart';
import 'home_screen.dart';
import 'progress_screen.dart';
import 'reading_list_screen.dart';
import 'vocabulary_screen.dart';
import 'writing_screen.dart';
import '../zoom.dart';

enum AppTab {
  home('Home', Icons.home_outlined, Icons.home_rounded),
  course('Course', Icons.route_outlined, Icons.route_rounded),
  reading('Reading', Icons.menu_book_outlined, Icons.menu_book_rounded),
  writing('Writing', Icons.edit_note_outlined, Icons.edit_note_rounded),
  grammar('Grammar', Icons.architecture_outlined, Icons.architecture_rounded),
  words('Words', Icons.style_outlined, Icons.style_rounded),
  dictionary('Dictionary', Icons.manage_search_outlined,
      Icons.manage_search_rounded),
  progress('Progress', Icons.insights_outlined, Icons.insights_rounded);

  const AppTab(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Lets any page switch the main tab (e.g. Course → Reading).
class ShellTabs extends InheritedNotifier<ValueNotifier<AppTab>> {
  const ShellTabs({super.key, required super.notifier, required super.child});

  static ValueNotifier<AppTab>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellTabs>()?.notifier;
}

/// Switches to [tab] when inside the shell, otherwise opens [fallback].
void goToTab(BuildContext context, AppTab tab, Widget Function() fallback) {
  final tabs = ShellTabs.maybeOf(context);
  if (tabs != null) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    tabs.value = tab;
  } else {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => fallback()));
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  static const wideBreakpoint = 900.0;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _tab = ValueNotifier(AppTab.home);

  static const _pages = [
    HomeScreen(),
    CourseScreen(),
    ReadingListScreen(),
    WritingScreen(),
    GrammarScreen(),
    VocabularyScreen(),
    DictionaryScreen(),
    ProgressScreen(),
  ];

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= AppShell.wideBreakpoint;
    return ShellTabs(
      notifier: _tab,
      child: ValueListenableBuilder(
        valueListenable: _tab,
        builder: (context, tab, _) {
          final body = IndexedStack(index: tab.index, children: _pages);
          if (wide) {
            return Scaffold(
              body: Row(
                children: [
                  // The home page shows every section itself.
                  if (tab != AppTab.home)
                    _Sidebar(selected: tab, onSelect: (t) => _tab.value = t),
                  Expanded(child: body),
                ],
              ),
            );
          }
          return PopScope(
            canPop: tab == AppTab.home,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _tab.value = AppTab.home;
            },
            child: Scaffold(
              extendBody: true,
              body: body,
              bottomNavigationBar: tab == AppTab.home
                  ? null
                  : _FloatingNavBar(
                      selected: tab,
                      onSelect: (t) => _tab.value = t,
                    ),
            ),
          );
        },
      ),
    );
  }
}

// ---- Phone: floating pill navigation bar ----------------------------------

class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({required this.selected, required this.onSelect});

  final AppTab selected;
  final ValueChanged<AppTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(36),
            boxShadow: softShadow(context, strength: 1.6),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(36),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                height: 68,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final t in AppTab.values)
                      if (t == selected)
                        Flexible(
                          child: _NavItem(
                            tab: t,
                            selected: true,
                            onTap: () => onSelect(t),
                          ),
                        )
                      else
                        _NavItem(
                          tab: t,
                          selected: false,
                          onTap: () => onSelect(t),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final AppTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 52,
          // Eight tabs share a phone's width: unselected icons stay compact
          // so the selected tab has room for its label.
          padding: EdgeInsets.symmetric(horizontal: selected ? 10 : 4),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? tab.selectedIcon : tab.icon,
                color: selected
                    ? Colors.white
                    : theme.colorScheme.onSurfaceVariant,
              ),
              if (selected) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tab.label,
                      maxLines: 1,
                      softWrap: false,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Windows: sidebar -------------------------------------------------------

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.selected, required this.onSelect});

  final AppTab selected;
  final ValueChanged<AppTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scope = AppScope.of(context);
    final progress = scope.progress;
    final course = scope.content.course;
    return Container(
      width: 252,
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(28),
        boxShadow: softShadow(context),
      ),
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF9A56), AppColors.accent],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.auto_stories_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'English with me',
                              style: theme.textTheme.titleMedium,
                            ),
                            Text(
                              'IELTS Academic',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.only(left: 10, bottom: 8),
                    child: Text(
                      'MENU',
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.2,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final t in AppTab.values)
                    _SidebarItem(
                      tab: t,
                      selected: t == selected,
                      onTap: () => onSelect(t),
                    ),
                  const Spacer(),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(left: 10, bottom: 4),
                    child: Text(
                      'ZOOM',
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.2,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const ZoomControl(),
                  const SizedBox(height: 12),
                  ListenableBuilder(
                    listenable: progress,
                    builder: (context, _) => Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: AppColors.heroGradient,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.local_fire_department_rounded,
                                color: AppColors.ink,
                                size: 20,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '${progress.streak}-day streak',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Band ${course.currentBand(progress).toStringAsFixed(1)}',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            'Day ${course.currentDay(progress).number} of 84 · target Band 9',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.inkSoft,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.ink,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                              onPressed: () => onSelect(AppTab.course),
                              child: const Text("Today's plan"),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final AppTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? AppColors.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(
                  selected ? tab.selectedIcon : tab.icon,
                  color: selected
                      ? AppColors.accent
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: selected
                          ? AppColors.accentInk
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
