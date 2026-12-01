import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/widgets/app_gradient_action_button.dart';
import '../../../../core/widgets/app_swipe_reveal_action.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../compliance_interaction_theme.dart';
import '../learning_track_strings.dart';
import '../providers/learning_track_draft_controller.dart';
import 'learning_track_browse_widgets.dart';
import 'learning_track_form_fields.dart';
import 'learning_track_lms_sheet.dart';

class LearningTrackDetailsForm extends StatelessWidget {
  const LearningTrackDetailsForm({
    super.key,
    required this.controller,
    required this.fieldKeys,
    required this.onViewExisting,
  });

  static final _triggers = LearningTrackStrings.triggers.entries
      .map((entry) => LearningTrackOption(entry.key, entry.value))
      .toList(growable: false);

  final LearningTrackDraftController controller;
  final Map<LearningTrackDetailField, GlobalKey> fieldKeys;
  final ValueChanged<LearningTrackOption> onViewExisting;

  @override
  Widget build(BuildContext context) {
    final enabled = !controller.busy && !controller.readOnly;
    final canChooseSeat =
        enabled && !controller.saved && controller.seats.isNotEmpty;
    final trigger = _triggers
        .where((option) => option.id == controller.trigger)
        .firstOrNull;

    return Column(
      spacing: 10,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LearningTrackTextField(
          key: fieldKeys[LearningTrackDetailField.name],
          label: LearningTrackStrings.name,
          controller: controller.name,
          error: controller.nameError,
          maxLength: LearningTrackDraftController.maxNameLength,
          compact: true,
          textInputAction: TextInputAction.next,
          onChanged: enabled ? (_) => controller.markChanged() : null,
        ),
        LearningTrackSeatField(
          key: fieldKeys[LearningTrackDetailField.seat],
          seats: controller.seats,
          value: controller.seat,
          error: controller.seatError,
          compact: true,
          onChanged: canChooseSeat ? controller.selectSeat : null,
        ),
        if (controller.seats.isEmpty && controller.seat == null)
          const AppTextView.body3(
            LearningTrackStrings.noSeats,
            color: AppColors.textSecondary,
          ),
        LearningTrackChoiceField(
          key: fieldKeys[LearningTrackDetailField.trigger],
          label: LearningTrackStrings.trigger,
          hint: LearningTrackStrings.chooseTrigger,
          options: _triggers,
          value: trigger,
          error: controller.triggerError,
          compact: true,
          isLoading: controller.checkingSchedules,
          onChanged: enabled
              ? (option) => controller.selectTrigger(option.id)
              : null,
        ),
        if (controller.trigger != null &&
            (controller.scheduleError || controller.conflictingTrack != null))
          _ScheduleFeedback(
            controller: controller,
            onViewExisting: onViewExisting,
          ),
        _buildCompletionFields(enabled),
      ],
    );
  }

  Widget _buildCompletionFields(bool enabled) {
    final days = LearningTrackTextField(
      key: fieldKeys[LearningTrackDetailField.days],
      label: LearningTrackStrings.days,
      controller: controller.days,
      hint: LearningTrackStrings.daysHint,
      error: controller.daysError,
      numeric: true,
      maxNumericValue: LearningTrackDraftController.maxDaysToFinish,
      compact: true,
      textInputAction: TextInputAction.next,
      onChanged: enabled ? (_) => controller.markChanged() : null,
    );
    final percentage = LearningTrackTextField(
      key: fieldKeys[LearningTrackDetailField.percentage],
      label: LearningTrackStrings.percentage,
      controller: controller.passingPercentage,
      hint: LearningTrackStrings.percentageHint,
      suffix: LearningTrackStrings.percentSign,
      error: controller.percentageError,
      numeric: true,
      compact: true,
      textInputAction: TextInputAction.done,
      onChanged: enabled ? (_) => controller.markChanged() : null,
    );
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth >=
              20 * MediaQuery.textScalerOf(context).scale(14)
          ? Row(
              spacing: 10,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: days),
                Expanded(child: percentage),
              ],
            )
          : Column(
              spacing: 10,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [days, percentage],
            ),
    );
  }
}

class _ScheduleFeedback extends StatelessWidget {
  const _ScheduleFeedback({
    required this.controller,
    required this.onViewExisting,
  });

  final LearningTrackDraftController controller;
  final ValueChanged<LearningTrackOption> onViewExisting;

  @override
  Widget build(BuildContext context) {
    final conflict = controller.conflictingTrack;
    if (conflict != null) {
      return _ScheduleConflictCard(
        onViewExisting: controller.busy ? null : () => onViewExisting(conflict),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppTextView.body3(
          LearningTrackStrings.schedulesFailed,
          color: AppColors.textSecondary,
        ),
        TextButton(
          onPressed: controller.busy ? null : controller.checkSchedules,
          child: const Text(LearningTrackStrings.retry),
        ),
      ],
    );
  }
}

