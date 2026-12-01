import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/managers/app_manager.dart';
import '../../../../core/navigation/app_menu_type.dart';
import '../../../../core/preference/app_preference.dart';
import '../../../../core/utils/app_permission_utils.dart';
import '../../../../core/widgets/app_bar_create_action.dart';
import '../../../../core/widgets/app_listing_search_bar.dart';
import '../../../../core/widgets/app_swipe_reveal_action.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../../../core/widgets/drawer_main_screen.dart';
import '../../../../core/widgets/fast_circular_progress.dart';
import '../../../../core/widgets/paid_features_unavailable_dialog.dart';
import '../../data/repositories/learning_track_browse_repository_impl.dart';
import '../../domain/entities/learning_track_browse.dart';
import '../../domain/repositories/learning_track_browse_repository.dart';
import '../../domain/usecases/get_compliance_overview_usecase.dart';
import '../compliance_interaction_theme.dart';
import '../learning_track_strings.dart';
import '../providers/compliance_controller.dart';
import '../providers/compliance_learning_track_controller.dart';
import '../providers/learning_track_browse_controller.dart';
import '../widgets/document_center_widgets.dart';
import '../widgets/learning_track_browse_widgets.dart';
import '../widgets/learning_track_send_sheet.dart';
import 'compliance_learning_track_tab_screen.dart';
import 'learning_track_create_screen.dart';
import 'learning_track_member_screen.dart';

class LearningTrackBrowseScreen extends StatelessWidget {
  const LearningTrackBrowseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final manager = AppManager.instance;
    return ListenableBuilder(
      listenable: manager,
      builder: (context, _) => _buildScope(context, manager),
    );
  }

  Widget _buildScope(BuildContext context, AppManager manager) {
    if (manager.isRefreshingOrganizationContext) {
      return const _TracksScaffold(
        child: Center(child: FastCircularProgressIndicator()),
      );
    }

    final user = manager.currentUser;
    final organization = manager.currentOrganizationId;
    final session = AppPreference.sessionVersion;
    final showTeam = AppPermissionUtils.canViewLearningTrackTeam(user);
    final canCreate = AppPermissionUtils.canCreateLearningTracks(user);

    bool isCurrent() =>
        session == AppPreference.sessionVersion &&
        organization == manager.currentOrganizationId &&
        user?.uuid == manager.currentUser?.uuid &&
        user?.userUuid == manager.currentUser?.userUuid &&
        !manager.isRefreshingOrganizationContext;

    bool canWrite() => isCurrent() && !manager.hasRestrictedBillingStatus;

    final overview = context.read<GetComplianceOverviewUseCase>();
    return MultiProvider(
      key: ValueKey((
        organization,
        session,
        user?.uuid,
        user?.userUuid,
        showTeam,
      )),
      providers: [
        Provider<LearningTrackBrowseRepository>(
          create: (_) =>
              LearningTrackBrowseRepositoryImpl(isCurrent: isCurrent),
        ),
        if (showTeam) ...[
          ChangeNotifierProvider(
            create: (context) => LearningTrackStatusController(
              context.read<LearningTrackBrowseRepository>(),
            )..load(),
          ),
          ChangeNotifierProvider(
            create: (context) => LearningTrackCatalogController(
              context.read<LearningTrackBrowseRepository>(),
            ),
          ),
        ],
        ChangeNotifierProvider(create: (_) => ComplianceController(overview)),
        ChangeNotifierProxyProvider<
          ComplianceController,
          ComplianceLearningTrackController
        >(
          create: (_) => ComplianceLearningTrackController(overview),
          update: (_, controller, tracks) =>
              (tracks ?? ComplianceLearningTrackController(overview))
                ..setTracks(
                  controller.state.overview?.learningTracks ?? const [],
                ),
        ),
      ],
      child: _TracksPages(
        showTeam: showTeam,
        onCanCreate: canCreate,
        canWrite: canWrite,
        canManage: (track) =>
            !track.fromSandbox &&
            AppPermissionUtils.canManageLearningTrackForSeat(
              manager.currentUser,
              seatId: track.seatId,
              departmentId: track.departmentId,
            ),
        canExtend: () => AppPermissionUtils.canExtendLearningTrackDeadline(
          manager.currentUser,
        ),
      ),
    );
  }
}

class _TracksScaffold extends StatelessWidget {
  const _TracksScaffold({required this.child, this.onCreate});

