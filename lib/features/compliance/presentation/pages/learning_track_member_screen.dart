import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/custom_functions.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_dialog_style.dart';
import '../../../../core/widgets/app_swipe_reveal_action.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../../../core/widgets/fast_circular_progress.dart';
import '../../../../core/widgets/paid_features_unavailable_dialog.dart';
import '../../domain/entities/learning_module_detail_track.dart';
import '../../domain/entities/learning_track_browse.dart';
import '../../domain/repositories/learning_track_browse_repository.dart';
import '../learning_track_strings.dart';
import '../providers/learning_track_browse_controller.dart';
import '../widgets/document_center_widgets.dart';
import '../widgets/learning_track_browse_widgets.dart';
import '../widgets/learning_track_card.dart';
import '../widgets/learning_track_results_sheet.dart';

class LearningTrackMemberScreen extends StatelessWidget {
  const LearningTrackMemberScreen({
    super.key,
    required this.member,
    required this.repository,
    required this.canWrite,
    required this.canExtend,
    required this.onChanged,
  });

  final LearningTrackMember member;
  final LearningTrackBrowseRepository repository;
  final bool Function() canWrite;
  final bool Function() canExtend;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) =>
        LearningTrackMemberController(repository, member.id, canWrite)
          ..loadAssignmentsAndRoles(),
    child: _MemberAssignments(
      member: member,
      repository: repository,
      canExtend: canExtend,
      onChanged: onChanged,
    ),
  );
}

class _MemberAssignments extends StatelessWidget {
  const _MemberAssignments({
    required this.member,
    required this.repository,
    required this.canExtend,
    required this.onChanged,
  });

  final LearningTrackMember member;
  final LearningTrackBrowseRepository repository;
  final bool Function() canExtend;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LearningTrackMemberController>();
    final items = controller.items;
    final writeError = controller.writeError;
    return PopScope(
      canPop: controller.activeAssignment == null,
      child: _AssignmentScaffold(
        title: LearningTrackStrings.memberAssignments,
        child: LearningTrackBrowseList(
          reload: controller.loadAssignmentsAndRoles,
          loading: controller.loading,
          error: controller.error,
          emptyMessage: LearningTrackStrings.noAssignments,
          loadingMore: controller.loadingMore,
          loadMore: controller.hasNextPage ? controller.loadMore : null,
          itemCount: items.length,
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              _MemberHeader(member: member, roleLabel: controller.roleLabel),
              if (writeError != null) DocumentCenterMessage(writeError),
            ],
          ),
          itemBuilder: (_, index) =>
              _buildAssignment(context, controller, items[index]),
        ),
      ),
    );
  }

  Widget _buildAssignment(
    BuildContext context,
    LearningTrackMemberController controller,
    LearningTrackModuleDetail track,
  ) {
    final today = DateUtils.dateOnly(DateTime.now());
    final busy = controller.activeAssignment != null;
    final canExtendDeadline =
        canExtend() && controller.latestNewDeadline(track, today) != null;
    final canCancel = controller.canCancel(track);
    final canViewResult =
        track.uuid?.isNotEmpty == true &&
        CustomFunctions.isPassedStatus(track.status);
    final VoidCallback? viewResults = canViewResult
        ? () => _viewResults(context, track)
        : null;
    final card = LearningTrackAssignmentCard(
      track: track,
      onViewResults: viewResults,
      footer: busy && controller.activeAssignment == track.uuid
          ? const SizedBox.square(
              dimension: 24,
              child: FastCircularProgressIndicator(width: 16, height: 16),
            )
          : canExtendDeadline
          ? TextButton(
              onPressed: busy
                  ? null
                  : () => _manage(
                      context,
                      () => _extend(context, controller, track),
                    ),
              child: const Text(LearningTrackStrings.extendDeadline),
            )
          : null,
    );
    if (!canCancel) return card;

    void cancelAssignment() =>
        _manage(context, () => _cancel(context, controller, track));

    return Semantics(
      key: ValueKey(track.uuid),
      customSemanticsActions: {
        if (!busy)
          const CustomSemanticsAction(
            label: LearningTrackStrings.cancelAssignment,
          ): cancelAssignment,
      },
      child: AppSwipeRevealAction(
        isEnabled: !busy,
        actionWidth: 80,
        actionBuilder: (_, close) => LearningTrackSwipeAction(
          label: LearningTrackStrings.cancel,
          color: AppColors.red1,
          onTap: () {
            close();
            cancelAssignment();
          },
        ),
        child: card,
      ),
    );
  }

  Future<void> _manage(
    BuildContext context,
    Future<bool> Function() action,
  ) async {
    if (showBillingRestrictionIfNeeded(context)) return;
    if (await action() && context.mounted) onChanged();
  }

  Future<bool> _cancel(
    BuildContext context,
    LearningTrackMemberController controller,
    LearningTrackModuleDetail track,
  ) async {
    final shouldCancel = await confirmLearningTrackCancellation(context);
    return shouldCancel && context.mounted && await controller.cancel(track);
  }

  Future<bool> _extend(
    BuildContext context,
    LearningTrackMemberController controller,
    LearningTrackModuleDetail track,
  ) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final latest = controller.latestNewDeadline(track, today);
    if (latest == null) return false;
    final chosen = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: latest,
      initialDate: today,
      helpText: LearningTrackStrings.chooseDeadline,
      builder: (context, child) {
        final theme = Theme.of(context);
        return Theme(
          data: theme.copyWith(
            colorScheme:
                ColorScheme.fromSeed(
                  seedColor: AppColors.secondaryColor,
                  brightness: Brightness.dark,
                ).copyWith(
                  surface: AppColors.surfaceDark,
                  onSurface: AppColors.textPrimary,
                  primary: AppColors.secondaryColor,
                ),
            datePickerTheme: theme.datePickerTheme.copyWith(
              shape: AppDialogStyle.shape(radius: 28),
            ),
          ),
          child: child!,
        );
      },
    );
    return chosen != null &&
        context.mounted &&
        canExtend() &&
        await controller.extend(track, chosen);
  }

  void _viewResults(BuildContext context, LearningTrackModuleDetail track) {
    showLearningTrackResultsSheet(
      context,
      title: track.displayName,
      load: () => repository.result(track.uuid!),
    );
  }
}

