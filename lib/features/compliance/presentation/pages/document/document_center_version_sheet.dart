import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_strings.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../../core/widgets/app_selection_sheet.dart';
import '../../../../../core/widgets/app_text_view.dart';
import '../../../domain/entities/compliance_document.dart';
import '../../../domain/entities/document_center.dart';
import '../../../domain/repositories/document_center_repository.dart';
import '../../document_center_strings.dart';
import '../../document_center_theme.dart';
import '../../providers/document_center_controller.dart';
import '../../widgets/document_center_widgets.dart';

enum DocumentVersionAction { edit, approve, reject }

Future<bool> showDocumentVersionSheet(
  BuildContext context, {
  required DocumentCenterRepository repository,
  required ComplianceDocument assignment,
  required DocumentCenterVersion version,
  required DocumentVersionAction action,
  required bool Function() canWrite,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChangeNotifierProvider(
        create: (_) => _DocumentVersionEditor(
          repository,
          assignment,
          version,
          action,
          canWrite,
        ),
        child: const _DocumentVersionSheet(),
      ),
    ) ??
    false;

class _DocumentVersionEditor extends ChangeNotifier {
  _DocumentVersionEditor(
    this.repository,
    this.assignment,
    this.version,
    this.action,
    this.canWrite,
  ) : primary = TextEditingController(
        text: action == DocumentVersionAction.edit ? version.name : '',
      ),
      description = TextEditingController(text: version.description),
      _expiry = documentCenterVersionExpiry(assignment, version);

  final DocumentCenterRepository repository;
  final ComplianceDocument assignment;
  final DocumentCenterVersion version;
  final DocumentVersionAction action;
  final bool Function() canWrite;
  final TextEditingController primary;
  final TextEditingController description;
  DateTime? _expiry;
  String? _error;
  bool _saving = false;
  bool _disposed = false;

  DateTime? get expiry => _expiry;
  String? get error => _error;
  bool get saving => _saving;
  bool get showsExpiry =>
      assignment.hasExpiry && action != DocumentVersionAction.reject;

  void selectExpiry(DateTime date) {
    _expiry = date;
    notifyListeners();
  }

  Future<bool> submit() async {
    if (_saving || !canWrite()) return false;
    final text = primary.text.trim();
    _error = switch (action) {
      DocumentVersionAction.edit when text.isEmpty =>
        DocumentCenterStrings.nameRequired,
      DocumentVersionAction.edit
          when text != version.name.trim() &&
              text.characters.length >
                  AppStrings.complianceDocumentNameMaxLength =>
        AppStrings.complianceDocumentNameTooLong,
      DocumentVersionAction.reject when text.isEmpty =>
        DocumentCenterStrings.reasonRequired,
      _ when showsExpiry && _expiry == null =>
        DocumentCenterStrings.expiryRequiredError,
      _ => null,
    };
    if (_error != null) {
      notifyListeners();
      return false;
    }

    _saving = true;
    notifyListeners();
    final expiryDate = showsExpiry
        ? _expiry?.toIso8601String().split('T').first
        : null;
    try {
      switch (action) {
        case DocumentVersionAction.edit:
          await repository.updateVersion(
            assignment.id,
            DocumentCenterVersion(
              id: version.id,
              name: text,
              status: version.status,
              url: version.url,
              description: description.text.trim(),
              expiryDate: expiryDate,
            ),
          );
        case DocumentVersionAction.approve:
          await repository.review(
            assignment.id,
            approve: true,
            expiryDate: expiryDate,
          );
        case DocumentVersionAction.reject:
          await repository.review(assignment.id, approve: false, reason: text);
      }
      return !_disposed;
    } catch (error) {
      _error = documentCenterError(error, DocumentCenterStrings.saveFailed);
      return false;
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    primary.dispose();
    description.dispose();
    super.dispose();
  }
}

class _DocumentVersionSheet extends StatelessWidget {
  const _DocumentVersionSheet();

  @override
  Widget build(BuildContext context) {
    final editor = context.watch<_DocumentVersionEditor>();
    final (title, action) = switch (editor.action) {
      DocumentVersionAction.edit => (
        DocumentCenterStrings.editVersion,
        DocumentCenterStrings.save,
      ),
      DocumentVersionAction.approve => (
        DocumentCenterStrings.approveDocument,
        DocumentCenterStrings.approve,
      ),
      DocumentVersionAction.reject => (
        DocumentCenterStrings.rejectDocument,
        DocumentCenterStrings.reject,
      ),
    };
    return AppSelectionSheet(
      heightFactor: 0.72,
      isBusy: editor.saving,
      child: Column(
        children: [
          AppFilterSheetHeader(
            title: title,
            onClose: editor.saving ? null : () => Navigator.pop(context),
          ),
          Expanded(child: _VersionFields(editor: editor)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppButton(
              text: action,
              isLoading: editor.saving,
              onPressed: () async {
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

class _VersionFields extends StatelessWidget {
  const _VersionFields({required this.editor});

  final _DocumentVersionEditor editor;

  @override
  Widget build(BuildContext context) {
    final isEditing = editor.action == DocumentVersionAction.edit;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      children: [
        if (isEditing) ...[
          _textField(
            AppStrings.complianceDocumentName,
            editor.primary,
            maxLength: AppStrings.complianceDocumentNameMaxLength,
          ),
          const SizedBox(height: 12),
          _textField(
            AppStrings.complianceDocumentDescription,
            editor.description,
            maxLines: 3,
            maxLength: 300,
          ),
        ],
        if (editor.action == DocumentVersionAction.reject)
          _textField(DocumentCenterStrings.reason, editor.primary, maxLines: 3),
        if (editor.showsExpiry)
          OutlinedButton.icon(
            onPressed: editor.saving ? null : () => _pickExpiry(context),
            style: isEditing
                ? documentCenterButtonStyle(
                    OutlinedButton.styleFrom(
                      foregroundColor: AppColors.lightPurple1,
                      side: const BorderSide(color: AppColors.lightPurple1),
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                    ),
                  )
                : null,
            icon: const Icon(
              Icons.calendar_today_outlined,
              size: 16,
              color: AppColors.lightPurple1,
            ),
            label: Text(
              editor.expiry == null
                  ? DocumentCenterStrings.expiryDate
                  : MaterialLocalizations.of(
                      context,
                    ).formatShortDate(editor.expiry!),
            ),
          ),
        if (editor.error case final error?)
          AppTextView.body3(error, color: AppColors.hexff7d7d),
      ],
    );
  }

  Widget _textField(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    int? maxLength,
  }) => TextField(
    controller: controller,
    enabled: !editor.saving,
    cursorHeight: 15,
    minLines: maxLines,
    maxLines: maxLines,
    maxLength: maxLength,
    textAlignVertical: maxLines > 1 ? TextAlignVertical.top : null,
    style: const TextStyle(color: AppColors.textPrimary),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AppColors.textSecondary),
      alignLabelWithHint: maxLines > 1,
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      focusedBorder: documentCenterFocusedInputBorder,
    ),
  );

  Future<void> _pickExpiry(BuildContext context) async {
    final now = DateTime.now();
    final first = DateTime(1900);
    final last = DateTime(now.year + 100, 12, 31);
    final initial = editor.expiry ?? now;
    final picked = await showDocumentCenterExpiryPicker(
      context,
      initialDate: initial.isBefore(first)
          ? first
          : initial.isAfter(last)
          ? last
          : initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null && context.mounted) editor.selectExpiry(picked);
  }
}
