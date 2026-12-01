import 'learning_module_detail_track.dart';

typedef LearningTrackMember = ({
  String id,
  String name,
  String? imageUrl,
  String status,
  int nonCompliantCount,
});

typedef LearningTrackTeamStatus = ({
  int total,
  int compliant,
  int nonCompliant,
  int pending,
  List<LearningTrackMember> members,
});

typedef LearningTrackCatalogItem = ({
  String id,
  String name,
  String seatId,
  String seatTitle,
  String departmentId,
  String schedule,
  int daysToComplete,
  int duration,
  bool fromSandbox,
});

typedef LearningTrackPage<T> = ({List<T> items, int? nextPage});

typedef LearningTrackResult = ({
  String name,
  int completionPercentage,
  List<LearningTrackModuleDetail> modules,
});

typedef LearningTrackCatalogFilter = ({String? seatId, String? schedule});
