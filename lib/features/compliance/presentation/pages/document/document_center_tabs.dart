import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_strings.dart';
import '../../../../../core/managers/app_manager.dart';
import '../../../../../core/preference/app_preference.dart';
import '../../../../../core/utils/app_permission_utils.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../../core/widgets/app_text_view.dart';
import '../../../../../core/widgets/fast_circular_progress.dart';
import '../../../../../core/widgets/paid_features_unavailable_dialog.dart';
import '../../../data/repositories/document_center_repository_impl.dart';
import '../../../domain/entities/compliance_document.dart';
import '../../../domain/entities/document_center.dart';
import '../../../domain/repositories/document_center_repository.dart';
import '../../../domain/usecases/get_compliance_documents_usecase.dart';
import '../../../domain/usecases/pick_compliance_document_file_usecase.dart';
import '../../../domain/usecases/upload_compliance_document_usecase.dart';
import '../../document_center_strings.dart';
import '../../providers/compliance_document_controller.dart';
import '../../providers/document_center_controller.dart';
import '../../widgets/document_card.dart';
import '../../widgets/document_center_widgets.dart';
import 'compliance_document_tab_screen.dart';
import 'document_center_member_screen.dart';
import 'document_center_type_sheet.dart';

class DocumentCenterTabs extends StatelessWidget {
  const DocumentCenterTabs({super.key});

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<AppManager>();
    if (manager.isRefreshingOrganizationContext) {
      return const Center(child: FastCircularProgressIndicator());
    }

    final organization = manager.currentOrganizationId;
    final user = manager.currentUser;
    final session = AppPreference.sessionVersion;
    final showTeam = AppPermissionUtils.canViewDocumentCenterTeam(user);
    final manageAll = AppPermissionUtils.hasOwnerManagementAccess(user);
    final departments = AppPermissionUtils.documentManagementDepartments(user);
    final departmentScope = departments.toList()..sort();
    bool isCurrent() =>
        session == AppPreference.sessionVersion &&
        organization == manager.currentOrganizationId &&
        user?.uuid == manager.currentUser?.uuid &&
        user?.userUuid == manager.currentUser?.userUuid &&
        !manager.isRefreshingOrganizationContext;
    bool canWrite() => isCurrent() && !manager.hasRestrictedBillingStatus;

    return MultiProvider(
      key: ValueKey((
        organization,
        user?.uuid,
        user?.userUuid,
        session,
        showTeam,
        manageAll,
        departmentScope.join(','),
      )),
      providers: [
        ChangeNotifierProvider(create: (_) => DocumentCenterChanges()),
        ChangeNotifierProvider(
          create: (context) => ComplianceDocumentController(
            context.read<GetComplianceDocumentsUseCase>(),
          ),
        ),
        Provider<DocumentCenterRepository>(
          create: (_) => DocumentCenterRepositoryImpl(isCurrent: isCurrent),
        ),
      ],
      child: _DocumentCenterPages(
        showTeam: showTeam,
        manageAll: manageAll,
        departments: departments,
        canWrite: canWrite,
      ),
    );
  }
}

class _DocumentCenterPages extends StatelessWidget {
  const _DocumentCenterPages({
    required this.showTeam,
    required this.manageAll,
    required this.departments,
    required this.canWrite,
  });

  final bool showTeam;
  final bool manageAll;
  final Set<String> departments;
  final bool Function() canWrite;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<DocumentCenterRepository>();
    final changes = context.read<DocumentCenterChanges>();
    final tabs = <({String label, Widget view})>[
      (
        label: DocumentCenterStrings.compliances,
        view: ComplianceDocumentTabScreen(
          onUploaded: () => _refreshDocumentCenter(context),
        ),
      ),
      if (showTeam)
        (
          label: DocumentCenterStrings.team,
          view: ChangeNotifierProvider(
            create: (_) =>
                DocumentCenterListController(repository.teamOverview, changes)
                  ..load(),
            child: _TeamMembersTab(canWrite: canWrite),
          ),
        ),
      (
        label: DocumentCenterStrings.documents,
        view: ChangeNotifierProvider(
          create: (_) => DocumentCenterListController(
            () => _loadCatalog(repository),
            changes,
          )..load(),
          child: _DocumentsTab(
            manageAll: manageAll,
            departments: departments,
            canWrite: canWrite,
          ),
        ),
      ),
      (
        label: DocumentCenterStrings.mine,
        view: ChangeNotifierProvider(
          create: (_) =>
              DocumentCenterListController(repository.myDocuments, changes)
                ..load(),
          child: _MyDocumentsTab(canWrite: canWrite),
        ),
      ),
    ];

