import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sparrowkaizen/core/constants/app_colors.dart';
import 'package:sparrowkaizen/core/constants/app_strings.dart';
import 'package:sparrowkaizen/core/managers/app_manager.dart';
import 'package:sparrowkaizen/core/managers/models/company_billing_details.dart';
import 'package:sparrowkaizen/core/network/api_processor.dart';
import 'package:sparrowkaizen/core/preference/app_preference.dart';
import 'package:sparrowkaizen/core/widgets/app_back_button.dart';
import 'package:sparrowkaizen/core/widgets/app_gradient_action_button.dart';
import 'package:sparrowkaizen/core/widgets/app_listing_tabs.dart';
import 'package:sparrowkaizen/core/widgets/app_overlay_close_button.dart';
import 'package:sparrowkaizen/core/widgets/app_radio_selection_tile.dart';
import 'package:sparrowkaizen/core/widgets/fast_circular_progress.dart';
import 'package:sparrowkaizen/core/widgets/main_navigation_shell.dart';
import 'package:sparrowkaizen/features/compliance/presentation/learning_track_strings.dart';
import 'package:sparrowkaizen/features/compliance/presentation/pages/learning_track_create_screen.dart';
import 'package:sparrowkaizen/features/compliance/presentation/pages/learning_track_preview_screen.dart';
import 'package:sparrowkaizen/features/compliance/presentation/widgets/learning_track_details_card.dart';
import 'package:sparrowkaizen/features/compliance/presentation/widgets/learning_track_form_fields.dart';
import 'package:sparrowkaizen/features/compliance/presentation/widgets/learning_track_lms_sheet.dart';
import 'package:sparrowkaizen/features/login/domain/entities/user.dart';
import 'package:sparrowkaizen/routes/app_router.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreference.init();
    await AppPreference.setAuthToken('test-token');
    ApiCallExecutor.clearGetCache();
    AppManager.instance.resetSessionState();
  });

  tearDown(AppManager.instance.resetSessionState);

  testWidgets('Creates a track with ordered content from the home Tracks tab', (
    tester,
  ) async {
    final writes = <http.Request>[];
    final requests = <http.Request>[];
    Completer<http.Response>? pendingScheduleCheck;
    Map<String, dynamic>? created;
    const lesson = {
      'uuid': 'module-1',
      'title': 'Practice Overview',
      'module_type': 'general',
      'duration': 17,
      'total_questions': 2,
      'milestone': 30,
      'learning_tracks': [
        {'uuid': 'existing-track', 'name': 'Existing On Hire'},
      ],
    };
    const generalLessonWithoutQuiz = {
      'uuid': 'module-2',
      'title': 'Practice Tour',
      'module_type': 'general',
      'duration': 8,
      'total_questions': 0,
    };
    const seatLessonWithoutQuiz = {
      'uuid': 'module-3',
      'title': 'Room Setup Walkthrough',
      'module_type': 'job_based',
      'duration': 8,
      'total_questions': 0,
    };
    final client = MockClient((request) async {
      requests.add(request);
      final path = request.url.path;
      if (path.endsWith('/my_tracks/')) return _json({'results': []});
      if (path.endsWith('/learning_compliance_status/')) {
        return _json({'profiles': []});
      }
      if (request.method == 'GET' && path.endsWith('/learning_tracks/')) {
        return _json({
          'results': [
            if (created != null)
              {
                ...created!,
                'uuid': 'saved-track',
                'job': {'uuid': 'seat-1', 'title': 'Dental Assisting'},
              },
          ],
        });
      }
      if (path.endsWith('/job/all_jobs/')) {
        return _json([
          {'uuid': 'seat-1', 'title': 'Dental Assisting'},
        ]);
      }
      if (path.endsWith('/job/seat-1/')) {
        return _json({
          'uuid': 'seat-1',
          'job_categories': [
            {
              'uuid': 'category-1',
              'title': 'Patient Care',
              'job_category_descriptions': [
                {'uuid': 'description-1', 'description': 'Room Setup'},
              ],
            },
          ],
        });
      }
      if (path.endsWith('/learning_track_schedules/')) {
        if (pendingScheduleCheck case final pending?) return pending.future;
        return _json({
          'on_hire_date': [
            {'uuid': 'existing-track', 'name': 'Existing On Hire'},
          ],
        });
      }
      if (path.endsWith('/learning_tracks/existing-track/')) {
        return _json({
          'uuid': 'existing-track',
          'name': 'Existing On Hire',
          'job': 'seat-1',
          'schedule': 'on_hire_date',
          'days_to_complete': 7,
          'passing_percentage': 85,
          'items': [
            {'position': 1, 'training_module': lesson},
            {
              'position': 2,
              'break_point': {
                'title': 'Onboarding Checkpoint',
                'subtitle': 'Review with your supervisor.',
              },
            },
          ],
        });
      }
      if (path.endsWith('/training_modules/')) {
        final filters = request.url.queryParameters;
        return filters['module_type'] == 'general'
            ? _json([
                lesson,
                generalLessonWithoutQuiz,
                {...lesson, 'uuid': 'module-4', 'title': 'Safety Basics'},
                {...lesson, 'uuid': 'module-5', 'title': 'Orientation'},
              ])
            : _json([
                seatLessonWithoutQuiz,
                if (!filters.containsKey('job'))
                  {
                    ...seatLessonWithoutQuiz,
                    'uuid': 'module-6',
                    'title': 'Front Desk Welcome',
                    'job': 'seat-2',
                  },
              ]);
      }
      if (path.endsWith('/training_modules/module-1/')) return _json(lesson);
      if (request.method == 'POST' && path.endsWith('/learning_tracks/')) {
        writes.add(request);
        created = jsonDecode(request.body) as Map<String, dynamic>;
        return _json({'uuid': 'saved-track'}, 201);
      }
      if (path.endsWith('/learning_tracks/saved-track/')) {
        if (request.method == 'DELETE') {
          writes.add(request);
          created = null;
          return http.Response('', 204);
        }
        if (request.method == 'PUT') {
          writes.add(request);
          created = jsonDecode(request.body) as Map<String, dynamic>;
        }
        final items = (created!['items'] as List).cast<Map<String, dynamic>>();
        return _json({
          ...created!,
          'uuid': 'saved-track',
          'items': List.generate(
            items.length,
            (index) => {...items[index], 'uuid': 'item-$index'},
          ),
        });
      }
      return _json({}, 404);
    });
    addTearDown(client.close);

    await http.runWithClient(() async {
      await _pumpTracks(tester, owner: true);
      expect(find.byType(MainNavigationShell), findsOneWidget);
      await _tapText(tester, LearningTrackStrings.mine);
      await tester.tap(find.byTooltip(LearningTrackStrings.create));
      await tester.pumpAndSettle();
      expect(find.byType(LearningTrackCreateScreen), findsOneWidget);
      tester.platformDispatcher.textScaleFactorTestValue = 1.2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      expect(find.byType(AppListingTabs), findsNothing);
      await _tapText(tester, LearningTrackStrings.details);
      expect(find.byType(TextField), findsNothing);
      expect(
        find.text(LearningTrackStrings.content).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(AppGradientActionButton, 'Create Track'),
        findsOneWidget,
      );
      await _tapText(tester, LearningTrackStrings.saveTrack);
      expect(find.text(LearningTrackStrings.requiredSeat), findsOneWidget);
      expect(writes, isEmpty);

      await _scrollToContent(tester, LearningTrackStrings.addLesson);
      expect(
        find.widgetWithText(AppGradientActionButton, 'Add Lesson'),
        findsOneWidget,
      );
      final addBreak = find.widgetWithText(
        OutlinedButton,
        LearningTrackStrings.addBreak,
      );
      expect(
        Theme.of(tester.element(addBreak)).splashFactory,
        NoSplash.splashFactory,
      );
      expect(
        tester.widget<OutlinedButton>(addBreak).style?.overlayColor?.resolve({
          WidgetState.pressed,
        }),
        Colors.transparent,
      );
      await _tapText(tester, LearningTrackStrings.addLesson);
      expect(find.text('Front Desk Welcome'), findsOneWidget);
      final unfiltered = requests.last.url.queryParameters;
      expect(unfiltered, containsPair('module_type', 'job_based'));
      expect(unfiltered.containsKey('job'), isFalse);
      await _openLmsFilters(tester);
      expect(find.text(AppStrings.trainingLibraryAllSeats), findsOneWidget);
      expect(
        _lmsFilterField(tester, LearningTrackStrings.category).onChanged,
        isNull,
      );
      expect(
        _lmsFilterField(tester, LearningTrackStrings.description).onChanged,
        isNull,
      );
      await _tapText(tester, AppStrings.done);
      expect(find.text(AppStrings.done), findsNothing);
      expect(find.text('Front Desk Welcome'), findsOneWidget);

      await _tapText(tester, LearningTrackStrings.generalLessons);
      expect(find.text('Practice Overview'), findsOneWidget);
      final firstCard = find.byKey(const ValueKey('module-1'));
      final secondCard = find.byKey(const ValueKey('module-2'));
      final thirdCard = find.byKey(const ValueKey('module-4'));
      final fourthCard = find.byKey(const ValueKey('module-5'));
      expect(
        find.descendant(of: firstCard, matching: find.text('30 Days')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: firstCard, matching: find.text('Used in 1 track')),
        findsOneWidget,
      );
      final firstPosition = tester.getTopLeft(firstCard);
      final secondPosition = tester.getTopLeft(secondCard);
      final thirdPosition = tester.getTopLeft(thirdCard);
      final fourthPosition = tester.getTopLeft(fourthCard);
      expect(secondPosition.dy, firstPosition.dy);
      expect(secondPosition.dx, greaterThan(firstPosition.dx));
      expect(thirdPosition.dy, greaterThan(firstPosition.dy));
      expect(thirdPosition.dx, firstPosition.dx);
      expect(fourthPosition.dy, thirdPosition.dy);
      expect(fourthPosition.dx, secondPosition.dx);
      expect(tester.getSize(firstCard).width, tester.getSize(secondCard).width);
      expect(
        find.descendant(of: secondCard, matching: find.text('P')),
        findsOneWidget,
      );
      await _expectUnavailableLesson(tester, 'module-2', 'Practice Tour');
      await tester.tap(find.byType(AppOverlayCloseButton).last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(LearningTrackSeatField));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(LearningTrackSeatField));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Dental Assisting');
      await _tapText(tester, LearningTrackStrings.chooseTrigger);
      await _selectTrigger(tester, 'no_automation');
      expect(
        tester
            .widget<TextField>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is TextField &&
                    widget.decoration?.labelText == LearningTrackStrings.name,
              ),
            )
            .controller!
            .text,
        isEmpty,
      );

      await _enter(tester, LearningTrackStrings.name, 'Dental onboarding');
      await _tapText(tester, LearningTrackStrings.details);
      expect(find.text('Dental onboarding').hitTestable(), findsOneWidget);
      await _tapText(tester, LearningTrackStrings.details);
      await _tapText(tester, LearningTrackStrings.triggers['no_automation']!);
      await _selectTrigger(tester, 'on_hire_date');
      final warning = find.text(LearningTrackStrings.scheduleExists);
      final warningCard = find.ancestor(
        of: warning,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Material && widget.color == const Color(0xFF512729),
        ),
      );
      expect(warningCard, findsOneWidget);
      expect(
        find.descendant(
          of: warningCard,
          matching: find.byIcon(Icons.arrow_forward_rounded),
        ),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(warning).dy,
        greaterThan(
          tester
              .getBottomRight(
                find.text(LearningTrackStrings.triggers['on_hire_date']!),
              )
              .dy,
        ),
      );
      await _tapText(tester, LearningTrackStrings.viewExisting);
      final infoCard = find.widgetWithText(
        LearningTrackDetailsCard,
        'Existing On Hire',
      );
      expect(infoCard, findsOneWidget);
      expect(find.text('Dental Assisting'), findsOneWidget);
      expect(find.text('On Hire'), findsOneWidget);
      expect(find.text('7 Days'), findsOneWidget);
      expect(find.text('85%'), findsOneWidget);
      expect(find.byType(AppListingTabs), findsNothing);
      expect(find.text(LearningTrackStrings.content), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text(LearningTrackStrings.saveChanges), findsNothing);
      expect(find.text(LearningTrackStrings.saveTrack), findsNothing);
      final lessonPosition = tester.getTopLeft(find.text('Practice Overview'));
      final breakPosition = tester.getTopLeft(
        find.text('Onboarding Checkpoint'),
      );
      expect(lessonPosition.dy, greaterThan(tester.getBottomLeft(infoCard).dy));
      expect(breakPosition.dy, lessonPosition.dy);
      expect(breakPosition.dx, greaterThan(lessonPosition.dx));
      await _tapText(tester, 'Existing On Hire');
      expect(find.text('85%'), findsNothing);
      expect(find.text('Practice Overview').hitTestable(), findsOneWidget);

      final previewTrack = find.descendant(
        of: find.byType(AppBar),
        matching: find.widgetWithText(
          AppGradientActionButton,
          LearningTrackStrings.preview,
        ),
      );
      expect(
        tester.getCenter(previewTrack).dx,
        lessThan(tester.getCenter(find.byType(AppBar)).dx),
      );
      await tester.tap(previewTrack);
      await tester.pumpAndSettle();
      expect(find.byType(LearningTrackPreviewScreen), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
      final lessonsList = find.widgetWithIcon(
        IconButton,
        Icons.format_list_bulleted_rounded,
      );
      expect(
        tester.getCenter(lessonsList).dx,
        greaterThan(tester.getTopRight(find.text('Existing On Hire')).dx),
      );
      await tester.tap(lessonsList);
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(sheet, findsOneWidget);
      expect(find.text(LearningTrackStrings.lessonsList), findsOneWidget);
      Finder lessonRow(String title) => find.descendant(
        of: sheet,
        matching: find.widgetWithText(AppRadioSelectionTile, title),
      );
      expect(
        tester
            .widget<AppRadioSelectionTile>(lessonRow('Practice Overview'))
            .isSelected,
        isTrue,
      );
      await tester.tap(lessonRow('Onboarding Checkpoint'));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(find.text('Review with your supervisor.'), findsOneWidget);
      expect(find.text('2 of 2'), findsOneWidget);
      await tester.tap(lessonsList);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AppRadioSelectionTile>(lessonRow('Onboarding Checkpoint'))
            .isSelected,
        isTrue,
      );
      await tester.tap(
        find.descendant(
          of: sheet,
          matching: find.byType(AppOverlayCloseButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 of 2'), findsOneWidget);
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();
      expect(infoCard, findsOneWidget);
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();
      expect(find.text('Dental onboarding'), findsOneWidget);
      await _tapText(tester, LearningTrackStrings.triggers['on_hire_date']!);
      await _selectTrigger(tester, 'no_automation');
      expect(warning, findsNothing);
      await _enter(tester, LearningTrackStrings.days, '30');
      await _enter(tester, LearningTrackStrings.days, '31');
      expect(find.widgetWithText(TextField, '30'), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 265);
      await tester.pumpAndSettle();
      await _enter(tester, LearningTrackStrings.percentage, '80');
      expect(
        tester.getBottomRight(find.text(LearningTrackStrings.saveTrack)).dy,
        lessThan(
          tester.view.physicalSize.height - tester.view.viewInsets.bottom,
        ),
      );
      await _tapText(tester, AppStrings.done);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await _tapText(tester, LearningTrackStrings.saveTrack);
      expect(find.text(LearningTrackStrings.requiredContent), findsOneWidget);
      expect(writes, isEmpty);

      await _tapText(tester, LearningTrackStrings.addBreak);
      await _enter(tester, LearningTrackStrings.breakTitle, 'Checkpoint');
      tester.view.viewInsets = const FakeViewPadding(bottom: 265);
      await tester.pumpAndSettle();
      await _enter(
        tester,
        LearningTrackStrings.breakDescription,
        'Pause here.',
      );
      await _tapText(tester, LearningTrackStrings.save);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();

      await _tapText(tester, LearningTrackStrings.addLesson);
      await _expectUnavailableLesson(
        tester,
        'module-3',
        'Room Setup Walkthrough',
      );
      expect(find.text('Front Desk Welcome'), findsNothing);
      await _openLmsFilters(tester);
      await _tapText(tester, LearningTrackStrings.allCategories);
      await _tapText(tester, 'Patient Care');
      await _tapText(tester, AppStrings.done);
      final categoryOnly = requests.last.url.queryParameters;
      expect(categoryOnly, containsPair('job', 'seat-1'));
      expect(categoryOnly, containsPair('job_category', 'category-1'));
      expect(categoryOnly.containsKey('job_category_description'), isFalse);

      await _openLmsFilters(tester);
      await _tapText(tester, LearningTrackStrings.allDescriptions);
      await _tapText(tester, 'Room Setup');
      expect(
        requests.where(
          (request) => request.url.queryParameters.containsKey(
            'job_category_description',
          ),
        ),
        isEmpty,
      );
      await _tapText(tester, AppStrings.done);
      expect(
        requests.last.url.queryParameters,
        containsPair('job_category_description', 'description-1'),
      );

      await _openLmsFilters(tester);
      await _tapText(tester, 'Dental Assisting');
      await _tapText(tester, AppStrings.trainingLibraryAllSeats);
      expect(
        _lmsFilterField(tester, LearningTrackStrings.category).onChanged,
        isNull,
      );
      expect(
        _lmsFilterField(tester, LearningTrackStrings.description).onChanged,
        isNull,
      );
      expect(find.text('Front Desk Welcome'), findsNothing);
      await _tapText(tester, AppStrings.done);
      expect(find.text('Front Desk Welcome'), findsOneWidget);

      await _tapText(tester, LearningTrackStrings.generalLessons);
      final search = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == LearningTrackStrings.searchLessons,
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 265);
      await tester.enterText(search, 'Unknown lesson');
      await tester.pumpAndSettle();
      expect(find.text(LearningTrackStrings.noMatchingLessons), findsOneWidget);
      await tester.enterText(search, 'Practice');
      tester.view.resetViewInsets();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final previewCard = find.descendant(
        of: firstCard,
        matching: find.byTooltip(LearningTrackStrings.viewLesson),
      );
      await tester.tap(previewCard);
      await tester.pumpAndSettle();
      expect(find.byType(LearningTrackPreviewScreen), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(LearningTrackPreviewScreen),
          matching: find.byType(AppBackButton),
        ),
      );
      await tester.pumpAndSettle();
      final selectCard = find.descendant(
        of: firstCard,
        matching: find.byType(Checkbox),
      );
      expect(
        CheckboxTheme.of(
          tester.element(selectCard),
        ).overlayColor?.resolve({WidgetState.pressed}),
        Colors.transparent,
      );
      await tester.tap(selectCard);
      await tester.pumpAndSettle();
      await _tapText(tester, LearningTrackStrings.addSelectedLessons(1));
      expect(find.text('Practice Overview').hitTestable(), findsOneWidget);

      expect(find.text(LearningTrackStrings.createTitle), findsOneWidget);
      final lessonCard = find.widgetWithText(ListTile, 'Practice Overview');
      final breakCard = find.widgetWithText(ListTile, 'Checkpoint');
      expect(tester.widget<ListTile>(lessonCard).trailing, isNull);
      expect(tester.widget<ListTile>(breakCard).trailing, isNull);
      expect(find.byIcon(Icons.drag_handle_rounded), findsNothing);
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
      expect(find.text(LearningTrackStrings.actions), findsNothing);
      await tester.ensureVisible(lessonCard);
      await tester.pumpAndSettle();
      await tester.drag(lessonCard, const Offset(-110, 0));
      await tester.pumpAndSettle();
      await _tapText(tester, LearningTrackStrings.actions);
      await _tapText(tester, LearningTrackStrings.viewLesson);
      expect(find.byType(LearningTrackPreviewScreen), findsOneWidget);
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();

      final reorderOffset =
          tester.getTopLeft(breakCard).dy -
          tester.getTopLeft(lessonCard).dy +
          12;
      final drag = await tester.startGesture(tester.getCenter(lessonCard));
      await tester.pump(const Duration(milliseconds: 600));
      await drag.moveBy(Offset(0, reorderOffset));
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(lessonCard).dy,
        lessThan(tester.getTopLeft(breakCard).dy),
      );

      await _tapText(tester, LearningTrackStrings.preview);
      expect(find.byType(LearningTrackPreviewScreen), findsOneWidget);
      expect(find.text('Practice Overview'), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
      final previous = find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            widget.tooltip == LearningTrackStrings.previous,
      );
      final next = find.byWidgetPredicate(
        (widget) =>
            widget is IconButton && widget.tooltip == LearningTrackStrings.next,
      );
      expect(tester.getSize(next).height, 44);
      expect(tester.widget<IconButton>(previous).onPressed, isNull);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('Pause here.'), findsOneWidget);
      expect(find.text('2 of 2'), findsOneWidget);
      expect(tester.widget<IconButton>(next).onPressed, isNull);
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();

      await _tapText(tester, LearningTrackStrings.saveTrack);
      expect(writes.single.method, 'POST');
      expect(jsonDecode(writes.single.body), {
        'name': 'Dental onboarding',
        'job': 'seat-1',
        'schedule': 'no_automation',
        'passing_percentage': 80,
        'days_to_complete': 30,
        'items': [
          {'position': 1, 'training_module': lesson},
          {
            'position': 2,
            'break_point': {'title': 'Checkpoint', 'subtitle': 'Pause here.'},
          },
        ],
      });
      expect(find.byType(LearningTrackCreateScreen), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      final savedTrack = find.text('Dental onboarding');
      expect(savedTrack, findsOneWidget);

      await tester.drag(savedTrack, const Offset(-110, 0));
      await tester.pumpAndSettle();
      final scheduleCheck = pendingScheduleCheck = Completer<http.Response>();
      await tester.tap(find.text(LearningTrackStrings.edit));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final triggerField = find.widgetWithText(
        InputDecorator,
        LearningTrackStrings.trigger,
      );
      final progress = find.byType(FastCircularProgressIndicator);
      final dropdownArrow = find.descendant(
        of: triggerField,
        matching: find.byIcon(Icons.keyboard_arrow_down),
      );
      expect(progress, findsOneWidget);
      expect(
        find.descendant(of: triggerField, matching: progress),
        findsOneWidget,
      );
      expect(dropdownArrow, findsNothing);
      scheduleCheck.complete(_json({}));
      pendingScheduleCheck = null;
      await tester.pumpAndSettle();
      expect(progress, findsNothing);
      expect(dropdownArrow, findsOneWidget);
      expect(find.byType(AppListingTabs), findsNothing);
      await _tapText(tester, LearningTrackStrings.details);
      expect(find.byType(TextField), findsNothing);
      expect(savedTrack.hitTestable(), findsOneWidget);
      expect(find.text('Practice Overview').hitTestable(), findsOneWidget);
      await _tapText(tester, LearningTrackStrings.details);
      await _enter(tester, LearningTrackStrings.days, '');
      await _tapText(tester, LearningTrackStrings.details);
      await _tapText(tester, LearningTrackStrings.saveChanges);
      expect(
        find.text(LearningTrackStrings.requiredDays).hitTestable(),
        findsOneWidget,
      );
      expect(writes, hasLength(1));
      await _enter(tester, LearningTrackStrings.days, '15');
      await _enter(tester, LearningTrackStrings.days, '300');
      expect(find.widgetWithText(TextField, '15'), findsOneWidget);
      await _tapText(tester, LearningTrackStrings.saveChanges);
      expect(writes.last.method, 'PUT');
      expect(find.byType(SnackBar), findsNothing);
      final updated = jsonDecode(writes.last.body) as Map<String, dynamic>;
      expect(updated['days_to_complete'], 15);
      expect((updated['items'] as List).map((item) => item['uuid']), [
        'item-0',
        'item-1',
      ]);

      await tester.drag(savedTrack, const Offset(-110, 0));
      await tester.pumpAndSettle();
      await _tapText(tester, LearningTrackStrings.edit);
      await tester.tap(find.byTooltip(LearningTrackStrings.deleteTrack));
      await tester.pumpAndSettle();
      await _tapText(tester, LearningTrackStrings.cancel);
      expect(writes, hasLength(2));
      await tester.tap(find.byTooltip(LearningTrackStrings.deleteTrack));
      await tester.pumpAndSettle();
      await _tapText(tester, LearningTrackStrings.delete);
      expect(writes.last.method, 'DELETE');
      expect(find.byType(LearningTrackCreateScreen), findsNothing);
      expect(savedTrack, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  testWidgets('Hides Create for a team member', (tester) async {
    final client = MockClient((_) async => _json({'results': []}));
    addTearDown(client.close);
    await http.runWithClient(() async {
      await _pumpTracks(tester, owner: false);
      expect(find.byTooltip(LearningTrackStrings.create), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });
}

Future<void> _pumpTracks(WidgetTester tester, {required bool owner}) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final manager = AppManager.instance;
  final user = User(uuid: 'user', organizationUuid: 'org', isOwner: owner);
  await AppPreference.saveUser(user);
  manager.updateCurrentUser(user);
  manager.saveBillingDetails(
    CompanyBillingDetails.fromApiJson({'status': 'paid'}),
  );
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: manager,
      child: MaterialApp(
        onGenerateRoute: AppRouter.onGenerateRoute,
        onGenerateInitialRoutes: (_) => [
          AppRouter.onGenerateRoute(
            const RouteSettings(name: AppRouter.learningTracks),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String label, String text) async {
  final field = find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

Future<void> _openLmsFilters(WidgetTester tester) async {
  await tester.tap(find.byTooltip(LearningTrackStrings.filters));
  await tester.pumpAndSettle();
}

LearningTrackChoiceField _lmsFilterField(WidgetTester tester, String label) =>
    tester.widget(
      find.byWidgetPredicate(
        (widget) => widget is LearningTrackChoiceField && widget.label == label,
      ),
    );

Future<void> _expectUnavailableLesson(
  WidgetTester tester,
  String id,
  String title,
) async {
  final card = find.byKey(ValueKey(id));
  final warning = find.descendant(
    of: card,
    matching: find.text(LearningTrackStrings.lessonNoQuizQuestions),
  );
  final text = tester.widget<Text>(warning);
  expect(text.style?.color, AppColors.hexff7d7d);
  expect(text.style?.fontSize, 10);
  expect(text.textAlign, TextAlign.center);
  final thumbnail = find.descendant(
    of: card,
    matching: find.byType(AspectRatio),
  );
  expect(
    tester.getCenter(warning).dx,
    closeTo(tester.getCenter(thumbnail).dx, 0.1),
  );
  expect(
    tester.getCenter(warning).dy,
    closeTo(tester.getCenter(thumbnail).dy, 0.1),
  );
  final checkbox = find.descendant(of: card, matching: find.byType(Checkbox));
  expect(tester.widget<Checkbox>(checkbox).onChanged, isNull);
  expect(tester.widget<Checkbox>(checkbox).value, isFalse);

  await _tapText(tester, title);
  expect(tester.widget<Checkbox>(checkbox).value, isFalse);
  final addButton = find.descendant(
    of: find.byType(LearningTrackLmsSheet),
    matching: find.widgetWithText(AppGradientActionButton, 'Add Lesson'),
  );
  expect(tester.widget<AppGradientActionButton>(addButton).onTap, isNull);
}

Future<void> _tapText(WidgetTester tester, String label) async {
  final finder = find.text(label).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _scrollToContent(WidgetTester tester, String label) async {
  final scrollable = find
      .descendant(
        of: find.byType(LearningTrackCreateScreen),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(
    find.text(label),
    140,
    scrollable: scrollable,
  );
}

Future<void> _selectTrigger(WidgetTester tester, String trigger) async {
  final label = LearningTrackStrings.triggers[trigger]!;
  final choice = find.widgetWithText(AppRadioSelectionTile, label);
  await tester.scrollUntilVisible(
    choice,
    120,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.tap(choice);
  await tester.pumpAndSettle();
}

http.Response _json(Object body, [int code = 200]) =>
    http.Response(jsonEncode(body), code);
