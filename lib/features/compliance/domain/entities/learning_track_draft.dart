class LearningTrackOption {
  const LearningTrackOption(this.id, this.title);

  final String id;
  final String title;
}

class LearningTrackLesson {
  const LearningTrackLesson({
    required this.id,
    required this.title,
    required this.moduleData,
    this.seatId,
    this.categoryId,
    this.descriptionId,
    this.thumbnail,
    this.duration = 0,
    this.questionCount = 0,
    this.milestone,
    this.learningTrackCount = 0,
    this.isGeneral = false,
  });

  final String id;
  final String title;
  final String? seatId;
  final String? categoryId;
  final String? descriptionId;
  final String? thumbnail;
  final int duration;
  final int questionCount;
  final int? milestone;
  final int learningTrackCount;
  final bool isGeneral;

  /// The API expects the lesson object returned by the LMS Drive in track items.
  final Map<String, Object?> moduleData;

  bool get hasQuizQuestions => questionCount > 0;
}

sealed class LearningTrackEntry {
  const LearningTrackEntry({this.id});

  final String? id;
  String get title;
}

class LearningTrackLessonEntry extends LearningTrackEntry {
  const LearningTrackLessonEntry(this.lesson, {super.id});

  final LearningTrackLesson lesson;

  @override
  String get title => lesson.title;
}

class LearningTrackBreak extends LearningTrackEntry {
  const LearningTrackBreak(this.title, this.subtitle, {super.id});

  @override
  final String title;
  final String subtitle;
}

class LearningTrackDraft {
  const LearningTrackDraft({
    required this.name,
    required this.seatId,
    required this.trigger,
    required this.days,
    required this.passingPercentage,
    required this.entries,
    this.id,
    this.fromSandbox = false,
  });

  final String? id;
  final String name;
  final String seatId;
  final String trigger;
  final int days;
  final int passingPercentage;
  final List<LearningTrackEntry> entries;
  final bool fromSandbox;
}