  final Widget child;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) => DrawerMainScreen(
    title: AppStrings.homeLearningTracks,
    selectedMenu: AppMenuType.learningTracks,
    centerTitle: true,
    appBarActions: [
      if (onCreate case final create?)
        AppBarCreateAction(label: LearningTrackStrings.create, onTap: create),
    ],
    child: SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 1),
        child: child,
      ),
    ),
  );
}

class _TracksPages extends StatelessWidget {
  const _TracksPages({
    required this.showTeam,
    required this.onCanCreate,
    required this.canWrite,
    required this.canManage,
    required this.canExtend,
  });

  final bool showTeam;
  final bool onCanCreate;
  final bool Function() canWrite;
  final bool Function(LearningTrackCatalogItem) canManage;
  final bool Function() canExtend;

  @override
  Widget build(BuildContext context) => showTeam
      ? DefaultTabController(length: 3, child: Builder(builder: _buildScaffold))
      : _buildScaffold(context);

  Widget _buildScaffold(BuildContext context) => _TracksScaffold(
    onCreate: onCanCreate ? () => _openEditor(context) : null,
    child: showTeam
        ? Column(
            children: [
              const DocumentCenterTabBar(
                labels: [
                  LearningTrackStrings.status,
                  LearningTrackStrings.catalog,
                  LearningTrackStrings.mine,
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(
                  children: [
                    _KeepTrackTab(
                      child: _StatusTab(
                        onOpen: (member) => _openMember(context, member),
                      ),
                    ),
                    _KeepTrackTab(
                      child: _CatalogTab(
                        onEdit: (track) => _openEditor(context, track: track),
                        onSend: (track) => _send(context, track),
                        canManage: canManage,
                      ),
                    ),
                    const _KeepTrackTab(
                      child: ComplianceLearningTrackTabScreen(),
                    ),
                  ],
                ),
              ),
            ],
          )
        : const ComplianceLearningTrackTabScreen(),
  );

  Future<void> _openEditor(
    BuildContext context, {
    LearningTrackCatalogItem? track,
  }) async {
    final manager = AppManager.instance;
    final repositoryCanWrite = track == null
        ? () => AppPermissionUtils.canCreateLearningTracks(manager.currentUser)
        : () => canManage(track);
    if (track == null && (!canWrite() || !repositoryCanWrite())) return;

    var changed = false;
    await Navigator.of(context).push<void>(
      complianceThemedRoute<void>(
        context,
        builder: (_) => LearningTrackCreateScreen(
          subordinateSeatsOnly:
              track == null &&
              !AppPermissionUtils.canManageLearningTrackSeats(
                manager.currentUser,
              ),
          trackId: track?.id,
          readOnly: track != null && !canManage(track),
          canWrite: () => canWrite() && repositoryCanWrite(),
          onChanged: () => changed = true,
        ),
      ),
    );
    if (!changed || !context.mounted) return;
    if (track == null) DefaultTabController.maybeOf(context)?.animateTo(1);
    await _refresh(context);
  }

  void _openMember(BuildContext context, LearningTrackMember member) {
    final repository = context.read<LearningTrackBrowseRepository>();
    Navigator.of(context).push<void>(
      complianceThemedRoute<void>(
        context,
        builder: (_) => LearningTrackMemberScreen(
          member: member,
          repository: repository,
          canWrite: () =>
              canWrite() &&
              AppPermissionUtils.canViewLearningTrackTeam(
                AppManager.instance.currentUser,
              ),
          canExtend: canExtend,
          onChanged: () {
            if (context.mounted) _refresh(context);
          },
        ),
      ),
    );
  }

  Future<void> _send(
    BuildContext context,
    LearningTrackCatalogItem track,
  ) async {
    if (showBillingRestrictionIfNeeded(context) ||
        !canWrite() ||
        !canManage(track)) {
      return;
    }
    final sent = await showLearningTrackSendSheet(
      context,
      repository: context.read<LearningTrackBrowseRepository>(),
      track: track,
      canWrite: () => canWrite() && canManage(track),
    );
    if (!sent || !context.mounted) return;
    await _refresh(context);
  }

  Future<void> _refresh(BuildContext context) async {
    final mine = context.read<ComplianceController>();
    final mySearch = context.read<ComplianceLearningTrackController>();
    final status = context.read<LearningTrackStatusController?>();
    final catalog = context.read<LearningTrackCatalogController?>();
    await Future.wait([
      if (status != null) status.load(),
      if (catalog != null) catalog.refreshIfVisited(),
      if (mine.state.overview != null) mine.refreshCurrentTab(),
    ]);
    if (context.mounted) await mySearch.refreshSearch(forceRefresh: true);
  }
}

class _KeepTrackTab extends StatefulWidget {
  const _KeepTrackTab({required this.child});

