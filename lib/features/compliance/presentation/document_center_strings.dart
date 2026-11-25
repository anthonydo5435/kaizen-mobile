abstract final class DocumentCenterStrings {
  static const compliances = 'Compliances';
  static const team = 'Team Members';
  static const documents = 'Documents';
  static const mine = 'My Documents';
  static const searchTeam = 'Search Employee';
  static const searchTypes = 'Search Document Type';
  static const searchMine = 'Search Document';
  static const status = 'Status';
  static const seatProfiles = 'Seat Profiles';
  static const all = 'All';
  static const allSeats = 'All Seat Profiles';
  static const compliant = 'Compliant';
  static const nonCompliant = 'Non-Compliant';
  static const pending = 'Pending';
  static const unknownStatus = 'No status';
  static const unknownMember = 'Team member';
  static const viewAll = 'View All';
  static const view = 'View';
  static const allDocuments = 'All Documents';
  static const archived = 'Archived';
  static const documentDetails = 'Document Details';
  static const reviewInstructions =
      'Review document status and manage uploads.';
  static const upload = 'Upload';
  static const uploadInstructions = 'Choose a file and add its details.';
  static const chooseDocument = 'Choose a document';
  static const uploadFileRequirements = 'JPEG, PNG or PDF · Up to 20 MB';
  static const uploadFileTypeError = 'Choose a JPEG, PNG, or PDF file.';
  static const uploadFileSizeError = 'Choose a file that is 20 MB or smaller.';
  static const pickDocumentError =
      'Unable to select a document. Please try again.';
  static const documentNameHint = 'e.g. Professional license';
  static const requiredExpirationDate = 'Expiration Date *';
  static const uploadNameTooLong =
      'Document name must be 300 characters or fewer.';
  static const uploadDescriptionTooLong =
      'Description must be 500 characters or fewer.';
  static const departmentLead = 'Department Lead';
  static const cSuite = 'C-Suite';
  static const expiryRequired = 'Expiration required';
  static const noExpiry = 'No expiration date';
  static const noSeats = 'No seat profiles available.';
  static const unassigned = 'Unassigned';
  static const noTeam = 'No team members found.';
  static const noTypes = 'No document types found.';
  static const noDocuments = 'No documents found.';
  static const noArchived = 'No archived documents.';
  static const noVersions = 'No uploaded versions.';
  static const loadFailed = 'Document Center couldn’t load this information.';
  static const saveFailed = 'The change couldn’t be saved. Please try again.';
  static const create = 'Create Document';
  static const edit = 'Edit';
  static const editType = 'Edit Document Type';
  static const save = 'Save';
  static const deleteType = 'Delete Document Type?';
  static const selectSeats = 'Select Seat Profiles';
  static const selectAtLeastOneSeat = 'Select at least one seat profile.';
  static const requireExpiry = 'Track the expiration date';
  static const nameRequired = 'Enter a document name.';
  static const versionHistory = 'Version History';
  static const editVersion = 'Edit Uploaded Document';
  static const deleteVersion = 'Delete Uploaded Document?';
  static const approve = 'Approve';
  static const reject = 'Reject';
  static const approveDocument = 'Approve Document';
  static const rejectDocument = 'Reject Document';
  static const reason = 'Reason';
  static const reasonRequired = 'Enter a reason for rejection.';
  static const expiryDate = 'Expiration Date';
  static const expiryRequiredError = 'Select an expiration date.';
  static const noDate = 'Not set';

  static String countOfTeam(int count, int total) =>
      '$count · ${total == 0 ? 0 : (count * 100 / total).round()}%';
  static String nonComplianceCount(int count) => '$count non-compliant';
  static String overallStatus(String status) => 'Overall status · $status';
  static String deleteTypeDescription(String name) =>
      'Remove "$name" from Document Center? Existing submissions will be archived.';
  static String deleteVersionDescription(String name) =>
      'Delete the uploaded file "$name"?';
  static String dueBy(String date) => 'Due by $date';
  static String expiresOn(String date) => 'Expires $date';
  static String uploadedOn(String date) => 'Uploaded $date';
}
