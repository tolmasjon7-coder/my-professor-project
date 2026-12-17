import '../models/content.dart';
import 'content_repository.dart';
import 'progress_store.dart';

/// One continuous day-by-day course from Band 6 to Band 9.
///
/// The course has 84 days in six two-week blocks. Each block ends with a
/// band gate (6.5, 7.0 … 9.0):
/// - day 7 of a block is a checkpoint: a full 60-minute Reading test;
/// - day 14 is the gate: a second full test, then the gate conditions are
///   checked. The next block opens only when every condition is met.
/// All other days are study days built from the app's own content, easiest
/// first: new words, a Writing lesson, an exercise set and a Reading passage.
enum DayKind { study, checkpoint, gate }

enum StepKind { words, lesson, exercise, passage, test, review, mistakes }

class CourseStep {
  const CourseStep({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.minutes,
    this.id,
    this.words = const [],
  });

  final StepKind kind;
  final String title;
  final String subtitle;
  final int minutes;

  /// Lesson, exercise or passage id for those kinds.
  final String? id;

  /// New words for a [StepKind.words] step.
  final List<Word> words;
}

class CourseDay {
  CourseDay({
    required this.number,
    required this.kind,
    required this.title,
    required this.focus,
    required this.steps,
    required this.newWords,
  });

  final int number;
  final DayKind kind;
  final String title;
  final String focus;
  final List<CourseStep> steps;
  final List<Word> newWords;

  int get week => (number - 1) ~/ 7 + 1;
  int get block => (number - 1) ~/ Course.daysPerBlock;
  int get minutes => steps.fold(0, (n, s) => n + s.minutes);
  bool get isTestDay => kind != DayKind.study;
}

/// The conditions for moving up half a band.
class Gate {
  const Gate({
    required this.index,
    required this.readingMin,
    required this.wordsMin,
    required this.exerciseMin,
  });

  final int index;

  /// Full Reading test score out of 40 needed in two tests in a row.
  final int readingMin;

  /// Course words that must be mastered (box 3 or higher).
  final int wordsMin;

  /// Accuracy needed across the block's Writing exercise sets (0–1).
  final double exerciseMin;

  double get band => 6.5 + index * 0.5;
  double get fromBand => band - 0.5;
  int get day => (index + 1) * Course.daysPerBlock;
  int get checkpointDay => day - 7;

  String get label => 'Band ${band.toStringAsFixed(1)}';
}

/// One condition of a gate, with the learner's current value.
class GateCondition {
  const GateCondition({
    required this.title,
    required this.detail,
    required this.value,
    required this.target,
    required this.met,
  });

  final String title;
  final String detail;
  final double value;
  final double target;
  final bool met;

  double get fraction => target <= 0 ? 1 : (value / target).clamp(0.0, 1.0);
}

class GateStatus {
  const GateStatus({
    required this.gate,
    required this.conditions,
    required this.passed,
    required this.testsTaken,
  });

  final Gate gate;
  final List<GateCondition> conditions;
  final bool passed;
  final int testsTaken;

  bool get allMet => conditions.every((c) => c.met);
}

class Course {
  Course._(this.days, this.gates, this.courseWords, this._introducedOn);

  static const totalDays = 84;
  static const daysPerBlock = 14;
  static const blocks = 6;
  static const wordsPerDay = 30;
  static const startBand = 6.0;

  /// Reading score out of 40 for each gate (IELTS Academic band table).
  static const readingTargets = [27, 30, 33, 35, 37, 39];

  /// Share of the course words introduced so far that must be mastered.
  static const wordShares = [0.55, 0.6, 0.65, 0.7, 0.75, 0.8];

  /// Writing exercise accuracy for each gate.
  static const exerciseTargets = [0.70, 0.75, 0.80, 0.85, 0.90, 0.95];

  final List<CourseDay> days;
  final List<Gate> gates;

