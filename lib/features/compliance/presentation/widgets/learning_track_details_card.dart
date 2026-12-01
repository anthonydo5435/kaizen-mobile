import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../learning_track_strings.dart';

class LearningTrackDetailsCard extends StatelessWidget {
  const LearningTrackDetailsCard({
    super.key,
    this.title = LearningTrackStrings.details,
    this.controller,
    this.collapsedSubtitle = '',
    required this.child,
  });

  static const animationDuration = Duration(milliseconds: 180);

  final String title;
  final ExpansibleController? controller;
  final String collapsedSubtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    return controller == null
        ? _buildTile(context)
        : ListenableBuilder(
            listenable: controller,
            builder: (context, _) => _buildTile(
              context,
              subtitle: controller.isExpanded ? '' : collapsedSubtitle,
            ),
          );
  }

  Widget _buildTile(BuildContext context, {String subtitle = ''}) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: AppColors.fieldBorder.withValues(alpha: 0.2)),
    );
    return ExpansionTile(
      controller: controller,
      initiallyExpanded: controller == null,
      maintainState: true,
      onExpansionChanged: (expanded) {
        if (!expanded) FocusScope.of(context).unfocus();
      },
      expansionAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(duration: animationDuration),
      shape: shape,
      collapsedShape: shape,
      clipBehavior: Clip.antiAlias,
      backgroundColor: AppColors.cardBg,
      collapsedBackgroundColor: AppColors.cardBg,
      iconColor: AppColors.secondaryColor,
      collapsedIconColor: AppColors.textSecondary,
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      leading: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.secondaryColor.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const SizedBox.square(
          dimension: 32,
          child: Icon(
            Icons.tune_rounded,
            color: AppColors.lightPurple1,
            size: 18,
          ),
        ),
      ),
      title: AppTextView.body2(
        title,
        color: AppColors.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
      subtitle: subtitle.isEmpty
          ? null
          : AppTextView.body3(
              subtitle,
              color: AppColors.textSecondary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      children: [child],
    );
  }
}
