import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../zoom.dart';

/// Limits content width so pages look good on a wide Windows screen, and
/// leaves room for the floating navigation bar on phones.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.maxWidth = 1040});

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final side = wide ? 32.0 : 18.0;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              side, 8, side, 28 + MediaQuery.paddingOf(context).bottom),
          children: children,
        ),
      ),
    );
  }
}

/// Page frame for the main sections. As a tab it shows a large title;
/// when pushed on top of another page it shows a normal app bar.
class SectionPage extends StatelessWidget {
  const SectionPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final pushed = ModalRoute.of(context)?.canPop ?? false;
    if (pushed) {
      return Scaffold(
        appBar: AppBar(title: Text(title), actions: const [ZoomButton(), SizedBox(width: 8)]),
        body: PageBody(children: children),
      );
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: PageBody(children: [
          PageHeader(title: title, subtitle: subtitle),
          ...children,
        ]),
      ),
    );
  }
}

/// Large page title with the stage switcher on the right.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.eyebrow});

  final String title;
  final String? subtitle;
  final String? eyebrow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titles = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null)
          Text(eyebrow!,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(title, maxLines: 1, style: theme.textTheme.headlineMedium),
        ),
      ],
    );
    final sub = subtitle == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(subtitle!,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          );
    const controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ZoomButton(),
        SizedBox(width: 8),
        Flexible(child: StageChip()),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 14),
      child: LayoutBuilder(builder: (context, c) {
        // With large text, put the controls above the title.
        final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
        if (c.maxWidth / textScale < 330) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Align(alignment: Alignment.centerRight, child: controls),
              const SizedBox(height: 8),
              titles,
              ?sub,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: titles),
                const SizedBox(width: 12),
                controls,
              ],
            ),
            ?sub,
          ],
        );
      }),
    );
  }
}

/// Shows the current stage; tapping it lets the learner change stage.
class StageChip extends StatelessWidget {
  const StageChip({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) => Material(
        color: theme.colorScheme.surface,
        shape: StadiumBorder(
            side: BorderSide(color: theme.colorScheme.outlineVariant)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => showStagePicker(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                      color: AppColors.accent, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('Band ${progress.stage.short}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge),
                ),
                const Icon(Icons.expand_more, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showStagePicker(BuildContext context) {
  final progress = AppScope.of(context).progress;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Choose your stage',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Pick the step that matches your current IELTS band.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 14),
            for (final s in Stage.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _StageOption(
                  stage: s,
                  selected: progress.stage == s,
                  onTap: () {
                    progress.setStage(s);
                    Navigator.of(context).pop();
                  },
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _StageOption extends StatelessWidget {
  const _StageOption(
      {required this.stage, required this.selected, required this.onTap});

  final Stage stage;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              IconBubble(
                icon: Icons.trending_up,
                color: selected ? Colors.white : AppColors.accent,
                background: selected ? AppColors.accent : AppColors.accentSoft,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Band ${stage.short}',
                        style: theme.textTheme.titleMedium),
                    Text(stage.long,
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle, color: AppColors.accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// White rounded card with a soft shadow.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.gradient,
    this.border,
    this.radius = 24,
    this.margin = const EdgeInsets.symmetric(vertical: 6),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Gradient? gradient;
  final BoxBorder? border;
  final double radius;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: gradient == null
              ? (color ?? Theme.of(context).colorScheme.surface)
              : null,
          gradient: gradient,
          borderRadius: r,
          border: border,
          boxShadow: softShadow(context, strength: 0.8),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: r,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Rounded square holding an icon.
class IconBubble extends StatelessWidget {
  const IconBubble({
    super.key,
    required this.icon,
    this.color = AppColors.accent,
    this.background = AppColors.accentSoft,
    this.size = 44,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}

/// Accent pairs for section icons.
abstract final class Accents {
  static const orange = (AppColors.accent, AppColors.accentSoft);
  static const lilac = (Color(0xFF7B61C9), AppColors.lilac);
  static const blue = (Color(0xFF3E6FD8), Color(0xFFE3EBFB));
  static const green = (AppColors.success, AppColors.successSoft);
  static const navy = (AppColors.inkSoft, AppColors.cool);
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.subtitle, this.trailing});

  final String text;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: theme.textTheme.titleLarge),
                if (subtitle != null)
                  Text(subtitle!,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A simple bullet list.
class Bullets extends StatelessWidget {
  const Bullets(this.items, {super.key, this.icon = Icons.check_circle_outline});

  final List<String> items;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(item)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Small pill label, e.g. a stage or a question type.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color, this.background});

  final String text;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: color ?? scheme.onSecondaryContainer)),
    );
  }
}

/// Thin rounded progress bar with a label and a fraction.
class LabeledBar extends StatelessWidget {
  const LabeledBar({
    super.key,
    required this.label,
    required this.done,
    required this.total,
    this.color,
  });

  final String label;
  final int done;
  final int total;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              Text('$done / $total',
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: total == 0 ? 0 : done / total,
            color: color,
            backgroundColor: color?.withValues(alpha: 0.15),
          ),
        ],
      ),
    );
  }
}

/// Lays out children in a responsive grid of equal-width columns.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    required this.children,
    this.minItemWidth = 300,
    this.maxColumns = 4,
    this.gap = 12,
  });

  final List<Widget> children;
  final double minItemWidth;
  final int maxColumns;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final columns =
          (c.maxWidth / minItemWidth).floor().clamp(1, maxColumns);
      final width = (c.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: 0,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    });
  }
}

String plural(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';

String formatDuration(Duration d) {
  final m = d.inMinutes.remainder(600).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}