  /// Course words in the order they are introduced.
  final List<Word> courseWords;
  final Map<String, int> _introducedOn;

  CourseDay day(int n) => days[(n - 1).clamp(0, days.length - 1)];

  Gate gateOfBlock(int block) => gates[block.clamp(0, gates.length - 1)];

  /// Words introduced on or before [day].
  List<Word> wordsIntroducedBy(int day) =>
      [for (final w in courseWords) if (_introducedOn[w.key]! <= day) w];

  /// Day on which a course word is introduced, or null for extra words.
  int? introducedOn(Word w) => _introducedOn[w.key];

  List<CourseDay> daysOfBlock(int block) => [
        for (final d in days)
          if (d.block == block) d,
      ];

  /// Writing exercise ids on the study days of [block] (Reading skills
  /// drills, whose ids start with "rs-", are not counted for the gate).
  List<String> exercisesOfBlock(int block) => [
        for (final d in daysOfBlock(block))
          for (final s in d.steps)
            if (s.kind == StepKind.exercise &&
                s.id != null &&
                !s.id!.startsWith('rs-'))
              s.id!,
      ];

  factory Course.build(ContentRepository content) {
    // Spread items evenly over [slots] positions.
    Map<int, T> spread<T>(List<T> items, int slots) {
      final out = <int, T>{};
      for (var j = 0; j < items.length; j++) {
        var pos = ((j + 0.5) * slots / items.length).floor();
        while (out.containsKey(pos) && pos < slots - 1) {
          pos++;
        }
        out[pos] = items[j];
      }
      return out;
    }

    // Spread items over [slots] days, several on one day when needed.
    Map<int, List<T>> spreadMany<T>(List<T> items, int slots) {
      final out = <int, List<T>>{};
      for (var j = 0; j < items.length; j++) {
        final pos = (j * slots / items.length).floor();
        (out[pos] ??= []).add(items[j]);
      }
      return out;
    }

    List<T> interleave<T>(List<T> a, List<T> b) => [
          for (var i = 0; i < a.length || i < b.length; i++) ...[
            if (i < a.length) a[i],
            if (i < b.length) b[i],
          ],
        ];

    const categoryOrder = [
      TopicCategory.academic,
      TopicCategory.task1,
      TopicCategory.task2,
      TopicCategory.reading,
    ];

    // Words of one level: chunks of 10 from each topic in turn, so every day
    // mixes academic, Task 1, essay and reading vocabulary.
    List<Word> wordsOfStage(int stage) {
      // Advanced (7,000–10,000) words are an extra track outside the course.
      final topics = [
        for (final t in content.topics)
          if (t.category != TopicCategory.advanced) t,
      ]..sort((a, b) =>
          categoryOrder.indexOf(a.category).compareTo(
              categoryOrder.indexOf(b.category)));
      final queues = [
        for (final t in topics) [for (final w in t.words) if (w.stage == stage) w],
      ]..removeWhere((q) => q.isEmpty);
      final out = <Word>[];
      var round = 0;
      var added = true;
      while (added) {
        added = false;
        for (final q in queues) {
          final chunk = q.skip(round * 10).take(10);
          if (chunk.isNotEmpty) added = true;
          out.addAll(chunk);
        }
        round++;
      }
      return out;
    }

    const studyDaysPerStage = 24;
    final days = <CourseDay>[];
    final courseWords = <Word>[];
    final introducedOn = <String, int>{};

    for (var stage = 1; stage <= 3; stage++) {
      final passages = [
        for (final p in content.passages) if (p.stage == stage) p,
      ];
      final lessons = interleave(
        [
          for (final l in content.lessons)
            if (l.stage == stage && l.task == 'Task 1') l,
        ],
        [
          for (final l in content.lessons)
            if (l.stage == stage && l.task != 'Task 1') l,
        ],
      );
      final exercises = interleave(
        [
          for (final x in content.exercises)
            if (x.stage == stage && x.task == 'Task 1') x,
        ],
        [
          for (final x in content.exercises)
            if (x.stage == stage && x.task != 'Task 1') x,
        ],
      );
      final words = wordsOfStage(stage);
      final perDay = (words.length / studyDaysPerStage).ceil().clamp(0, wordsPerDay);

      final passageAt = spread(passages, studyDaysPerStage);
      final lessonAt = spread(lessons, studyDaysPerStage);
      final exerciseAt = spreadMany(exercises, studyDaysPerStage);
      final drillAt = spreadMany([
        for (final x in content.readingSkills) if (x.stage == stage) x,
      ], studyDaysPerStage);

      var k = 0; // study-day index within the stage
      final firstDay = (stage - 1) * 2 * daysPerBlock + 1;
      for (var n = firstDay; n < firstDay + 2 * daysPerBlock; n++) {
        final inBlock = (n - 1) % daysPerBlock + 1;
        final block = (n - 1) ~/ daysPerBlock;
        final gate = 6.5 + block * 0.5;
        if (inBlock == 7) {
          days.add(CourseDay(
            number: n,
            kind: DayKind.checkpoint,
            title: 'Checkpoint test',
            focus: 'A full Reading test under exam conditions: 3 passages, '
                '40 questions, 60 minutes. It is the first of the two tests '
                'you need for the Band ${gate.toStringAsFixed(1)} gate.',
            newWords: const [],
            steps: const [
              CourseStep(
                kind: StepKind.test,
                title: 'Full Reading test',
                subtitle: '3 passages · 40 questions · 60 minutes',
                minutes: 60,
              ),
              CourseStep(
                kind: StepKind.review,
                title: 'Review your words',
                subtitle: 'Every course word that is due today',
                minutes: 10,
              ),
            ],
          ));
          continue;
        }
        if (inBlock == 14) {
          days.add(CourseDay(
            number: n,
            kind: DayKind.gate,
            title: 'Band ${gate.toStringAsFixed(1)} gate',
            focus: 'A second full Reading test. Pass two tests in a row and '
                'meet the word and Writing targets to move up to Band '
                '${gate.toStringAsFixed(1)}.',
            newWords: const [],
            steps: const [
              CourseStep(
                kind: StepKind.test,
                title: 'Gate Reading test',
                subtitle: '3 passages · 40 questions · 60 minutes',
                minutes: 60,
              ),
              CourseStep(
                kind: StepKind.mistakes,
                title: 'Clear your mistake notebook',
                subtitle: 'Writing items you got wrong before',
                minutes: 8,
              ),
            ],
          ));
          continue;
        }

        final newWords = words.skip(k * perDay).take(perDay).toList();
        for (final w in newWords) {
          courseWords.add(w);
          introducedOn[w.key] = n;
        }
        final lesson = lessonAt[k];
        final dayExercises = [
          ...?exerciseAt[k],
          ...?drillAt[k],
        ];
        final exercise = exerciseAt[k]?.first;
        final passage = passageAt[k];
        final steps = <CourseStep>[
          if (newWords.isNotEmpty)
            CourseStep(
              kind: StepKind.words,
              title: 'Words: ${newWords.length} new + reviews',
              subtitle: _topicsOf(newWords, content),
              minutes: (newWords.length * 0.35).ceil() + 4,
              words: newWords,
            ),
          if (lesson != null)
            CourseStep(
              kind: StepKind.lesson,
              title: lesson.title,
              subtitle: '${lesson.task} lesson',
              minutes: 8,
              id: lesson.id,
            ),
          for (final x in dayExercises)
            CourseStep(
              kind: StepKind.exercise,
              title: x.title,
              subtitle: '${x.task == 'Reading' ? 'Reading skills' : x.task} · '
                  '${x.items.length} questions · instant feedback',
              minutes: (x.items.length * 0.6).ceil(),
              id: x.id,
            ),
          if (passage != null)
            CourseStep(
              kind: StepKind.passage,
              title: passage.title,
              subtitle: '${passage.questions.length} questions · '
                  '${passage.groupLabels.join(', ')}',
              minutes: 20,
              id: passage.id,
            ),
        ];
        days.add(CourseDay(
          number: n,
          kind: DayKind.study,
          title: lesson?.title ?? exercise?.title ?? passage?.title ??
              'Vocabulary day',
          focus: lesson?.summary ??
              exercise?.instructions ??
              (passage != null
                  ? 'Reading skill: ${passage.skill}.'
                  : 'Learn and review course words.'),
          steps: steps,
          newWords: newWords,
        ));
        k++;
      }
    }

    final gates = <Gate>[];
    for (var i = 0; i < blocks; i++) {
      final gateDay = (i + 1) * daysPerBlock;
      final introduced =
          courseWords.where((w) => introducedOn[w.key]! <= gateDay).length;
      gates.add(Gate(
        index: i,
        readingMin: readingTargets[i],
        wordsMin: (introduced * wordShares[i] / 10).round() * 10,
        exerciseMin: exerciseTargets[i],
      ));
    }
    return Course._(days, gates, courseWords, introducedOn);
  }

