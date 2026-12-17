/// Data models for the learning content stored in `assets/content/*.json`.
library;

/// The three learning stages of the programme.
enum Stage {
  s1(1, '6 → 7', 'Band 6.0 to 7.0'),
  s2(2, '7 → 8', 'Band 7.0 to 8.0'),
  s3(3, '8 → 9', 'Band 8.0 to 9.0');

  const Stage(this.number, this.short, this.long);

  final int number;
  final String short;
  final String long;

  static Stage fromNumber(int n) =>
      Stage.values.firstWhere((s) => s.number == n, orElse: () => Stage.s1);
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
        collocations: List<String>.from(j['collocations'] as List),
        example: j['example'] as String,
        synonyms: List<String>.from(j['synonyms'] as List),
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
    required this.words,
  });

  factory Topic.fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    return Topic(
      id: id,
      title: j['title'] as String,
      titleUz: j['titleUz'] as String,
      words: (j['words'] as List)
          .map((w) => Word.fromJson(w as Map<String, dynamic>, id))
          .toList(),
    );
  }

  final String id;
  final String title;
  final String titleUz;
  final List<Word> words;

  List<Word> wordsFor(Stage stage) =>
      words.where((w) => w.stage == stage.number).toList();
}

enum QuestionType { tfng, mcq, gap }

class ReadingQuestion {
  ReadingQuestion({
    required this.type,
    required this.prompt,
    required this.options,
    required this.answer,
    required this.accept,
    required this.evidence,
    required this.explanation,
  });

  factory ReadingQuestion.fromJson(Map<String, dynamic> j) {
    final type = QuestionType.values.byName(j['type'] as String);
    return ReadingQuestion(
      type: type,
      prompt: j['prompt'] as String,
      options: type == QuestionType.tfng
          ? const ['True', 'False', 'Not Given']
          : List<String>.from((j['options'] as List?) ?? const []),
      answer: j['answer'] as String,
      accept: List<String>.from(
          (j['accept'] as List?) ?? [j['answer'] as String]),
      evidence: (j['evidence'] as String?) ?? '',
      explanation: j['explanation'] as String,
    );
  }

  final QuestionType type;
  final String prompt;
  final List<String> options;
  final String answer;
  final List<String> accept;
  final String evidence;
  final String explanation;

  bool isCorrect(String? given) {
    if (given == null) return false;
    final g = given.trim().toLowerCase();
    return accept.any((a) => a.trim().toLowerCase() == g);
  }
}

class Passage {
  Passage({
    required this.id,
    required this.stage,
    required this.title,
    required this.skill,
    required this.paragraphs,
    required this.questions,
  });

  factory Passage.fromJson(Map<String, dynamic> j) => Passage(
        id: j['id'] as String,
        stage: j['stage'] as int,
        title: j['title'] as String,
        skill: j['skill'] as String,
        paragraphs: List<String>.from(j['paragraphs'] as List),
        questions: (j['questions'] as List)
            .map((q) => ReadingQuestion.fromJson(q as Map<String, dynamic>))
            .toList(),
      );

  final String id;
  final int stage;
  final String title;
  final String skill;
  final List<String> paragraphs;
  final List<ReadingQuestion> questions;
}

class Criterion {
  Criterion({
    required this.id,
    required this.name,
    required this.uz,
    required this.checks,
  });

  factory Criterion.fromJson(Map<String, dynamic> j) => Criterion(
        id: j['id'] as String,
        name: j['name'] as String,
        uz: j['uz'] as String,
        checks: (j['checks'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(int.parse(k), List<String>.from(v as List)),
        ),
      );

  final String id;
  final String name;
  final String uz;
  final Map<int, List<String>> checks;
}

class WritingPrompt {
  WritingPrompt({
    required this.id,
    required this.stage,
    required this.type,
    required this.topic,
    required this.prompt,
    required this.plan,
    required this.usefulWords,
  });

  factory WritingPrompt.fromJson(Map<String, dynamic> j) => WritingPrompt(
        id: j['id'] as String,
        stage: j['stage'] as int,
        type: j['type'] as String,
        topic: j['topic'] as String,
        prompt: j['prompt'] as String,
        plan: List<String>.from(j['plan'] as List),
        usefulWords: List<String>.from(j['usefulWords'] as List),
      );

  final String id;
  final int stage;
  final String type;
  final String topic;
  final String prompt;
  final List<String> plan;
  final List<String> usefulWords;
}

class WritingContent {
  WritingContent({
    required this.criteria,
    required this.stageTips,
    required this.prompts,
  });

  factory WritingContent.fromJson(Map<String, dynamic> j) => WritingContent(
        criteria: (j['criteria'] as List)
            .map((c) => Criterion.fromJson(c as Map<String, dynamic>))
            .toList(),
        stageTips: (j['stageTips'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(int.parse(k), List<String>.from(v as List)),
        ),
        prompts: (j['prompts'] as List)
            .map((p) => WritingPrompt.fromJson(p as Map<String, dynamic>))
            .toList(),
      );

  final List<Criterion> criteria;
  final Map<int, List<String>> stageTips;
  final List<WritingPrompt> prompts;
}
