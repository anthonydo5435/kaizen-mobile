import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/utils/custom_functions.dart';
import '../../domain/entities/learning_module_detail_track.dart';
import '../../domain/entities/learning_track_browse.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../../domain/repositories/learning_track_browse_repository.dart';
import '../learning_track_strings.dart';
import 'document_center_controller.dart' show documentCenterMemberRoleLabel;

class LearningTrackStatusController extends ChangeNotifier {
  LearningTrackStatusController(this._repository);

  final LearningTrackBrowseRepository _repository;
  final searchController = TextEditingController();
  LearningTrackTeamStatus? _status;
  String _search = '';
  String? _filter;
  String? _error;
  bool _loading = true;
  bool _disposed = false;
  int _request = 0;

  LearningTrackTeamStatus? get status => _status;
  String? get filter => _filter;
  String? get error => _error;
  bool get loading => _loading;

  List<LearningTrackMember> get members => (_status?.members ?? [])
      .where(
        (member) =>
            member.name.toLowerCase().contains(_search) &&
            _matchesStatus(member.status),
      )
      .toList(growable: false);

  bool _matchesStatus(String raw) {
    final status = CustomFunctions.normalizedStatus(raw);
    return switch (_filter) {
      null => true,
      'pending' => const {
        'pending',
        'in progress',
        'due',
        'due by',
        'extended deadline',
      }.contains(status),
      'due by' => status == 'due' || status == 'due by',
      _ => status == _filter,
    };
  }

  void search(String query) {
    _search = query.trim().toLowerCase();
    notifyListeners();
  }

  void filterBy(String? value) {
    if (_filter == value) return;
    _filter = value;
    notifyListeners();
  }

  Future<void> load() async {
    if (_disposed) return;
    final request = ++_request;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final status = await _repository.teamStatus();
      if (_disposed || request != _request) return;
      _status = status;
    } catch (error) {
      if (_disposed || request != _request) return;
      _error = learningTrackError(error, LearningTrackStrings.statusLoadFailed);
    }
    _loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    searchController.dispose();
    super.dispose();
  }
}

abstract class LearningTrackPagedController<T> extends ChangeNotifier {
  final List<T> _items = [];
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
  bool _disposed = false;
  int _request = 0;
  int? _nextPage;

  List<T> get items => List.unmodifiable(_items);
  String? get error => _error;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get hasNextPage => _nextPage != null;
  bool get disposed => _disposed;

  String get loadError;
  Future<LearningTrackPage<T>> fetch(int page);

  void reset() {
    if (_disposed) return;
    _request++;
    _items.clear();
    _error = null;
    _nextPage = null;
    _loading = true;
    _loadingMore = false;
    notifyListeners();
  }

  Future<void> load() async {
    if (_disposed) return;
    reset();
    await _loadPage(1);
  }

  Future<void> loadMore() async {
    final page = _nextPage;
    if (_disposed || _loading || _loadingMore || page == null) return;
    _loadingMore = true;
    _error = null;
    notifyListeners();
    await _loadPage(page);
  }