  static String _topicsOf(List<Word> words, ContentRepository content) {
    final ids = <String>[];
    for (final w in words) {
      if (!ids.contains(w.topicId)) ids.add(w.topicId);
    }
    final names = [
      for (final id in ids.take(3))
        content.topics.firstWhere((t) => t.id == id).title,
    ];
    return names.join(' · ');
  }

  // ---- Progress ----------------------------------------------------------------

  static String flagKey(int day, StepKind kind) => 'd$day-${kind.name}';

  bool stepDone(CourseDay day, CourseStep step, ProgressStore p) =>
      switch (step.kind) {
        StepKind.words => step.words.every((w) => !p.isNew(w)),
        StepKind.lesson => p.lessonDone(step.id!),
        StepKind.exercise => p.exerciseBest(step.id!) != null,
        StepKind.passage => p.bestScore(step.id!) != null,
        StepKind.test =>
          p.testAttemptsInBlock(day.block).length >=
              (day.kind == DayKind.gate ? 2 : 1),
        StepKind.review ||
        StepKind.mistakes =>
          p.hasCourseFlag(flagKey(day.number, step.kind)),
      };

  int stepsDone(CourseDay day, ProgressStore p) =>
      day.steps.where((s) => stepDone(day, s, p)).length;

  bool dayDone(CourseDay day, ProgressStore p) =>
      day.steps.every((s) => stepDone(day, s, p));

