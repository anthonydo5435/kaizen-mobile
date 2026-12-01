import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/network/api_processor.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../../domain/repositories/learning_track_repository.dart';

class LearningTrackRepositoryImpl implements LearningTrackRepository {
  const LearningTrackRepositoryImpl([this._api = const ApiCallExecutor()]);

  static const _tracks = 'learning_compliance/learning_tracks/';
  final ApiCallExecutor _api;

  @override
  Future<List<LearningTrackOption>> getSeats({required bool subordinateOnly}) {
    return _api.processApi(
      apiCallType: ApiCallType.get,
      endpoint: subordinateOnly
          ? ApiEndPoints.subordinateJobs
          : '${ApiEndPoints.jobs}all_jobs/',
      decoder: (json) => _readOptions(json, titleKey: 'title'),
    );
  }

  @override
  Future<Map<String, List<LearningTrackOption>>> getSchedules(String seatId) {
    return _api.processApi(
      apiCallType: ApiCallType.get,
      endpoint:
          '${ApiEndPoints.seatProfileJob(seatId)}learning_track_schedules/',
      invalidateCacheBeforeRequest: true,
      decoder: (json) => {
        for (final entry in _map(json).entries)
          if (entry.value is List)
            entry.key: _readOptions(entry.value, titleKey: 'name'),
      },
    );
  }

  @override
  Future<LearningTrackDraft> getTrack(String id) {
    return _api.processApi(
      apiCallType: ApiCallType.get,
      endpoint: '$_tracks$id/',
      invalidateCacheBeforeRequest: true,
      decoder: (json) {
        final data = _map(json);
        final rawItems = data['items'];
        if (rawItems is! List) throw const ApiError.invalidResponse();

        final seatId = _identifier(data['job']);
        final items = rawItems.map(_map).toList()
          ..sort((a, b) => _int(a['position']).compareTo(_int(b['position'])));

        return LearningTrackDraft(
          id: id,
          name: _string(data['name']),
          seatId: seatId,
          trigger: _string(data['schedule']),
          days: _int(data['days_to_complete']),
          passingPercentage: _int(data['passing_percentage']),
          fromSandbox: data['from_sandbox'] == true,
          entries: items
              .map((item) {
                final itemId = _optionalString(item['uuid']);
                final lesson = item['training_module'];
                if (lesson != null) {
                  final data = lesson is String
                      ? <String, Object?>{'uuid': lesson}
                      : _map(lesson);
                  return LearningTrackLessonEntry(_lesson(data), id: itemId);
                }
                final trackBreak = _map(item['break_point']);
                return LearningTrackBreak(
                  _string(trackBreak['title']),
                  _string(trackBreak['subtitle']),
                  id: itemId,
                );
              })
              .toList(growable: false),
        );
      },
    );
  }

  @override
  Future<String> createTrack(LearningTrackDraft draft) {
    return _api.processApi(
      apiCallType: ApiCallType.post,
      endpoint: _tracks,
      parameters: _payload(draft),
      decoder: (json) {
        final id = _string(_map(json)['uuid']);
        if (id.isEmpty) throw const ApiError.invalidResponse();
        return id;
      },
    );
  }

  @override
  Future<void> updateTrack(LearningTrackDraft draft) {
    return _api.processApi(
      apiCallType: ApiCallType.put,
      endpoint: '$_tracks${draft.id}/',
      parameters: _payload(draft),
      decoder: (_) {},
    );
  }

  @override
  Future<void> deleteTrack(String id) {
    return _api.processApi(
      apiCallType: ApiCallType.delete,
      endpoint: '$_tracks$id/',
      decoder: (_) {},
    );
  }