  Future<void> _loadPage(int page) async {
    final request = ++_request;
    try {
      final response = await fetch(page);
      if (_disposed || request != _request) return;
      _items.addAll(response.items);
      _nextPage = response.nextPage;
    } catch (error) {
      if (_disposed || request != _request) return;
      _error = learningTrackError(error, loadError);
    }
    _loading = false;
    _loadingMore = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class LearningTrackCatalogController
    extends LearningTrackPagedController<LearningTrackCatalogItem> {
  LearningTrackCatalogController(this._repository);

  final LearningTrackBrowseRepository _repository;
  final searchController = TextEditingController();
  String _search = '';
  LearningTrackCatalogFilter _filter = (seatId: null, schedule: null);
  Timer? _debounce;
  bool _visited = false;

  LearningTrackCatalogFilter get filter => _filter;
  @override
  String get loadError => LearningTrackStrings.catalogLoadFailed;
  @override
  Future<LearningTrackPage<LearningTrackCatalogItem>> fetch(int page) =>
      _repository.catalog(page: page, search: _search, filter: _filter);

  Future<void> open() async {
    if (_visited) return;
    _visited = true;
    await load();
  }

  Future<void> refreshIfVisited() async {
    if (_visited) await load();
  }

  Future<List<LearningTrackOption>> seats() => _repository.catalogSeats();

  void search(String query) {
    final value = query.trim();
    if (_search == value) return;
    _search = value;
    _debounce?.cancel();
    if (value.isEmpty) {
      unawaited(load());
      return;
    }
    reset();
    _debounce = Timer(const Duration(milliseconds: 400), load);
  }

  void applyFilter(LearningTrackCatalogFilter value) {
    if (_filter == value) return;
    _filter = value;
    unawaited(load());
  }

  @override
  Future<void> load() {
    _debounce?.cancel();
    return super.load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    searchController.dispose();
    super.dispose();
  }
}

class LearningTrackMemberController
    extends LearningTrackPagedController<LearningTrackModuleDetail> {
  LearningTrackMemberController(
    this._repository,
    this.memberId,
    this._canWrite,
  );

  final LearningTrackBrowseRepository _repository;
  final String memberId;
  final bool Function() _canWrite;
  String _roleLabel = '';
  bool _loadingRoles = false;
  String? _activeAssignment;
  String? _writeError;

  String get roleLabel =>
      _roleLabel.isEmpty ? LearningTrackStrings.unknownMember : _roleLabel;
  String? get activeAssignment => _activeAssignment;
  String? get writeError => _writeError;
  @override
  String get loadError => LearningTrackStrings.assignmentsLoadFailed;

  @override
  Future<LearningTrackPage<LearningTrackModuleDetail>> fetch(int page) =>
      _repository.memberAssignments(memberId, page: page);

  Future<void> loadAssignmentsAndRoles() async {
    await Future.wait([load(), _loadRoles()]);
  }

  Future<void> _loadRoles() async {
    if (disposed || _loadingRoles) return;
    _loadingRoles = true;
    try {
      final roles = await _repository.memberRoles(memberId);
      if (disposed) return;
      _roleLabel = roles.map(documentCenterMemberRoleLabel).toSet().join(', ');
      notifyListeners();
    } on ApiError {
      // The assignments can still be used if the optional role details fail.
    } finally {
      _loadingRoles = false;
    }
  }

  bool canCancel(LearningTrackModuleDetail track) =>
      track.uuid?.isNotEmpty == true &&
      !CustomFunctions.isPassedStatus(track.status) &&
      !CustomFunctions.isCancelledStatus(track.status);

  DateTime? latestNewDeadline(LearningTrackModuleDetail track, DateTime today) {
    if (track.uuid?.isNotEmpty != true ||
        CustomFunctions.normalizedStatus(track.status) != 'non compliant') {
      return null;
    }

    final daysUntilNext = switch (track.schedule) {
      'every_90_days_after_90_days_post_hire' => 89,
      'every_180_days_after_90_days_post_hire' => 179,
      'every_365_days_after_90_days_post_hire' => 364,
      _ => null,
    };
    var latest = DateTime(today.year, today.month, today.day + 7);
    if (daysUntilNext == null) return latest;
    final timestamp = int.tryParse(track.createdAt ?? '');
    final created = timestamp == null
        ? DateTime.tryParse(track.createdAt ?? '')?.toLocal()
        : DateTime.fromMillisecondsSinceEpoch(
            timestamp.abs() < 100000000000 ? timestamp * 1000 : timestamp,
          );
    if (created == null) return latest;
    final cutoff = DateTime(
      created.year,
      created.month,
      created.day + daysUntilNext,
    );
    if (cutoff.isBefore(latest)) latest = cutoff;
    return latest.isBefore(today) ? null : latest;
  }

  Future<bool> cancel(LearningTrackModuleDetail track) async {
    if (!canCancel(track)) return false;
    return _write(track.uuid!, () => _repository.cancelAssignment(track.uuid!));
  }

  Future<bool> extend(LearningTrackModuleDetail track, DateTime deadline) {
    final today = DateUtils.dateOnly(DateTime.now());
    final latest = latestNewDeadline(track, today);
    if (latest == null ||
        deadline.isBefore(today) ||
        deadline.isAfter(latest)) {
      return Future.value(false);
    }
    return _write(
      track.uuid!,
      () => _repository.extendDeadline(
        track.uuid!,
        CustomFunctions.apiDateString(date: deadline),
      ),
    );
  }

  Future<bool> _write(String id, Future<void> Function() action) async {
    if (disposed || _activeAssignment != null || !_canWrite()) return false;
    _activeAssignment = id;
    _writeError = null;
    notifyListeners();
    try {
      await action();
      if (disposed) return false;
      await load();
      return !disposed;
    } catch (error) {
      _writeError = learningTrackError(
        error,
        LearningTrackStrings.assignmentSaveFailed,
      );
      return false;
    } finally {
      _activeAssignment = null;
      if (!disposed) notifyListeners();
    }
  }
}

class LearningTrackSendController extends ChangeNotifier {
  LearningTrackSendController(this._repository, this._track, this._canWrite);

  final LearningTrackBrowseRepository _repository;
  final LearningTrackCatalogItem _track;
  final bool Function() _canWrite;
  List<LearningTrackMember> _recipients = const [];
  String? _selectedId;
  String? _error;
  bool _loading = true;
  bool _sending = false;
  bool _disposed = false;

  List<LearningTrackMember> get recipients => _recipients;
  String? get selectedId => _selectedId;
  String? get error => _error;
  bool get loading => _loading;
  bool get sending => _sending;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final recipients = await _repository.recipients(_track.seatId);
      if (_disposed) return;
      _recipients = recipients;
    } catch (error) {
      if (_disposed) return;
      _error = learningTrackError(
        error,
        LearningTrackStrings.recipientsLoadFailed,
      );
    }
    _loading = false;
    notifyListeners();
  }

  void select(String id) {
    if (_sending) return;
    _selectedId = id;
    _error = null;
    notifyListeners();
  }

  Future<bool> send(Future<bool> Function() confirmReassign) async {
    final recipient = _selectedId;
    if (_sending || _loading || recipient == null || !_canWrite()) return false;
    _sending = true;
    _error = null;
    notifyListeners();
    try {
      final existing = await _repository.assignmentExists(_track.id, recipient);
      if (_disposed || !_canWrite()) return false;
      if (existing && !await confirmReassign()) return false;
      if (_disposed || !_canWrite()) return false;
      await _repository.assign(_track.id, recipient);
      return !_disposed;
    } catch (error) {
      _error = learningTrackError(
        error,
        LearningTrackStrings.assignmentSaveFailed,
      );
      return false;
    } finally {
      _sending = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

String learningTrackError(Object error, String fallback) =>
    error is ApiError && error.statusCode != null && error.statusCode! < 500
    ? error.message
    : fallback;