  bool dayUnlocked(CourseDay day, ProgressStore p) {
    if (day.number == 1) return true;
    final prev = days[day.number - 2];
    if (!dayDone(prev, p)) return false;
    if (prev.kind == DayKind.gate && !p.gatePassed(prev.block)) return false;
    return dayUnlocked(prev, p);
  }

  /// The first day that is not finished yet (or the last day).
  CourseDay currentDay(ProgressStore p) {
    for (final d in days) {
      if (!dayDone(d, p)) return d;
      if (d.kind == DayKind.gate && !p.gatePassed(d.block)) return d;
    }
    return days.last;
  }

  int daysCompleted(ProgressStore p) {
    var n = 0;
    for (final d in days) {
      if (!dayDone(d, p)) break;
      if (d.kind == DayKind.gate && !p.gatePassed(d.block)) break;
      n++;
    }
    return n;
  }

  /// Highest band whose gate is passed.
  double currentBand(ProgressStore p) {
    var band = startBand;
    for (final g in gates) {
      if (!p.gatePassed(g.index)) break;
      band = g.band;
    }
    return band;
  }

  GateStatus gateStatus(Gate g, ProgressStore p) {
    final attempts = p.testAttemptsInBlock(g.index);
    final lastTwo = attempts.length >= 2
        ? attempts.sublist(attempts.length - 2)
        : attempts;
    final scores = [for (final a in lastTwo) a.outOf40];
    final readingMet = scores.length == 2 && scores.every((s) => s >= g.readingMin);

    final words = wordsIntroducedBy(g.day);
    final mastered = p.masteredCount(words);

    var got = 0;
    var total = 0;
    for (final id in exercisesOfBlock(g.index)) {
      final best = p.exerciseBest(id);
      final size = p.exerciseTotal(id);
      got += best ?? 0;
      total += size ?? 0;
      if (size == null) total += 10; // not done yet counts as 0 / 10
    }
    final accuracy = total == 0 ? 1.0 : got / total;

    final conditions = [
      GateCondition(
        title: 'Two Reading tests in a row: ${g.readingMin}+ / 40',
        detail: scores.isEmpty
            ? 'No full test taken in this block yet'
            : 'Last tests: ${scores.map((s) => '$s/40').join(', ')}',
        value: scores.where((s) => s >= g.readingMin).length.toDouble(),
        target: 2,
        met: readingMet,
      ),
      GateCondition(
        title: 'Words mastered: ${g.wordsMin}',
        detail: '$mastered of ${words.length} course words so far '
            '(remembered on 3+ separate reviews)',
        value: mastered.toDouble(),
        target: g.wordsMin.toDouble(),
        met: mastered >= g.wordsMin,
      ),
      GateCondition(
        title: 'Writing exercises: ${(g.exerciseMin * 100).round()}% correct',
        detail: 'Best scores across this block\'s exercise sets: '
            '${(accuracy * 100).round()}%',
        value: accuracy,
        target: g.exerciseMin,
        met: accuracy >= g.exerciseMin,
      ),
    ];
    return GateStatus(
      gate: g,
      conditions: conditions,
      passed: p.gatePassed(g.index),
      testsTaken: attempts.length,
    );
  }

