import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/custom_functions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_gradient_action_button.dart';
import '../../../../core/widgets/app_listing_search_bar.dart';
import '../../../../core/widgets/app_listing_tabs.dart';
import '../../../../core/widgets/app_selection_sheet.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../../../core/widgets/fast_circular_progress.dart';
import '../../../seat_profile/domain/usecases/get_seat_profiles_usecase.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../../domain/repositories/learning_track_repository.dart';
import '../learning_track_strings.dart';
import '../providers/learning_track_lms_controller.dart';
import 'learning_track_form_fields.dart';
import 'learning_track_lesson_thumbnail.dart';

class LearningTrackLmsSheet extends StatelessWidget {
  const LearningTrackLmsSheet._({required this.onPreviewLesson});

  final ValueChanged<LearningTrackLesson> onPreviewLesson;

  static Future<List<LearningTrackLesson>?> show(
    BuildContext context, {
    required LearningTrackRepository repository,
    required GetSeatProfilesUseCase getSeatProfiles,
    required LearningTrackOption? initialSeat,
    required Set<String> addedIds,
    required ValueChanged<LearningTrackLesson> onPreviewLesson,
  }) => showModalBottomSheet<List<LearningTrackLesson>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ChangeNotifierProvider(
      create: (_) => LearningTrackLmsController(
        repository,
        getSeatProfiles,
        initialSeat: initialSeat,
        addedIds: addedIds,
      )..loadLessons(),
      child: LearningTrackLmsSheet._(onPreviewLesson: onPreviewLesson),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LearningTrackLmsController>();
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return AppSelectionSheet(
      heightFactor: 0.92,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFilterSheetHeader(
            title: LearningTrackStrings.lmsDrive,
            onClose: () => Navigator.pop(context),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: _PickerControls(
              controller: controller,
              onFilter: () => _filter(context, controller),
            ),
          ),
          Expanded(
            child: _LessonResults(
              controller: controller,
              onPreviewLesson: onPreviewLesson,
            ),
          ),
          if (!keyboardVisible)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: AppGradientActionButton(
                label: LearningTrackStrings.addSelectedLessons(
                  controller.selectedCount,
                ),
                borderRadius: 12,
                onTap: controller.selectedCount == 0
                    ? null
                    : () => Navigator.pop(context, controller.selected),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _filter(
    BuildContext context,
    LearningTrackLmsController controller,
  ) async {
    FocusScope.of(context).unfocus();
    final filters = await showModalBottomSheet<LearningTrackLmsFilters>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChangeNotifierProvider(
        create: (_) => LearningTrackLmsFilterController(controller)..load(),
        child: const _LmsFilterSheet(),
      ),
    );
    if (filters != null && context.mounted) controller.applyFilters(filters);
  }
}

class _PickerControls extends StatelessWidget {
  const _PickerControls({required this.controller, required this.onFilter});

  final LearningTrackLmsController controller;
  final VoidCallback onFilter;

  @override
  Widget build(BuildContext context) {
    final filters = controller.filters;
    final path = [
      filters.seat?.title,
      filters.category?.title,
      filters.description?.title,
    ].whereType<String>().join(' › ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        AppListingTabs(
          maxLabelLines: 2,
          tabs: [
            (
              title: LearningTrackStrings.seatLessons,
              isSelected: !controller.general,
              onTap: () => controller.selectGeneral(false),
            ),
            (
              title: LearningTrackStrings.generalLessons,
              isSelected: controller.general,
              onTap: () => controller.selectGeneral(true),
            ),
          ],
        ),
        AppListingSearchBar(
          controller: controller.searchController,
          hintText: LearningTrackStrings.searchLessons,
          onChanged: controller.search,
          onClearTap: controller.clearSearch,
          onFilterTap: controller.general ? null : onFilter,
          filterTooltip: LearningTrackStrings.filters,
        ),
        if (!controller.general &&
            path.isNotEmpty &&
            MediaQuery.viewInsetsOf(context).bottom == 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: AppTextView.body3(
              path,
              color: AppColors.textSecondary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }
}

class _LessonResults extends StatelessWidget {
  const _LessonResults({
    required this.controller,
    required this.onPreviewLesson,
  });

  final LearningTrackLmsController controller;
  final ValueChanged<LearningTrackLesson> onPreviewLesson;

  @override
  Widget build(BuildContext context) {
    if (controller.loadingLessons) {
      return const Center(child: FastCircularProgressIndicator());
    }
    if (controller.lessonsError) {
      return _LmsMessage(
        message: LearningTrackStrings.lessonsFailed,
        onRetry: controller.loadLessons,
      );
    }
    final lessons = controller.lessons;
    if (lessons.isEmpty) {
      return _LmsMessage(
        message: controller.hasSearch
            ? LearningTrackStrings.noMatchingLessons
            : LearningTrackStrings.noLessons,
      );
    }

    // Build a row at a time so wrapped titles and warnings can grow the grid.
    return ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      itemCount: (lessons.length + 1) ~/ 2,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final first = index * 2;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Expanded(child: _buildCard(context, lessons[first])),
            if (first + 1 < lessons.length)
              Expanded(child: _buildCard(context, lessons[first + 1]))
            else
              const Spacer(),
          ],
        );
      },
    );
  }

