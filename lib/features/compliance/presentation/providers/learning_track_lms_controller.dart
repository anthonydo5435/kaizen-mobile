import 'dart:async';

import 'package:flutter/material.dart';

import '../../../seat_profile/domain/entities/seat_profile_detail.dart';
import '../../../seat_profile/domain/usecases/get_seat_profiles_usecase.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../../domain/repositories/learning_track_repository.dart';

typedef LearningTrackLmsFilters = ({
  LearningTrackOption? seat,
  LearningTrackOption? category,
  LearningTrackOption? description,
  bool sortByMilestone,
});

class LearningTrackLmsController extends ChangeNotifier {
  LearningTrackLmsController(
    this.repository,
    this.getSeatProfiles, {
    required LearningTrackOption? initialSeat,
    required Set<String> addedIds,
  }) : _filters = (
         seat: initialSeat,
         category: null,
         description: null,
         sortByMilestone: false,
       ),
       _addedIds = addedIds;

  final LearningTrackRepository repository;
  final GetSeatProfilesUseCase getSeatProfiles;
  final Set<String> _addedIds;
  final searchController = TextEditingController();
  final Map<String, LearningTrackLesson> _selected = {};
  List<LearningTrackLesson> _lessons = const [];
  LearningTrackLmsFilters _filters;
  String _query = '';
  bool _general = false;
  bool _loadingLessons = false;
  bool _lessonsError = false;
  bool _disposed = false;
  int _lessonRequest = 0;

  LearningTrackLmsFilters get filters => _filters;
  bool get general => _general;
  bool get loadingLessons => _loadingLessons;
  bool get lessonsError => _lessonsError;
  bool get hasSearch => _query.isNotEmpty;
  List<LearningTrackLesson> get selected => _selected.values.toList();
  int get selectedCount => _selected.length;

  List<LearningTrackLesson> get lessons {
    final matches = _lessons
        .where((lesson) => lesson.title.toLowerCase().contains(_query))
        .toList();
    if (_general || !_filters.sortByMilestone) return matches;
    return matches..sort((a, b) {
      final first = a.milestone;
      final second = b.milestone;
      if (first == null) return second == null ? 0 : 1;
      return second == null ? -1 : first.compareTo(second);
    });
  }

  bool isAdded(String id) => _addedIds.contains(id);
  bool isSelected(String id) => _selected.containsKey(id);
  bool canSelectLesson(LearningTrackLesson lesson) =>
      lesson.hasQuizQuestions && !isAdded(lesson.id);

  void search(String query) {
    _query = query.trim().toLowerCase();
    notifyListeners();
  }

  void clearSearch() {
    searchController.clear();
    search('');
  }

  Future<void> loadLessons() async {
    final request = ++_lessonRequest;
    _lessons = const [];
    _lessonsError = false;
    _loadingLessons = true;
    notifyListeners();
    try {
      final lessons = await repository.getLessons(
        general: _general,
        seatId: _filters.seat?.id,
        categoryId: _filters.category?.id,
        descriptionId: _filters.description?.id,
      );
      if (_disposed || request != _lessonRequest) return;
      _lessons = lessons;
      for (final lesson in lessons) {
        if (!lesson.hasQuizQuestions) _selected.remove(lesson.id);
      }
    } catch (_) {
      if (_disposed || request != _lessonRequest) return;
      _lessonsError = true;
    }
    _loadingLessons = false;
    notifyListeners();
  }

  void applyFilters(LearningTrackLmsFilters value) {
    if (_filters == value) return;
    final sourceChanged =
        _filters.seat?.id != value.seat?.id ||
        _filters.category?.id != value.category?.id ||
        _filters.description?.id != value.description?.id;
    _filters = value;
    if (sourceChanged) {
      unawaited(loadLessons());
    } else {
      notifyListeners();
    }
  }

  void selectGeneral(bool value) {
    if (_general == value) return;
    _general = value;
    unawaited(loadLessons());
  }

  void toggleLesson(LearningTrackLesson lesson) {
    if (!canSelectLesson(lesson)) return;
    if (_selected.remove(lesson.id) == null) _selected[lesson.id] = lesson;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    searchController.dispose();
    super.dispose();
  }
}

/// Owns pending filter choices until the picker confirms them.
class LearningTrackLmsFilterController extends ChangeNotifier {
  LearningTrackLmsFilterController(this._picker) : _draft = _picker.filters;

  final LearningTrackLmsController _picker;
  final Map<String, List<SeatProfileCategory>> _seatCategories = {};
  List<LearningTrackOption> _seats = const [];
  LearningTrackLmsFilters _draft;
  bool _loading = true;
  bool _error = false;
  bool _disposed = false;
  int _request = 0;

  LearningTrackLmsFilters get draft => _draft;
  List<LearningTrackOption> get seats => _seats;
  bool get loading => _loading;
  bool get error => _error;

  List<SeatProfileCategory> get categories =>
      _seatCategories[_draft.seat?.id] ?? const [];

  List<SeatProfileDescription> get descriptions =>
      categories
          .where((category) => category.id == _draft.category?.id)
          .firstOrNull
          ?.descriptions ??
      const [];

  Future<void> load() async {
    final request = ++_request;
    final seatId = _draft.seat?.id;
    _loading = true;
    _error = false;
    notifyListeners();
    try {
      if (_seats.isEmpty) {
        final seats = await _picker.repository.getSeats(subordinateOnly: false);
        if (_disposed || request != _request) return;
        _seats = [...seats]
          ..sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          );
      }
      if (seatId != null && !_seatCategories.containsKey(seatId)) {
        final details = await _picker.getSeatProfiles.getSeatProfileDetail(
          seatId,
        );
        if (_disposed || request != _request) return;
        _seatCategories[seatId] = details.categories;
      }
    } catch (_) {
      if (_disposed || request != _request) return;
      _error = true;
    }
    _loading = false;
    notifyListeners();
  }

  void selectSeat(LearningTrackOption option) {
    final seat = option.id.isEmpty ? null : option;
    if (_draft.seat?.id == seat?.id) return;
    _draft = (
      seat: seat,
      category: null,
      description: null,
      sortByMilestone: _draft.sortByMilestone,
    );
    unawaited(load());
  }

  void selectCategory(LearningTrackOption option) {
    final category = option.id.isEmpty ? null : option;
    if (_draft.category?.id == category?.id) return;
    _draft = (
      seat: _draft.seat,
      category: category,
      description: null,
      sortByMilestone: _draft.sortByMilestone,
    );
    notifyListeners();
  }

  void selectDescription(LearningTrackOption option) {
    _draft = (
      seat: _draft.seat,
      category: _draft.category,
      description: option.id.isEmpty ? null : option,
      sortByMilestone: _draft.sortByMilestone,
    );
    notifyListeners();
  }

  void sortByMilestone(bool value) {
    _draft = (
      seat: _draft.seat,
      category: _draft.category,
      description: _draft.description,
      sortByMilestone: value,
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
