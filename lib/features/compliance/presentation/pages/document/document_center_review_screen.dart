import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_strings.dart';
import '../../../../../core/utils/custom_functions.dart';
import '../../../../../core/widgets/app_gradient_action_button.dart';
import '../../../../../core/widgets/app_text_view.dart';
import '../../../../../core/widgets/drawer_main_screen.dart';
import '../../../../../core/widgets/fast_circular_progress.dart';
import '../../../../../core/widgets/paid_features_unavailable_dialog.dart';
import '../../../domain/entities/compliance_document.dart';
import '../../../domain/entities/document_center.dart';
import '../../../domain/repositories/document_center_repository.dart';
import '../../document_center_strings.dart';
import '../../document_center_theme.dart';
import '../../providers/document_center_controller.dart';
import '../../widgets/document_center_widgets.dart';
import 'document_center_version_sheet.dart';
import 'full_screen_doc.dart';

class DocumentCenterReviewScreen extends StatelessWidget {
  const DocumentCenterReviewScreen._({
    required this.repository,
    required this.assignment,
    required this.canManage,
    required this.canWrite,
    required this.onDocumentsChanged,
    required this.isPersonalDocument,
  });

  final DocumentCenterRepository repository;
  final ComplianceDocument assignment;
  final bool canManage;
  final bool Function() canWrite;
  final Future<void> Function() onDocumentsChanged;
  final bool isPersonalDocument;

