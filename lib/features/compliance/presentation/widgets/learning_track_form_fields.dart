import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_radio_selection_tile.dart';
import '../../../../core/widgets/app_selection_sheet.dart';
import '../../../../core/widgets/app_text_view.dart';
import '../../../../core/widgets/fast_circular_progress.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../learning_track_strings.dart';

InputDecoration learningTrackFieldDecoration(
  String label, {
  String? hint,
  String? error,
  String? suffixText,
  Widget? suffixIcon,
  bool compact = false,
}) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(
      color: compact
          ? AppColors.fieldBorder.withValues(alpha: 0.42)
          : AppColors.grey1,
    ),
  );
  final errorBorder = compact
      ? border.copyWith(
          borderSide: const BorderSide(color: AppColors.hexff7d7d),
        )
      : null;
  return InputDecoration(
    labelText: label,
    hintText: hint,
    hintStyle: compact ? const TextStyle(color: AppColors.textSecondary) : null,
    errorText: error,
    errorMaxLines: compact ? 3 : null,
    errorStyle: compact ? const TextStyle(color: AppColors.hexff7d7d) : null,
    suffixText: suffixText,
    suffixStyle: compact
        ? const TextStyle(color: AppColors.textSecondary)
        : null,
    suffixIcon: suffixIcon,
    suffixIconConstraints: compact
        ? const BoxConstraints(minWidth: 36, minHeight: 40)
        : null,
    isDense: true,
    filled: true,
    fillColor: AppColors.surfaceDark,
    labelStyle: TextStyle(
      color: AppColors.textSecondary,
      fontSize: compact ? 14 : null,
    ),
    counterStyle: compact
        ? const TextStyle(color: AppColors.textSecondary, fontSize: 10)
        : null,
    contentPadding: EdgeInsets.symmetric(
      horizontal: 12,
      vertical: compact ? 12 : 14,
    ),
    border: border,
    enabledBorder: border,
    disabledBorder: border,
    errorBorder: errorBorder,
    focusedErrorBorder: errorBorder,
    focusedBorder: border.copyWith(
      borderSide: const BorderSide(color: AppColors.secondaryColor),
    ),
  );
}

class LearningTrackTextField extends StatelessWidget {
  const LearningTrackTextField({
    super.key,
    required this.label,
    required this.controller,
    this.onChanged,
    this.error,
    this.hint,
    this.suffix,
    this.numeric = false,
    this.maxNumericValue,
    this.maxLength,
    this.maxLines = 1,
    this.editable,
    this.textInputAction,
    this.compact = false,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final String? error;
  final String? hint;
  final String? suffix;
  final bool numeric;
  final int? maxNumericValue;
  final int? maxLength;
  final int maxLines;
  final bool? editable;
  final TextInputAction? textInputAction;
  final bool compact;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    readOnly: !(editable ?? (onChanged != null)),
    onChanged: onChanged,
    onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
    maxLines: maxLines,
    maxLength: maxLength,
    keyboardType: numeric ? TextInputType.number : null,
    textInputAction: textInputAction,
    inputFormatters: numeric
        ? [
            FilteringTextInputFormatter.digitsOnly,
            if (maxNumericValue case final limit?)
              TextInputFormatter.withFunction((previous, next) {
                if (next.text.isEmpty || !next.composing.isCollapsed) {
                  return next;
                }
                final value = int.tryParse(next.text);
                return value != null && value <= limit ? next : previous;
              }),
          ]
        : null,
    style: TextStyle(
      color: AppColors.textPrimary,
      fontSize: compact ? 14 : null,
    ),
    cursorHeight: 15,
    decoration: learningTrackFieldDecoration(
      label,
      hint: hint,
      error: error,
      suffixText: suffix,
      compact: compact,
    ),
  );
}

class LearningTrackDropdown extends StatelessWidget {
  const LearningTrackDropdown({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.allLabel,
    this.error,
  });

