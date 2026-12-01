import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_confirmation_dialog.dart';
import '../../../../core/widgets/app_gradient_action_button.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../../../core/widgets/fast_circular_progress.dart';
import '../../../../core/widgets/paid_features_unavailable_dialog.dart';
import '../../../seat_profile/data/datasources/seat_profile_remote_data_source.dart';
import '../../../seat_profile/data/repositories/seat_profile_repository_impl.dart';
import '../../../seat_profile/domain/usecases/get_seat_profiles_usecase.dart';
import '../../data/repositories/learning_track_repository_impl.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../../domain/repositories/learning_track_repository.dart';
import '../compliance_interaction_theme.dart';
import '../learning_track_strings.dart';
import '../providers/learning_track_draft_controller.dart';
import '../widgets/learning_track_break_sheet.dart';
import '../widgets/learning_track_details_card.dart';
import '../widgets/learning_track_editor_sections.dart';
import '../widgets/learning_track_lms_sheet.dart';
import '../widgets/learning_track_overview.dart';
import 'learning_track_preview_screen.dart';

class LearningTrackCreateScreen extends StatelessWidget {
  const LearningTrackCreateScreen({
    super.key,
    required this.subordinateSeatsOnly,
    this.repository = const LearningTrackRepositoryImpl(),
    this.trackId,
    this.readOnly = false,
    this.canWrite,
    this.onChanged,
  });

  final bool subordinateSeatsOnly;
  final LearningTrackRepository repository;
  final String? trackId;
  final bool readOnly;
  final bool Function()? canWrite;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider<GetSeatProfilesUseCase>(
        create: (_) => GetSeatProfilesUseCase(
          SeatProfileRepositoryImpl(SeatProfileRemoteDataSource()),
        ),
      ),
      ChangeNotifierProvider(
        create: (_) => LearningTrackDraftController(
          repository,
          subordinateSeatsOnly: subordinateSeatsOnly,
          trackId: trackId,
          readOnly: readOnly,
          canWrite: canWrite,
        )..load(),
      ),
    ],
    child: _LearningTrackForm(onChanged: onChanged),
  );
}

class _LearningTrackForm extends StatefulWidget {
  const _LearningTrackForm({required this.onChanged});

  final VoidCallback? onChanged;

  @override
  State<_LearningTrackForm> createState() => _LearningTrackFormState();
}

class _LearningTrackFormState extends State<_LearningTrackForm> {
  final _detailsFields = {
    for (final field in LearningTrackDetailField.values) field: GlobalKey(),
  };
  final _detailsExpansion = ExpansibleController()..expand();
  final _contentActions = GlobalKey();
  bool _confirmingExit = false;

  @override
  void dispose() {
    _detailsExpansion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LearningTrackDraftController>();
    final ready = !controller.loading && controller.loadError == null;
    final footer = ready && !controller.readOnly
        ? _EditorFooter(controller: controller, onSave: () => _save(controller))
        : null;

    return PopScope(
      canPop: !controller.busy && !controller.dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && controller.dirty && !controller.busy) _discard();
      },
      child: Scaffold(
        backgroundColor: AppColors.mainBg,
        appBar: _buildAppBar(controller, ready: ready),
        body: _buildBody(controller),
        bottomNavigationBar: footer == null
            ? null
            : Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: footer,
              ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    LearningTrackDraftController controller, {
    required bool ready,
  }) {
    final showPreview =
        ready && controller.readOnly && controller.entries.isNotEmpty;
    return AppBar(
      backgroundColor: AppColors.mainBg,
      foregroundColor: AppColors.textPrimary,
      leadingWidth: showPreview
          ? 60 + MediaQuery.textScalerOf(context).scale(54).clamp(54.0, 96.0)
          : 40,
      leading: showPreview
          ? _buildPreviewLeading(controller)
          : const AppBackButton(),
      centerTitle: true,
      titleSpacing: showPreview ? 8 : null,
      title: AppTextView.body1(
        controller.saved
            ? LearningTrackStrings.detailTitle
            : LearningTrackStrings.createTitle,
        color: AppColors.secondaryColor,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        if (MediaQuery.viewInsetsOf(context).bottom > 0)
          TextButton(
            onPressed: () => FocusScope.of(context).unfocus(),
            child: const Text(AppStrings.done),
          )
        else if (ready && controller.saved && !controller.readOnly)
          IconButton(
            tooltip: LearningTrackStrings.deleteTrack,
            onPressed: controller.busy ? null : () => _delete(controller),
            icon: controller.deleting
                ? const FastCircularProgressIndicator(width: 18, height: 18)
                : SvgPicture.asset(
                    '${AppStrings.imagePath}delete.svg',
                    height: 18,
                    width: 18,
                    colorFilter: const ColorFilter.mode(
                      AppColors.textPrimary,
                      BlendMode.srcIn,
                    ),
                  ),
          ),
      ],
    );
  }

