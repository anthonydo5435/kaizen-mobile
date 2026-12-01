import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/utils/custom_functions.dart';
import '../../../login/domain/entities/user_role_utils.dart';
import '../document_center_strings.dart';

class DocumentCenterController<T> extends ChangeNotifier {
  DocumentCenterController(this._fetch);

  final Future<T> Function() _fetch;
  T? _data;
  String? _error;
  String? _writeError;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _disposed = false;
  int _request = 0;

  T? get data => _data;
  String? get error => _error;
  String? get writeError => _writeError;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;

  Future<void> load({bool silent = false}) async {
    if (_disposed) return;
    final request = ++_request;
    final showFeedback = !silent || _data == null || _isLoading;
    if (showFeedback) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final data = await _fetch();
      if (_disposed || request != _request) return;
      _data = data;
      _error = null;
    } catch (error) {
      if (_disposed || request != _request || !showFeedback) return;
      _error = documentCenterError(error, DocumentCenterStrings.loadFailed);
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> save(Future<void> Function() action) async {
    if (_disposed || _isSaving) return false;
    _isSaving = true;
    _writeError = null;
    notifyListeners();
    try {
      await action();
      return !_disposed;
    } catch (error) {
      _writeError = documentCenterError(
        error,
        DocumentCenterStrings.saveFailed,
      );
      return false;
    } finally {
      _isSaving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class DocumentCenterListController<T> extends DocumentCenterController<T> {
  DocumentCenterListController(super.fetch, this._changes) {
    _changes.addListener(load);
  }

  final DocumentCenterChanges _changes;
  final searchController = TextEditingController();
  String _query = '';
  String? _filter;

  String? get filter => _filter;

  bool matchesSearch(String text) => text.toLowerCase().contains(_query);

  void search(String text) {
    _query = text.trim().toLowerCase();
    notifyListeners();
  }

  void selectFilter(String? value) {
    if (value == _filter) return;
    _filter = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _changes.removeListener(load);
    searchController.dispose();
    super.dispose();
  }
}

class DocumentCenterChanges extends ChangeNotifier {
  void refreshLists() => notifyListeners();
}

String documentCenterError(Object error, String fallback) {
  if (error is ApiError &&
      error.statusCode != null &&
      error.statusCode! < 500) {
    return error.message;
  }
  return fallback;
}

String documentCenterStatusLabel(String? status) =>
    switch (CustomFunctions.normalizedStatus(status)) {
      'non compliant' => DocumentCenterStrings.nonCompliant,
      '' => DocumentCenterStrings.unknownStatus,
      _ =>
        CustomFunctions.displayStatus(status) ??
            DocumentCenterStrings.unknownStatus,
    };

String documentCenterMemberRoleLabel(String? role) => switch (normalizeUserRole(
  role,
)) {
  'dept_lead' => DocumentCenterStrings.departmentLead,
  'csuite' => DocumentCenterStrings.cSuite,
  final value =>
    CustomFunctions.displayStatus(value) ?? DocumentCenterStrings.unknownMember,
};

bool documentCenterStatusMatches(String status, String? filter) {
  final normalized = CustomFunctions.normalizedStatus(status);
  return switch (filter) {
    null => true,
    'pending' => const {
      'pending approval',
      'pending submission',
      'rejected',
      'expiring soon',
    }.contains(normalized),
    _ => normalized == filter,
  };
}