  /// Marks every gate whose conditions are now met as passed. Returns the
  /// gates that were newly passed.
  Future<List<Gate>> refreshGates(ProgressStore p) async {
    final newly = <Gate>[];
    for (final g in gates) {
      if (p.gatePassed(g.index)) continue;
      final gateDay = days[g.day - 1];
      final prevDays = days.take(g.day - 1);
      if (!prevDays.every((d) => dayDone(d, p))) break;
      if (!dayDone(gateDay, p)) break;
      if (!gateStatus(g, p).allMet) break;
      await p.passGate(g.index);
      newly.add(g);
    }
    return newly;
  }

  /// The full test to use next in [block]: the block's own two tests first,
  /// then tests the learner has never taken, then the least recent one.
  ReadingTest? nextTest(ContentRepository content, int block, ProgressStore p) {
    final tests = content.tests;
    if (tests.isEmpty) return null;
    final taken = p.testAttempts.map((a) => a.testId).toSet();
    final own = [
      for (final i in [block * 2, block * 2 + 1])
        if (i < tests.length) tests[i],
    ];
    for (final t in own) {
      if (!taken.contains(t.id)) return t;
    }
    final reserved = {
      for (var b = block + 1; b < blocks; b++)
        for (final i in [b * 2, b * 2 + 1])
          if (i < tests.length) tests[i].id,
    };
    for (final t in tests) {
      if (!taken.contains(t.id) && !reserved.contains(t.id)) return t;
    }
    // Every test has been seen: use the one taken longest ago.
    final lastTaken = <String, int>{};
    for (var i = 0; i < p.testAttempts.length; i++) {
      lastTaken[p.testAttempts[i].testId] = i;
    }
    final pool = [
      for (final t in tests)
        if (!reserved.contains(t.id)) t,
    ]..sort((a, b) => (lastTaken[a.id] ?? -1).compareTo(lastTaken[b.id] ?? -1));
    return pool.isEmpty ? tests.first : pool.first;
  }
}
