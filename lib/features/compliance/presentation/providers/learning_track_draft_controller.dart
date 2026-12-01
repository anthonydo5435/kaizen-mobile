import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/network/api_error.dart';
import '../../domain/entities/learning_track_draft.dart';
import '../../domain/repositories/learning_track_repository.dart';
import '../learning_track_strings.dart';

enum LearningTrackDetailField { seat, trigger, name, days, percentage }

class LearningTrackDraftController extends ChangeNotifier {
  LearningTrackDraftController(
    this.repository, {
    required bool subordinateSeatsOnly,
    String? trackId,
    bool readOnly = false,
    this.canWrite,
  }) : _subordinateSeatsOnly = subordinateSeatsOnly,
       _trackId = trackId,
       _readOnly = readOnly;

  static const maxNameLength = 50;
  static const maxDaysToFinish = 30;
  final LearningTrackRepository repository;
  final bool _subordinateSeatsOnly;
  final bool _readOnly;
  final bool Function()? canWrite;
  bool _fromSandbox = false;
  final name = TextEditingController();
  final days = TextEditingController();
  final passingPercentage = TextEditingController();

  String? _trackId;
  List<LearningTrackOption> _seats = const [];
  List<LearningTrackEntry> _entries = [];
  Map<String, List<LearningTrackOption>> _schedules = const {};
  LearningTrackOption? _seat;
  String? _trigger;
  String? _savedTrigger;
  String? _savedSeatId;
  String? _loadError;
  String? _writeError;
  bool _loading = true;
  bool _saving = false;
  bool _deleting = false;
  bool _checkingSchedules = false;
  bool _scheduleError = false;
  bool _showDetailsValidation = false;
  bool _showContentValidation = false;
  bool _dirty = false;
  bool _disposed = false;
  int _scheduleRequest = 0;

  List<LearningTrackOption> get seats => _seats;
  List<LearningTrackEntry> get entries => List.unmodifiable(_entries);
  LearningTrackOption? get seat => _seat;
  String? get trigger => _trigger;
  String? get loadError => _loadError;
  String? get writeError => _writeError;
  bool get loading => _loading;
  bool get saving => _saving;
  bool get deleting => _deleting;
  bool get busy => _saving || _deleting;
  bool get saved => _trackId != null;
  bool get dirty => _dirty;
  bool get readOnly => _readOnly || _fromSandbox;
  bool get checkingSchedules => _checkingSchedules;
  bool get scheduleError => _scheduleError;

  LearningTrackOption? get conflictingTrack {
    if (_trigger == _savedTrigger && _seat?.id == _savedSeatId) return null;
    return _schedules[_trigger]
        ?.where((track) => track.id != _trackId)
        .firstOrNull;
  }

  String? get nameError => _showDetailsValidation && name.text.trim().isEmpty
      ? LearningTrackStrings.requiredName
      : null;
  String? get seatError => _showDetailsValidation && _seat == null
      ? LearningTrackStrings.requiredSeat
      : null;
  String? get triggerError => _showDetailsValidation && _trigger == null
      ? LearningTrackStrings.requiredTrigger
      : null;
  String? get daysError {
    final value = int.tryParse(days.text);
    return _showDetailsValidation &&
            (value == null || value < 1 || value > maxDaysToFinish)
        ? LearningTrackStrings.requiredDays
        : null;
  }

  String? get percentageError {
    final value = int.tryParse(passingPercentage.text);
    return _showDetailsValidation && (value == null || value < 0 || value > 100)
        ? LearningTrackStrings.requiredPercentage
        : null;
  }

  String? get contentError => _showContentValidation && _entries.isEmpty
      ? LearningTrackStrings.requiredContent
      : null;

  LearningTrackDetailField? get firstDetailError {
    if (seatError != null) return LearningTrackDetailField.seat;
    if (triggerError != null) return LearningTrackDetailField.trigger;
    if (nameError != null) return LearningTrackDetailField.name;
    if (daysError != null) return LearningTrackDetailField.days;
    if (percentageError != null) return LearningTrackDetailField.percentage;
    return null;
  }