  final String label;
  final List<LearningTrackOption> options;
  final String? value;
  final ValueChanged<String?>? onChanged;
  final String? allLabel;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final selected = options.any((option) => option.id == value) ? value : null;
    return DropdownButtonFormField<String>(
      key: ValueKey((label, selected)),
      initialValue: selected ?? (allLabel == null ? null : ''),
      decoration: learningTrackFieldDecoration(label, error: error),
      isExpanded: true,
      dropdownColor: AppColors.surfaceDark,
      style: const TextStyle(color: AppColors.textPrimary),
      icon: const Icon(
        Icons.keyboard_arrow_down,
        color: AppColors.textSecondary,
      ),
      items: [
        if (allLabel != null)
          DropdownMenuItem(value: '', child: Text(allLabel!)),
        ...options.map(
          (option) => DropdownMenuItem(
            value: option.id,
            child: Text(
              option.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: onChanged == null
          ? null
          : (value) {
              onChanged!(value == '' ? null : value);
            },
    );
  }
}

class LearningTrackSeatField extends LearningTrackChoiceField {
  const LearningTrackSeatField({
    super.key,
    required List<LearningTrackOption> seats,
    required super.value,
    required super.onChanged,
    super.error,
    super.compact,
    super.isLoading,
  }) : super(
         label: LearningTrackStrings.seat,
         hint: LearningTrackStrings.chooseSeat,
         options: seats,
         searchHint: LearningTrackStrings.searchSeats,
       );
}

class LearningTrackChoiceField extends StatelessWidget {
  const LearningTrackChoiceField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.error,
    this.hint,
    this.searchHint,
    this.compact = false,
    this.isLoading = false,
  });

  final String label;
  final List<LearningTrackOption> options;
  final LearningTrackOption? value;
  final ValueChanged<LearningTrackOption>? onChanged;
  final String? error;
  final String? hint;
  final String? searchHint;
  final bool compact;
  final bool isLoading;

  Future<void> _pick(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final selection = await showModalBottomSheet<LearningTrackOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ChoicePicker(
        title: label,
        options: options,
        current: value,
        searchHint: searchHint,
      ),
    );
    if (selection != null && context.mounted) onChanged?.call(selection);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null && !isLoading;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: enabled ? () => _pick(context) : null,
      child: InputDecorator(
        isEmpty: value == null && hint == null,
        decoration: learningTrackFieldDecoration(
          label,
          error: error,
          compact: compact,
          suffixIcon: isLoading
              ? const Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: SizedBox.square(
                    dimension: 16,
                    child: FastCircularProgressIndicator(width: 16, height: 16),
                  ),
                )
              : enabled
              ? const Icon(
                  Icons.keyboard_arrow_down,
                  color: AppColors.textSecondary,
                )
              : null,
        ).copyWith(enabled: enabled),
        child: AppTextView.body(
          value?.title ?? hint ?? '',
          color: value == null
              ? AppColors.textSecondary
              : AppColors.textPrimary,
          fontSize: compact ? 14 : null,
        ),
      ),
    );
  }
}

class _ChoicePicker extends StatefulWidget {
  const _ChoicePicker({
    required this.title,
    required this.options,
    required this.current,
    required this.searchHint,
  });

  final String title;
  final List<LearningTrackOption> options;
  final LearningTrackOption? current;
  final String? searchHint;

  @override
  State<_ChoicePicker> createState() => _ChoicePickerState();
}

class _ChoicePickerState extends State<_ChoicePicker> {
  final _search = ValueNotifier('');

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppSelectionSheet(
    child: Column(
      children: [
        if (widget.searchHint case final hint?)
          AppSelectionHeader(
            title: widget.title,
            searchHint: hint,
            onSearchChanged: (query) =>
                _search.value = query.trim().toLowerCase(),
          )
        else
          AppFilterSheetHeader(
            title: widget.title,
            onClose: () => Navigator.pop(context),
          ),
        Expanded(
          child: ValueListenableBuilder(
            valueListenable: _search,
            builder: (context, query, _) {
              final options = widget.options
                  .where((seat) => seat.title.toLowerCase().contains(query))
                  .toList();
              if (options.isEmpty) {
                return const Center(
                  child: Text(LearningTrackStrings.noMatchingOptions),
                );
              }
              return ListView.builder(
                itemCount: options.length,
                itemBuilder: (context, index) => AppRadioSelectionTile(
                  title: options[index].title,
                  isSelected: options[index].id == widget.current?.id,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  onTap: () => Navigator.pop(context, options[index]),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}
