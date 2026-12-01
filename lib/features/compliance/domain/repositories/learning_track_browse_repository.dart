import '../entities/learning_module_detail_track.dart';
import '../entities/learning_track_browse.dart';
import '../entities/learning_track_draft.dart';

abstract interface class LearningTrackBrowseRepository {
  Future<LearningTrackTeamStatus> teamStatus();
  Future<List<String>> memberRoles(String profileId);
  Future<List<LearningTrackOption>> catalogSeats();
  Future<LearningTrackPage<LearningTrackCatalogItem>> catalog({
    required int page,
    required String search,
    required LearningTrackCatalogFilter filter,
  });
  Future<LearningTrackPage<LearningTrackModuleDetail>> memberAssignments(
    String profileId, {
    required int page,
  });
  Future<LearningTrackResult> result(String assignmentId);
  Future<List<LearningTrackMember>> recipients(String seatId);
  Future<bool> assignmentExists(String trackId, String profileId);
  Future<void> assign(String trackId, String profileId);
  Future<void> extendDeadline(String assignmentId, String date);
  Future<void> cancelAssignment(String assignmentId);
}