    return DefaultTabController(
      length: tabs.length,
      child: Column(
        children: [
          DocumentCenterTabBar(labels: tabs.map((tab) => tab.label).toList()),
          const SizedBox(height: 12),
          Expanded(
            child: TabBarView(
              children: tabs
                  .map((tab) => _KeepDocumentTab(child: tab.view))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Future<_DocumentCatalog> _loadCatalog(
    DocumentCenterRepository repository,
  ) async {
    final documents = await repository.documentTypes();
    final managedSeatIds = <String>{};
    if (!manageAll && departments.isNotEmpty) {
      final seats = await Future.wait(
        departments.map((id) => repository.seats(departmentId: id)),
      );
      managedSeatIds.addAll(
        seats.expand((seats) => seats.map((seat) => seat.id)),
      );
    }
    return (types: documents, managedSeatIds: managedSeatIds);
  }
}

Future<void> _refreshDocumentCenter(BuildContext context) async {
  if (!context.mounted) return;
  final legacy = context.read<ComplianceDocumentController>();
  context.read<DocumentCenterChanges>().refreshLists();
  await legacy.refresh();
}

class _KeepDocumentTab extends StatefulWidget {
  const _KeepDocumentTab({required this.child});

  final Widget child;

  @override
  State<_KeepDocumentTab> createState() => _KeepDocumentTabState();
}

class _KeepDocumentTabState extends State<_KeepDocumentTab>
    with AutomaticKeepAliveClientMixin<_KeepDocumentTab> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _TeamMembersTab extends StatelessWidget {
  const _TeamMembersTab({required this.canWrite});

  final bool Function() canWrite;

  @override
  Widget build(BuildContext context) {
    final controller = context
        .watch<DocumentCenterListController<DocumentCenterOverview>>();
    final overview = controller.data;
    final members =
        overview?.members
            .where(
              (member) =>
                  controller.matchesSearch(member.name) &&
                  documentCenterStatusMatches(member.status, controller.filter),
            )
            .toList() ??
        const <DocumentCenterMember>[];
    return DocumentCenterListing(
      controller: controller,
      header: Column(
        children: [
          if (overview != null) ...[
            _TeamSummary(overview: overview, controller: controller),
            const SizedBox(height: 12),
          ],
          DocumentCenterSearch(
            controller: controller,
            hint: DocumentCenterStrings.searchTeam,
            filterTitle: DocumentCenterStrings.status,
            filters: {
              'compliant': DocumentCenterStrings.compliant,
              'non compliant': DocumentCenterStrings.nonCompliant,
              'pending': DocumentCenterStrings.pending,
              for (final member
                  in overview?.members ?? const <DocumentCenterMember>[])
                if (member.status.isNotEmpty &&
                    !documentCenterStatusMatches(member.status, 'compliant') &&
                    !documentCenterStatusMatches(
                      member.status,
                      'non compliant',
                    ))
                  member.status.replaceAll('_', ' ').toLowerCase():
                      documentCenterStatusLabel(member.status),
            },
          ),
        ],
      ),
      itemCount: members.length,
      emptyMessage: DocumentCenterStrings.noTeam,
      itemBuilder: (_, index) {
        final member = members[index];
        return _TeamMemberCard(
          member: member,
          open: () => _openMember(context, member),
        );
      },
    );
  }

  Future<void> _openMember(
    BuildContext context,
    DocumentCenterMember member,
  ) async {
    final repository = context.read<DocumentCenterRepository>();
    final pick = context.read<PickComplianceDocumentFileUseCase>();
    final upload = context.read<UploadComplianceDocumentUseCase>();
    final overview = context
        .read<DocumentCenterListController<DocumentCenterOverview>>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MultiProvider(
          providers: [
            Provider.value(value: repository),
            Provider.value(value: pick),
            Provider.value(value: upload),
            ChangeNotifierProvider.value(value: overview),
          ],
          child: DocumentCenterMemberScreen(
            member: member,
            canWrite: canWrite,
            onDocumentsChanged: () => _refreshDocumentCenter(context),
          ),
        ),
      ),
    );
  }
}

class _TeamSummary extends StatelessWidget {
  const _TeamSummary({required this.overview, required this.controller});

  final DocumentCenterOverview overview;
  final DocumentCenterListController<DocumentCenterOverview> controller;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        key: 'compliant',
        name: DocumentCenterStrings.compliant,
        count: overview.compliant,
        color: AppColors.green1,
      ),
      (
        key: 'non compliant',
        name: DocumentCenterStrings.nonCompliant,
        count: overview.nonCompliant,
        color: AppColors.hexff7d7d,
      ),
      (
        key: 'pending',
        name: DocumentCenterStrings.pending,
        count: overview.pending,
        color: AppColors.lightPurple1,
      ),
    ];
    return Row(
      spacing: 6,
      children: items
          .map(
            (item) => Expanded(
              child: Semantics(
                button: true,
                selected: controller.filter == item.key,
                child: Material(
                  color: AppColors.surfaceDark,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => controller.selectFilter(
                      controller.filter == item.key ? null : item.key,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 10,
                      ),
                      child: Column(
                        children: [
                          AppTextView.body2(
                            DocumentCenterStrings.countOfTeam(
                              item.count,
                              overview.total,
                            ),
                            color: item.color,
                            fontWeight: FontWeight.w700,
                            textAlign: TextAlign.center,
                          ),
                          AppTextView.body3(
                            item.name,
                            color: AppColors.textPrimary,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}

class _TeamMemberCard extends StatelessWidget {
  const _TeamMemberCard({required this.member, required this.open});

  final DocumentCenterMember member;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final name = member.name.isEmpty
        ? DocumentCenterStrings.unknownMember
        : member.name;
    return Material(
      color: AppColors.surfaceDark,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: open,
        leading: DocumentCenterMemberAvatar(
          name: name,
          imageUrl: member.imageUrl,
        ),
        title: AppTextView.body2(
          name,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DocumentCenterStatusChip(member.status),
              AppTextView.body3(
                DocumentCenterStrings.nonComplianceCount(
                  member.nonCompliantCount,
                ),
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
        trailing: const Tooltip(
          message: DocumentCenterStrings.viewAll,
          child: Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _MyDocumentsTab extends StatelessWidget {
  const _MyDocumentsTab({required this.canWrite});

  final bool Function() canWrite;

  @override
  Widget build(BuildContext context) {
    final controller = context
        .watch<DocumentCenterListController<List<ComplianceDocument>>>();
    final assignments = controller.data ?? const [];
    final filtered = assignments
        .where(
          (document) =>
              controller.matchesSearch(document.title) &&
              (controller.filter == null ||
                  document.seatProfiles.contains(controller.filter)),
        )
        .toList();
    final seats =
        assignments.expand((document) => document.seatProfiles).toSet().toList()
          ..sort();
    return DocumentCenterListing(
      controller: controller,
      header: DocumentCenterSearch(
        controller: controller,
        hint: DocumentCenterStrings.searchMine,
        filterTitle: DocumentCenterStrings.seatProfiles,
        filters: {for (final seat in seats) seat: seat},
      ),
      itemCount: filtered.length,
      emptyMessage: DocumentCenterStrings.noDocuments,
      itemBuilder: (_, index) {
        final document = filtered[index];
        return DocumentCard(
          document: document,
          dateLabel: documentCenterDateLabel(context, document),
          canUpload: canWrite,
          onUploaded: () => _refreshDocumentCenter(context),
        );
      },
    );
  }
}

typedef _DocumentCatalog = ({
  List<DocumentCenterType> types,
  Set<String> managedSeatIds,
});

class _DocumentsTab extends StatelessWidget {
  const _DocumentsTab({
    required this.manageAll,
    required this.departments,
    required this.canWrite,
  });

  final bool manageAll;
  final Set<String> departments;
  final bool Function() canWrite;

  bool get canManage => manageAll || departments.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final controller = context
        .watch<DocumentCenterListController<_DocumentCatalog>>();
    final catalog = controller.data;
    final types = catalog?.types ?? const [];
    final visible = types
        .where(
          (type) =>
              controller.matchesSearch(type.name) &&
              (controller.filter == null ||
                  type.allSeats ||
                  type.seats.any((seat) => seat.id == controller.filter)),
        )
        .toList();
    final seats = {
      for (final type in types)
        for (final seat in type.seats) seat.id: seat.title,
    };
    final orderedSeats = seats.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return DocumentCenterListing(
      controller: controller,
      header: Column(
        spacing: 12,
        children: [
          if (canManage)
            AppButton(
              text: DocumentCenterStrings.create,
              onPressed: () => _edit(context),
            ),
          DocumentCenterSearch(
            controller: controller,
            hint: DocumentCenterStrings.searchTypes,
            filterTitle: DocumentCenterStrings.seatProfiles,
            filters: Map.fromEntries(orderedSeats),
          ),
        ],
      ),
      itemCount: visible.length,
      emptyMessage: DocumentCenterStrings.noTypes,
      itemBuilder: (_, index) {
        final document = visible[index];
        final canEdit =
            manageAll ||
            (!document.allSeats &&
                document.seats.isNotEmpty &&
                document.seats.every(
                  (seat) => catalog!.managedSeatIds.contains(seat.id),
                ));
        return _DocumentTypeCard(
          document: document,
          canManage: canManage && canEdit && document.id.isNotEmpty,
          edit: () => _edit(context, document: document),
          delete: () => _delete(context, controller, document),
        );
      },
    );
  }

  Future<void> _edit(
    BuildContext context, {
    DocumentCenterType? document,
  }) async {
    if (showBillingRestrictionIfNeeded(context) || !canWrite()) return;
    final saved = await showDocumentCenterTypeSheet(
      context,
      repository: context.read<DocumentCenterRepository>(),
      document: document,
      manageAll: manageAll,
      departments: departments,
      canWrite: canWrite,
    );
    if (saved && context.mounted) await _refreshDocumentCenter(context);
  }

  Future<void> _delete(
    BuildContext context,
    DocumentCenterListController<_DocumentCatalog> controller,
    DocumentCenterType document,
  ) async {
    if (showBillingRestrictionIfNeeded(context) || !canWrite()) return;
    final repository = context.read<DocumentCenterRepository>();
    final confirmed = await confirmDocumentCenterDeletion(
      context,
      title: DocumentCenterStrings.deleteType,
      description: DocumentCenterStrings.deleteTypeDescription(document.name),
    );
    if (!confirmed || !context.mounted || !canWrite()) return;
    final didDelete = await controller.save(
      () => repository.deleteType(document.id),
    );
    if (didDelete && context.mounted) await _refreshDocumentCenter(context);
  }
}

enum _DocumentTypeAction { edit, delete }

class _DocumentTypeCard extends StatelessWidget {
  const _DocumentTypeCard({
    required this.document,
    required this.canManage,
    required this.edit,
    required this.delete,
  });

  final DocumentCenterType document;
  final bool canManage;
  final VoidCallback edit;
  final VoidCallback delete;

  @override
  Widget build(BuildContext context) {
    final seats = document.seats.map((seat) => seat.title).join(', ');
    return Material(
      color: AppColors.surfaceDark,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        title: AppTextView.body2(
          document.name,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              AppTextView.body3(
                document.allSeats
                    ? DocumentCenterStrings.allSeats
                    : seats.isEmpty
                    ? DocumentCenterStrings.unassigned
                    : seats,
                color: AppColors.textSecondary,
              ),
              AppTextView.body3(
                document.hasExpiry
                    ? DocumentCenterStrings.expiryRequired
                    : DocumentCenterStrings.noExpiry,
                color: AppColors.lightPurple1,
              ),
            ],
          ),
        ),
        trailing: !canManage
            ? null
            : PopupMenuButton<_DocumentTypeAction>(
                iconColor: AppColors.textSecondary,
                onSelected: (action) => switch (action) {
                  _DocumentTypeAction.edit => edit(),
                  _DocumentTypeAction.delete => delete(),
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _DocumentTypeAction.edit,
                    child: Text(DocumentCenterStrings.edit),
                  ),
                  PopupMenuItem(
                    value: _DocumentTypeAction.delete,
                    child: Text(AppStrings.actionDelete),
                  ),
                ],
              ),
      ),
    );
  }
}