class _ScheduleConflictCard extends StatelessWidget {
  const _ScheduleConflictCard({required this.onViewExisting});

  static const _surface = Color(0xFF512729);
  static const _border = Color(0xFF9E7475);
  static const _foreground = Color(0xFFFFE6E5);

  final VoidCallback? onViewExisting;

  @override
  Widget build(BuildContext context) => Material(
    color: _surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: _border, width: 1.25),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppTextView.body(
            LearningTrackStrings.scheduleExists,
            color: _foreground,
            fontSize: 16,
            height: 1.25,
          ),
          InkWell(
            onTap: onViewExisting,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    Flexible(
                      child: AppTextView.body(
                        LearningTrackStrings.viewExisting,
                        color: _foreground,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 20,
                      color: _foreground,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class LearningTrackContentList extends StatelessWidget {
  const LearningTrackContentList({
    super.key,
    required this.controller,
    required this.actionsKey,
    required this.onPreview,
    required this.onPreviewLesson,
    required this.onAddLessons,
    required this.onAddBreak,
    required this.onEditBreak,
  });

  final LearningTrackDraftController controller;
  final Key actionsKey;
  final VoidCallback onPreview;
  final ValueChanged<LearningTrackLesson> onPreviewLesson;
  final VoidCallback onAddLessons;
  final VoidCallback onAddBreak;
  final void Function(int, LearningTrackBreak) onEditBreak;

  @override
  Widget build(BuildContext context) {
    final entries = controller.entries;
    final editable = !controller.readOnly;
    final enabled = editable && !controller.busy;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: AppTextView.body1(
                        LearningTrackStrings.content,
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (entries.isNotEmpty)
                      TextButton.icon(
                        onPressed: controller.busy ? null : onPreview,
                        style: complianceButtonStyle(
                          TextButton.styleFrom(
                            foregroundColor: AppColors.lightPurple1,
                            iconSize: 18,
                          ),
                        ),
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text(LearningTrackStrings.preview),
                      ),
                  ],
                ),
                if (editable)
                  _ContentActions(
                    key: actionsKey,
                    onAddLessons: enabled ? onAddLessons : null,
                    onAddBreak: enabled ? onAddBreak : null,
                  ),
                if (controller.contentError case final error?)
                  AppTextView.body3(error, color: AppColors.hexff7d7d),
              ],
            ),
          ),
        ),
        if (entries.isEmpty && controller.contentError == null)
          const SliverToBoxAdapter(child: _ContentEmpty())
        else if (editable && entries.isNotEmpty)
          SliverReorderableList(
            itemCount: entries.length,
            onReorderItem: controller.reorder,
            itemBuilder: (_, index) => _buildEntry(entries, index, enabled),
          )
        else if (entries.isNotEmpty)
          SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (_, index) => _buildEntry(entries, index, false),
          ),
      ],
    );
  }

  Widget _buildEntry(
    List<LearningTrackEntry> entries,
    int index,
    bool enabled,
  ) {
    final item = entries[index];
    return Padding(
      key: ObjectKey(item),
      padding: const EdgeInsets.only(bottom: 8),
      child: _TrackEntryTile(
        entry: item,
        index: index,
        total: entries.length,
        enabled: enabled,
        onPreviewLesson: controller.busy ? null : onPreviewLesson,
        onEditBreak: (item) => onEditBreak(index, item),
        onMove: (offset) => controller.reorder(index, index + offset),
        onRemove: () => controller.removeEntry(index),
      ),
    );
  }
}

class _ContentActions extends StatelessWidget {
  const _ContentActions({super.key, this.onAddLessons, this.onAddBreak});

  final VoidCallback? onAddLessons;
  final VoidCallback? onAddBreak;

  @override
  Widget build(BuildContext context) {
    final addLesson = AppGradientActionButton(
      label: LearningTrackStrings.addLesson,
      minHeight: 44,
      borderRadius: 12,
      textSize: 14,
      boxShadows: const [],
      onTap: onAddLessons,
    );
    final addBreak = OutlinedButton(
      style: complianceButtonStyle(
        OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          foregroundColor: AppColors.secondaryColor,
          side: const BorderSide(color: AppColors.secondaryColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      onPressed: onAddBreak,
      child: const Text(LearningTrackStrings.addBreak),
    );

    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth < MediaQuery.textScalerOf(context).scale(280)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [addLesson, addBreak],
            )
          : Row(
              spacing: 8,
              children: [
                Expanded(child: addLesson),
                Expanded(child: addBreak),
              ],
            ),
    );
  }
}

