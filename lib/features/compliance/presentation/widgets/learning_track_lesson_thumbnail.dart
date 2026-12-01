import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/custom_functions.dart';
import '../../../../core/widgets/app_text_view.dart';

class LearningTrackLessonThumbnail extends StatelessWidget {
  const LearningTrackLessonThumbnail({
    super.key,
    required this.title,
    required this.thumbnail,
    this.aspectRatio = 4 / 3,
  });

  final String title;
  final String? thumbnail;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final imageUrl = CustomFunctions.resolveImageUrl(thumbnail);
    final fallback = ColoredBox(
      color: AppColors.grey2,
      child: ExcludeSemantics(
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AppTextView.title1(
              title.characters.firstOrNull?.toUpperCase() ?? '',
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: imageUrl == null
          ? fallback
          : Image.network(
              imageUrl,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              frameBuilder: (_, child, frame, _) =>
                  frame == null ? fallback : child,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}
