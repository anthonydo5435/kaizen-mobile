import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_selection_sheet.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../learning_track_strings.dart';
import 'learning_track_form_fields.dart';

class LearningTrackBreakSheet extends StatefulWidget {
  const LearningTrackBreakSheet({super.key, this.initialBreak});

  final LearningTrackBreak? initialBreak;

  @override
  State<LearningTrackBreakSheet> createState() =>
      _LearningTrackBreakSheetState();
}

class _LearningTrackBreakSheetState extends State<LearningTrackBreakSheet> {
  late final _title = TextEditingController(text: widget.initialBreak?.title);
  late final _description = TextEditingController(
    text: widget.initialBreak?.subtitle,
  );
  late final _fields = Listenable.merge([_title, _description]);

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppSelectionSheet(
    heightFactor: MediaQuery.viewInsetsOf(context).bottom > 0 ? 0.94 : 0.72,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFilterSheetHeader(
          title: widget.initialBreak == null
              ? LearningTrackStrings.addBreak
              : LearningTrackStrings.editBreak,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              LearningTrackTextField(
                label: LearningTrackStrings.breakTitle,
                controller: _title,
                editable: true,
                maxLength: 50,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 8),
              LearningTrackTextField(
                label: LearningTrackStrings.breakDescription,
                controller: _description,
                editable: true,
                maxLength: 500,
                maxLines: 3,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: ListenableBuilder(
            listenable: _fields,
            builder: (context, _) {
              final title = _title.text.trim();
              final description = _description.text.trim();
              return AppButton(
                text: LearningTrackStrings.save,
                minimumHeight: 44,
                onPressed: title.isEmpty || description.isEmpty
                    ? null
                    : () => Navigator.pop(
                        context,
                        LearningTrackBreak(
                          title,
                          description,
                          id: widget.initialBreak?.id,
                        ),
                      ),
              );
            },
          ),
        ),
      ],
    ),
  );
}
