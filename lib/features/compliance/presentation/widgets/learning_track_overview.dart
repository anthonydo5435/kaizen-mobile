import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../learning_track_strings.dart';
import '../providers/learning_track_draft_controller.dart';
import 'learning_track_details_card.dart';
import 'learning_track_lesson_thumbnail.dart';

class LearningTrackOverview extends StatelessWidget {
  const LearningTrackOverview({
    super.key,
    required this.controller,
    required this.onPreviewLesson,
  });

  final LearningTrackDraftController controller;
  final ValueChanged<LearningTrackLesson> onPreviewLesson;

  @override
  Widget build(BuildContext context) {
    final entries = controller.entries;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.symmetric(horizontal: 8),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 16),
              child: _TrackInfoCard(controller: controller),
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: AppTextView.body1(
                LearningTrackStrings.content,
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (entries.isEmpty)
            const SliverToBoxAdapter(
              child: AppTextView.body3(
                LearningTrackStrings.noContent,
                color: AppColors.textSecondary,
              ),
            )
          else
            _TrackModuleGrid(
              entries: entries,
              onPreviewLesson: onPreviewLesson,
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ),
    );
  }
}

class _TrackInfoCard extends StatelessWidget {
  const _TrackInfoCard({required this.controller});

  final LearningTrackDraftController controller;

  @override
  Widget build(BuildContext context) {
    final title = controller.name.text;
    final trigger = controller.trigger;
    final days = int.tryParse(controller.days.text);
    final percentage = int.tryParse(controller.passingPercentage.text);
    final fields = [
      if (controller.seat case final seat? when seat.title.isNotEmpty)
        (LearningTrackStrings.seat, seat.title),
      if (trigger != null && trigger.isNotEmpty)
        (
          LearningTrackStrings.startOn,
          LearningTrackStrings.triggers[trigger] ?? trigger,
        ),
      if (days != null)
        (
          LearningTrackStrings.deadline,
          LearningTrackStrings.finishInDays(days),
        ),
      if (percentage != null)
        (
          LearningTrackStrings.percentage,
          LearningTrackStrings.resultPercent(percentage),
        ),
    ];
    return LearningTrackDetailsCard(
      title: title.isEmpty ? LearningTrackStrings.detailTitle : title,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 12.0;
          final twoColumns =
              constraints.maxWidth >=
              16 * MediaQuery.textScalerOf(context).scale(14);
          final width = twoColumns
              ? (constraints.maxWidth - gap) / 2
              : constraints.maxWidth;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: fields
                .map((field) {
                  final (label, value) = field;
                  return SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        AppTextView.body3(
                          label,
                          color: AppColors.textSecondary,
                        ),
                        AppTextView.body2(
                          value,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ],
                    ),
                  );
                })
                .toList(growable: false),
          );
        },
      ),
    );
  }
}

class _TrackModuleGrid extends StatelessWidget {
  const _TrackModuleGrid({
    required this.entries,
    required this.onPreviewLesson,
  });

  final List<LearningTrackEntry> entries;
  final ValueChanged<LearningTrackLesson> onPreviewLesson;

  @override
  Widget build(BuildContext context) => SliverList.separated(
    itemCount: (entries.length + 1) ~/ 2,
    separatorBuilder: (_, _) => const SizedBox(height: 10),
    itemBuilder: (_, row) {
      final first = row * 2;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Expanded(child: _buildCard(entries[first])),
          if (first + 1 < entries.length)
            Expanded(child: _buildCard(entries[first + 1]))
          else
            const Spacer(),
        ],
      );
    },
  );

  Widget _buildCard(LearningTrackEntry entry) {
    final title = entry.title.isEmpty
        ? LearningTrackStrings.lessonTitleFallback
        : entry.title;
    final (thumbnail, details, onTap) = switch (entry) {
      LearningTrackLessonEntry(:final lesson) => (
        LearningTrackLessonThumbnail(title: title, thumbnail: lesson.thumbnail),
        LearningTrackStrings.lessonDetails(
          lesson.duration,
          lesson.questionCount,
        ),
        () => onPreviewLesson(lesson),
      ),
      LearningTrackBreak(:final subtitle) => (
        const AspectRatio(
          aspectRatio: 4 / 3,
          child: ColoredBox(
            color: AppColors.surfaceDark2,
            child: Center(
              child: Icon(Icons.flag_outlined, color: AppColors.secondaryColor),
            ),
          ),
        ),
        subtitle,
        null,
      ),
    };

    return Material(
      color: AppColors.cardBg,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            thumbnail,
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  AppTextView.body2(title, color: AppColors.textPrimary),
                  if (details.isNotEmpty)
                    AppTextView.body3(
                      details,
                      color: AppColors.textSecondary,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