  Widget _buildPreviewLeading(LearningTrackDraftController controller) => Row(
    children: [
      const SizedBox(width: 40, child: AppBackButton()),
      Expanded(
        child: AppGradientActionButton(
          label: LearningTrackStrings.preview,
          minHeight: 34,
          textSize: 12,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          borderRadius: 10,
          boxShadows: const [],
          onTap: () => _preview(controller.name.text, controller.entries),
        ),
      ),
    ],
  );

  Widget _buildBody(LearningTrackDraftController controller) {
    if (controller.loading) {
      return const Center(child: FastCircularProgressIndicator());
    }
    if (controller.loadError case final error?) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextView.body(
                error,
                color: AppColors.textSecondary,
                textAlign: TextAlign.center,
              ),
              TextButton(
                onPressed: controller.load,
                child: const Text(LearningTrackStrings.retry),
              ),
            ],
          ),
        ),
      );
    }

    if (controller.readOnly) {
      return LearningTrackOverview(
        controller: controller,
        onPreviewLesson: _previewLesson,
      );
    }

    return SafeArea(
      top: false,
      bottom: false,
      minimum: const EdgeInsets.symmetric(horizontal: 8),
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.only(top: 8),
            sliver: SliverToBoxAdapter(
              child: LearningTrackDetailsCard(
                controller: _detailsExpansion,
                collapsedSubtitle: controller.name.text.trim(),
                child: LearningTrackDetailsForm(
                  controller: controller,
                  fieldKeys: _detailsFields,
                  onViewExisting: (track) => _viewExisting(controller, track),
                ),
              ),
            ),
          ),
          LearningTrackContentList(
            controller: controller,
            actionsKey: _contentActions,
            onPreview: () => _preview(controller.name.text, controller.entries),
            onPreviewLesson: _previewLesson,
            onAddLessons: () => _pickLessons(controller),
            onAddBreak: () => _editBreak(controller),
            onEditBreak: (index, item) =>
                _editBreak(controller, index: index, item: item),
          ),
        ],
      ),
    );
  }

  void _revealError(LearningTrackDraftController controller) {
    final field = controller.firstDetailError;
    final key = field == null
        ? controller.contentError != null
              ? _contentActions
              : null
        : _detailsFields[field];
    if (key == null) return;
    final expandDetails = field != null && !_detailsExpansion.isExpanded;
    final animate = !MediaQuery.disableAnimationsOf(context);
    if (expandDetails) _detailsExpansion.expand();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (expandDetails && animate) {
        await Future<void>.delayed(LearningTrackDetailsCard.animationDuration);
      }
      if (!mounted || (field != null && !_detailsExpansion.isExpanded)) return;
      final fieldContext = key.currentContext;
      if (fieldContext == null || !fieldContext.mounted) return;
      Scrollable.ensureVisible(
        fieldContext,
        alignment: 0.1,
        duration: animate ? const Duration(milliseconds: 200) : Duration.zero,
      );
    });
  }

  Future<void> _save(LearningTrackDraftController controller) async {
    if (showBillingRestrictionIfNeeded(context)) return;
    FocusScope.of(context).unfocus();
    final saved = await controller.save();
    if (!mounted) return;
    if (!saved) {
      _revealError(controller);
      return;
    }
    widget.onChanged?.call();
    Navigator.pop(context);
  }

  Future<void> _delete(LearningTrackDraftController controller) async {
    if (showBillingRestrictionIfNeeded(context)) return;
    final confirmed = await _confirm(
      title: LearningTrackStrings.deleteTrack,
      description: LearningTrackStrings.deleteTrackDescription,
      action: LearningTrackStrings.delete,
    );
    if (!confirmed || !mounted) return;
    final deleted = await controller.delete();
    if (!deleted || !mounted) return;
    widget.onChanged?.call();
    Navigator.pop(context);
  }

  Future<void> _discard() async {
    if (_confirmingExit) return;
    _confirmingExit = true;
    final confirmed = await _confirm(
      title: LearningTrackStrings.discardTitle,
      description: LearningTrackStrings.discardDescription,
      action: LearningTrackStrings.discard,
    );
    _confirmingExit = false;
    if (confirmed && mounted) Navigator.pop(context);
  }

  Future<bool> _confirm({
    required String title,
    required String description,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AppConfirmationDialog(
          title: title,
          description: description,
          confirmText: action,
          cancelText: LearningTrackStrings.cancel,
          onConfirmCallback: () async => Navigator.pop(dialogContext, true),
          onCancelCallback: () async => Navigator.pop(dialogContext, false),
        ),
      ) ??
      false;

  Future<void> _pickLessons(LearningTrackDraftController controller) async {
    FocusScope.of(context).unfocus();
    final selected = await LearningTrackLmsSheet.show(
      context,
      repository: controller.repository,
      getSeatProfiles: context.read<GetSeatProfilesUseCase>(),
      initialSeat: controller.seat,
      addedIds: controller.entries
          .whereType<LearningTrackLessonEntry>()
          .map((entry) => entry.lesson.id)
          .toSet(),
      onPreviewLesson: _previewLesson,
    );
    if (selected != null && mounted) {
      controller.addLessons(controller.entries.length, selected);
      _revealAddedContent();
    }
  }

  Future<void> _editBreak(
    LearningTrackDraftController controller, {
    int? index,
    LearningTrackBreak? item,
  }) async {
    FocusScope.of(context).unfocus();
    final result = await showModalBottomSheet<LearningTrackBreak>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LearningTrackBreakSheet(initialBreak: item),
    );
    if (result == null || !mounted) return;
    if (index == null) {
      controller.addBreak(controller.entries.length, result);
      _revealAddedContent();
    } else {
      controller.editBreak(index, result);
    }
  }

  void _revealAddedContent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final actions = _contentActions.currentContext;
      if (!mounted || actions == null) return;
      final position = Scrollable.maybeOf(actions)?.position;
      if (position == null || position.extentAfter == 0) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        position.jumpTo(position.maxScrollExtent);
      } else {
        position.animateTo(
          position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _previewLesson(LearningTrackLesson lesson) =>
      _preview(lesson.title, [LearningTrackLessonEntry(lesson)]);

  void _preview(String title, List<LearningTrackEntry> entries) {
    if (entries.isEmpty) return;
    FocusScope.of(context).unfocus();
    final getSeatProfiles = context.read<GetSeatProfilesUseCase>();
    Navigator.of(context).push<void>(
      complianceThemedRoute<void>(
        context,
        builder: (_) => LearningTrackPreviewScreen(
          title: title,
          entries: entries,
          getSeatProfiles: getSeatProfiles,
        ),
      ),
    );
  }

  void _viewExisting(
    LearningTrackDraftController controller,
    LearningTrackOption track,
  ) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push<void>(
      complianceThemedRoute<void>(
        context,
        builder: (_) => LearningTrackCreateScreen(
          subordinateSeatsOnly: false,
          repository: controller.repository,
          trackId: track.id,
          readOnly: true,
        ),
      ),
    );
  }
}

class _EditorFooter extends StatelessWidget {
  const _EditorFooter({required this.controller, required this.onSave});

  final LearningTrackDraftController controller;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final save = controller.busy || (controller.saved && !controller.dirty)
        ? null
        : onSave;
    return Material(
      color: AppColors.mainBg,
      elevation: 4,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (controller.writeError case final error?)
              AppTextView.body(error, color: AppColors.textPrimary),
            if (controller.saved)
              AppButton(
                text: LearningTrackStrings.saveChanges,
                minimumHeight: 48,
                isLoading: controller.saving,
                onPressed: save,
              )
            else
              AppGradientActionButton(
                label: LearningTrackStrings.saveTrack,
                borderRadius: 12,
                isLoading: controller.saving,
                onTap: save,
              ),
          ],
        ),
      ),
    );
  }
}