  final Widget child;

  @override
  State<_KeepTrackTab> createState() => _KeepTrackTabState();
}

class _KeepTrackTabState extends State<_KeepTrackTab>
    with AutomaticKeepAliveClientMixin<_KeepTrackTab> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _StatusTab extends StatelessWidget {
  const _StatusTab({required this.onOpen});

  final ValueChanged<LearningTrackMember> onOpen;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LearningTrackStatusController>();
    final members = controller.members;
    final status = controller.status;
    return LearningTrackBrowseList(
      reload: controller.load,
      loading: controller.loading,
      error: controller.error,
      emptyMessage: LearningTrackStrings.noTeam,
      itemCount: members.length,
      header: Column(
        spacing: 12,
        children: [
          if (status != null)
            _StatusSummary(status: status, controller: controller),
          AppListingSearchBar(
            controller: controller.searchController,
            hintText: LearningTrackStrings.searchTeam,
            onChanged: controller.search,
            showClearButton: true,
            onClearTap: () {
              controller.searchController.clear();
              controller.search('');
            },
            filterTooltip: LearningTrackStrings.status,
            onFilterTap: () =>
                showLearningTrackStatusFilter(context, controller),
          ),
        ],
      ),
      itemBuilder: (_, index) => _MemberCard(
        member: members[index],
        onTap: () => onOpen(members[index]),
      ),
    );
  }
}

class _StatusSummary extends StatelessWidget {
  const _StatusSummary({required this.status, required this.controller});

  final LearningTrackTeamStatus status;
  final LearningTrackStatusController controller;

