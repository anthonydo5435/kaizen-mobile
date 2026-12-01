import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/custom_functions.dart';
import '../../../../core/widgets/app_overlay_close_button.dart';
import '../../../../core/widgets/app_selection_sheet.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../../../core/widgets/fast_circular_progress.dart';
import '../../domain/entities/learning_module_detail_track.dart';
import '../../domain/entities/learning_track_browse.dart';
import '../learning_track_strings.dart';
import 'document_center_widgets.dart';
import 'learning_track_lesson_thumbnail.dart';

Future<void> showLearningTrackResultsSheet(
  BuildContext context, {
  required String title,
  required Future<LearningTrackResult> Function() load,
}) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: Colors.transparent,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _TrackResultsSheet(title: title, load: load),
);

class _TrackResultsSheet extends StatefulWidget {
  const _TrackResultsSheet({required this.title, required this.load});

  final String title;
  final Future<LearningTrackResult> Function() load;

  @override
  State<_TrackResultsSheet> createState() => _TrackResultsSheetState();
}

class _TrackResultsSheetState extends State<_TrackResultsSheet> {
  late final _result = ValueNotifier(widget.load());

  @override
  void dispose() {
    _result.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppSelectionSheet(
    heightFactor: 0.75,
    safeAreaBottom: false,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.cardBg, AppColors.hex1b1e27],
        ),
      ),
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder(
          valueListenable: _result,
          builder: (_, future, _) => FutureBuilder<LearningTrackResult>(
            future: future,
            builder: (context, snapshot) {
              final result = snapshot.data;
              final resultTitle = CustomFunctions.resolvedText(result?.name);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ResultsHeader(
                    title: resultTitle ?? widget.title,
                    average: result?.completionPercentage,
                  ),
                  Expanded(child: _buildContent(snapshot)),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _buildContent(AsyncSnapshot<LearningTrackResult> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const Center(child: FastCircularProgressIndicator());
    }

    final result = snapshot.data;
    if (result == null) {
      return DocumentCenterMessage(
        LearningTrackStrings.resultsLoadFailed,
        retry: () => _result.value = widget.load(),
      );
    }

    final lessons = result.modules;
    if (lessons.isEmpty) {
      return const DocumentCenterMessage(LearningTrackStrings.noResults);
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      itemCount: lessons.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, index) => _LessonResultCard(lesson: lessons[index]),
    );
  }
}

class _ResultsHeader extends StatelessWidget {
  const _ResultsHeader({required this.title, required this.average});

  final String title;
  final int? average;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
    child: LayoutBuilder(
      builder: (context, constraints) => Row(
        spacing: 8,
        children: [
          Tooltip(
            message: MaterialLocalizations.of(context).closeButtonTooltip,
            child: AppOverlayCloseButton(onTap: () => Navigator.pop(context)),
          ),
          Expanded(
            child: AppTextView.body1(
              title,
              color: AppColors.textPrimary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (average case final percentage?)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.5),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.learningTrackCompliantBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.green1),
                ),
                child: AppTextView.body3(
                  LearningTrackStrings.average(percentage),
                  color: AppColors.learningTrackCompliantForeground,
                  fontWeight: FontWeight.w700,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _LessonResultCard extends StatelessWidget {
  const _LessonResultCard({required this.lesson});

  final LearningTrackModuleDetail lesson;

  @override
  Widget build(BuildContext context) {
    final status = _lessonStatus(lesson);
    final (foreground, background) = switch (status) {
      LearningTrackStrings.passed => (
        AppColors.learningTrackCompliantForeground,
        AppColors.learningTrackCompliantBackground,
      ),
      LearningTrackStrings.failed => (AppColors.hexc62828, AppColors.hexffe1e1),
      _ => (AppColors.textSecondary, AppColors.cardBg),
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.hex1b1e27,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.grey3),
      ),
      child: Row(
        spacing: 12,
        children: [
          SizedBox(
            width: 96,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LearningTrackLessonThumbnail(
                title: lesson.displayName,
                thumbnail: lesson.thumbnailLink ?? lesson.videoThumbnailLink,
                aspectRatio: 1,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                DocumentCenterStatusChip(
                  LearningTrackStrings.lessonResult(
                    status,
                    lesson.completionPercentage,
                  ),
                  outlined: true,
                  foregroundColor: foreground,
                  backgroundColor: background,
                ),
                AppTextView.body2(
                  lesson.displayName,
                  color: AppColors.lightPurple1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _lessonStatus(LearningTrackModuleDetail lesson) {
    if (CustomFunctions.isPassedStatus(lesson.status)) {
      return LearningTrackStrings.passed;
    }
    if (CustomFunctions.isFailedStatus(lesson.status)) {
      return LearningTrackStrings.failed;
    }

    final score = lesson.completionPercentage;
    if (lesson.status != null || score == null) return lesson.displayStatus;

    // Older results for compliant tracks can omit the individual lesson status.
    final passingScore = lesson.passingPercentage;
    return passingScore != null && score < passingScore
        ? LearningTrackStrings.failed
        : LearningTrackStrings.passed;
  }
}
