import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/custom_functions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_confirmation_dialog.dart';
import '../../../../core/widgets/app_radio_selection_tile.dart';
import '../../../../core/widgets/app_selection_sheet.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../../../core/widgets/fast_circular_progress.dart';
import '../../domain/entities/learning_track_browse.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../learning_track_strings.dart';
import '../providers/learning_track_browse_controller.dart';
import 'document_center_widgets.dart';
import 'learning_track_form_fields.dart';

class LearningTrackMemberStatusChip extends StatelessWidget {
  const LearningTrackMemberStatusChip(
    this.status, {
    super.key,
    this.compact = false,
  });

  final String status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final compliant = CustomFunctions.normalizedStatus(status) == 'compliant';
    return DocumentCenterStatusChip(
      status,
      outlined: true,
      compact: compact,
      foregroundColor: compliant
          ? AppColors.learningTrackCompliantForeground
          : AppColors.hex6546cc,
      backgroundColor: compliant
          ? AppColors.learningTrackCompliantBackground
          : AppColors.hexe8f2ff,
    );
  }
}

class LearningTrackSwipeAction extends StatelessWidget {
  const LearningTrackSwipeAction({
    super.key,
    required this.label,
    required this.onTap,
    this.color = AppColors.secondaryColor,
  });

  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: AppTextView.body3(
            label,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}

class LearningTrackBrowseList extends StatelessWidget {
  const LearningTrackBrowseList({
    super.key,
    required this.reload,
    required this.loading,
    required this.error,
    required this.emptyMessage,
    required this.itemCount,
    required this.itemBuilder,
    this.header,
    this.loadingMore = false,
    this.loadMore,
  });

  final Future<void> Function() reload;
  final bool loading;
  final String? error;
  final String emptyMessage;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final Widget? header;
  final bool loadingMore;
  final VoidCallback? loadMore;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: AppColors.secondaryColor,
    onRefresh: reload,
    child: CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (header case final header?)
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 12),
            sliver: SliverToBoxAdapter(child: header),
          ),
        if (loading)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: FastCircularProgressIndicator()),
          )
        else if (itemCount == 0)
          SliverFillRemaining(
            hasScrollBody: false,
            child: DocumentCenterMessage(
              error ?? emptyMessage,
              retry: error == null ? null : reload,
            ),
          )
        else ...[
          SliverList.separated(
            itemCount: itemCount,
            itemBuilder: itemBuilder,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
          ),
          if (error case final error?)
            SliverToBoxAdapter(
              child: DocumentCenterMessage(error, retry: loadMore ?? reload),
            )
          else if (loadingMore)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: FastCircularProgressIndicator(width: 18, height: 18),
              ),
            )
          else if (loadMore != null)
            SliverToBoxAdapter(
              child: Center(
                child: TextButton(
                  onPressed: loadMore,
                  child: const Text(LearningTrackStrings.loadMore),
                ),
              ),
            ),
        ],
        SliverToBoxAdapter(
          child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 16),
        ),
      ],
    ),
  );
}

Future<bool> confirmLearningTrackCancellation(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => DialogTheme(
        data: DialogTheme.of(dialog).copyWith(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          actionsPadding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
        ),
        child: AppConfirmationDialog(
          title: LearningTrackStrings.cancelAssignment,
          description: LearningTrackStrings.cancelAssignmentPrompt,
          confirmText: LearningTrackStrings.keepAssignment,
          cancelText: LearningTrackStrings.cancel,
          onConfirmCallback: () async => Navigator.pop(dialog, false),
          onCancelCallback: () async => Navigator.pop(dialog, true),
        ),
      ),
    ) ??
    false;

Future<void> showLearningTrackStatusFilter(
  BuildContext context,
  LearningTrackStatusController controller,
) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _StatusFilter(selected: controller.filter ?? ''),
  );
  if (context.mounted && result != null) {
    controller.filterBy(result.isEmpty ? null : result);
  }
}

