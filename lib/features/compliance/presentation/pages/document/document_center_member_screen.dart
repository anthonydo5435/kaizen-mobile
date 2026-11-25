import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_strings.dart';
import '../../../../../core/utils/custom_functions.dart';
import '../../../../../core/widgets/app_text_view.dart';
import '../../../../../core/widgets/drawer_main_screen.dart';
import '../../../../../core/widgets/paid_features_unavailable_dialog.dart';
import '../../../domain/entities/compliance_document.dart';
import '../../../domain/entities/document_center.dart';
import '../../../domain/repositories/document_center_repository.dart';
import '../../document_center_strings.dart';
import '../../providers/document_center_controller.dart';
import '../../widgets/document_card.dart';
import '../../widgets/document_center_widgets.dart';
import 'document_center_version_sheet.dart';
import 'full_screen_doc.dart';

class DocumentCenterMemberScreen extends StatelessWidget {
  const DocumentCenterMemberScreen({
    super.key,
    required this.member,
    required this.canWrite,
    required this.onDocumentsChanged,
  });

  final DocumentCenterMember member;
  final bool Function() canWrite;
  final Future<void> Function() onDocumentsChanged;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<DocumentCenterRepository>();
    return DrawerMainScreen(
      title: DocumentCenterStrings.documentDetails,
      centerTitle: true,
      selectedMenu: null,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: LayoutBuilder(
            builder: (context, constraints) => DefaultTabController(
              length: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  // Let long profile text scroll while the document tabs stay visible.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight * 0.55,
                    ),
                    child: ChangeNotifierProvider(
                      create: (_) => DocumentCenterController(
                        () => repository.memberProfile(member.id),
                      )..load(),
                      child: _MemberHeader(member: member),
                    ),
                  ),
                  const DocumentCenterTabBar(
                    labels: [
                      DocumentCenterStrings.allDocuments,
                      DocumentCenterStrings.archived,
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [false, true]
                          .map(
                            (archived) => ChangeNotifierProvider(
                              create: (_) => DocumentCenterController(
                                () => repository.memberDocuments(
                                  member.id,
                                  archived: archived,
                                ),
                              )..load(),
                              child: _MemberDocuments(
                                archived: archived,
                                canWrite: canWrite,
                                onDocumentsChanged: onDocumentsChanged,
                              ),
                            ),
                          )
                          .toList(growable: false),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MemberHeader extends StatelessWidget {
  const _MemberHeader({required this.member});

  final DocumentCenterMember member;

  @override
  Widget build(BuildContext context) {
    final profile = context
        .watch<DocumentCenterController<DocumentCenterMemberProfile>>()
        .data;
    final status = context
        .select<DocumentCenterListController<DocumentCenterOverview>, String>(
          (overview) =>
              overview.data?.members
                  .firstWhere(
                    (item) => item.id == member.id,
                    orElse: () => member,
                  )
                  .status ??
              member.status,
        );
    final name =
        profile?.name ??
        (member.name.isEmpty
            ? DocumentCenterStrings.unknownMember
            : member.name);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SingleChildScrollView(
        primary: false,
        child: Column(
          spacing: 4,
          children: [
            DocumentCenterMemberAvatar(
              name: name,
              imageUrl: profile?.imageUrl ?? member.imageUrl,
              radius: 28,
            ),
            AppTextView.body3(
              documentCenterMemberRoleLabel(profile?.role),
              color: AppColors.grey1,
              textAlign: TextAlign.center,
            ),
            AppTextView.body1(
              name,
              color: AppColors.textPrimary,
              textAlign: TextAlign.center,
            ),
            const AppTextView.body2(
              DocumentCenterStrings.reviewInstructions,
              color: AppColors.textSecondary,
              textAlign: TextAlign.center,
            ),
            AppTextView.body2(
              DocumentCenterStrings.overallStatus(
                documentCenterStatusLabel(status),
              ),
              color: AppColors.textSecondary,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberDocuments extends StatelessWidget {
  const _MemberDocuments({
    required this.archived,
    required this.canWrite,
    required this.onDocumentsChanged,
  });

  final bool archived;
  final bool Function() canWrite;
  final Future<void> Function() onDocumentsChanged;

  @override
  Widget build(BuildContext context) {
    final controller = context
        .watch<DocumentCenterController<List<ComplianceDocument>>>();
    final documents = controller.data ?? const [];
    return DocumentCenterListing(
      controller: controller,
      itemCount: documents.length,
      emptyMessage: archived
          ? DocumentCenterStrings.noArchived
          : DocumentCenterStrings.noDocuments,
      itemBuilder: (_, index) {
        final document = documents[index];
        return DocumentCard(
          document: document,
          showUpload: !archived,
          uploadForTeamMember: !document.hasLatestDocument,
          canUpload: canWrite,
          dateLabel: documentCenterDateLabel(context, document),
          onView: document.id.isNotEmpty && document.hasLatestDocument
              ? () => _openVersions(context, controller, document)
              : null,
          onUploaded: () async {
            await Future.wait([controller.load(), onDocumentsChanged()]);
          },
        );
      },
    );
  }

  Future<void> _openVersions(
    BuildContext context,
    DocumentCenterController<List<ComplianceDocument>> controller,
    ComplianceDocument document,
  ) async {
    final repository = context.read<DocumentCenterRepository>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider(
          create: (_) =>
              DocumentCenterController(() => repository.versions(document.id))
                ..load(),
          child: _DocumentVersions(
            repository: repository,
            assignment: document,
            archived: archived,
            canWrite: canWrite,
            onDocumentsChanged: onDocumentsChanged,
          ),
        ),
      ),
    );
    if (context.mounted) await controller.load();
  }
}

class _DocumentVersions extends StatelessWidget {
  const _DocumentVersions({
    required this.repository,
    required this.assignment,
    required this.archived,
    required this.canWrite,
    required this.onDocumentsChanged,
  });

  final DocumentCenterRepository repository;
  final ComplianceDocument assignment;
  final bool archived;
  final bool Function() canWrite;
  final Future<void> Function() onDocumentsChanged;

  @override
  Widget build(BuildContext context) {
    final controller = context
        .watch<DocumentCenterController<List<DocumentCenterVersion>>>();
    final versions = controller.data ?? const [];
    return DrawerMainScreen(
      title: DocumentCenterStrings.versionHistory,
      selectedMenu: null,
      centerTitle: true,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: DocumentCenterListing(
            controller: controller,
            header: AppTextView.body1(
              assignment.title,
              color: AppColors.textPrimary,
            ),
            itemCount: versions.length,
            emptyMessage: DocumentCenterStrings.noVersions,
            itemBuilder: (_, index) {
              final version = versions[index];
              final canReview =
                  !archived &&
                  assignment.hasExpiry &&
                  CustomFunctions.isPendingApprovalStatus(version.status);
              return _VersionCard(
                version: version,
                edit: archived
                    ? null
                    : () => _showForm(
                        context,
                        controller,
                        version,
                        DocumentVersionAction.edit,
                      ),
                delete: archived
                    ? null
                    : () => _delete(context, controller, version),
                approve: canReview
                    ? () => _showForm(
                        context,
                        controller,
                        version,
                        DocumentVersionAction.approve,
                      )
                    : null,
                reject: canReview
                    ? () => _showForm(
                        context,
                        controller,
                        version,
                        DocumentVersionAction.reject,
                      )
                    : null,
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _showForm(
    BuildContext context,
    DocumentCenterController<List<DocumentCenterVersion>> controller,
    DocumentCenterVersion version,
    DocumentVersionAction action,
  ) async {
    if (showBillingRestrictionIfNeeded(context) || !canWrite()) return;
    final saved = await showDocumentVersionSheet(
      context,
      repository: repository,
      assignment: assignment,
      version: version,
      action: action,
      canWrite: canWrite,
    );
    if (saved && context.mounted) {
      await Future.wait([controller.load(), onDocumentsChanged()]);
    }
  }

  Future<void> _delete(
    BuildContext context,
    DocumentCenterController<List<DocumentCenterVersion>> controller,
    DocumentCenterVersion version,
  ) async {
    if (showBillingRestrictionIfNeeded(context) || !canWrite()) return;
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
      await Future.wait([controller.load(), onDocumentsChanged()]);
    }
  }
}

class _VersionCard extends StatelessWidget {
  const _VersionCard({
    required this.version,
    this.edit,
    this.delete,
    this.approve,
    this.reject,
  });

  final DocumentCenterVersion version;
  final VoidCallback? edit;
  final VoidCallback? delete;
  final VoidCallback? approve;
  final VoidCallback? reject;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceDark,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(
              child: AppTextView.body2(
                version.name,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (edit != null)
              IconButton(
                tooltip: DocumentCenterStrings.edit,
                onPressed: edit,
                icon: const Icon(
                  Icons.edit_outlined,
                  color: AppColors.lightPurple1,
                  size: 20,
                ),
              ),
            if (delete != null)
              IconButton(
                tooltip: AppStrings.actionDelete,
                onPressed: delete,
                icon: SvgPicture.asset(
                  '${AppStrings.imagePath}delete.svg',
                  width: 20,
                  height: 20,
                  colorFilter: const ColorFilter.mode(
                    AppColors.hexff7d7d,
                    BlendMode.srcIn,
                  ),
                ),
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DocumentCenterStatusChip(version.status),
            if (DateTime.tryParse(version.expiryDate ?? '') case final date?)
              AppTextView.body3(
                DocumentCenterStrings.expiresOn(
                  MaterialLocalizations.of(context).formatShortDate(date),
                ),
                color: AppColors.textSecondary,
              ),
            if (DateTime.tryParse(version.createdAt ?? '') case final date?)
              AppTextView.body3(
                DocumentCenterStrings.uploadedOn(
                  MaterialLocalizations.of(
                    context,
                  ).formatShortDate(date.toLocal()),
                ),
                color: AppColors.textSecondary,
              ),
          ],
        ),
        if (version.description case final description?)
          AppTextView.body3(description, color: AppColors.textSecondary),
        if (version.reason case final reason?)
          AppTextView.body3(reason, color: AppColors.hexff7d7d),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (CustomFunctions.resolveNetworkUrl(version.url) case final url?)
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ViewFullScreenDoc(title: version.name, imageUrl: url),
                  ),
                ),
                child: const Text(DocumentCenterStrings.view),
              ),
            if (approve != null)
              OutlinedButton(
                onPressed: approve,
                child: const Text(DocumentCenterStrings.approve),
              ),
            if (reject != null)
              TextButton(
                onPressed: reject,
                child: const Text(DocumentCenterStrings.reject),
              ),
          ],
        ),
      ],
    ),
  );
}
