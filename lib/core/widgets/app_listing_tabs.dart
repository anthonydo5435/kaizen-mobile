import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'app_text_view.dart';

class AppListingTabs extends StatelessWidget {
  const AppListingTabs({
    super.key,
    required this.tabs,
    this.maxLabelLines = 1,
    this.scrollable = false,
  });

  final List<({String title, bool isSelected, VoidCallback onTap})> tabs;
  final int maxLabelLines;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      spacing: 6,
      children: tabs
          .map((tab) {
            final button = Semantics(
              button: true,
              selected: tab.isSelected,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: tab.onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: tab.isSelected
                        ? AppColors.secondaryColor
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: AppTextView.body3(
                    tab.title,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    textAlign: TextAlign.center,
                    maxLines: maxLabelLines,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            );
            return Expanded(
              child: scrollable
                  ? _RevealSelectedTab(
                      isSelected: tab.isSelected,
                      child: button,
                    )
                  : button,
            );
          })
          .toList(growable: false),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(12),
      ),
      child: scrollable
          ? LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: IntrinsicWidth(child: row),
                ),
              ),
            )
          : row,
    );
  }
}

/// Follows selection changes made by an adjacent page swipe or a tab tap.
class _RevealSelectedTab extends StatefulWidget {
  const _RevealSelectedTab({required this.isSelected, required this.child});

  final bool isSelected;
  final Widget child;

  @override
  State<_RevealSelectedTab> createState() => _RevealSelectedTabState();
}

class _RevealSelectedTabState extends State<_RevealSelectedTab> {
  @override
  void didUpdateWidget(covariant _RevealSelectedTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isSelected || oldWidget.isSelected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isSelected) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