class _ContentEmpty extends StatelessWidget {
  const _ContentEmpty();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: AppTextView.body3(
          LearningTrackStrings.noContent,
          color: AppColors.textSecondary,
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
}

enum _EntryAction { preview, edit, up, down, remove }

class _TrackEntryTile extends StatelessWidget {
  const _TrackEntryTile({
    required this.entry,
    required this.index,
    required this.total,
    required this.enabled,
    required this.onPreviewLesson,
    required this.onEditBreak,
    required this.onMove,
    required this.onRemove,
  });

  final LearningTrackEntry entry;
  final int index;
  final int total;
  final bool enabled;
  final ValueChanged<LearningTrackLesson>? onPreviewLesson;
  final ValueChanged<LearningTrackBreak> onEditBreak;
  final ValueChanged<int> onMove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final item = entry;
    final tile = switch (item) {
      LearningTrackLessonEntry(:final lesson) => LearningTrackLessonTile(
        lesson: lesson,
        onTap: onPreviewLesson == null ? null : () => onPreviewLesson!(lesson),
      ),
      LearningTrackBreak(:final title, :final subtitle) => Material(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
          horizontalTitleGap: 10,
          leading: const SizedBox(
            width: 54,
            height: 40,
            child: Icon(Icons.flag_outlined, color: AppColors.secondaryColor),
          ),
          title: AppTextView.body(title, color: AppColors.textPrimary),
          subtitle: AppTextView.body3(
            subtitle,
            color: AppColors.textSecondary,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: enabled ? () => onEditBreak(item) : null,
        ),
      ),
    };
    if (!enabled) return tile;

    return Semantics(
      customSemanticsActions: {
        if (index > 0)
          const CustomSemanticsAction(label: LearningTrackStrings.moveUp): () =>
              onMove(-1),
        if (index < total - 1)
          const CustomSemanticsAction(
            label: LearningTrackStrings.moveDown,
          ): () =>
              onMove(1),
        const CustomSemanticsAction(label: LearningTrackStrings.remove):
            onRemove,
      },
      child: AppSwipeRevealAction(
        actionWidth: 80,
        actionBuilder: (context, close) => LearningTrackSwipeAction(
          label: LearningTrackStrings.actions,
          onTap: () => _showEntryMenu(context, close),
        ),
        child: ReorderableDelayedDragStartListener(
          index: index,
          enabled: total > 1,
          child: tile,
        ),
      ),
    );
  }

  Future<void> _showEntryMenu(BuildContext context, VoidCallback close) async {
    final card = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final topRight = card.localToGlobal(
      card.size.topRight(Offset.zero),
      ancestor: overlay,
    );
    close();
    final action = await showMenu<_EntryAction>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(topRight, topRight + Offset(0, card.size.height)),
        Offset.zero & overlay.size,
      ),
      items: _entryMenuItems(),
    );
    if (action != null && context.mounted) _runAction(action);
  }

  List<PopupMenuEntry<_EntryAction>> _entryMenuItems() => [
    if (entry is LearningTrackLessonEntry)
      const PopupMenuItem(
        value: _EntryAction.preview,
        child: Text(LearningTrackStrings.viewLesson),
      )
    else
      const PopupMenuItem(
        value: _EntryAction.edit,
        child: Text(LearningTrackStrings.editBreak),
      ),
    if (index > 0)
      const PopupMenuItem(
        value: _EntryAction.up,
        child: Text(LearningTrackStrings.moveUp),
      ),
    if (index < total - 1)
      const PopupMenuItem(
        value: _EntryAction.down,
        child: Text(LearningTrackStrings.moveDown),
      ),
    PopupMenuItem(
      value: _EntryAction.remove,
      child: Row(
        spacing: 10,
        children: [
          SvgPicture.asset(
            '${AppStrings.imagePath}delete.svg',
            height: 18,
            width: 18,
            colorFilter: const ColorFilter.mode(
              AppColors.hexff7d7d,
              BlendMode.srcIn,
            ),
          ),
          const Text(LearningTrackStrings.remove),
        ],
      ),
    ),
  ];

  void _runAction(_EntryAction action) {
    switch (action) {
      case _EntryAction.preview:
        onPreviewLesson?.call((entry as LearningTrackLessonEntry).lesson);
      case _EntryAction.edit:
        onEditBreak(entry as LearningTrackBreak);
      case _EntryAction.up:
        onMove(-1);
      case _EntryAction.down:
        onMove(1);
      case _EntryAction.remove:
        onRemove();
    }
  }
}