  static Future<void> open(
    BuildContext context, {
    required ComplianceDocument assignment,
    required bool canManage,
    required bool Function() canWrite,
    required Future<void> Function() onDocumentsChanged,
    bool isPersonalDocument = false,
  }) async {
    final repository = context.read<DocumentCenterRepository>();
    await Navigator.of(context).push(
      documentCenterRoute<void>(
        context,
        builder: (_) => ChangeNotifierProvider(
          create: (_) => _DocumentReviewController(
            assignment: assignment,
            repository: repository,
            loadVersions: !isPersonalDocument || canManage,
          )..load(),
          child: DocumentCenterReviewScreen._(
            repository: repository,
            assignment: assignment,
            canManage:
                canManage &&
                assignment.id.isNotEmpty &&
                !CustomFunctions.isNoLongerNeededStatus(
                  assignment.rawStatus ?? assignment.status,
                ),
            canWrite: canWrite,
            onDocumentsChanged: onDocumentsChanged,
            isPersonalDocument: isPersonalDocument,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<_DocumentReviewController>();
    final latest = controller.latest;
    final status = latest == null ? '' : controller.statusFor(latest);
    final loadError = controller.error;
    final isAssignedVersion =
        latest != null && controller.matchesAssignment(latest);
    final name = latest == null
        ? assignment.title
        : _submissionName(latest, isAssignedVersion);
    final url = latest == null
        ? null
        : _submissionUri(latest, isAssignedVersion);
    final preview = switch (url) {
      final previewUrl? => DocumentFilePreview(
        key: ValueKey(previewUrl),
        url: previewUrl.toString(),
        fileName: name,
        fitPdfWidth: true,
      ),
      _ when controller.isLoading => const Center(
        child: FastCircularProgressIndicator(),
      ),
      _ when loadError != null => DocumentCenterMessage(
        loadError,
        retry: controller.load,
      ),
      _ when latest != null => const DocumentCenterMessage(
        DocumentCenterStrings.previewUnavailable,
      ),
      _ => const DocumentCenterMessage(DocumentCenterStrings.noVersions),
    };
    final canReview =
        latest != null &&
        !isPersonalDocument &&
        canManage &&
        loadError == null &&
        !controller.isLoading &&
        !controller.isSaving &&
        CustomFunctions.isPendingApprovalStatus(status);

    return DrawerMainScreen(
      title: assignment.title,
      selectedMenu: null,
      centerTitle: true,
      titleMaxLines: 1,
      appBarActions: [
        if (latest != null)
          IconButton(
            tooltip: DocumentCenterStrings.details,
            style: documentCenterButtonStyle(null),
            onPressed: () => _showDocumentDetails(context, controller),
            icon: const Icon(Icons.info_outline),
          ),
      ],
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(child: preview),
            if (canReview)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: _ReviewActions(
                  onAccept: () => _showForm(
                    context,
                    controller,
                    latest,
                    DocumentVersionAction.approve,
                  ),
                  onReject: () => _showForm(
                    context,
                    controller,
                    latest,
                    DocumentVersionAction.reject,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDocumentDetails(
    BuildContext context,
    _DocumentReviewController controller,
  ) => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.mainBg,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: controller,
        builder: (_, _) {
          final latest = controller.latest;
          final isAssignedVersion =
              latest != null && controller.matchesAssignment(latest);
          final error = controller.error;
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            children: [
              if (latest != null)
                _submissionDetails(
                  latest,
                  name: _submissionName(latest, isAssignedVersion),
                  status: controller.statusFor(latest),
                  isAssignedVersion: isAssignedVersion,
                  actions: error == null
                      ? _versionActions(sheetContext, controller, latest)
                      : null,
                )
              else
                const DocumentCenterMessage(DocumentCenterStrings.noVersions),
              if (error != null)
                DocumentCenterMessage(error, retry: controller.load),
              if (controller.writeError case final writeError?)
                DocumentCenterMessage(writeError),
            ],
          );
        },
      ),
    ),
  );

  String _submissionName(
    DocumentCenterVersion version,
    bool isAssignedVersion,
  ) =>
      CustomFunctions.resolvedText(version.name) ??
      (isAssignedVersion ? assignment.latestDocumentName : null) ??
      assignment.title;

  Uri? _submissionUri(DocumentCenterVersion version, bool isAssignedVersion) {
    final url =
        CustomFunctions.resolveNetworkUrl(version.url) ??
        (isAssignedVersion
            ? CustomFunctions.resolveNetworkUrl(assignment.latestDocumentUrl) ??
                  CustomFunctions.resolveNetworkUrl(
                    assignment.latestDocumentThumbnailUrl,
                  )
            : null);
    return url == null ? null : Uri.tryParse(url);
  }

  Widget _submissionDetails(
    DocumentCenterVersion version, {
    required String name,
    required String status,
    required bool isAssignedVersion,
    Widget? actions,
  }) => _SubmissionDetails(
    key: PageStorageKey(version.id),
    name: name,
    status: status,
    description:
        version.description ??
        (isAssignedVersion ? assignment.latestDocumentDescription : null),
    reason: version.reason,
    hasExpiry: assignment.hasExpiry,
    expiry: documentCenterVersionExpiry(assignment, version),
    actions: actions,
  );

  Widget? _versionActions(
    BuildContext context,
    _DocumentReviewController controller,
    DocumentCenterVersion version,
  ) => !canManage || version.id.isEmpty
      ? null
      : _VersionActions(
          onEdit: () => _showForm(
            context,
            controller,
            version,
            DocumentVersionAction.edit,
          ),
          onDelete: () => _delete(context, controller, version),
        );

  Future<void> _showForm(
    BuildContext context,
    _DocumentReviewController controller,
    DocumentCenterVersion version,
    DocumentVersionAction action,
  ) async {
    if (!canManage || showBillingRestrictionIfNeeded(context) || !canWrite()) {
      return;
    }
    final saved = await showDocumentVersionSheet(
      context,
      repository: repository,
      assignment: assignment,
      version: version,
      action: action,
      canWrite: canWrite,
    );
    if (saved && context.mounted) {
      final status = switch (action) {
        DocumentVersionAction.approve => 'approved',
        DocumentVersionAction.reject => 'rejected',
        DocumentVersionAction.edit => null,
      };
      await Future.wait([
        if (status == null)
          controller.load()
        else
          controller.refreshAfterReview(version, status),
        onDocumentsChanged(),
      ]);
    }
  }

  Future<void> _delete(
    BuildContext context,
    _DocumentReviewController controller,
    DocumentCenterVersion version,
  ) async {
    if (!canManage || showBillingRestrictionIfNeeded(context) || !canWrite()) {
      return;
    }
    final confirmed = await confirmDocumentCenterDeletion(
      context,
      title: DocumentCenterStrings.deleteVersion,
      description: DocumentCenterStrings.deleteVersionDescription(version.name),
    );
    if (!confirmed || !context.mounted || !canWrite()) return;
    if (await controller.save(
          () => repository.deleteVersion(assignment.id, version.id),
        ) &&
        context.mounted) {
      await Future.wait([
        controller.refreshAfterDelete(version),
        onDocumentsChanged(),
      ]);
    }
  }
}

class _DocumentReviewController
    extends DocumentCenterController<List<DocumentCenterVersion>> {
  _DocumentReviewController({
    required this.assignment,
    required DocumentCenterRepository repository,
    required bool loadVersions,
  }) : super(
         loadVersions && assignment.id.isNotEmpty
             ? () => repository.versions(assignment.id)
             : () async => const [],
       );

  final ComplianceDocument assignment;
  bool _useAssignmentSubmission = true;
  ({String id, String status})? _reviewResult;

  DocumentCenterVersion? get latest {
    final versions = data ?? const <DocumentCenterVersion>[];
    final submitted = versions.where(matchesAssignment).firstOrNull;
    if (submitted != null) return submitted;
    if (!_useAssignmentSubmission || !assignment.hasSubmission) {
      return versions.firstOrNull;
    }
    return DocumentCenterVersion(
      id: assignment.latestDocumentUuid ?? '',
      name: assignment.latestDocumentName ?? assignment.title,
      status: _assignmentStatus,
      url:
          CustomFunctions.resolvedText(assignment.latestDocumentUrl) ??
          assignment.latestDocumentThumbnailUrl ??
          '',
      description: assignment.latestDocumentDescription,
      expiryDate: assignment.latestDocumentExpiryDate ?? assignment.expiryDate,
      createdAt: assignment.latestDocumentCreatedAt,
      reason: assignment.latestDocumentReason,
    );
  }

  bool matchesAssignment(DocumentCenterVersion version) {
    final submittedId = CustomFunctions.resolvedText(
      assignment.latestDocumentUuid,
    );
    return submittedId == null || submittedId == version.id;
  }

  String get _assignmentStatus =>
      CustomFunctions.resolvedText(assignment.latestDocumentStatus) ??
      CustomFunctions.resolvedText(assignment.rawStatus) ??
      assignment.status;

  String statusFor(DocumentCenterVersion version) {
    final status =
        CustomFunctions.resolvedText(version.status) ??
        (matchesAssignment(version) ? _assignmentStatus : '');
    final review = _reviewResult;
    if (review != null &&
        review.id == version.id &&
        (status.isEmpty || CustomFunctions.isPendingApprovalStatus(status))) {
      return review.status;
    }
    return status;
  }

  Future<void> refreshAfterReview(
    DocumentCenterVersion version,
    String status,
  ) {
    _reviewResult = (id: version.id, status: status);
    return load();
  }

  Future<void> refreshAfterDelete(DocumentCenterVersion version) {
    if (matchesAssignment(version)) _useAssignmentSubmission = false;
    return load();
  }
}

class _SubmissionDetails extends StatefulWidget {
  const _SubmissionDetails({
    super.key,
    required this.name,
    required this.status,
    required this.description,
    required this.reason,
    required this.hasExpiry,
    required this.expiry,
    required this.actions,
  });

  final String name;
  final String status;
  final String? description;
  final String? reason;
  final bool hasExpiry;
  final DateTime? expiry;
  final Widget? actions;

  @override
  State<_SubmissionDetails> createState() => _SubmissionDetailsState();
}

class _SubmissionDetailsState extends State<_SubmissionDetails> {
  final _expansion = ExpansibleController()..expand();

  @override
  void dispose() {
    _expansion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Expansible(
    controller: _expansion,
    maintainState: false,
    headerBuilder: (_, animation) => _summary(animation),
    bodyBuilder: (context, _) => _extraDetails(context),
    expansibleBuilder: (_, header, body, _) => Material(
      color: AppColors.surfaceDark,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        expanded: _expansion.isExpanded,
        child: InkWell(
          onTap: _expansion.toggle,
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [header, body],
            ),
          ),
        ),
      ),
    ),
  );

  Widget get _divider =>
      Divider(height: 1, color: AppColors.fieldBorder.withValues(alpha: 0.28));

  Widget _summary(Animation<double> animation) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      Row(
        spacing: 8,
        children: [
          const Expanded(
            child: AppTextView.title1(
              DocumentCenterStrings.details,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 20,
            ),
          ),
          if (widget.actions case final actions?) actions,
          Tooltip(
            message: _expansion.isExpanded
                ? DocumentCenterStrings.collapseDetails
                : DocumentCenterStrings.expandDetails,
            excludeFromSemantics: true,
            child: RotationTransition(
              turns: animation.drive(Tween<double>(begin: 0, end: 0.5)),
              child: const Icon(
                Icons.expand_more,
                color: AppColors.secondaryColor,
              ),
            ),
          ),
        ],
      ),
      _divider,
      Row(
        spacing: 8,
        children: [
          const Expanded(
            child: AppTextView.body2(
              AppStrings.complianceDocumentName,
              color: AppColors.textSecondary,
            ),
          ),
          if (widget.status.isNotEmpty)
            Flexible(
              child: DocumentCenterStatusChip(widget.status, outlined: true),
            ),
        ],
      ),
      AppTextView.body(widget.name, color: AppColors.textPrimary),
    ],
  );

