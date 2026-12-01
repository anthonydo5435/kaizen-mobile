import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/network/api_processor.dart';
import '../../domain/entities/learning_module_detail_track.dart';
import '../../domain/entities/learning_track_browse.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../../domain/repositories/learning_track_browse_repository.dart';
import 'document_center_repository_impl.dart';
import 'learning_track_repository_impl.dart';

class LearningTrackBrowseRepositoryImpl
    implements LearningTrackBrowseRepository {
  const LearningTrackBrowseRepositoryImpl({
    required bool Function() isCurrent,
    ApiCallExecutor api = const ApiCallExecutor(),
  }) : _isCurrent = isCurrent,
       _api = api;

  static const _tracks = 'learning_compliance/learning_tracks/';
  final bool Function() _isCurrent;
  final ApiCallExecutor _api;

  @override
  Future<LearningTrackTeamStatus> teamStatus() =>
      _request('${_tracks}learning_compliance_status/', (data) {
        final json = _map(data);
        final counts = _map(json['counts']);
        return (
          total: _int(json['total_profiles']),
          compliant: _int(counts['total_compliants']),
          nonCompliant: _int(counts['total_non_compliants']),
          pending: _int(counts['total_pending']),
          members: _members(json['profiles']),
        );
      });

  @override
  Future<List<String>> memberRoles(String profileId) async {
    final profile = await DocumentCenterRepositoryImpl(
      isCurrent: _isCurrent,
      api: _api,
    ).memberProfile(Uri.encodeComponent(profileId));
    return profile.roles;
  }

  @override
  Future<List<LearningTrackOption>> catalogSeats() async {
    if (!_isCurrent()) throw const ApiError.invalidResponse();
    final seats = await LearningTrackRepositoryImpl(
      _api,
    ).getSeats(subordinateOnly: false);
    if (!_isCurrent()) throw const ApiError.invalidResponse();
    return seats;
  }

  @override
  Future<LearningTrackPage<LearningTrackCatalogItem>> catalog({
    required int page,
    required String search,
    required LearningTrackCatalogFilter filter,
  }) => _request(
    _tracks,
    (data) => _page(data, page, (json) {
      final job = _map(json['job']);
      return (
        id: _string(json['uuid']),
        name: _string(json['name']),
        seatId: _string(job['uuid']),
        seatTitle: _string(job['title']),
        departmentId: _string(_map(job['department'])['uuid']),
        schedule: _string(json['schedule']),
        daysToComplete: _int(json['days_to_complete']),
        duration: _int(json['track_length']),
        fromSandbox: json['from_sandbox'] == true,
      );
    }),
    parameters: {
      'page': page,
      'page_size': 10,
      if (search.isNotEmpty) 'search': search,
      if (filter.seatId != null) 'job': filter.seatId,
      if (filter.schedule != null) 'schedule': filter.schedule,
    },
  );

  @override
  Future<LearningTrackPage<LearningTrackModuleDetail>> memberAssignments(
    String profileId, {
    required int page,
  }) => _request(
    'profiles/${Uri.encodeComponent(profileId)}/track_assignments/',
    (data) => _page(data, page, LearningTrackModuleDetail.fromJson),
    parameters: {'page': page},
  );

  @override
  Future<LearningTrackResult> result(String assignmentId) => _request(
    '${_assignment(assignmentId)}result/',
    (data) {
      final json = _map(data);
      return (
        name: _string(json['name']),
        completionPercentage: _int(json['completion_percentage']),
        modules: _list(json['training_modules'])
            .map((item) {
              final isPassed = item['is_passed'];
              return LearningTrackModuleDetail.fromJson({
                ...item,
                'name': item['title'] ?? item['name'],
                if (isPassed is bool) 'status': isPassed ? 'passed' : 'failed',
              });
            })
            .toList(growable: false),
      );
    },
  );

  @override
  Future<List<LearningTrackMember>> recipients(String seatId) => _request(
    'profiles/subordinate_profiles/',
    (data) => _members(data is List ? data : _map(data)['results']),
    parameters: {'job': seatId},
  );

  @override
  Future<bool> assignmentExists(String trackId, String profileId) => _request(
    'learning_compliance/track_assignments/check_track_assignment/',
    (data) {
      final exists = _map(data)['exists'];
      if (exists is! bool) throw const ApiError.invalidResponse();
      return exists;
    },
    type: ApiCallType.post,
    parameters: {'learning_track': trackId, 'profile': profileId},
  );

  @override
  Future<void> assign(String trackId, String profileId) => _request(
    '$_tracks${Uri.encodeComponent(trackId)}/assign/',
    (_) {},
    type: ApiCallType.put,
    parameters: {'uuid': trackId, 'profile': profileId},
  );

  @override
  Future<void> extendDeadline(String assignmentId, String date) => _request(
    '${_assignment(assignmentId)}extend_deadline/',
    (_) {},
    type: ApiCallType.patch,
    parameters: {'uuid': assignmentId, 'new_deadline': date},
  );

  @override
  Future<void> cancelAssignment(String assignmentId) => _request(
    '${_assignment(assignmentId)}cancel_assignment/',
    (_) {},
    type: ApiCallType.patch,
  );

  static String _assignment(String id) =>
      ApiEndPoints.learningTrackAssignmentDetail(Uri.encodeComponent(id));

  Future<T> _request<T>(
    String endpoint,
    T Function(Object?) decode, {
    ApiCallType type = ApiCallType.get,
    Map<String, Object?>? parameters,
  }) async {
    if (!_isCurrent()) throw const ApiError.invalidResponse();
    final result = await _api.processApi<T>(
      apiCallType: type,
      endpoint: endpoint,
      parameters: parameters,
      invalidateCacheBeforeRequest: type == ApiCallType.get,
      decoder: decode,
    );
    if (!_isCurrent()) throw const ApiError.invalidResponse();
    return result;
  }

  static LearningTrackPage<T> _page<T>(
    Object? data,
    int page,
    T Function(Map<String, dynamic>) decode,
  ) {
    final json = _map(data);
    final next = Uri.tryParse(_string(json['next']));
    final number = int.tryParse(next?.queryParameters['page'] ?? '');
    return (
      items: _list(data is List ? data : json['results']).map(decode).toList(),
      nextPage: number != null && number > page ? number : null,
    );
  }

  static List<LearningTrackMember> _members(Object? data) => _list(data)
      .map(
        (row) => (
          id: _string(row['uuid']),
          name: _memberName(row),
          imageUrl: (row['image_url'] ?? row['image'])?.toString(),
          status: _string(row['status']),
          nonCompliantCount: _int(row['non_compliant_count']),
        ),
      )
      .where((member) => member.id.isNotEmpty)
      .toList(growable: false);

  static String _memberName(Map<String, dynamic> row) {
    final name = _string(row['name']);
    return name.isNotEmpty
        ? name
        : [
            row['first_name'],
            row['last_name'],
          ].map(_string).where((value) => value.isNotEmpty).join(' ');
  }

  static Map<String, dynamic> _map(Object? data) =>
      data is Map<String, dynamic> ? data : const {};

  static List<Map<String, dynamic>> _list(Object? data) {
    if (data is! List) throw const ApiError.invalidResponse();
    return data.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  static String _string(Object? value) => value?.toString().trim() ?? '';

  static int _int(Object? value) => num.tryParse(_string(value))?.toInt() ?? 0;
}