class _MemberHeader extends StatelessWidget {
  const _MemberHeader({required this.member, required this.roleLabel});

  final LearningTrackMember member;
  final String roleLabel;

  @override
  Widget build(BuildContext context) {
    final name = member.name.isEmpty
        ? LearningTrackStrings.unknownMember
        : member.name;
    final profile = Row(
      spacing: 8,
      children: [
        DocumentCenterMemberAvatar(
          name: name,
          imageUrl: member.imageUrl,
          fallbackBackgroundColor: AppColors.hex51597a,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              AppTextView.body3(roleLabel, color: AppColors.textSecondary),
              AppTextView.body2(
                name,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ],
          ),
        ),
      ],
    );
    final overallStatus = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 2,
      children: [
        const AppTextView.body3(
          LearningTrackStrings.overallStatus,
          color: AppColors.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          textAlign: TextAlign.end,
        ),
        LearningTrackMemberStatusChip(member.status, compact: true),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lightGrey1.withValues(alpha: 0.2)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: 12,
          children: [
            Expanded(child: profile),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.45,
              ),
              child: overallStatus,
            ),
          ],
        ),
      ),
    );
  }
}

class _AssignmentScaffold extends StatelessWidget {
  const _AssignmentScaffold({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.mainBg,
    appBar: AppBar(
      backgroundColor: AppColors.mainBg,
      foregroundColor: AppColors.textPrimary,
      leadingWidth: 40,
      leading: const AppBackButton(),
      centerTitle: true,
      title: AppTextView.body1(
        title,
        color: AppColors.secondaryColor,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
    body: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(8, 0, 8, 0),
      child: child,
    ),
  );
}