  Widget _extraDetails(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (widget.hasExpiry) ...[
          _divider,
          const AppTextView.body2(
            DocumentCenterStrings.expiryDate,
            color: AppColors.textSecondary,
          ),
          Row(
            spacing: 10,
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                color: AppColors.textPrimary,
                size: 19,
              ),
              Expanded(
                child: AppTextView.body(
                  widget.expiry == null
                      ? DocumentCenterStrings.noDate
                      : MaterialLocalizations.of(
                          context,
                        ).formatShortDate(widget.expiry!),
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ],
        _divider,
        const AppTextView.body2(
          DocumentCenterStrings.description,
          color: AppColors.textSecondary,
        ),
        AppTextView.body2(
          widget.description ?? DocumentCenterStrings.noDescription,
          color: widget.description == null
              ? AppColors.textSecondary
              : AppColors.textPrimary,
        ),
        if (widget.reason case final reason?)
          AppTextView.body2(reason, color: AppColors.red2),
      ],
    ),
  );
}

class _VersionActions extends StatelessWidget {
  const _VersionActions({required this.onEdit, required this.onDelete});

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surfaceDark2,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: AppColors.fieldBorder.withValues(alpha: 0.28)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: DocumentCenterStrings.edit,
          onPressed: onEdit,
          icon: const Icon(
            Icons.edit_outlined,
            color: AppColors.secondaryColor,
            size: 19,
          ),
        ),
        SizedBox(
          height: 18,
          child: VerticalDivider(
            width: 1,
            color: AppColors.fieldBorder.withValues(alpha: 0.28),
          ),
        ),
        IconButton(
          tooltip: AppStrings.actionDelete,
          onPressed: onDelete,
          icon: SvgPicture.asset(
            '${AppStrings.imagePath}delete.svg',
            width: 18,
            height: 18,
            colorFilter: const ColorFilter.mode(
              AppColors.red2,
              BlendMode.srcIn,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ReviewActions extends StatelessWidget {
  const _ReviewActions({required this.onAccept, required this.onReject});

  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      spacing: 16,
      children: [
        Expanded(
          child: AppGradientActionButton(
            label: DocumentCenterStrings.reject,
            onTap: onReject,
            gradientColors: const [AppColors.cardBg, AppColors.hex1b1e27],
            foregroundColor: AppColors.secondaryColor,
            borderColor: AppColors.fieldBorder.withValues(alpha: 0.28),
            boxShadows: const [],
            borderRadius: 12,
            minHeight: 48,
          ),
        ),
        Expanded(
          child: AppGradientActionButton(
            label: DocumentCenterStrings.accept,
            onTap: onAccept,
            gradientColors: const [AppColors.secondaryColor, Color(0xFF5146A6)],
            borderColor: AppColors.secondaryColor,
            boxShadows: const [],
            borderRadius: 12,
            minHeight: 48,
          ),
        ),
      ],
    ),
  );
}
