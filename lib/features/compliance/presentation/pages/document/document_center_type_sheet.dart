import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_strings.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../../core/widgets/app_radio_selection_tile.dart';
import '../../../../../core/widgets/app_selection_sheet.dart';
import '../../../../../core/widgets/app_text_view.dart';
import '../../../../../core/widgets/fast_circular_progress.dart';
import '../../../domain/entities/document_center.dart';
import '../../../domain/repositories/document_center_repository.dart';
import '../../document_center_strings.dart';
import '../../providers/document_center_controller.dart';
import '../../widgets/document_center_widgets.dart';

Future<bool> showDocumentCenterTypeSheet(
  BuildContext context, {
  required DocumentCenterRepository repository,
  required DocumentCenterType? document,
  required bool manageAll,
  required Set<String> departments,
  required bool Function() canWrite,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChangeNotifierProvider(
        create: (_) => _DocumentTypeEditor(
          repository: repository,
          document: document,
          manageAll: manageAll,
          departments: departments,
          canWrite: canWrite,
        )..load(),
        child: const _DocumentTypeSheet(),
      ),
    ) ??
    false;

class _DocumentTypeEditor
    extends DocumentCenterController<List<DocumentCenterSeat>> {
  _DocumentTypeEditor({
    required this.repository,
    required this.document,
    required this.manageAll,
    required Set<String> departments,
    required this.canWrite,
  }) : nameController = TextEditingController(text: document?.name),
       _selected = {
         for (final seat in document?.seats ?? const <DocumentCenterSeat>[])
           seat.id: seat,
       },
       _allSeats = document?.allSeats ?? false,
       _hasExpiry = document?.hasExpiry ?? false,
       super(() async {
         final seats = manageAll
             ? await repository.seats()
             : (await Future.wait(
                 departments.map((id) => repository.seats(departmentId: id)),
               )).expand((seats) => seats);
         final unique = {
           for (final seat in seats) seat.id: seat,
         }.values.toList();
         return unique..sort(
           (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
         );
       });

  final DocumentCenterRepository repository;
  final DocumentCenterType? document;
  final bool manageAll;
  final bool Function() canWrite;
  final TextEditingController nameController;
  final Map<String, DocumentCenterSeat> _selected;
  bool _allSeats;
  bool _hasExpiry;
  String? _validation;

  bool get allSeats => _allSeats;
  bool get hasExpiry => _hasExpiry;
  String? get validation => _validation;
  bool isSelected(String id) => _selected.containsKey(id);

  void selectAll() {
    _allSeats = !_allSeats;
    _validation = null;
    notifyListeners();
  }

  void toggleSeat(DocumentCenterSeat seat) {
    if (_selected.remove(seat.id) == null) _selected[seat.id] = seat;
    _validation = null;
    notifyListeners();
  }

  void trackExpiry(bool value) {
    _hasExpiry = value;
    notifyListeners();
  }

  Future<bool> submit() async {
    if (isLoading || error != null || !canWrite()) return false;
    final name = nameController.text.trim();
    if (name.isEmpty || (!_allSeats && _selected.isEmpty)) {
      _validation = name.isEmpty
          ? DocumentCenterStrings.nameRequired
          : DocumentCenterStrings.selectAtLeastOneSeat;
      notifyListeners();
      return false;
    }

    return save(
      () => repository.saveType(
        DocumentCenterType(
          id: document?.id ?? '',
          name: name,
          hasExpiry: _hasExpiry,
          allSeats: _allSeats,
          seats: _selected.values.toList(growable: false),
        ),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }
}

class _DocumentTypeSheet extends StatelessWidget {
  const _DocumentTypeSheet();

  @override
  Widget build(BuildContext context) {
    final editor = context.watch<_DocumentTypeEditor>();
    return AppSelectionSheet(
      heightFactor: 0.83,
      isBusy: editor.isSaving,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFilterSheetHeader(
            title: editor.document == null
                ? DocumentCenterStrings.create
                : DocumentCenterStrings.editType,
            onClose: editor.isSaving ? null : () => Navigator.pop(context),
          ),
          Expanded(child: _DocumentTypeFields(editor: editor)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: AppButton(
              text: DocumentCenterStrings.save,
              isLoading: editor.isSaving,
              onPressed: editor.isLoading || editor.error != null
                  ? null
                  : () async {
                      FocusManager.instance.primaryFocus?.unfocus();
                      if (await editor.submit() && context.mounted) {
                        Navigator.pop(context, true);
                      }
                    },
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentTypeFields extends StatelessWidget {
  const _DocumentTypeFields({required this.editor});

  final _DocumentTypeEditor editor;

  @override
  Widget build(BuildContext context) {
    if (editor.isLoading) {
      return const Center(child: FastCircularProgressIndicator());
    }
    if (editor.error case final error?) {
      return DocumentCenterMessage(error, retry: editor.load);
    }
    final seats = editor.data ?? const <DocumentCenterSeat>[];
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      itemCount: 1 + (editor.allSeats ? 0 : seats.length),
      itemBuilder: (context, index) {
        if (index == 0) {
          return _TypeDetailsFields(editor: editor, noSeats: seats.isEmpty);
        }
        final seat = seats[index - 1];
        return AppRadioSelectionTile(
          title: seat.title,
          isSelected: editor.isSelected(seat.id),
          onTap: editor.isSaving ? null : () => editor.toggleSeat(seat),
        );
      },
    );
  }
}

class _TypeDetailsFields extends StatelessWidget {
  const _TypeDetailsFields({required this.editor, required this.noSeats});

  final _DocumentTypeEditor editor;
  final bool noSeats;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      TextField(
        controller: editor.nameController,
        enabled: !editor.isSaving,
        cursorHeight: 15,
        style: const TextStyle(color: AppColors.textPrimary),
        decoration: const InputDecoration(
          labelText: AppStrings.complianceDocumentName,
          labelStyle: TextStyle(color: AppColors.textSecondary),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const AppTextView.body2(
          DocumentCenterStrings.requireExpiry,
          color: AppColors.textPrimary,
        ),
        value: editor.hasExpiry,
        activeThumbColor: AppColors.secondaryColor,
        onChanged: editor.isSaving || editor.document != null
            ? null
            : editor.trackExpiry,
      ),
      const AppTextView.body2(
        DocumentCenterStrings.selectSeats,
        color: AppColors.textPrimary,
      ),
      if (editor.manageAll)
        AppRadioSelectionTile(
          title: DocumentCenterStrings.allSeats,
          isSelected: editor.allSeats,
          onTap: editor.isSaving ? null : editor.selectAll,
        ),
      if (noSeats && !editor.allSeats)
        const DocumentCenterMessage(DocumentCenterStrings.noSeats),
      if ((editor.validation ?? editor.writeError) case final error?)
        AppTextView.body3(error, color: AppColors.hexff7d7d),
    ],
  );
}
