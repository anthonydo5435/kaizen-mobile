import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/widgets/app_text_view.dart';
import '../../../../../core/widgets/drawer_main_screen.dart';
import '../../../domain/entities/compliance_document.dart';
import '../../../domain/entities/document_center.dart';
import '../../../domain/repositories/document_center_repository.dart';
import '../../document_center_strings.dart';
import '../../providers/document_center_controller.dart';
import '../../widgets/document_card.dart';
import '../../widgets/document_center_widgets.dart';
import 'document_center_review_screen.dart';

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
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                // Let long profile text scroll while the document list stays visible.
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
                Expanded(
                  child: ChangeNotifierProvider(
                    create: (_) => DocumentCenterController(
                      () => repository.memberDocuments(
                        member.id,
                        archived: false,
                      ),
                    )..load(),
                    child: _MemberDocuments(
                      canWrite: canWrite,
                      onDocumentsChanged: onDocumentsChanged,
                    ),
                  ),
                ),
              ],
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
    required this.canWrite,
    required this.onDocumentsChanged,
  });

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
      emptyMessage: DocumentCenterStrings.noDocuments,
      itemBuilder: (_, index) {
        final document = documents[index];
        return DocumentCard(
          document: document,
          uploadForTeamMember: !document.hasLatestDocument,
          canUpload: canWrite,
          dateLabel: documentCenterDateLabel(context, document),
          onView: document.hasSubmission
              ? () => _openReview(context, controller, document)
              : null,
          onUploaded: () async {
            await Future.wait([
              controller.load(silent: true),
              onDocumentsChanged(),
            ]);
          },
        );
      },
    );
  }

  Future<void> _openReview(
    BuildContext context,
    DocumentCenterController<List<ComplianceDocument>> controller,
    ComplianceDocument document,
  ) async {
    await DocumentCenterReviewScreen.open(
      context,
      assignment: document,
      canManage: true,
      canWrite: canWrite,
      onDocumentsChanged: onDocumentsChanged,
    );
    if (context.mounted) await controller.load(silent: true);
  }
}
