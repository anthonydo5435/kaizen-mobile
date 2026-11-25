import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/custom_functions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_confirmation_dialog.dart';
import '../../../../core/widgets/app_listing_search_bar.dart';
import '../../../../core/widgets/app_listing_tabs.dart';
import '../../../../core/widgets/app_radio_selection_tile.dart';
import '../../../../core/widgets/app_selection_sheet.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../../../core/widgets/fast_circular_progress.dart';
import '../../domain/entities/compliance_document.dart';
import '../document_center_strings.dart';
import '../providers/document_center_controller.dart';

class DocumentCenterMemberAvatar extends StatelessWidget {
  const DocumentCenterMemberAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.radius = 20,
  });

  final String name;
  final String? imageUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = CustomFunctions.resolveNetworkUrl(imageUrl);
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.surfaceDark2,
      foregroundImage: url == null ? null : NetworkImage(url),
      onForegroundImageError: url == null ? null : (_, _) {},
      child: AppTextView.body2(
        name.characters.first.toUpperCase(),
        color: AppColors.lightPurple1,
      ),
    );
  }
}

class DocumentCenterTabBar extends StatelessWidget {
  const DocumentCenterTabBar({super.key, required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => AppListingTabs(
        scrollable: true,
        tabs: labels.indexed
            .map((entry) {
              final (index, label) = entry;
              return (
                title: label,
                isSelected: controller.index == index,
                onTap: () => controller.animateTo(index),
              );
            })
            .toList(growable: false),
      ),
    );
  }
}

class DocumentCenterSearch<T> extends StatelessWidget {
  const DocumentCenterSearch({
    super.key,
    required this.controller,
    required this.hint,
    required this.filterTitle,
    required this.filters,
  });

  final DocumentCenterListController<T> controller;
  final String hint;
  final String filterTitle;
  final Map<String, String> filters;

  @override
  Widget build(BuildContext context) => AppListingSearchBar(
    controller: controller.searchController,
    hintText: hint,
    onChanged: controller.search,
    filterTooltip: filterTitle,
    onFilterTap: () async {
      FocusManager.instance.primaryFocus?.unfocus();
      final selection = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ChangeNotifierProvider(
          create: (_) => ValueNotifier(controller.filter ?? ''),
          child: _DocumentCenterFilterSheet(
            title: filterTitle,
            filters: filters,
          ),
        ),
      );
      if (context.mounted && selection != null) {
        controller.selectFilter(selection.isEmpty ? null : selection);
      }
    },
  );
}

class _DocumentCenterFilterSheet extends StatelessWidget {
  const _DocumentCenterFilterSheet({
    required this.title,
    required this.filters,
  });

  final String title;
  final Map<String, String> filters;

  @override
  Widget build(BuildContext context) {
    final selection = context.watch<ValueNotifier<String>>();
    final options = {
      '': DocumentCenterStrings.all,
      ...filters,
    }.entries.toList();
    return AppSelectionSheet(
      heightFactor: 0.65,
      child: Column(
        children: [
          AppFilterSheetHeader(
            title: title,
            onClose: () => Navigator.pop(context),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              itemCount: options.length,
              itemBuilder: (_, index) {
                final option = options[index];
                return AppRadioSelectionTile(
                  title: option.value,
                  isSelected: option.key == selection.value,
                  onTap: () => selection.value = option.key,
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: AppStrings.done,
              onPressed: () => Navigator.pop(context, selection.value),
            ),
          ),
        ],
      ),
    );
  }
}

class DocumentCenterListing extends StatelessWidget {
  const DocumentCenterListing({
    super.key,
    required this.controller,
    required this.itemCount,
    required this.itemBuilder,
    required this.emptyMessage,
    this.header,
  });

  final DocumentCenterController<Object?> controller;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final String emptyMessage;
  final Widget? header;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: controller.load,
    color: AppColors.secondaryColor,
    child: CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (header case final content?)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: content,
            ),
          ),
        if (controller.writeError case final error?)
          SliverToBoxAdapter(child: DocumentCenterMessage(error)),
        if (controller.isLoading || controller.isSaving)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: FastCircularProgressIndicator()),
          )
        else if (controller.error case final error?)
          SliverFillRemaining(
            hasScrollBody: false,
            child: DocumentCenterMessage(error, retry: controller.load),
          )
        else if (itemCount == 0)
          SliverFillRemaining(
            hasScrollBody: false,
            child: DocumentCenterMessage(emptyMessage),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 16),
            sliver: SliverList.separated(
              itemCount: itemCount,
              itemBuilder: itemBuilder,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
            ),
          ),
      ],
    ),
  );
}

class DocumentCenterMessage extends StatelessWidget {
  const DocumentCenterMessage(this.text, {super.key, this.retry});

  final String text;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextView.body2(
            text,
            color: AppColors.textSecondary,
            textAlign: TextAlign.center,
          ),
          if (retry != null)
            TextButton(
              onPressed: retry,
              child: const Text(AppStrings.actionRetry),
            ),
        ],
      ),
    ),
  );
}

class DocumentCenterStatusChip extends StatelessWidget {
  const DocumentCenterStatusChip(this.status, {super.key});

  final String? status;

  @override
  Widget build(BuildContext context) {
    final color = switch (CustomFunctions.normalizedStatus(status)) {
      'compliant' || 'approved' => AppColors.green1,
      'non compliant' || 'rejected' || 'expired' => AppColors.hexff7d7d,
      'pending approval' ||
      'pending submission' ||
      'expiring soon' => AppColors.lightPurple1,
      _ => AppColors.textSecondary,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: AppTextView.body3(
          documentCenterStatusLabel(status),
          color: color,
        ),
      ),
    );
  }
}

Future<bool> confirmDocumentCenterDeletion(
  BuildContext context, {
  required String title,
  required String description,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AppConfirmationDialog(
        title: title,
        description: description,
        confirmText: AppStrings.actionDelete,
        cancelText: AppStrings.actionCancel,
        onConfirmCallback: () async => Navigator.pop(dialog, true),
        onCancelCallback: () async => Navigator.pop(dialog, false),
      ),
    ) ??
    false;

String documentCenterDateLabel(
  BuildContext context,
  ComplianceDocument document,
) {
  if (!document.hasExpiry) return DocumentCenterStrings.noExpiry;
  final labels = MaterialLocalizations.of(context);
  final expiry = DateTime.tryParse(document.latestDocumentExpiryDate ?? '');
  if (expiry != null) {
    return DocumentCenterStrings.expiresOn(labels.formatShortDate(expiry));
  }
  final assigned = DateTime.tryParse(document.updatedAt);
  if (!document.hasLatestDocument &&
      assigned != null &&
      !CustomFunctions.isNoLongerNeededStatus(document.rawStatus)) {
    final due = assigned.toLocal().add(const Duration(days: 7));
    return DocumentCenterStrings.dueBy(labels.formatShortDate(due));
  }
  return DocumentCenterStrings.noDate;
}