  @override
  Widget build(BuildContext context) {
    final stats = [
      (
        'compliant',
        LearningTrackStrings.compliant,
        status.compliant,
        AppColors.green1,
      ),
      (
        'non compliant',
        LearningTrackStrings.nonCompliant,
        status.nonCompliant,
        AppColors.hexff7d7d,
      ),
      (
        'pending',
        LearningTrackStrings.pending,
        status.pending,
        AppColors.lightPurple1,
      ),
    ];
    return Row(
      spacing: 6,
      children: stats
          .map((stat) {
            final (filter, label, count, color) = stat;
            final selected = controller.filter == filter;
            return Expanded(
              child: Semantics(
                selected: selected,
                button: true,
                child: Material(
                  color: AppColors.surfaceDark,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => controller.filterBy(selected ? null : filter),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 10,
                      ),
                      child: Column(
                        children: [
                          AppTextView.body2(
                            LearningTrackStrings.countOfTeam(
                              count,
                              status.total,
                            ),
                            color: color,
                            fontWeight: FontWeight.w700,
                            textAlign: TextAlign.center,
                          ),
                          AppTextView.body3(
                            label,
                            color: AppColors.textPrimary,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          })
          .toList(growable: false),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.member, required this.onTap});

  final LearningTrackMember member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = member.name.isEmpty
        ? LearningTrackStrings.unknownMember
        : member.name;
    return Material(
      color: AppColors.surfaceDark,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: DocumentCenterMemberAvatar(
          name: name,
          imageUrl: member.imageUrl,
          fallbackBackgroundColor: AppColors.hex51597a,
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
              LearningTrackMemberStatusChip(member.status),
              AppTextView.body3(
                LearningTrackStrings.nonComplianceCount(
                  member.nonCompliantCount,
                ),
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
        trailing: const Tooltip(
          message: LearningTrackStrings.viewAll,
          child: Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _CatalogTab extends StatefulWidget {
  const _CatalogTab({
    required this.onEdit,
    required this.onSend,
    required this.canManage,
  });

  final ValueChanged<LearningTrackCatalogItem> onEdit;
  final ValueChanged<LearningTrackCatalogItem> onSend;
  final bool Function(LearningTrackCatalogItem) canManage;

  @override
  State<_CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<_CatalogTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LearningTrackCatalogController>().open();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LearningTrackCatalogController>();
    final tracks = controller.items;
    return LearningTrackBrowseList(
      reload: controller.load,
      loading: controller.loading,
      error: controller.error,
      itemCount: tracks.length,
      emptyMessage: LearningTrackStrings.noCatalog,
      loadingMore: controller.loadingMore,
      loadMore: controller.hasNextPage ? controller.loadMore : null,
      header: AppListingSearchBar(
        controller: controller.searchController,
        hintText: LearningTrackStrings.searchTrack,
        focusedBorderColor: AppColors.secondaryColor,
        onChanged: controller.search,
        showClearButton: true,
        onClearTap: () {
          controller.searchController.clear();
          controller.search('');
        },
        filterTooltip: LearningTrackStrings.filters,
        onFilterTap: () => showLearningTrackCatalogFilter(context, controller),
      ),
      itemBuilder: (_, index) {
        final track = tracks[index];
        final canEdit = widget.canManage(track);
        return _CatalogCard(
          key: ValueKey(track.id),
          track: track,
          onEdit: canEdit ? () => widget.onEdit(track) : null,
          onSend:
              canEdit &&
                  track.seatId.isNotEmpty &&
                  track.schedule == 'no_automation'
              ? () => widget.onSend(track)
              : null,
        );
      },
    );
  }
}

class _CatalogCard extends StatelessWidget {
  const _CatalogCard({
    super.key,
    required this.track,
    this.onEdit,
    this.onSend,
  });

  final LearningTrackCatalogItem track;
  final VoidCallback? onEdit;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final edit = onEdit;
    final send = onSend;
    final card = _buildTile();
    if (edit == null && send == null) return card;

    return Semantics(
      customSemanticsActions: {
        if (edit != null)
          const CustomSemanticsAction(label: LearningTrackStrings.editTrack):
              edit,
        if (send != null)
          const CustomSemanticsAction(label: LearningTrackStrings.assign): send,
      },
      child: AppSwipeRevealAction(
        actionWidth: edit != null && send != null ? 138 : 64,
        actionBuilder: (_, close) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            if (edit != null)
              Expanded(
                child: LearningTrackSwipeAction(
                  label: LearningTrackStrings.edit,
                  onTap: () {
                    close();
                    edit();
                  },
                ),
              ),
            if (send != null)
              Expanded(
                child: LearningTrackSwipeAction(
                  label: LearningTrackStrings.assign,
                  onTap: () {
                    close();
                    send();
                  },
                ),
              ),
          ],
        ),
        child: card,
      ),
    );
  }

  Widget _buildTile() {
    final radius = BorderRadius.circular(14);
    final name = track.name.isEmpty
        ? LearningTrackStrings.detailTitle
        : track.name;
    return ExpansionTile(
      key: PageStorageKey(track.id),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: AppColors.secondaryColor.withValues(alpha: 0.3),
        ),
      ),
      collapsedShape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: AppColors.fieldBorder.withValues(alpha: 0.16)),
      ),
      clipBehavior: Clip.antiAlias,
      backgroundColor: AppColors.surfaceDark,
      collapsedBackgroundColor: AppColors.surfaceDark,
      iconColor: AppColors.secondaryColor,
      collapsedIconColor: AppColors.textSecondary,
      minTileHeight: 64,
      tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      title: AppTextView.body2(
        name,
        color: AppColors.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
      subtitle: track.seatTitle.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 2),
              child: AppTextView.body3(
                track.seatTitle,
                color: AppColors.textSecondary,
              ),
            ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      children: [_CatalogDetails(track: track)],
    );
  }
}

class _CatalogDetails extends StatelessWidget {
  const _CatalogDetails({required this.track});

  final LearningTrackCatalogItem track;

  @override
  Widget build(BuildContext context) {
    final schedule =
        LearningTrackStrings.triggers[track.schedule] ?? track.schedule;
    final scheduleColor = switch (track.schedule) {
      'on_hire_date' => AppColors.orange1,
      'no_automation' => AppColors.hex3cc4f4,
      _ => AppColors.lightPurple1,
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceDark3,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (schedule.isNotEmpty) ...[
              Row(
                spacing: 12,
                children: [
                  const Expanded(
                    child: AppTextView.body3(
                      LearningTrackStrings.startOn,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: AppTextView.body3(
                      schedule,
                      color: scheduleColor,
                      fontWeight: FontWeight.w600,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
              Divider(
                height: 20,
                thickness: 1,
                color: AppColors.fieldBorder.withValues(alpha: 0.18),
              ),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Expanded(
                  child: _CatalogField(
                    label: LearningTrackStrings.deadline,
                    value: LearningTrackStrings.finishInDays(
                      track.daysToComplete,
                    ),
                  ),
                ),
                Expanded(
                  child: _CatalogField(
                    label: LearningTrackStrings.trackLength,
                    value: LearningTrackStrings.duration(track.duration),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogField extends StatelessWidget {
  const _CatalogField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 3,
    children: [
      AppTextView.body3(label, color: AppColors.textSecondary),
      AppTextView.body2(
        value,
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    ],
  );
}
