import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_dialog_style.dart';
import '../../../../core/widgets/app_gradient_action_button.dart';
import '../../../../core/widgets/app_radio_selection_tile.dart';
import '../../../../core/widgets/app_selection_sheet.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../../../core/widgets/fast_circular_progress.dart';
import '../../domain/entities/learning_track_browse.dart';
import '../../domain/repositories/learning_track_browse_repository.dart';
import '../compliance_interaction_theme.dart';
import '../learning_track_strings.dart';
import '../providers/learning_track_browse_controller.dart';
import 'document_center_widgets.dart';

Future<bool> showLearningTrackSendSheet(
  BuildContext context, {
  required LearningTrackBrowseRepository repository,
  required LearningTrackCatalogItem track,
  required bool Function() canWrite,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => ChangeNotifierProvider(
        create: (_) =>
            LearningTrackSendController(repository, track, canWrite)..load(),
        child: const _SendSheet(),
      ),
    ) ??
    false;

class _SendSheet extends StatelessWidget {
  const _SendSheet();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LearningTrackSendController>();
    return AppSelectionSheet(
      isBusy: controller.sending,
      heightFactor: 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFilterSheetHeader(
            title: LearningTrackStrings.sendTo,
            onClose: controller.sending ? null : () => Navigator.pop(context),
          ),
          Expanded(child: _Recipients(controller: controller)),
          if (controller.error case final error?
              when controller.recipients.isNotEmpty)
            DocumentCenterMessage(error),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: AppGradientActionButton(
              label: LearningTrackStrings.sendNow,
              isLoading: controller.sending,
              onTap: controller.selectedId == null || controller.loading
                  ? null
                  : () => _send(context, controller),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _send(
    BuildContext context,
    LearningTrackSendController controller,
  ) async {
    final sent = await controller.send(() async {
      if (!context.mounted) return false;
      return await showDialog<bool>(
            context: context,
            builder: (_) => const _ReassignDialog(),
          ) ??
          false;
    });
    if (sent && context.mounted) Navigator.pop(context, true);
  }
}

class _ReassignDialog extends StatelessWidget {
  const _ReassignDialog();

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    constraints: const BoxConstraints(maxWidth: 600),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: AppDialogStyle.border,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.cardBg, AppColors.hex111317],
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppTextView.body1(
              LearningTrackStrings.reassignTitle,
              color: AppColors.textPrimary,
              fontSize: 20,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            const AppTextView.body2(
              LearningTrackStrings.reassignPrompt,
              color: AppColors.lightPurple2,
              fontWeight: FontWeight.w400,
              textAlign: TextAlign.center,
              height: 1.45,
            ),
            const SizedBox(height: 24),
            _buildActions(context),
          ],
        ),
      ),
    ),
  );

  Widget _buildActions(BuildContext context) {
    final cancel = OutlinedButton(
      onPressed: () => Navigator.pop(context, false),
      style: complianceButtonStyle(
        OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          foregroundColor: AppColors.secondaryColor,
          side: const BorderSide(color: AppColors.secondaryColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        ),
      ),
      child: const Text(LearningTrackStrings.cancel),
    );
    final reassign = AppGradientActionButton(
      label: LearningTrackStrings.reassign,
      onTap: () => Navigator.pop(context, true),
      minHeight: 44,
      borderRadius: 12,
      textSize: 14,
      fontWeight: FontWeight.w500,
      gradientColors: const [AppColors.secondaryColor, AppColors.hex5f3cb8],
      borderColor: AppColors.secondaryColor,
      boxShadows: const [],
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 344),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >=
                MediaQuery.textScalerOf(context).scale(14) * 17
            ? Row(
                spacing: 12,
                children: [
                  Expanded(child: cancel),
                  Expanded(child: reassign),
                ],
              )
            : Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [cancel, reassign],
              ),
      ),
    );
  }
}

class _Recipients extends StatelessWidget {
  const _Recipients({required this.controller});

  final LearningTrackSendController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.loading) {
      return const Center(child: FastCircularProgressIndicator());
    }
    final recipients = controller.recipients;
    if (recipients.isEmpty) {
      final error = controller.error;
      return DocumentCenterMessage(
        error ?? LearningTrackStrings.noRecipients,
        retry: error == null ? null : controller.load,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      itemCount: recipients.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: AppColors.surfaceDark2),
      itemBuilder: (_, index) {
        final recipient = recipients[index];
        return AppRadioSelectionTile(
          title: recipient.name.isEmpty
              ? LearningTrackStrings.unknownMember
              : recipient.name,
          isSelected: controller.selectedId == recipient.id,
          onTap: controller.sending
              ? null
              : () => controller.select(recipient.id),
        );
      },
    );
  }
}
