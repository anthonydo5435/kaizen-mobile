import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_strings.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../../core/widgets/app_listing_search_bar.dart';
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
  final seatSearchController = TextEditingController();
  final Map<String, DocumentCenterSeat> _selected;
  bool _allSeats;
  bool _hasExpiry;
  String _seatQuery = '';
  String? _validation;

  bool get allSeats => _allSeats;
  bool get hasExpiry => _hasExpiry;
  String? get validation => _validation;
  bool isSelected(String id) => _selected.containsKey(id);

  List<DocumentCenterSeat> get matchingSeats {
    final seats = data ?? const <DocumentCenterSeat>[];
    if (_seatQuery.isEmpty) return seats;
    return seats
        .where((seat) => seat.title.toLowerCase().contains(_seatQuery))
        .toList(growable: false);
  }

  void searchSeats(String value) {
    final query = value.trim().toLowerCase();
    if (query == _seatQuery) return;
    _seatQuery = query;
    notifyListeners();
  }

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
    seatSearchController.dispose();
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
    final seats = editor.matchingSeats;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      itemCount: 1 + (editor.allSeats ? 0 : seats.length),
      itemBuilder: (context, index) {
        if (index == 0) {
          return _TypeDetailsFields(
            editor: editor,
            hasSeats: editor.data?.isNotEmpty ?? false,
            hasMatches: seats.isNotEmpty,
          );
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
  const _TypeDetailsFields({
    required this.editor,
    required this.hasSeats,
    required this.hasMatches,
  });

  final _DocumentTypeEditor editor;
  final bool hasSeats;
  final bool hasMatches;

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
          focusedBorder: documentCenterFocusedInputBorder,
        ),
      ),
      _buildExpirySwitch(context),
      const AppTextView.body2(
        DocumentCenterStrings.selectSeats,
        color: AppColors.textPrimary,
      ),
      if (hasSeats && !editor.allSeats)
        IgnorePointer(
          ignoring: editor.isSaving,
          child: AppListingSearchBar(
            controller: editor.seatSearchController,
            hintText: AppStrings.seatProfileSearchHint,
            focusedBorderColor: AppColors.secondaryColor,
            onChanged: editor.searchSeats,
          ),
        ),
      if (editor.manageAll)
        AppRadioSelectionTile(
          title: DocumentCenterStrings.allSeats,
          isSelected: editor.allSeats,
          onTap: editor.isSaving ? null : editor.selectAll,
        ),
      if (!hasMatches && !editor.allSeats)
        DocumentCenterMessage(
          hasSeats
              ? DocumentCenterStrings.noMatchingSeats
              : DocumentCenterStrings.noSeats,
        ),
      if ((editor.validation ?? editor.writeError) case final error?)
        AppTextView.body3(error, color: AppColors.hexff7d7d),
    ],
  );

  Widget _buildExpirySwitch(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      tileColor: AppColors.surfaceDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: const AppTextView.body2(
        DocumentCenterStrings.requireExpiry,
        color: AppColors.textPrimary,
      ),
      value: editor.hasExpiry,
      inactiveThumbColor: AppColors.textPrimary,
      activeThumbColor: AppColors.textPrimary,
      inactiveTrackColor: colors.surfaceContainerHighest.withValues(
        alpha: 0.12,
      ),
      activeTrackColor: AppColors.textPrimary.withAlpha(0x80),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : colors.onSurface.withValues(alpha: 0.12),
      ),
      onChanged: editor.isSaving || editor.document != null
          ? null
          : editor.trackExpiry,
    );
  }
}
