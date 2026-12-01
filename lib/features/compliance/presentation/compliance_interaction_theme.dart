import 'package:flutter/material.dart';

class ComplianceInteractionTheme extends StatelessWidget {
  const ComplianceInteractionTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dates = DatePickerTheme.of(context);
    final switches = SwitchTheme.of(context);
    final checkboxes = CheckboxTheme.of(context);
    return Theme(
      data: theme.copyWith(
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        filledButtonTheme: FilledButtonThemeData(
          style: complianceButtonStyle(FilledButtonTheme.of(context).style),
        ),
        textButtonTheme: TextButtonThemeData(
          style: complianceButtonStyle(TextButtonTheme.of(context).style),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: complianceButtonStyle(OutlinedButtonTheme.of(context).style),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: complianceButtonStyle(IconButtonTheme.of(context).style),
        ),
        switchTheme: switches.copyWith(
          overlayColor: _withoutPress(switches.overlayColor),
        ),
        checkboxTheme: checkboxes.copyWith(
          overlayColor: _withoutPress(checkboxes.overlayColor),
        ),
        datePickerTheme: dates.copyWith(
          dayOverlayColor: _withoutPress(dates.dayOverlayColor),
          yearOverlayColor: _withoutPress(dates.yearOverlayColor),
        ),
        tabBarTheme: theme.tabBarTheme.copyWith(
          overlayColor: _withoutPress(theme.tabBarTheme.overlayColor),
        ),
      ),
      child: child,
    );
  }
}

ButtonStyle complianceButtonStyle(ButtonStyle? style) =>
    (style ?? const ButtonStyle()).copyWith(
      splashFactory: NoSplash.splashFactory,
      overlayColor: _withoutPress(style?.overlayColor),
    );

ButtonStyle inheritComplianceButtonStyle(
  BuildContext context,
  ButtonStyle style,
) => Theme.of(context).splashFactory == NoSplash.splashFactory
    ? complianceButtonStyle(style)
    : style;

WidgetStateProperty<Color?> _withoutPress(
  WidgetStateProperty<Color?>? overlay,
) => WidgetStateProperty.resolveWith(
  (states) => states.contains(WidgetState.pressed)
      ? Colors.transparent
      : overlay?.resolve(states),
);

MaterialPageRoute<T> complianceThemedRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final themes = InheritedTheme.capture(
    from: context,
    to: Navigator.of(context).context,
  );
  return MaterialPageRoute<T>(
    builder: (context) => themes.wrap(builder(context)),
  );
}
