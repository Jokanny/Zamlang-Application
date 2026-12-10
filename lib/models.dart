/// Plain data classes for the backend's JSON responses.
library;

typedef Json = Map<String, dynamic>;

class User {
  const User({required this.id, required this.username, required this.displayName});

  factory User.fromJson(Json j) =>
      User(id: j['id'] as int, username: j['username'] as String, displayName: j['display_name'] as String);

  final int id;
  final String username;
  final String displayName;
}

class Session {
  const Session({required this.token, required this.user});

  factory Session.fromJson(Json j) =>
      Session(token: j['token'] as String, user: User.fromJson(j['user'] as Json));

  final String token;
  final User user;
}

class Me {
  const Me({required this.user, required this.xp, required this.streak});

  factory Me.fromJson(Json j) =>
      Me(user: User.fromJson(j['user'] as Json), xp: j['xp'] as int, streak: j['streak'] as int);

  final User user;
  final int xp;
  final int streak;
}

class CourseSummary {
  const CourseSummary({
    required this.language,
    required this.name,
    required this.nativeName,
    required this.draft,
    required this.lessonCount,
    required this.completedCount,
    this.comingSoon = false,
  });

  factory CourseSummary.fromJson(Json j) => CourseSummary(
        language: j['language'] as String,
        name: j['name'] as String,
        nativeName: j['native_name'] as String,
        draft: j['draft'] as bool,
        lessonCount: j['lesson_count'] as int,
        completedCount: j['completed_count'] as int,
        comingSoon: j['coming_soon'] as bool? ?? false,
      );

  final String language;
  final String name;
  final String nativeName;
  final bool draft;
  final int lessonCount;
  final int completedCount;

  /// Planned language with no lessons yet: listed, but can't be opened.
  final bool comingSoon;
}

class LessonNode {
  const LessonNode({required this.id, required this.title, required this.done, required this.unlocked});

  factory LessonNode.fromJson(Json j) => LessonNode(
        id: j['id'] as String,
        title: j['title'] as String,
        done: j['done'] as bool,
        unlocked: j['unlocked'] as bool,
      );

  final String id;
  final String title;
  final bool done;
  final bool unlocked;
}

class Unit {
  const Unit({required this.title, required this.lessons});

  factory Unit.fromJson(Json j) => Unit(
        title: j['title'] as String,
        lessons: [for (final l in j['lessons'] as List) LessonNode.fromJson(l as Json)],
      );

  final String title;
  final List<LessonNode> lessons;
}

class CourseDetail {
  const CourseDetail({required this.language, required this.name, required this.nativeName, required this.draft, required this.units});

  factory CourseDetail.fromJson(Json j) => CourseDetail(
        language: j['language'] as String,
        name: j['name'] as String,
        nativeName: j['native_name'] as String,
        draft: j['draft'] as bool,
        units: [for (final u in j['units'] as List) Unit.fromJson(u as Json)],
      );

  final String language;
  final String name;
  final String nativeName;
  final bool draft;
  final List<Unit> units;
}

class Word {
  const Word({required this.word, required this.meaning, this.audio});

  factory Word.fromJson(Json j) =>
      Word(word: j['word'] as String, meaning: j['meaning'] as String, audio: j['audio'] as String?);

  final String word;
  final String meaning;

  /// Pronunciation clip URL, or null when the word has no clip yet.
  final String? audio;
}

Map<String, String> _audioMap(Object? raw) =>
    {for (final e in ((raw as Map?) ?? const {}).entries) e.key as String: e.value as String};

enum ExerciseType { multipleChoice, translate, wordBank }

class Exercise {
  const Exercise({
    required this.index,
    required this.type,
    required this.prompt,
    required this.instruction,
    this.options = const [],
    this.tiles = const [],
    this.promptAudio,
    this.optionAudio = const {},
    this.tileAudio = const {},
  });

  factory Exercise.fromJson(Json j) => Exercise(
        index: j['index'] as int,
        type: switch (j['type']) {
          'multiple_choice' => ExerciseType.multipleChoice,
          'word_bank' => ExerciseType.wordBank,
          _ => ExerciseType.translate,
        },
        prompt: j['prompt'] as String,
        instruction: j['instruction'] as String,
        options: [for (final o in (j['options'] as List?) ?? const []) o as String],
        tiles: [for (final t in (j['tiles'] as List?) ?? const []) t as String],
        promptAudio: j['prompt_audio'] as String?,
        optionAudio: _audioMap(j['option_audio']),
        tileAudio: _audioMap(j['tile_audio']),
      );

  final int index;
  final ExerciseType type;
  final String prompt;
  final String instruction;
  final List<String> options;
  final List<String> tiles;

  /// Clip for the prompt when it is in the course language.
  final String? promptAudio;

  /// Clips for course-language options and tiles, keyed by their text.
  final Map<String, String> optionAudio;
  final Map<String, String> tileAudio;
}

class LessonStart {
  const LessonStart({required this.attemptId, required this.title, required this.words, required this.exercises});

  factory LessonStart.fromJson(Json j) {
    final lesson = j['lesson'] as Json;
    return LessonStart(
      attemptId: j['attempt_id'] as int,
      title: lesson['title'] as String,
      words: [for (final w in lesson['words'] as List) Word.fromJson(w as Json)],
      exercises: [for (final e in j['exercises'] as List) Exercise.fromJson(e as Json)],
    );
  }

  final int attemptId;
  final String title;
  final List<Word> words;
  final List<Exercise> exercises;
}

class AnswerResult {
  const AnswerResult({required this.correct, required this.typo, required this.expected, this.expectedAudio});

  factory AnswerResult.fromJson(Json j) => AnswerResult(
        correct: j['correct'] as bool,
        typo: j['typo'] as bool,
        expected: j['expected'] as String,
        expectedAudio: j['expected_audio'] as String?,
      );

  final bool correct;
  final bool typo;
  final String expected;

  /// Clip for the expected answer when it is in the course language.
  final String? expectedAudio;
}

class LessonResult {
  const LessonResult({required this.xp, required this.accuracy, required this.totalXp, required this.streak});

  factory LessonResult.fromJson(Json j) => LessonResult(
        xp: j['xp'] as int,
        accuracy: (j['accuracy'] as num).toDouble(),
        totalXp: j['total_xp'] as int,
        streak: j['streak'] as int,
      );

  final int xp;
  final double accuracy;
  final int totalXp;
  final int streak;
}
