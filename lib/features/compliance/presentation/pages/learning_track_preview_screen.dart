import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_radio_selection_tile.dart';
import '../../../../core/widgets/app_selection_sheet.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../../seat_profile/domain/entities/seat_profile_detail.dart';
import '../../../seat_profile/domain/usecases/get_seat_profiles_usecase.dart';
import '../../../training/domain/entities/seat_description_training_route.dart';
import '../../../training/presentation/pages/shared_lesson_details_screen.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../learning_track_strings.dart';

class LearningTrackPreviewScreen extends StatefulWidget {
  const LearningTrackPreviewScreen({
    super.key,
    required this.title,
    required this.entries,
    required this.getSeatProfiles,
  });

  final String title;
  final List<LearningTrackEntry> entries;
  final GetSeatProfilesUseCase getSeatProfiles;

  @override
  State<LearningTrackPreviewScreen> createState() =>
      _LearningTrackPreviewScreenState();
}

class _LearningTrackPreviewScreenState
    extends State<LearningTrackPreviewScreen> {
  final _position = ValueNotifier(0);
  Future<List<SeatProfileDetail>>? _seatProfiles;

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _position,
    builder: (context, index, _) {
      final entry = widget.entries[index];
      final header = _PreviewHeader(
        title: widget.title,
        entries: widget.entries,
        position: index,
        onSelect: (position) => _position.value = position,
      );
      return switch (entry) {
        LearningTrackLessonEntry(:final lesson) => _buildLesson(lesson, header),
        LearningTrackBreak(:final title, :final subtitle) => Scaffold(
          backgroundColor: AppColors.mainBg,
          body: SafeArea(
            minimum: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              children: [
                header,
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        spacing: 12,
                        children: [
                          const Icon(
                            Icons.flag_outlined,
                            size: 36,
                            color: AppColors.secondaryColor,
                          ),
                          AppTextView.title1(
                            title,
                            textAlign: TextAlign.center,
                            color: AppColors.textPrimary,
                          ),
                          AppTextView.body(
                            subtitle,
                            textAlign: TextAlign.center,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      };
    },
  );

  Widget _buildLesson(LearningTrackLesson lesson, Widget header) {
    Widget viewer({SeatProfileDetail? seat}) => TrainingLessonViewerScreen(
      key: ValueKey(lesson.id),
      trainingRoute: lesson.isGeneral
          ? SeatDescriptionTrainingRoute.general(initialModuleId: lesson.id)
          : SeatDescriptionTrainingRoute(
              job: lesson.seatId ?? seat?.id ?? '',
              actualSeatProfileId: seat?.actualId,
              category: lesson.categoryId ?? '',
              description: lesson.descriptionId ?? '',
              initialModuleId: lesson.id,
            ),
      previewHeader: header,
    );

    final descriptionId = lesson.descriptionId;
    if (lesson.isGeneral || lesson.seatId != null || descriptionId == null) {
      return viewer();
    }

    // Saved track items omit the lesson's seat. Resolve it from the LMS hierarchy.
    return FutureBuilder<List<SeatProfileDetail>>(
      future: _seatProfiles ??= widget.getSeatProfiles
          .seatProfileCategoryTrainings(),
      builder: (context, snapshot) {
        final seat = snapshot.data
            ?.where(
              (profile) => profile.categories.any(
                (category) => category.descriptions.any(
                  (description) => description.id == descriptionId,
                ),
              ),
            )
            .firstOrNull;
        return viewer(seat: seat);
      },
    );
  }
}

class _PreviewHeader extends StatelessWidget {
  const _PreviewHeader({
    required this.title,
    required this.entries,
    required this.position,
    required this.onSelect,
  });

  final String title;
  final List<LearningTrackEntry> entries;
  final int position;
  final ValueChanged<int> onSelect;

  static const _controlSize = 44.0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _buildTitleRow(context),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox.square(
            dimension: _controlSize,
            child: IconButton(
              tooltip: LearningTrackStrings.previous,
              icon: const Icon(Icons.chevron_left),
              onPressed: position > 0 ? () => onSelect(position - 1) : null,
            ),
          ),
          AppTextView.body(
            LearningTrackStrings.itemPosition(position, entries.length),
            color: AppColors.textSecondary,
          ),
          SizedBox.square(
            dimension: _controlSize,
            child: IconButton(
              tooltip: LearningTrackStrings.next,
              icon: const Icon(Icons.chevron_right),
              onPressed: position + 1 < entries.length
                  ? () => onSelect(position + 1)
                  : null,
            ),
          ),
        ],
      ),
    ],
  );

  Widget _buildTitleRow(BuildContext context) => Row(
    children: [
      const SizedBox.square(dimension: _controlSize, child: AppBackButton()),
      Expanded(
        child: AppTextView.body1(
          title.isEmpty ? LearningTrackStrings.preview : title,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          color: AppColors.secondaryColor,
        ),
      ),
      SizedBox.square(
        dimension: _controlSize,
        child: IconButton(
          tooltip: LearningTrackStrings.lessonsList,
          icon: const Icon(
            Icons.format_list_bulleted_rounded,
            color: AppColors.textPrimary,
          ),
          onPressed: () => _showLessonsList(context),
        ),
      ),
    ],
  );

  Future<void> _showLessonsList(BuildContext context) async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.mainBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) =>
          _PreviewLessonsSheet(entries: entries, selected: position),
    );
    if (context.mounted && selected != null) onSelect(selected);
  }
}

class _PreviewLessonsSheet extends StatelessWidget {
  const _PreviewLessonsSheet({required this.entries, required this.selected});

  final List<LearningTrackEntry> entries;
  final int selected;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFilterSheetHeader(
            title: LearningTrackStrings.lessonsList,
            onClose: () => Navigator.pop(context),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final item = entries[index];
                return AppRadioSelectionTile(
                  title: item.title,
                  isSelected: index == selected,
                  onTap: () => Navigator.pop(context, index),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
