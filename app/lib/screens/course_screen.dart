import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/course.dart';
import '../data/progress_store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/goal.dart';
import 'day_screen.dart';

/// Home tab: the Band 6 → 9 course as one day-by-day path.
class CourseScreen extends StatefulWidget {
  const CourseScreen({super.key});

  @override
  State<CourseScreen> createState() => _CourseScreenState();
}

class _CourseScreenState extends State<CourseScreen> {
  final Set<int> _openWeeks = {};
  int? _autoWeek;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final progress = scope.progress;
    final course = scope.content.course;
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final today = course.currentDay(progress);
        if (_autoWeek != today.week) {
          _openWeeks.add(today.week);
          _autoWeek = today.week;
        }
        final gate = course.gateOfBlock(today.block);
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: PageBody(children: [
              const PageHeader(
                eyebrow: 'IELTS Academic · Reading & Writing',
                title: 'Band 6 → 9 course',
              ),
              _CourseHero(course: course, today: today),
              const SizedBox(height: 6),
              ResponsiveGrid(
                minItemWidth: 330,
                children: [
                  _GateCard(course: course, gate: gate),
                  const DailyGoalCard(),
                ],
              ),
              const SectionTitle('Your path',
                  subtitle: '12 weeks · a full Reading test every 7th day · '
                      'a band gate every 14th day'),
              for (var w = 1; w <= Course.totalDays ~/ 7; w++)
                _WeekSection(
                  course: course,
                  week: w,
                  today: today,
                  open: _openWeeks.contains(w),
                  onToggle: () => setState(() {
                    if (!_openWeeks.remove(w)) _openWeeks.add(w);
                  }),
                ),
            ]),
          ),
        );
      },
    );
  }
}

Future<void> openDay(BuildContext context, CourseDay day) =>
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DayScreen(dayNumber: day.number)));

// ---- Hero ---------------------------------------------------------------------

class _CourseHero extends StatelessWidget {
  const _CourseHero({required this.course, required this.today});

  final Course course;
  final CourseDay today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = AppScope.of(context).progress;
    final band = course.currentBand(progress);
    final done = course.daysCompleted(progress);
    final finished = done >= Course.totalDays;
    final stepsDone = course.stepsDone(today, progress);
    final gate = course.gateOfBlock(today.block);