  Widget _buildCard(BuildContext context, LearningTrackLesson lesson) =>
      _LmsLessonCard(
        key: ValueKey(lesson.id),
        lesson: lesson,
        added: controller.isAdded(lesson.id),
        selected: controller.isSelected(lesson.id),
        onPreview: () => onPreviewLesson(lesson),
        onToggle: controller.canSelectLesson(lesson)
            ? () {
                FocusScope.of(context).unfocus();
                controller.toggleLesson(lesson);
              }
            : null,
      );
}

class _LmsLessonCard extends StatelessWidget {
  const _LmsLessonCard({
    super.key,
    required this.lesson,
    required this.added,
    required this.selected,
    required this.onPreview,
    required this.onToggle,
  });

  final LearningTrackLesson lesson;
  final bool added;
  final bool selected;
  final VoidCallback onPreview;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final title = _lessonTitle(lesson);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        _LmsLessonThumbnail(
          title: title,
          lesson: lesson,
          checked: added || selected,
          onToggle: onToggle,
        ),
        _buildDetails(title),
      ],
    );
  }

  Widget _buildDetails(String title) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      IconButton(
        tooltip: LearningTrackStrings.viewLesson,
        onPressed: onPreview,
        alignment: Alignment.topCenter,
        padding: const EdgeInsets.only(top: 2),
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        icon: const Icon(Icons.play_lesson_outlined, size: 20),
        color: AppColors.textPrimary,
      ),
      Expanded(
        child: InkWell(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                AppTextView.body2(
                  title,
                  color: AppColors.textPrimary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                AppTextView.body3(
                  LearningTrackStrings.duration(lesson.duration),
                  color: AppColors.textSecondary,
                ),
                if (added)
                  const AppTextView.body3(
                    LearningTrackStrings.lessonAdded,
                    color: AppColors.textSecondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

class _LmsLessonThumbnail extends StatelessWidget {
  const _LmsLessonThumbnail({
    required this.title,
    required this.lesson,
    required this.checked,
    required this.onToggle,
  });

  final String title;
  final LearningTrackLesson lesson;
  final bool checked;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: Stack(
      children: [
        LearningTrackLessonThumbnail(title: title, thumbnail: lesson.thumbnail),
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onToggle,
              canRequestFocus: false,
              excludeFromSemantics: true,
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(child: _LessonThumbnailDetails(lesson: lesson)),
        ),
        PositionedDirectional(top: 0, end: 0, child: _buildSelection()),
      ],
    ),
  );

  Widget _buildSelection() => SizedBox.square(
    dimension: 48,
    child: Checkbox(
      value: checked,
      semanticLabel: title,
      onChanged: onToggle == null ? null : (_) => onToggle!(),
      shape: const CircleBorder(),
      side: BorderSide(
        color: onToggle == null ? AppColors.grey1 : AppColors.lightGrey2,
        width: 1.5,
      ),
      checkColor: AppColors.textPrimary,
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (!states.contains(WidgetState.selected)) {
          return AppColors.hex40000000;
        }
        return states.contains(WidgetState.disabled)
            ? AppColors.grey2
            : AppColors.purple1;
      }),
    ),
  );
}

class _LessonThumbnailDetails extends StatelessWidget {
  const _LessonThumbnailDetails({required this.lesson});

  final LearningTrackLesson lesson;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (lesson.milestone case final days? when days > 0)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 42),
            child: _LessonBadge(label: LearningTrackStrings.finishInDays(days)),
          ),
        Expanded(
          child: lesson.hasQuizQuestions
              ? const SizedBox.shrink()
              : const _LessonQuizWarning(),
        ),
        if (lesson.learningTrackCount > 0)
          _LessonBadge(
            label: LearningTrackStrings.usedInTracks(lesson.learningTrackCount),
            filled: true,
          ),
      ],
    ),
  );
}

