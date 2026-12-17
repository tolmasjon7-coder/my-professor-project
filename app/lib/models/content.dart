/// Data models for the learning content in `assets/content/` (see
/// CONTENT_SCHEMA.md).
library;

/// Difficulty levels of the content. The course runs through all three in
/// one continuous path from Band 6 to Band 9.
enum Stage {
  s1(1, '6–7', 'Band 6–7 level'),
  s2(2, '7–8', 'Band 7–8 level'),
  s3(3, '8–9', 'Band 8–9 level');

  const Stage(this.number, this.short, this.long);

  final int number;
  final String short;
  final String long;

  static Stage fromNumber(int n) =>
      Stage.values.firstWhere((s) => s.number == n, orElse: () => Stage.s1);
}

List<String> _strings(Object? v) => v == null ? [] : List<String>.from(v as List);

// ---------------------------------------------------------------------------
// Vocabulary
// ---------------------------------------------------------------------------

enum TopicCategory {
  task2('Essay topics', 'Task 2 mavzulari'),
  task1('Task 1 language', 'Grafik va jarayonlar tili'),
  academic('Academic language', 'Akademik ifodalar'),
  reading('Reading topics', 'Reading mavzulari');

  const TopicCategory(this.title, this.titleUz);

  final String title;
  final String titleUz;
}

class Word {
  Word({
    required this.word,
    required this.pos,
    required this.stage,
    required this.definition,
    required this.uz,
    required this.collocations,
    required this.example,
    required this.synonyms,
    required this.topicId,
  });

  factory Word.fromJson(Map<String, dynamic> j, String topicId) => Word(
        word: j['word'] as String,
        pos: j['pos'] as String,
        stage: j['stage'] as int,
        definition: j['definition'] as String,
        uz: j['uz'] as String,
        collocations: _strings(j['collocations']),
        example: j['example'] as String,
        synonyms: _strings(j['synonyms']),
        topicId: topicId,
      );

  final String word;
  final String pos;
  final int stage;
  final String definition;
  final String uz;
  final List<String> collocations;
  final String example;
  final List<String> synonyms;
  final String topicId;

  /// Stable key used to store spaced-repetition progress.
  String get key => '$topicId/$word';
}

class Topic {
  Topic({
    required this.id,
    required this.title,
    required this.titleUz,
    required this.category,
    required this.words,
  });

  factory Topic.fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    return Topic(
      id: id,
      title: j['title'] as String,
      titleUz: j['titleUz'] as String,
      category: TopicCategory.values.byName((j['category'] as String?) ?? 'task2'),
      words: (j['words'] as List)
          .map((w) => Word.fromJson(w as Map<String, dynamic>, id))
          .toList(),
    );
  }

  final String id;
  final String title;
  final String titleUz;
  final TopicCategory category;
  final List<Word> words;

  List<Word> wordsFor(Stage stage) =>
      words.where((w) => w.stage == stage.number).toList();

  /// Adds words from another file's topic with the same id.
  void absorb(Topic other) {
    final known = {for (final w in words) w.word.toLowerCase()};
    words.addAll(other.words.where((w) => known.add(w.word.toLowerCase())));
  }
}

// ---------------------------------------------------------------------------
// Reading
// ---------------------------------------------------------------------------

enum GroupType { tfng, ynng, mcq, match, gap }

class ReadingQuestion {
  ReadingQuestion({
    required this.prompt,
    required this.options,
    required this.answer,
    required this.accept,
    required this.evidence,
    required this.explanation,
  });

  factory ReadingQuestion.fromJson(
      Map<String, dynamic> j, GroupType type, List<String> groupOptions) {
    final List<String> options = switch (type) {
      GroupType.tfng => const ['True', 'False', 'Not Given'],
      GroupType.ynng => const ['Yes', 'No', 'Not Given'],
      GroupType.mcq => _strings(j['options']),
      GroupType.match => groupOptions,
      GroupType.gap => const [],
    };
    return ReadingQuestion(
      prompt: j['prompt'] as String,
      options: options,
      answer: j['answer'] as String,
      accept: j['accept'] == null ? [j['answer'] as String] : _strings(j['accept']),
      evidence: (j['evidence'] as String?) ?? '',
      explanation: j['explanation'] as String,
    );
  }

  final String prompt;
  final List<String> options;
  final String answer;
  final List<String> accept;
  final String evidence;
  final String explanation;

  static String _norm(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[.,;:!?]$'), '');

  bool isCorrect(String? given) {
    if (given == null || given.trim().isEmpty) return false;
    final g = _norm(given);
    return _norm(answer) == g || accept.any((a) => _norm(a) == g);
  }
}

class QuestionGroup {
  QuestionGroup({
    required this.type,
    required this.instructions,
    required this.options,
    required this.questions,
  });

  factory QuestionGroup.fromJson(Map<String, dynamic> j) {
    final type = GroupType.values.byName(j['type'] as String);
    final options = _strings(j['options']);
    return QuestionGroup(
      type: type,
      instructions: j['instructions'] as String,
      options: options,
      questions: (j['questions'] as List)
          .map((q) =>
              ReadingQuestion.fromJson(q as Map<String, dynamic>, type, options))
          .toList(),
    );
  }

  final GroupType type;
  final String instructions;
  final List<String> options;
  final List<ReadingQuestion> questions;

  /// True when the shared options are a list to read (headings, endings,
  /// word boxes) rather than single letters.
  bool get showsOptionList =>
      type == GroupType.match && options.any((o) => o.length > 1);

