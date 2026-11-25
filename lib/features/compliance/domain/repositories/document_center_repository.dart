import '../entities/compliance_document.dart';
import '../entities/document_center.dart';

abstract interface class DocumentCenterRepository {
  Future<DocumentCenterOverview> teamOverview();
  Future<DocumentCenterMemberProfile> memberProfile(String profileId);
  Future<List<DocumentCenterType>> documentTypes();
  Future<List<ComplianceDocument>> myDocuments();
  Future<List<ComplianceDocument>> memberDocuments(
    String profileId, {
    required bool archived,
  });
  Future<List<DocumentCenterSeat>> seats({String? departmentId});
  Future<void> saveType(DocumentCenterType document);
  Future<void> deleteType(String id);

  Future<List<DocumentCenterVersion>> versions(String assignmentId);
  Future<void> review(
    String assignmentId, {
    required bool approve,
    String? expiryDate,
    String? reason,
  });
  Future<void> updateVersion(
    String assignmentId,
    DocumentCenterVersion version,
  );
  Future<void> deleteVersion(String assignmentId, String versionId);
}
