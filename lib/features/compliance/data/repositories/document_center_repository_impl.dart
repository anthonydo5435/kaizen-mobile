import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/network/api_processor.dart';
import '../../domain/entities/compliance_document.dart';
import '../../domain/entities/document_center.dart';
import '../../domain/repositories/document_center_repository.dart';
import '../models/compliance_document_model.dart';

class DocumentCenterRepositoryImpl implements DocumentCenterRepository {
  const DocumentCenterRepositoryImpl({
    required bool Function() isCurrent,
    ApiCallExecutor api = const ApiCallExecutor(),
  }) : _isCurrent = isCurrent,
       _api = api;

  final bool Function() _isCurrent;
  final ApiCallExecutor _api;

  @override
  Future<DocumentCenterOverview> teamOverview() => _request(
    ApiEndPoints.documentComplianceStatus,
    (json) {
      if (json is List && json.isEmpty) return const DocumentCenterOverview();
      if (json is! Map<String, dynamic>) throw const ApiError.invalidResponse();
      final counts = json['counts'] as Map<String, dynamic>? ?? const {};
      return DocumentCenterOverview(
        total: _count(json['total_profiles']),
        compliant: _count(counts['total_compliants']),
        nonCompliant: _count(counts['total_non_compliants']),
        pending: _count(counts['total_pending']),
        members: _rows(json['profiles'])
            .map((row) {
              final name = [
                _text(row['first_name']),
                _text(row['last_name']),
              ].where((part) => part.isNotEmpty).join(' ');
              return DocumentCenterMember(
                id: _text(row['uuid']),
                name: name,
                status: _text(row['status']),
                nonCompliantCount: _count(row['non_compliant_count']),
                imageUrl: _optionalText(row['image_url']),
              );
            })
            .where((member) => member.id.isNotEmpty)
            .toList(growable: false),
      );
    },
  );

  @override
  Future<DocumentCenterMemberProfile> memberProfile(String profileId) =>
      _request(ApiEndPoints.memberProfileWithJobs(profileId), (json) {
        if (json is! Map<String, dynamic>) {
          throw const ApiError.invalidResponse();
        }
        final jobs = json['jobs'];
        final roles = jobs is List
            ? jobs.whereType<Map<String, dynamic>>().where(
                (job) => _optionalText(job['role']) != null,
              )
            : const <Map<String, dynamic>>[];
        final primary =
            roles.where((job) => job['is_primary'] == true).firstOrNull ??
            roles.firstOrNull;
        return (
          name: _optionalText(json['name']),
          role: _optionalText(primary?['role']),
          roles: List<String>.unmodifiable(
            roles.map((job) => _text(job['role'])),
          ),
          imageUrl: _optionalText(json['image']),
        );
      }, parameters: {'basic_data': true});

  @override
  Future<List<DocumentCenterType>> documentTypes() => _pages(
    ApiEndPoints.complianceDocumentTypes,
    (row) => DocumentCenterType(
      id: _text(row['uuid']),
      name: _text(row['name']),
      hasExpiry: row['expiry'] == true,
      allSeats: row['all_jobs'] == true,
      seats: _seats(row['jobs']),
    ),
  );

  @override
  Future<List<ComplianceDocument>> myDocuments() => _pages(
    ApiEndPoints.myDocumentCompliances,
    ComplianceDocumentModal.fromApiJson,
  );

  @override
  Future<List<ComplianceDocument>> memberDocuments(
    String profileId, {
    required bool archived,
  }) => _pages(
    ApiEndPoints.memberDocumentCompliances(profileId),
    ComplianceDocumentModal.fromApiJson,
    parameters: {if (archived) 'status': 'no_longer_required'},
  );

  @override
  Future<List<DocumentCenterSeat>> seats({String? departmentId}) => _request(
    ApiEndPoints.subordinateJobs,
    _seats,
    parameters: {if (departmentId != null) 'department_uuid': departmentId},
  );

  @override
  Future<void> saveType(DocumentCenterType document) => _request(
    document.id.isEmpty
        ? ApiEndPoints.complianceDocumentTypes
        : '${ApiEndPoints.complianceDocumentTypes}${document.id}/',
    (_) {},
    method: document.id.isEmpty ? ApiCallType.post : ApiCallType.patch,
    parameters: {
      'name': document.name,
      'all_jobs': document.allSeats,
      if (document.id.isEmpty) 'expiry': document.hasExpiry,
      'jobs': document.allSeats
          ? <String>[]
          : document.seats.map((seat) => seat.id).toList(),
    },
  );