  @override
  Future<List<LearningTrackLesson>> getLessons({
    required bool general,
    String? seatId,
    String? categoryId,
    String? descriptionId,
  }) async {
    final lessons = <String, LearningTrackLesson>{};
    var page = 1;
    var hasNext = true;
    while (hasNext) {
      final result = await _api.processApi(
        apiCallType: ApiCallType.get,
        endpoint: ApiEndPoints.trainingModules,
        parameters: {
          'module_type': general ? 'general' : 'job_based',
          if (!general && seatId != null) 'job': seatId,
          if (!general && categoryId != null) 'job_category': categoryId,
          if (!general && descriptionId != null)
            'job_category_description': descriptionId,
          'page': page,
          'page_size': 100,
        },
        decoder: (json) {
          final rows = json is List ? json : _map(json)['results'];
          if (rows is! List) throw const ApiError.invalidResponse();

          return (
            lessons: rows.map(
              (row) =>
                  _lesson(_map(row), fallbackSeatId: seatId, general: general),
            ),
            hasNext: json is! List && _map(json)['next'] != null,
          );
        },
      );
      for (final lesson in result.lessons) {
        if (lesson.id.isNotEmpty) lessons[lesson.id] = lesson;
      }
      hasNext = result.hasNext;
      page++;
    }
    return lessons.values.toList(growable: false);
  }

  static LearningTrackLesson _lesson(
    Map<String, Object?> data, {
    String? fallbackSeatId,
    bool general = false,
  }) {
    final isGeneral = data['module_type'] == 'general' || general;
    final seatId = _identifier(data['job']);
    final questionCount = _int(data['total_questions']);
    final questions = data['questions'];
    final tracks = data['learning_tracks'];
    return LearningTrackLesson(
      id: _string(data['uuid']),
      title: _string(data['title']),
      seatId: isGeneral ? null : (seatId.isEmpty ? fallbackSeatId : seatId),
      categoryId: _optionalString(data['category_uuid']),
      descriptionId: _optionalString(data['description_uuid']),
      thumbnail: _optionalString(data['thumbnail_link']),
      duration: _int(data['duration']),
      questionCount: questionCount > 0
          ? questionCount
          : (questions is List ? questions.length : 0),
      milestone:
          int.tryParse(_string(data['milestone'])) ??
          int.tryParse(_string(data['milestone_day'])),
      learningTrackCount: tracks is List
          ? tracks.length
          : _int(data['learning_track_count']),
      isGeneral: isGeneral,
      moduleData: Map.unmodifiable(data),
    );
  }

  static Map<String, Object?> _payload(LearningTrackDraft draft) => {
    'name': draft.name,
    'job': draft.seatId,
    'schedule': draft.trigger,
    'passing_percentage': draft.passingPercentage,
    'days_to_complete': draft.days,
    'items': List.generate(draft.entries.length, (index) {
      final entry = draft.entries[index];
      return <String, Object?>{
        if (entry.id != null) 'uuid': entry.id,
        'position': index + 1,
        if (entry case LearningTrackLessonEntry(:final lesson))
          'training_module': lesson.moduleData,
        if (entry case LearningTrackBreak(:final title, :final subtitle))
          'break_point': {'title': title, 'subtitle': subtitle},
      };
    }),
  };

  static List<LearningTrackOption> _readOptions(
    Object? json, {
    required String titleKey,
  }) {
    final rows = json is List ? json : _map(json)['results'];
    if (rows is! List) return const [];
    return rows
        .map(_map)
        .map(
          (row) =>
              LearningTrackOption(_string(row['uuid']), _string(row[titleKey])),
        )
        .where((option) => option.id.isNotEmpty && option.title.isNotEmpty)
        .toList(growable: false);
  }

  static Map<String, Object?> _map(Object? value) =>
      value is Map<String, Object?> ? value : const {};

  static String _string(Object? value) => value?.toString().trim() ?? '';

  static String? _optionalString(Object? value) {
    final text = _string(value);
    return text.isEmpty ? null : text;
  }

  static int _int(Object? value) => num.tryParse(_string(value))?.toInt() ?? 0;

  static String _identifier(Object? value) =>
      value is Map ? _string(value['uuid']) : _string(value);
}
