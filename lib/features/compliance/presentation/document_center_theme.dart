import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/app_dialog_style.dart';
import 'compliance_interaction_theme.dart';

ButtonStyle documentCenterButtonStyle(ButtonStyle? style) =>
    complianceButtonStyle(style);

Future<DateTime?> showDocumentCenterExpiryPicker(
  BuildContext context, {
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) => showDatePicker(
  context: context,
  initialDate: initialDate,
  firstDate: firstDate,
  lastDate: lastDate,
  builder: (context, child) {
    final theme = Theme.of(context);
    final colors =
        ColorScheme.fromSeed(
          seedColor: AppColors.secondaryColor,
          brightness: Brightness.dark,
        ).copyWith(
          surface: AppColors.surfaceDark,
          onSurface: AppColors.textPrimary,
          onSurfaceVariant: AppColors.textSecondary,
          primary: AppColors.secondaryColor,
          onPrimary: AppColors.bgDark,
        );
    return Theme(
      data: theme.copyWith(
        colorScheme: colors,
        textTheme: theme.textTheme.apply(
          bodyColor: AppColors.textPrimary,
          displayColor: AppColors.textPrimary,
        ),
        inputDecorationTheme: InputDecorationTheme.of(context).copyWith(
          focusedBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: AppColors.secondaryColor, width: 2),
          ),
        ),
        datePickerTheme: DatePickerTheme.of(context).copyWith(
          backgroundColor: AppColors.surfaceDark,
          shape: AppDialogStyle.shape(radius: 28),
          dayShape: WidgetStateProperty.resolveWith<OutlinedBorder?>(
            (states) => states.contains(WidgetState.selected)
                ? const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  )
                : null,
          ),
        ),
      ),
      child: child!,
    );
  },
);

MaterialPageRoute<T> documentCenterRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => complianceThemedRoute(context, builder: builder);