  String get label => switch (type) {
        GroupType.tfng => 'True / False / Not Given',
        GroupType.ynng => 'Yes / No / Not Given',
        GroupType.mcq => 'Multiple choice',
        GroupType.match => 'Matching',
        GroupType.gap => 'Completion',
      };
}

class Passage {
  Passage({
    required this.id,
    required this.stage,
    required this.title,
    required this.topic,
    required this.skill,
    required this.paragraphs,
    required this.groups,
  });

  factory Passage.fromJson(Map<String, dynamic> j) => Passage(
        id: j['id'] as String,
        stage: j['stage'] as int,
        title: j['title'] as String,
        topic: j['topic'] as String,
        skill: j['skill'] as String,
        paragraphs: _strings(j['paragraphs']),
        groups: (j['groups'] as List)
            .map((g) => QuestionGroup.fromJson(g as Map<String, dynamic>))
            .toList(),
      );

  final String id;
  final int stage;
  final String title;
  final String topic;
  final String skill;
  final List<String> paragraphs;
  final List<QuestionGroup> groups;

  List<ReadingQuestion> get questions =>
      [for (final g in groups) ...g.questions];

  int get wordCount =>
      paragraphs.fold(0, (n, p) => n + p.split(RegExp(r'\s+')).length);

  Set<String> get groupLabels => {for (final g in groups) g.label};
}

/// A full Academic Reading test: three passages, 40 questions, 60 minutes.
class ReadingTest {
  ReadingTest({required this.id, required this.title, required this.passages});

  factory ReadingTest.fromJson(Map<String, dynamic> j) => ReadingTest(
        id: j['id'] as String,
        title: j['title'] as String,
        passages: (j['passages'] as List)
            .map((p) => Passage.fromJson(p as Map<String, dynamic>))
            .toList(),
      );

  static const timeLimit = Duration(minutes: 60);

  final String id;
  final String title;
  final List<Passage> passages;

  int get questionCount =>
      passages.fold(0, (n, p) => n + p.questions.length);
}

/// IELTS Academic Reading raw score (out of 40) to band.
double academicReadingBand(int correctOutOf40) {
  const table = [
    (39, 9.0), (37, 8.5), (35, 8.0), (33, 7.5), (30, 7.0), (27, 6.5),
    (23, 6.0), (19, 5.5), (15, 5.0), (13, 4.5), (10, 4.0),
  ];
  for (final (min, band) in table) {
    if (correctOutOf40 >= min) return band;
  }
  return 3.5;
}

// ---------------------------------------------------------------------------
// Writing (learning)
// ---------------------------------------------------------------------------

class LessonExample {
  LessonExample({this.label, required this.text, this.note});

  factory LessonExample.fromJson(Map<String, dynamic> j) => LessonExample(
        label: j['label'] as String?,
        text: j['text'] as String,
        note: j['note'] as String?,
      );

  final String? label;
  final String text;
  final String? note;
}

class LessonSection {
  LessonSection({
    required this.heading,
    this.text,
    this.uz,
    required this.bullets,
    required this.examples,
  });

  factory LessonSection.fromJson(Map<String, dynamic> j) => LessonSection(
        heading: j['heading'] as String,
        text: j['text'] as String?,
        uz: j['uz'] as String?,
        bullets: _strings(j['bullets']),
        examples: ((j['examples'] as List?) ?? const [])
            .map((e) => LessonExample.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  final String heading;
  final String? text;
  final String? uz;
  final List<String> bullets;
  final List<LessonExample> examples;
}

class Lesson {
  Lesson({
    required this.id,
    required this.stage,
    required this.task,
    required this.title,
    required this.titleUz,
    required this.summary,
    required this.sections,
  });

  factory Lesson.fromJson(Map<String, dynamic> j) => Lesson(
        id: j['id'] as String,
        stage: j['stage'] as int,
        task: j['task'] as String,
        title: j['title'] as String,
        titleUz: j['titleUz'] as String,
        summary: j['summary'] as String,
        sections: (j['sections'] as List)
            .map((s) => LessonSection.fromJson(s as Map<String, dynamic>))
            .toList(),
      );

  final String id;
  final int stage;
  final String task;
  final String title;
  final String titleUz;
  final String summary;
  final List<LessonSection> sections;
}

class ExerciseItem {
  ExerciseItem({
    required this.prompt,
    required this.options,
    required this.answer,
    required this.accept,
    required this.explanation,
  });

  factory ExerciseItem.fromJson(Map<String, dynamic> j) => ExerciseItem(
        prompt: j['prompt'] as String,
        options: _strings(j['options']),
        answer: j['answer'] as String,
        accept: j['accept'] == null ? [j['answer'] as String] : _strings(j['accept']),
        explanation: j['explanation'] as String,
      );

  final String prompt;
  final List<String> options;
  final String answer;
  final List<String> accept;
  final String explanation;

  bool get isChoice => options.isNotEmpty;

  bool isCorrect(String? given) {
    if (given == null) return false;
    String n(String s) => s.trim().toLowerCase().replaceAll('’', "'")
        .replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'[.!]$'), '');
    final g = n(given);
    if (isChoice) return g == n(answer);
    return n(answer) == g || accept.any((a) => n(a) == g);
  }
}

class Exercise {
  Exercise({
    required this.id,
    required this.stage,
    required this.task,
    required this.title,
    required this.instructions,
    required this.items,
  });

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
        id: j['id'] as String,
        stage: j['stage'] as int,
        task: j['task'] as String,
        title: j['title'] as String,
        instructions: j['instructions'] as String,
        items: (j['items'] as List)
            .map((i) => ExerciseItem.fromJson(i as Map<String, dynamic>))
            .toList(),
      );

  final String id;
  final int stage;
  final String task;
  final String title;
  final String instructions;
  final List<ExerciseItem> items;
}