  @override
  Future<void> deleteType(String id) => _request(
    '${ApiEndPoints.complianceDocumentTypes}$id/',
    (_) {},
    method: ApiCallType.delete,
  );

  @override
  Future<List<DocumentCenterVersion>> versions(String assignmentId) => _request(
    ApiEndPoints.complianceDocumentVersions(assignmentId),
    (json) => _rows(json)
        .map(
          (row) => DocumentCenterVersion(
            id: _text(row['uuid']),
            name: _text(row['name']),
            status: _text(row['status']),
            url: _text(row['doc_url']),
            description: _optionalText(row['description']),
            expiryDate: readComplianceExpiryDate(row),
            createdAt: _optionalText(row['created_at']),
            reason: _optionalText(row['reason']),
          ),
        )
        .toList(growable: false),
  );

  @override
  Future<void> review(
    String assignmentId, {
    required bool approve,
    String? expiryDate,
    String? reason,
  }) => _request(
    ApiEndPoints.reviewComplianceDocument(assignmentId),
    (_) {},
    method: ApiCallType.patch,
    parameters: {
      'status': approve ? 'approved' : 'rejected',
      if (expiryDate != null) 'expiry_date': expiryDate,
      if (reason != null) 'reason': reason,
    },
  );

  @override
  Future<void> updateVersion(
    String assignmentId,
    DocumentCenterVersion version,
  ) => _request(
    '${ApiEndPoints.complianceDocumentVersions(assignmentId)}${version.id}/',
    (_) {},
    method: ApiCallType.patch,
    parameters: {
      'name': version.name,
      'description': version.description ?? '',
      if (version.expiryDate != null) 'expiry_date': version.expiryDate,
    },
  );

  @override
  Future<void> deleteVersion(String assignmentId, String versionId) => _request(
    '${ApiEndPoints.complianceDocumentVersions(assignmentId)}$versionId/',
    (_) {},
    method: ApiCallType.delete,
  );

  Future<List<T>> _pages<T>(
    String endpoint,
    T Function(Map<String, dynamic>) decode, {
    Map<String, dynamic> parameters = const {},
  }) async {
    final items = <T>[];
    var page = 1;
    while (true) {
      final (rows, next) = await _request(
        endpoint,
        (json) => (
          _rows(json),
          json is Map && json['next'] is String ? json['next'] as String : null,
        ),
        parameters: {...parameters, 'page': page, 'page_size': 100},
      );
      items.addAll(rows.map(decode));
      if (next == null || next.isEmpty) return List.unmodifiable(items);
      final nextPage = int.tryParse(
        Uri.tryParse(next)?.queryParameters['page'] ?? '',
      );
      if (nextPage == null || nextPage <= page || rows.isEmpty) {
        throw const ApiError.invalidResponse();
      }
      page = nextPage;
    }
  }

  Future<T> _request<T>(
    String endpoint,
    T Function(dynamic) decode, {
    ApiCallType method = ApiCallType.get,
    Map<String, dynamic>? parameters,
  }) async {
    if (!_isCurrent()) throw ApiError.requestFailed(409);
    final result = await _api.processApi(
      apiCallType: method,
      endpoint: endpoint,
      decoder: decode,
      parameters: parameters,
      allowConflictRetry: false,
      invalidateCacheBeforeRequest: method == ApiCallType.get,
    );
    if (!_isCurrent()) throw ApiError.requestFailed(409);
    return result;
  }

  static List<Map<String, dynamic>> _rows(Object? json) {
    final data = json is Map ? json['results'] : json;
    if (data is! List) throw const ApiError.invalidResponse();
    return data.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  static List<DocumentCenterSeat> _seats(Object? json) => json == null
      ? const []
      : _rows(json)
            .map((row) => (id: _text(row['uuid']), title: _text(row['title'])))
            .where((seat) => seat.id.isNotEmpty && seat.title.isNotEmpty)
            .toList(growable: false);

  static String _text(Object? value) => value?.toString().trim() ?? '';
  static String? _optionalText(Object? value) {
    final text = _text(value);
    return text.isEmpty ? null : text;
  }

  static int _count(Object? value) => int.tryParse(_text(value)) ?? 0;
}