    final ring = ScoreRing(
      value: ((band - Course.startBand) / 3).clamp(0.02, 1.0),
      size: 96,
      stroke: 9,
      color: AppColors.ink,
      trackColor: Colors.white.withValues(alpha: 0.5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            child: Text(band.toStringAsFixed(1),
                style: theme.textTheme.headlineSmall?.copyWith(
                    color: AppColors.ink, fontWeight: FontWeight.w800)),
          ),
          Text('your band',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: AppColors.inkSoft)),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(30),
        boxShadow: softShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        finished
                            ? 'Course complete'
                            : 'Day ${today.number} of ${Course.totalDays}',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: AppColors.inkSoft)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text('Week ${today.week}',
                          style: theme.textTheme.displaySmall?.copyWith(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w800)),
                    ),
                    Text(today.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: AppColors.inkSoft)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ring,
            ],
          ),
          const SizedBox(height: 18),
          _MilestoneBar(course: course),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.ink,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () => openDay(context, today),
              icon: Icon(today.isTestDay
                  ? Icons.flag_rounded
                  : Icons.play_arrow_rounded),
              label: Text(
                today.kind == DayKind.gate &&
                        course.dayDone(today, progress) &&
                        !progress.gatePassed(today.block)
                    ? 'Open the ${gate.label} gate'
                    : stepsDone == 0
                        ? 'Start day ${today.number} · ~${today.minutes} min'
                        : 'Continue day ${today.number} · '
                            '$stepsDone/${today.steps.length} done',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The 6.0 → 9.0 line with a marker for every gate.
class _MilestoneBar extends StatelessWidget {
  const _MilestoneBar({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = AppScope.of(context).progress;
    final bands = [
      Course.startBand,
      for (final g in course.gates) g.band,
    ];
    final reached = [
      true,
      for (final g in course.gates) progress.gatePassed(g.index),
    ];
    final fill = course.daysCompleted(progress) / Course.totalDays;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      const dot = 26.0;
      return SizedBox(
        height: 48,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: dot / 2,
              right: dot / 2,
              top: 9,
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            Positioned(
              left: dot / 2,
              top: 9,
              child: Container(
                width: (w - dot) * fill,
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            for (var i = 0; i < bands.length; i++)
              Positioned(
                left: (w - dot) * i / (bands.length - 1),
                top: 0,
                child: SizedBox(
                  width: dot,
                  child: Column(
                    children: [
                      Container(
                        width: dot,
                        height: dot,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: reached[i] ? AppColors.ink : Colors.white,
                          border: Border.all(color: AppColors.ink, width: 2),
                        ),
                        child: i == bands.length - 1
                            ? Icon(Icons.emoji_events_rounded,
                                size: 14,
                                color: reached[i]
                                    ? AppColors.accent
                                    : AppColors.accent)
                            : reached[i] && i > 0
                                ? const Icon(Icons.check_rounded,
                                    size: 14, color: Colors.white)
                                : null,
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        child: Text(bands[i].toStringAsFixed(1),
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}

// ---- Next gate ------------------------------------------------------------------

class _GateCard extends StatelessWidget {
  const _GateCard({required this.course, required this.gate});

  final Course course;
  final Gate gate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = AppScope.of(context).progress;
    final status = course.gateStatus(gate, progress);
    final allPassed = course.gates.every((g) => progress.gatePassed(g.index));
    return AppCard(
      onTap: () => openDay(context, course.day(gate.day)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBubble(
                icon: Icons.flag_rounded,
                color: Color(0xFF7B61C9),
                background: AppColors.lilac,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        allPassed
                            ? 'All gates passed'
                            : 'Next gate: ${gate.label}',
                        style: theme.textTheme.titleMedium),
                    Text(
                        'Day ${gate.day} · tests on days '
                        '${gate.checkpointDay} and ${gate.day}',
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              if (status.passed)
                const Tag('Passed',
                    color: AppColors.success,
                    background: AppColors.successSoft),
            ],
          ),
          const SizedBox(height: 10),
          for (final c in status.conditions)
            _ConditionLine(condition: c, compact: true),
        ],
      ),
    );
  }
}

class _ConditionLine extends StatelessWidget {
  const _ConditionLine({required this.condition, this.compact = false});

  final GateCondition condition;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = condition;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(
            c.met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            size: 18,
            color: c.met ? AppColors.success : theme.colorScheme.outline,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.title,
                    style: compact
                        ? theme.textTheme.bodyMedium
                        : theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: c.fraction,
                    minHeight: 6,
                    color: c.met ? AppColors.success : AppColors.accent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Gate condition row used on the gate day too.
class GateConditionTile extends StatelessWidget {
  const GateConditionTile({super.key, required this.condition});

  final GateCondition condition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ConditionLine(condition: condition),
        Padding(
          padding: const EdgeInsets.only(left: 28, bottom: 6),
          child: Text(condition.detail,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ),
      ],
    );
  }
}

// ---- Weeks and days -------------------------------------------------------------

class _WeekSection extends StatelessWidget {
  const _WeekSection({
    required this.course,
    required this.week,
    required this.today,
    required this.open,
    required this.onToggle,
  });

  final Course course;
  final int week;
  final CourseDay today;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = AppScope.of(context).progress;
    final days = course.days.sublist((week - 1) * 7, week * 7);
    final done = days.where((d) => course.dayDone(d, progress)).length;
    final gate = course.gateOfBlock(days.first.block);
    final bandText = week.isOdd
        ? 'Band ${gate.fromBand.toStringAsFixed(1)}'
        : 'Band ${gate.fromBand.toStringAsFixed(1)} → '
            '${gate.band.toStringAsFixed(1)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Row(
              children: [
                Text('WEEK $week',
                    style: theme.textTheme.labelMedium?.copyWith(
                        letterSpacing: 1.2,
                        color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                      alignment: Alignment.centerLeft, child: Tag(bandText)),
                ),
                const SizedBox(width: 8),
                if (done == 7)
                  const Icon(Icons.check_circle_rounded,
                      color: AppColors.success, size: 20)
                else
                  Text('$done/7',
                      style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                Icon(open
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded),
              ],
            ),
          ),
        ),
        if (open)
          for (final d in days) _DayRow(course: course, day: d, today: today),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.course, required this.day, required this.today});

  final Course course;
  final CourseDay day;
  final CourseDay today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ProgressStore progress = AppScope.of(context).progress;
    final done = course.dayDone(day, progress) &&
        (day.kind != DayKind.gate || progress.gatePassed(day.block));
    final isToday = day.number == today.number;
    final locked = !course.dayUnlocked(day, progress);
    final test = day.isTestDay;

    final circle = Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? AppColors.success
            : isToday
                ? AppColors.accent
                : test
                    ? AppColors.lilac
                    : theme.colorScheme.surface,
        border: locked && !test
            ? Border.all(color: theme.colorScheme.outlineVariant, width: 2)
            : null,
      ),
      child: done
          ? const Icon(Icons.check_rounded, color: Colors.white)
          : test
              ? Icon(
                  day.kind == DayKind.gate
                      ? Icons.emoji_events_rounded
                      : Icons.flag_rounded,
                  color: isToday ? Colors.white : const Color(0xFF7B61C9))
              : Text('${day.number}',
                  style: theme.textTheme.titleMedium?.copyWith(
                      color: isToday
                          ? Colors.white
                          : theme.colorScheme.onSurfaceVariant)),
    );

    final subtitle = test
        ? day.steps.first.subtitle
        : [
            for (final s in day.steps)
              switch (s.kind) {
                StepKind.words => '${s.words.length} words',
                StepKind.lesson => 'lesson',
                StepKind.exercise => 'exercise',
                StepKind.passage => 'reading',
                _ => s.title,
              },
          ].join(' · ');

    return Row(
      children: [
        SizedBox(width: 56, child: Center(child: circle)),
        Expanded(
          child: AppCard(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: isToday ? AppColors.ink : null,
            onTap: locked ? null : () => openDay(context, day),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isToday ? 'TODAY · DAY ${day.number}' : 'DAY ${day.number}',
                        style: theme.textTheme.labelSmall?.copyWith(
                            letterSpacing: 1,
                            color: isToday
                                ? AppColors.accent
                                : theme.colorScheme.onSurfaceVariant),
                      ),
                      Text(day.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                              color: isToday
                                  ? Colors.white
                                  : locked
                                      ? theme.colorScheme.onSurfaceVariant
                                      : null)),
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: isToday
                                  ? Colors.white70
                                  : theme.colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isToday)
                  const Icon(Icons.arrow_forward_rounded, color: Colors.white)
                else if (done)
                  const Tag('Done',
                      color: AppColors.success,
                      background: AppColors.successSoft)
                else if (locked)
                  Icon(Icons.lock_outline_rounded,
                      size: 18, color: theme.colorScheme.outline)
                else
                  Text('${course.stepsDone(day, progress)}/${day.steps.length}',
                      style: theme.textTheme.labelLarge),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
