import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/custom_functions.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../domain/entities/learning_module_detail_track.dart';
import '../compliance_interaction_theme.dart';
import '../learning_track_strings.dart';
import 'learning_track_browse_widgets.dart';

class LearningTrackCard extends StatelessWidget {
  const LearningTrackCard({super.key, required this.track, this.onTap});

  final LearningTrackModuleDetail track;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final progressPercent = '${track.completionPercentage ?? 0}%';

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surfaceDark,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _TrackThumbnail(url: track.thumbnailLink, size: 106),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStartOn(),
                  const SizedBox(height: 6),
                  AppTextView.body(
                    track.displayName,
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  _buildProgressRow(progressPercent),
                  const SizedBox(height: 8),
                  _buildStatusRow(),
                  const SizedBox(height: 5),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStartOn() {
    final schedule =
        LearningTrackStrings.triggers[track.schedule] ?? track.displaySchedule;
    final scheduleColor = switch (track.schedule) {
      'on_hire_date' => AppColors.orange1,
      'no_automation' => AppColors.hex3cc4f4,
      _ => AppColors.green1,
    };
    return Text.rich(
      TextSpan(
        text: LearningTrackStrings.catalogFieldLabel(
          LearningTrackStrings.startOn,
        ),
        children: [
          TextSpan(
            text: schedule,
            style: TextStyle(color: scheduleColor),
          ),
        ],
      ),
      style: const TextStyle(color: AppColors.textPrimary, fontSize: 11),
      textAlign: TextAlign.start,
    );
  }

  Widget _buildProgressRow(String progressPercent) {
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: track.progressValue,
              minHeight: 6,
              backgroundColor: AppColors.textPrimary,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.progressColor,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        AppTextView.body3(
          progressPercent,
          color: AppColors.textSecondary,
          fontSize: 13,
        ),
      ],
    );
  }

  Widget _buildStatusRow() {
    final status = track.displayStatus;
    if (CustomFunctions.isPassedStatus(status)) {
      return const AppTextView.body3(
        LearningTrackStrings.finished,
        color: AppColors.green1,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      );
    }

    final deadlineText = _truncateDeadlineText(
      CustomFunctions.formatDeadlineInDays(track.deadline),
    );
    final isOverdue = CustomFunctions.isDeadlineOverdue(track.deadline);

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _TrackStatusChip(status),
          Text.rich(
            TextSpan(
              style: const TextStyle(fontSize: 13),
              children: [
                TextSpan(
                  text: LearningTrackStrings.catalogFieldLabel(
                    isOverdue
                        ? LearningTrackStrings.overdue
                        : LearningTrackStrings.deadline,
                  ),
                  style: TextStyle(
                    color: isOverdue ? AppColors.red : AppColors.textPrimary,
                    fontSize: 10,
                    fontWeight: isOverdue ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                TextSpan(
                  text: deadlineText,
                  style: TextStyle(
                    color: isOverdue ? AppColors.red : AppColors.textPrimary,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  String _truncateDeadlineText(String value) {
    const maxLength = 17;
    if (value.length <= maxLength) {
      return value;
    }

    return '${value.substring(0, maxLength - 3)}...';
  }
}

class LearningTrackAssignmentCard extends StatelessWidget {
  const LearningTrackAssignmentCard({
    super.key,
    required this.track,
    this.onViewResults,
    this.footer,
  });

  final LearningTrackModuleDetail track;
  final VoidCallback? onViewResults;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Material(
      type: MaterialType.transparency,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.cardBg, AppColors.hex1b1e27],
          ),
          borderRadius: radius,
          border: Border.all(color: AppColors.hex33364b),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onViewResults,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final thumbnailSize = (constraints.maxWidth * 0.26).clamp(
                  64.0,
                  108.0,
                );
                final detailsWidth = constraints.maxWidth - thumbnailSize - 10;
                final metadataWidth =
                    MediaQuery.textScalerOf(context).scale(10) * 22;
                return _buildContent(
                  thumbnailSize,
                  fullWidthMetadata: detailsWidth < metadataWidth,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    double thumbnailSize, {
    required bool fullWidthMetadata,
  }) {
    final metadata = _buildMetadata();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 4,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            _TrackThumbnail(url: track.thumbnailLink, size: thumbnailSize),
            Expanded(child: _buildDetails(fullWidthMetadata ? null : metadata)),
          ],
        ),
        if (fullWidthMetadata)
          Align(alignment: AlignmentDirectional.centerStart, child: metadata),
        if (footer case final footer?) footer,
      ],
    );
  }

  Widget _buildDetails(Widget? metadata) {
    final status = CustomFunctions.isPassedStatus(track.status)
        ? const LearningTrackMemberStatusChip(LearningTrackStrings.compliant)
        : _TrackStatusChip(track.displayStatus);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              status,
              if (onViewResults case final viewResults?)
                TextButton.icon(
                  style: complianceButtonStyle(
                    TextButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      iconSize: 16,
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                  ),
                  onPressed: viewResults,
                  icon: const Icon(Icons.visibility_outlined),
                  label: const AppTextView.body3(
                    LearningTrackStrings.viewResults,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 4),
          child: AppTextView.body1(
            track.displayName,
            color: AppColors.textPrimary,
            fontSize: 16,
          ),
        ),
        if (metadata != null) metadata,
      ],
    );
  }

  Widget _buildMetadata() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      _AssignmentDetail(
        icon: Icons.calendar_month_outlined,
        label: LearningTrackStrings.deadline,
        value: CustomFunctions.formatDate(
          track.displayDeadline,
          monthFirst: true,
        ),
      ),
      _AssignmentDetail(
        icon: Icons.schedule_outlined,
        label: LearningTrackStrings.schedule,
        value:
            LearningTrackStrings.triggers[track.schedule] ??
            track.displaySchedule,
      ),
    ],
  );
}

class _AssignmentDetail extends StatelessWidget {
  const _AssignmentDetail({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(icon, size: 12, color: AppColors.textPrimary),
        Flexible(
          child: Transform.translate(
            // Adjust the text visually while keeping the icon on its baseline.
            offset: const Offset(0, -2),
            child: Text.rich(
              TextSpan(
                text: LearningTrackStrings.catalogFieldLabel(label),
                children: [
                  TextSpan(
                    text: value,
                    style: const TextStyle(color: AppColors.secondaryColor),
                  ),
                ],
              ),
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _TrackThumbnail extends StatelessWidget {
  const _TrackThumbnail({required this.url, required this.size});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final imageUrl = CustomFunctions.resolveImageUrl(url);
    final fallback = Image.asset(
      'lib/assets/images/no_image.png',
      fit: BoxFit.cover,
    );
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: imageUrl == null || imageUrl.isEmpty
            ? fallback
            : CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                placeholder: (_, _) => fallback,
                errorWidget: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class _TrackStatusChip extends StatelessWidget {
  const _TrackStatusChip(this.status);

  final String status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (CustomFunctions.normalizedStatus(
      status,
    )) {
      'due' || 'due by' => (AppColors.hexffe8d9, AppColors.orange1),
      'non compliant' || 'cancelled' => (AppColors.hexffe1e1, AppColors.red),
      _ => (AppColors.textPrimary, AppColors.secondaryColor),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1.5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: foreground),
      ),
      child: AppTextView.body3(
        status,
        color: foreground,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