  Future<void> load() async {
    _loading = true;
    _loadError = null;
    _notify();
    try {
      final id = _trackId;
      final (seats, track) = await (
        repository.getSeats(subordinateOnly: _subordinateSeatsOnly),
        id == null
            ? Future<LearningTrackDraft?>.value()
            : repository.getTrack(id),
      ).wait;
      if (_disposed) return;
      _seats = List.unmodifiable(
        [...seats]..sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        ),
      );
      if (track != null) _applyTrack(track);
    } catch (_) {
      _loadError = LearningTrackStrings.loadFailed;
    } finally {
      _loading = false;
      _notify();
    }
    if (!_disposed && !readOnly && _seat != null) unawaited(checkSchedules());
  }

  void selectSeat(LearningTrackOption value) {
    if (_seat?.id == value.id || saved || busy || readOnly) return;
    _seat = value;
    markChanged();
    unawaited(checkSchedules());
  }

  void selectTrigger(String? value) {
    if (_trigger == value || busy || readOnly) return;
    _trigger = value;
    markChanged();
  }

  void markChanged() {
    _dirty = true;
    _writeError = null;
    _notify();
  }

  Future<void> checkSchedules() async {
    final seatId = _seat?.id;
    if (seatId == null) return;
    final requestId = ++_scheduleRequest;
    _schedules = const {};
    _checkingSchedules = true;
    _scheduleError = false;
    _notify();
    try {
      final schedules = await repository.getSchedules(seatId);
      if (_disposed || requestId != _scheduleRequest) return;
      _schedules = schedules;
    } catch (_) {
      if (_disposed || requestId != _scheduleRequest) return;
      _scheduleError = true;
    }
    if (_disposed || requestId != _scheduleRequest) return;
    _checkingSchedules = false;
    _notify();
  }

  void addLessons(int position, List<LearningTrackLesson> lessons) {
    if (busy || readOnly || lessons.isEmpty) return;
    final existingIds = _entries
        .whereType<LearningTrackLessonEntry>()
        .map((entry) => entry.lesson.id)
        .toSet();
    _entries.insertAll(
      position,
      lessons
          .where((lesson) => existingIds.add(lesson.id))
          .map(LearningTrackLessonEntry.new),
    );
    markChanged();
  }

  void addBreak(int position, LearningTrackBreak item) {
    if (busy || readOnly) return;
    _entries.insert(position, item);
    markChanged();
  }

  void editBreak(int index, LearningTrackBreak item) {
    if (busy || readOnly) return;
    _entries[index] = item;
    markChanged();
  }

  void removeEntry(int index) {
    if (busy || readOnly) return;
    _entries.removeAt(index);
    markChanged();
  }

  void reorder(int from, int to) {
    if (busy || readOnly) return;
    if (from == to) return;
    _entries.insert(to, _entries.removeAt(from));
    markChanged();
  }

  Future<bool> save() async {
    if (busy || loading || readOnly || canWrite?.call() == false) return false;
    _showDetailsValidation = true;
    _showContentValidation = true;
    _writeError = null;
    if (firstDetailError != null || contentError != null) {
      _notify();
      return false;
    }

    final draft = LearningTrackDraft(
      id: _trackId,
      name: name.text.trim(),
      seatId: _seat!.id,
      trigger: _trigger!,
      days: int.parse(days.text),
      passingPercentage: int.parse(passingPercentage.text),
      entries: entries,
    );
    _saving = true;
    _notify();
    try {
      final id = _trackId;
      if (id == null) {
        _trackId = await repository.createTrack(draft);
      } else {
        await repository.updateTrack(draft);
      }
      if (_disposed) return false;
      _dirty = false;
      return true;
    } catch (error) {
      _writeError = error is ApiError
          ? error.message
          : LearningTrackStrings.saveFailed;
      return false;
    } finally {
      _saving = false;
      _notify();
    }
  }

  Future<bool> delete() async {
    final id = _trackId;
    if (id == null || busy || readOnly || canWrite?.call() == false) {
      return false;
    }
    _deleting = true;
    _writeError = null;
    _notify();
    try {
      await repository.deleteTrack(id);
      _dirty = false;
      return true;
    } catch (error) {
      _writeError = error is ApiError
          ? error.message
          : LearningTrackStrings.deleteFailed;
      return false;
    } finally {
      _deleting = false;
      _notify();
    }
  }

  void _applyTrack(LearningTrackDraft track) {
    _fromSandbox = track.fromSandbox;
    name.text = track.name;
    days.text = track.days.toString();
    passingPercentage.text = track.passingPercentage.toString();
    _seat = _seats.firstWhere(
      (seat) => seat.id == track.seatId,
      orElse: () => LearningTrackOption(track.seatId, track.seatId),
    );
    _trigger = track.trigger;
    _savedTrigger = track.trigger;
    _savedSeatId = track.seatId;
    _entries = [...track.entries];
    _dirty = false;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    name.dispose();
    days.dispose();
    passingPercentage.dispose();
    super.dispose();
  }
}