class _StatusFilter extends StatefulWidget {
  const _StatusFilter({required this.selected});

  final String selected;

  @override
  State<_StatusFilter> createState() => _StatusFilterState();
}

class _StatusFilterState extends State<_StatusFilter> {
  late final _draft = ValueNotifier(widget.selected);

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = {
      '': LearningTrackStrings.all,
      ...LearningTrackStrings.statuses,
    }.entries.toList();
    return _FilterSheet(
      title: LearningTrackStrings.status,
      onDone: () => Navigator.pop(context, _draft.value),
      child: ValueListenableBuilder(
        valueListenable: _draft,
        builder: (context, value, _) => ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          itemCount: options.length,
          itemBuilder: (_, index) {
            final item = options[index];
            return AppRadioSelectionTile(
              title: item.value,
              isSelected: item.key == value,
              onTap: () => _draft.value = item.key,
            );
          },
        ),
      ),
    );
  }
}

Future<void> showLearningTrackCatalogFilter(
  BuildContext context,
  LearningTrackCatalogController controller,
) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final result = await showModalBottomSheet<LearningTrackCatalogFilter>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CatalogFilter(controller: controller),
  );
  if (result != null && context.mounted) controller.applyFilter(result);
}

class _CatalogFilter extends StatefulWidget {
  const _CatalogFilter({required this.controller});

  final LearningTrackCatalogController controller;

  @override
  State<_CatalogFilter> createState() => _CatalogFilterState();
}

class _CatalogFilterState extends State<_CatalogFilter> {
  late final _draft = ValueNotifier(widget.controller.filter);
  late final _seats = ValueNotifier(widget.controller.seats());

  @override
  void dispose() {
    _draft.dispose();
    _seats.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FilterSheet(
    title: LearningTrackStrings.filters,
    onDone: () => Navigator.pop(context, _draft.value),
    child: ValueListenableBuilder(
      valueListenable: _draft,
      builder: (_, draft, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        children: [
          ValueListenableBuilder(
            valueListenable: _seats,
            builder: (_, future, _) => FutureBuilder(
              future: future,
              builder: (_, snapshot) {
                final loading =
                    snapshot.connectionState != ConnectionState.done;
                if (!loading && snapshot.hasError) {
                  return DocumentCenterMessage(
                    LearningTrackStrings.lessonFiltersFailed,
                    retry: () => _seats.value = widget.controller.seats(),
                  );
                }
                final seats = snapshot.data ?? const <LearningTrackOption>[];
                const allSeats = LearningTrackOption(
                  '',
                  LearningTrackStrings.all,
                );
                return LearningTrackSeatField(
                  seats: [allSeats, ...seats],
                  value:
                      seats
                          .where((seat) => seat.id == draft.seatId)
                          .firstOrNull ??
                      (loading && draft.seatId != null ? null : allSeats),
                  isLoading: loading,
                  onChanged: (seat) => _draft.value = (
                    seatId: seat.id.isEmpty ? null : seat.id,
                    schedule: draft.schedule,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          LearningTrackDropdown(
            label: LearningTrackStrings.startType,
            options: LearningTrackStrings.triggers.entries
                .map(
                  (trigger) => LearningTrackOption(trigger.key, trigger.value),
                )
                .toList(growable: false),
            value: draft.schedule,
            allLabel: LearningTrackStrings.all,
            onChanged: (schedule) =>
                _draft.value = (seatId: draft.seatId, schedule: schedule),
          ),
        ],
      ),
    ),
  );
}

class _FilterSheet extends StatelessWidget {
  const _FilterSheet({
    required this.title,
    required this.onDone,
    required this.child,
  });

  final String title;
  final VoidCallback onDone;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppSelectionSheet(
    heightFactor: 0.65,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFilterSheetHeader(
          title: title,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(child: child),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: AppButton(text: AppStrings.done, onPressed: onDone),
        ),
      ],
    ),
  );
}
