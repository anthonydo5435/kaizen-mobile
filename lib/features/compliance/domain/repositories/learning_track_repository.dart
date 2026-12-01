import '../entities/learning_track_draft.dart';

abstract interface class LearningTrackRepository {
  Future<List<LearningTrackOption>> getSeats({required bool subordinateOnly});

  Future<Map<String, List<LearningTrackOption>>> getSchedules(String seatId);

  Future<LearningTrackDraft> getTrack(String id);

  Future<String> createTrack(LearningTrackDraft draft);

  Future<void> updateTrack(LearningTrackDraft draft);

  Future<void> deleteTrack(String id);

  Future<List<LearningTrackLesson>> getLessons({
    required bool general,
    String? seatId,
    String? categoryId,
    String? descriptionId,
  });
}