class _LessonQuizWarning extends StatelessWidget {
  const _LessonQuizWarning();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: constraints.maxWidth),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.hex111317.withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: AppTextView.body4(
                LearningTrackStrings.lessonNoQuizQuestions,
                color: AppColors.hexff7d7d,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _LessonBadge extends StatelessWidget {
  const _LessonBadge({required this.label, this.filled = false});

  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: filled ? AppColors.purple1 : AppColors.hexf0e9ff,
      border: Border.all(color: AppColors.secondaryColor),
      borderRadius: BorderRadius.circular(20),
    ),
    child: AppTextView.body4(
      label,
      color: filled ? AppColors.textPrimary : AppColors.purple1,
      fontWeight: FontWeight.w600,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

class _LmsFilterSheet extends StatelessWidget {
  const _LmsFilterSheet();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LearningTrackLmsFilterController>();
    final draft = controller.draft;
    const allSeats = LearningTrackOption(
      '',
      AppStrings.trainingLibraryAllSeats,
    );
    const allCategories = LearningTrackOption(
      '',
      LearningTrackStrings.allCategories,
    );
    const allDescriptions = LearningTrackOption(
      '',
      LearningTrackStrings.allDescriptions,
    );
    return AppSelectionSheet(
      heightFactor: 0.72,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFilterSheetHeader(
            title: LearningTrackStrings.filters,
            onClose: () => Navigator.pop(context),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              children: [
                LearningTrackSeatField(
                  seats: [allSeats, ...controller.seats],
                  value: draft.seat ?? allSeats,
                  onChanged: controller.loading && controller.seats.isEmpty
                      ? null
                      : controller.selectSeat,
                ),
                const SizedBox(height: 12),
                LearningTrackChoiceField(
                  label: LearningTrackStrings.category,
                  value: draft.category ?? allCategories,
                  options: [
                    allCategories,
                    ...controller.categories.map(
                      (category) =>
                          LearningTrackOption(category.id, category.title),
                    ),
                  ],
                  onChanged: controller.categories.isEmpty
                      ? null
                      : controller.selectCategory,
                ),
                const SizedBox(height: 12),
                LearningTrackChoiceField(
                  label: LearningTrackStrings.description,
                  value: draft.description ?? allDescriptions,
                  options: [
                    allDescriptions,
                    ...controller.descriptions.map(
                      (description) =>
                          LearningTrackOption(description.id, description.name),
                    ),
                  ],
                  onChanged: controller.descriptions.isEmpty
                      ? null
                      : controller.selectDescription,
                ),
                SwitchListTile.adaptive(
                  title: const AppTextView.body(
                    LearningTrackStrings.sortMilestone,
                    color: AppColors.textPrimary,
                  ),
                  contentPadding: EdgeInsets.zero,
                  value: draft.sortByMilestone,
                  onChanged: controller.sortByMilestone,
                ),
                if (controller.loading)
                  const Center(
                    child: FastCircularProgressIndicator(width: 18, height: 18),
                  ),
                if (controller.error)
                  _LmsMessage(
                    message: LearningTrackStrings.lessonFiltersFailed,
                    onRetry: controller.load,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: AppButton(
              text: AppStrings.done,
              minimumHeight: 44,
              onPressed: () => Navigator.pop(context, draft),
            ),
          ),
        ],
      ),
    );
  }
}

class LearningTrackLessonTile extends StatelessWidget {
  const LearningTrackLessonTile({super.key, required this.lesson, this.onTap});

  final LearningTrackLesson lesson;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final thumbnail = CustomFunctions.resolveImageUrl(lesson.thumbnail);
    return Material(
      color: AppColors.cardBg,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.only(
          left: 8,
          right: 4,
          top: 4,
          bottom: 4,
        ),
        horizontalTitleGap: 10,
        onTap: onTap,
        leading: SizedBox(
          width: 54,
          height: 40,
          child: thumbnail == null
              ? const _LessonFallback()
              : ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    thumbnail,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const _LessonFallback(),
                  ),
                ),
        ),
        title: AppTextView.body(
          _lessonTitle(lesson),
          color: AppColors.textPrimary,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: AppTextView.body3(
          LearningTrackStrings.lessonDetails(
            lesson.duration,
            lesson.questionCount,
          ),
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

String _lessonTitle(LearningTrackLesson lesson) => lesson.title.isEmpty
    ? LearningTrackStrings.lessonTitleFallback
    : lesson.title;

class _LessonFallback extends StatelessWidget {
  const _LessonFallback();

  @override
  Widget build(BuildContext context) => const Icon(
    Icons.ondemand_video_outlined,
    color: AppColors.secondaryColor,
  );
}

class _LmsMessage extends StatelessWidget {
  const _LmsMessage({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextView.body(
            message,
            color: AppColors.textSecondary,
            textAlign: TextAlign.center,
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text(LearningTrackStrings.retry),
            ),
        ],
      ),
    ),
  );
}
