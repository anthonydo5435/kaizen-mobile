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
import 'package:sparrowkaizen/core/widgets/app_dialog_style.dart';
import 'package:sparrowkaizen/core/widgets/app_gradient_action_button.dart';
import 'package:sparrowkaizen/core/widgets/app_overlay_close_button.dart';
import 'package:sparrowkaizen/core/widgets/app_swipe_reveal_action.dart';
import 'package:sparrowkaizen/core/widgets/fast_circular_progress.dart';
import 'package:sparrowkaizen/features/compliance/presentation/learning_track_strings.dart';
import 'package:sparrowkaizen/features/compliance/presentation/pages/learning_track_create_screen.dart';
import 'package:sparrowkaizen/features/compliance/presentation/providers/learning_track_browse_controller.dart';
import 'package:sparrowkaizen/features/compliance/presentation/widgets/learning_track_browse_widgets.dart';
import 'package:sparrowkaizen/features/compliance/presentation/widgets/learning_track_card.dart';
import 'package:sparrowkaizen/features/compliance/presentation/widgets/learning_track_form_fields.dart';
import 'package:sparrowkaizen/features/compliance/presentation/widgets/learning_track_lesson_thumbnail.dart';
import 'package:sparrowkaizen/features/login/domain/entities/user.dart';
import 'package:sparrowkaizen/routes/app_router.dart';

void main() {
  late Future<http.Response> Function(http.Request) respond;
  final client = MockClient((request) => respond(request));
  tearDownAll(client.close);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreference.init();
    await AppPreference.setAuthToken('test-token');
    ApiCallExecutor.clearGetCache();
    AppManager.instance.resetSessionState();
  });
  tearDown(AppManager.instance.resetSessionState);

  testWidgets(
    'Opens team results and refreshes Status after assignment changes',
    (tester) async {
      final requests = <http.Request>[];
      final averyRolesResponse = Completer<http.Response>();
      respond = (request) async {
        requests.add(request);
        final path = request.url.path;
        if (path.endsWith('/learning_compliance_status/')) return _team();
        if (path.endsWith('/profiles/person-1/get_jobs/')) {
          return averyRolesResponse.future;
        }
        if (path.endsWith('/profiles/person-2/get_jobs/')) {
          return _json({
            'jobs': [
              {'role': 'team_member'},
            ],
          });
        }
        if (path.endsWith('/profiles/person-2/track_assignments/')) {
          return _json({'results': []});
        }
        if (path.endsWith('/profiles/person-1/track_assignments/')) {
          return _json({
            'results': [
              {
                'uuid': 'overdue-1',
                'name': 'Overdue Track',
                'status': 'non_compliant',
                'schedule': 'on_hire_date',
              },
              {
                'uuid': 'passed-1',
                'name': 'Finished Track',
                'status': 'compliant',
                'deadline': '2026-12-06',
                'schedule': 'on_hire_date',
                'completion_percentage': 96,
              },
            ],
          });
        }
        if (path.endsWith('/passed-1/result/')) {
          return _json({
            'name': 'Finished Track results',
            'completion_percentage': 96,
            'training_modules': [
              {
                'title': 'Procedure Review',
                'completion_percentage': 96,
                'thumbnail_link': '/media/lesson-thumbnail.png',
              },
              {
                'name': 'Practice Review',
                'completion_percentage': 45,
                'is_passed': false,
              },
            ],
          });
        }
        if (path.endsWith('/extend_deadline/') ||
            path.endsWith('/cancel_assignment/')) {
          return http.Response('', 204);
        }
        return _json({}, 404);
      };

      await http.runWithClient(() async {
        await _pumpTracks(tester, owner: true);
        tester.view.physicalSize = const Size(320, 844);
        await tester.pumpAndSettle();
        expect(find.text('Avery Brooks'), findsOneWidget);
        expect(find.text('Jordan Smith'), findsOneWidget);
        _expectNoTapHighlight(
          tester,
          find.widgetWithText(InkWell, AppStrings.bottomNavLtc),
        );
        _expectNoTapHighlight(
          tester,
          find.widgetWithText(ListTile, 'Jordan Smith'),
        );
        final statusChips = find.byType(LearningTrackMemberStatusChip);
        _expectMemberStatusStyle(
          tester,
          find.descendant(
            of: find.widgetWithText(ListTile, 'Jordan Smith'),
            matching: statusChips,
          ),
          compliant: true,
        );
        expect(find.text(LearningTrackStrings.finished), findsNothing);

        await _tapText(tester, 'Jordan Smith');
        final overallStatus = find.text(LearningTrackStrings.overallStatus);
        expect(overallStatus, findsOneWidget);
        expect(find.text('Team Member'), findsOneWidget);
        _expectMemberStatusStyle(tester, statusChips, compliant: true);
        expect(
          tester.getBottomLeft(overallStatus).dy,
          lessThan(tester.getTopLeft(statusChips).dy),
        );
        await tester.tap(find.byType(AppBackButton));
        await tester.pumpAndSettle();

        await _tapText(tester, LearningTrackStrings.nonCompliant, first: true);
        expect(find.text('Avery Brooks'), findsOneWidget);
        expect(find.text('Jordan Smith'), findsNothing);
        final statusController = tester
            .element(find.text('Avery Brooks'))
            .read<LearningTrackStatusController>();
        expect(statusController.filter, 'non compliant');
        _expectMemberStatusStyle(tester, statusChips);
        expect(find.text(LearningTrackStrings.compliant), findsOneWidget);
        final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
        expect(avatar.foregroundImage, isNull);
        expect(avatar.backgroundColor, AppColors.hex51597a);

        await _tapText(tester, 'Avery Brooks');
        expect(
          find.text(LearningTrackStrings.memberAssignments),
          findsOneWidget,
        );
        final profileName = find.text('Avery Brooks');
        final roles = find.text('Team Lead, Department Lead');
        final defaultRole = find.text(LearningTrackStrings.unknownMember);
        expect(defaultRole, findsOneWidget);
        expect(roles, findsNothing);
        expect(
          tester.getBottomLeft(defaultRole).dy,
          lessThan(tester.getTopLeft(profileName).dy),
        );
        averyRolesResponse.complete(
          _json({
            'jobs': [
              {'role': 'team_lead'},
              {'role': 'dept_lead', 'is_primary': true},
              {'role': 'TEAM_LEAD'},
            ],
          }),
        );
        await tester.pumpAndSettle();
        expect(roles, findsOneWidget);
        expect(defaultRole, findsNothing);
        expect(tester.widget<Text>(profileName).style?.fontSize, 14);
        expect(tester.widget<Text>(overallStatus).style?.fontSize, 11);
        expect(
          tester
              .widget<Text>(find.text(LearningTrackStrings.nonCompliant))
              .style
              ?.fontSize,
          11,
        );
        expect(
          find.text('Review learning progress and compliance.'),
          findsNothing,
        );
        final assignmentCards = find.byType(LearningTrackAssignmentCard);
        expect(
          tester.getBottomLeft(roles).dy,
          lessThan(tester.getTopLeft(profileName).dy),
        );
        expect(
          tester.getTopLeft(overallStatus).dx,
          greaterThan(tester.getTopRight(profileName).dx),
        );
        expect(
          tester.getTopLeft(overallStatus).dy,
          lessThan(tester.getBottomLeft(profileName).dy),
        );
        expect(
          tester.getBottomLeft(overallStatus).dy,
          lessThan(tester.getTopLeft(assignmentCards.first).dy),
        );
        expect(
          tester
              .widget<CircleAvatar>(find.byType(CircleAvatar))
              .backgroundColor,
          AppColors.hex51597a,
        );
        _expectMemberStatusStyle(
          tester,
          find.ancestor(
            of: find.text(LearningTrackStrings.nonCompliant),
            matching: statusChips,
          ),
        );
        expect(find.byTooltip(LearningTrackStrings.actions), findsNothing);
        expect(find.text(LearningTrackStrings.cancel), findsNothing);
        expect(
          find.ancestor(
            of: find.text('Finished Track'),
            matching: find.byType(AppSwipeRevealAction),
          ),
          findsNothing,
        );
        final trackName = find.text('Finished Track');
        final finishedCard = find.ancestor(
          of: trackName,
          matching: assignmentCards,
        );
        Finder inFinishedCard(Finder matching) =>
            find.descendant(of: finishedCard, matching: matching);
        final compliantStatus = inFinishedCard(statusChips);
        _expectMemberStatusStyle(tester, compliantStatus, compliant: true);
        expect(
          inFinishedCard(find.byIcon(Icons.visibility_outlined)),
          findsOneWidget,
        );
        final deadlineIcon = inFinishedCard(
          find.byIcon(Icons.calendar_month_outlined),
        );
        final scheduleIcon = inFinishedCard(
          find.byIcon(Icons.schedule_outlined),
        );
        expect(tester.widget<Icon>(deadlineIcon).color, AppColors.textPrimary);
        expect(tester.widget<Icon>(scheduleIcon).color, AppColors.textPrimary);
        expect(find.text(LearningTrackStrings.finished), findsNothing);
        final deadline = inFinishedCard(
          find.text('Deadline: Dec 06, 2026', findRichText: true),
        );
        final schedule = inFinishedCard(
          find.text('Schedule: On Hire', findRichText: true),
        );
        final results = inFinishedCard(
          find.text(LearningTrackStrings.viewResults),
        );
        expect(deadline, findsOneWidget);
        expect(schedule, findsOneWidget);
        expect(tester.widget<Text>(trackName).style?.fontSize, 16);
        EdgeInsetsGeometry paddingAround(Finder content) => tester
            .widget<Padding>(
              find.ancestor(of: content, matching: find.byType(Padding)).first,
            )
            .padding;
        expect(
          paddingAround(trackName),
          const EdgeInsets.only(top: 2, bottom: 4),
        );
        expect(paddingAround(deadline), const EdgeInsets.only(bottom: 2));
        expect(paddingAround(schedule), const EdgeInsets.only(bottom: 2));
        final deadlineStyle = tester.widget<RichText>(deadline).text.style;
        final scheduleStyle = tester.widget<RichText>(schedule).text.style;
        expect(deadlineStyle?.fontSize, 10);
        expect(scheduleStyle?.fontSize, 10);
        expect(deadlineStyle?.color, AppColors.textPrimary);
        expect(scheduleStyle?.color, AppColors.textPrimary);
        double baselineOf(Finder finder) {
          final text = tester.widget<RichText>(finder);
          final painter = TextPainter(
            text: text.text,
            textDirection: Directionality.of(tester.element(finder)),
            textScaler: text.textScaler,
          )..layout(maxWidth: tester.getSize(finder).width);
          final baseline = painter.computeDistanceToActualBaseline(
            TextBaseline.alphabetic,
          );
          painter.dispose();
          return tester.getTopLeft(finder).dy + baseline;
        }

        Finder glyphOf(Finder icon) =>
            find.descendant(of: icon, matching: find.byType(RichText));
        expect(
          baselineOf(deadline),
          closeTo(baselineOf(glyphOf(deadlineIcon)) - 2, 0.01),
        );
        expect(
          baselineOf(schedule),
          closeTo(baselineOf(glyphOf(scheduleIcon)) - 2, 0.01),
        );
        expect(
          tester.getTopLeft(schedule).dy,
          greaterThan(tester.getBottomLeft(deadline).dy),
        );
        expect(
          tester.getTopLeft(schedule).dx,
          closeTo(tester.getTopLeft(deadline).dx, 1),
        );
        expect(results, findsOneWidget);
        _expectNoTapHighlight(
          tester,
          find.ancestor(
            of: results,
            matching: find.byWidgetPredicate((widget) => widget is TextButton),
          ),
        );
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(800, 844);
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(results).dx,
          greaterThan(tester.getTopRight(compliantStatus).dx),
        );
        expect(
          tester.getBottomLeft(results).dy,
          lessThan(tester.getTopLeft(trackName).dy),
        );
        expect(
          tester.getTopLeft(schedule).dy,
          greaterThan(tester.getBottomLeft(deadline).dy),
        );
        expect(
          tester.getTopLeft(overallStatus).dx,
          greaterThan(tester.getTopRight(profileName).dx),
        );
        tester.view.physicalSize = const Size(320, 844);
        await tester.pumpAndSettle();
        await _tapText(tester, LearningTrackStrings.viewResults);
        final resultsSheet = find.byType(BottomSheet);
        expect(resultsSheet, findsOneWidget);
        Finder inResultsSheet(Finder matching) =>
            find.descendant(of: resultsSheet, matching: matching);
        final closeResults = inResultsSheet(find.byType(AppOverlayCloseButton));
        _expectNoTapHighlight(tester, closeResults);
        final sheetTitle = inResultsSheet(find.text('Finished Track results'));
        final totalAverage = inResultsSheet(
          find.text(LearningTrackStrings.average(96)),
        );
        expect(inResultsSheet(find.byType(AppBackButton)), findsNothing);
        expect(
          tester.getCenter(closeResults).dx,
          lessThan(tester.getCenter(sheetTitle).dx),
        );
        expect(
          tester.getCenter(totalAverage).dx,
          greaterThan(tester.getCenter(sheetTitle).dx),
        );
        expect(
          tester.getCenter(totalAverage).dy,
          closeTo(tester.getCenter(sheetTitle).dy, 1),
        );
        final lessonTitle = inResultsSheet(find.text('Procedure Review'));
        final lessonScore = inResultsSheet(
          find.text(
            LearningTrackStrings.lessonResult(LearningTrackStrings.passed, 96),
          ),
        );
        final thumbnails = inResultsSheet(
          find.byType(LearningTrackLessonThumbnail),
        );
        expect(
          tester
              .widget<LearningTrackLessonThumbnail>(thumbnails.first)
              .thumbnail,
          '/media/lesson-thumbnail.png',
        );
        expect(
          tester.getSize(thumbnails.first).width,
          tester.getSize(thumbnails.first).height,
        );
        expect(
          tester.getTopRight(thumbnails.first).dx,
          lessThan(tester.getTopLeft(lessonScore).dx),
        );
        expect(
          tester.getBottomLeft(lessonScore).dy,
          lessThan(tester.getTopLeft(lessonTitle).dy),
        );
        expect(inResultsSheet(find.text('Practice Review')), findsOneWidget);
        expect(
          inResultsSheet(
            find.text(
              LearningTrackStrings.lessonResult(
                LearningTrackStrings.failed,
                45,
              ),
            ),
          ),
          findsOneWidget,
        );
        await tester.tap(closeResults);
        await tester.pumpAndSettle();
        expect(resultsSheet, findsNothing);
        expect(
          find.text(LearningTrackStrings.memberAssignments),
          findsOneWidget,
        );

        await _tapText(tester, LearningTrackStrings.extendDeadline);
        expect(find.text(LearningTrackStrings.chooseDeadline), findsOneWidget);
        final picker = tester.element(find.byType(DatePickerDialog));
        await _tapText(tester, MaterialLocalizations.of(picker).okButtonLabel);
        final extend = requests.singleWhere(
          (request) => request.url.path.endsWith('/overdue-1/extend_deadline/'),
        );
        expect(extend.method, 'PATCH');
        expect(jsonDecode(extend.body), containsPair('uuid', 'overdue-1'));
        expect(
          (jsonDecode(extend.body) as Map)['new_deadline'],
          matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')),
        );

        final assignment = find.ancestor(
          of: find.text('Overdue Track'),
          matching: find.byType(AppSwipeRevealAction),
        );
        await _revealCancel(tester, assignment);
        expect(
          requests.any(
            (request) => request.url.path.endsWith('/cancel_assignment/'),
          ),
          isFalse,
        );
        expect(
          find.text(LearningTrackStrings.cancelAssignmentPrompt),
          findsNothing,
        );
        await _tapText(tester, LearningTrackStrings.cancel);
        final dialog = find.byType(AlertDialog);
        final keepButton = find.widgetWithText(TextButton, 'Keep It');
        final cancelButton = find.descendant(
          of: dialog,
          matching: find.widgetWithText(TextButton, 'Cancel'),
        );
        _expectNoTapHighlight(tester, keepButton);
        expect(
          tester.getCenter(cancelButton).dx,
          lessThan(tester.getCenter(keepButton).dx),
        );
        expect(
          tester.getCenter(cancelButton).dy,
          tester.getCenter(keepButton).dy,
        );
        expect(
          find.descendant(
            of: dialog,
            matching: find.text(
              "Are you sure to cancel this member's learning assignment?",
            ),
          ),
          findsOneWidget,
        );
        await _tapText(tester, 'Keep It');
        expect(
          requests.any(
            (request) => request.url.path.endsWith('/cancel_assignment/'),
          ),
          isFalse,
        );
        await _revealCancel(tester, assignment);
        await _tapText(tester, LearningTrackStrings.cancel);
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(dialog, findsNothing);
        expect(
          requests.any(
            (request) => request.url.path.endsWith('/cancel_assignment/'),
          ),
          isFalse,
        );
        await _revealCancel(tester, assignment);
        await _tapText(tester, LearningTrackStrings.cancel);
        await tester.tap(cancelButton);
        await tester.pumpAndSettle();
        expect(
          requests
              .singleWhere(
                (request) =>
                    request.url.path.endsWith('/overdue-1/cancel_assignment/'),
              )
              .method,
          'PATCH',
        );

        await tester.tap(find.byType(AppBackButton));
        await tester.pumpAndSettle();
        expect(
          requests.where(
            (request) =>
                request.url.path.endsWith('/learning_compliance_status/'),
          ),
          hasLength(3),
        );
        expect(
          tester
              .element(find.text('Avery Brooks'))
              .read<LearningTrackStatusController>(),
          same(statusController),
        );
        expect(statusController.filter, 'non compliant');
        expect(find.text('Jordan Smith'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets('Filters catalog tracks and confirms before reassigning', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final seatsResponse = Completer<http.Response>();
    respond = (request) async {
      requests.add(request);
      final path = request.url.path;
      if (path.endsWith('/learning_compliance_status/')) return _team();
      if (path.endsWith('/learning_tracks/')) {
        return _json({
          'results': [
            {
              'uuid': 'track-1',
              'name': 'Manual Track',
              'job': {'uuid': 'seat-1', 'title': 'Training Seat'},
              'schedule': 'no_automation',
              'days_to_complete': 7,
              'track_length': 153,
            },
            if (request.url.queryParameters['schedule'] == null)
              {
                'uuid': 'track-2',
                'name': 'Onboarding Track',
                'job': {'uuid': 'seat-1', 'title': 'Training Seat'},
                'schedule': 'on_hire_date',
                'days_to_complete': 1,
                'track_length': 0,
                'from_sandbox': true,
              },
          ],
        });
      }
      if (path.endsWith('/job/all_jobs/')) {
        return seatsResponse.future;
      }
      if (path.endsWith('/learning_track_schedules/')) return _json({});
      if (path.endsWith('/learning_tracks/track-1/')) {
        return _json({
          'uuid': 'track-1',
          'name': 'Manual Track',
          'job': 'seat-1',
          'schedule': 'no_automation',
          'days_to_complete': 7,
          'passing_percentage': 85,
          'items': [],
        });
      }
      if (path.endsWith('/profiles/subordinate_profiles/')) {
        return _json([
          {'uuid': 'person-1', 'name': 'Avery Brooks'},
        ]);
      }
      if (path.endsWith('/check_track_assignment/')) {
        return _json({'exists': true});
      }
      if (path.endsWith('/track-1/assign/')) return _json({});
      return _json({}, 404);
    };

    await http.runWithClient(() async {
      await _pumpTracks(tester, owner: true);
      tester.view.physicalSize = const Size(320, 844);
      await tester.pumpAndSettle();
      await _tapText(tester, LearningTrackStrings.catalog);
      final manualTrack = find.text('Manual Track');
      final onboardingTrack = find.text('Onboarding Track');
      expect(manualTrack, findsOneWidget);
      expect(find.text('Training Seat'), findsNWidgets(2));
      await _tapText(tester, 'Manual Track');
      await _tapText(tester, 'Onboarding Track');
      expect(find.text('Training Seat'), findsNWidgets(2));
      expect(find.text('7 Days'), findsOneWidget);
      expect(find.text('1 Day'), findsOneWidget);
      expect(find.text('2 min 33 sec'), findsOneWidget);
      expect(find.text('0 sec'), findsOneWidget);
      final manualTile = find.ancestor(
        of: manualTrack,
        matching: find.byType(ExpansionTile),
      );
      Finder inManualTile(Finder matching) =>
          find.descendant(of: manualTile, matching: matching);
      final deadline = inManualTile(find.text(LearningTrackStrings.deadline));
      final trackLength = inManualTile(
        find.text(LearningTrackStrings.trackLength),
      );
      expect(
        tester.getTopLeft(trackLength).dy,
        closeTo(tester.getTopLeft(deadline).dy, 1),
      );
      expect(
        tester.getTopLeft(trackLength).dx,
        greaterThan(tester.getTopLeft(deadline).dx),
      );
      final expandArrow = inManualTile(find.byIcon(Icons.expand_more));
      expect(expandArrow, findsOneWidget);
      expect(inManualTile(find.byType(Icon)), findsOneWidget);
      _expectStartOnStyle(tester, 'Assign as needed', AppColors.hex3cc4f4);
      _expectStartOnStyle(tester, 'On Hire', AppColors.orange1);
      expect(
        find.ancestor(
          of: onboardingTrack,
          matching: find.byType(AppSwipeRevealAction),
        ),
        findsNothing,
      );
      await tester.tap(expandArrow);
      await tester.pumpAndSettle();
      expect(find.text('7 Days'), findsNothing);
      expect(expandArrow, findsOneWidget);
      await tester.tap(find.byTooltip(LearningTrackStrings.filters));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final seatField = find.byType(LearningTrackSeatField);
      Finder inSeatField(Finder matching) =>
          find.descendant(of: seatField, matching: matching);
      final seatArrow = inSeatField(find.byIcon(Icons.keyboard_arrow_down));
      final seatSpinner = inSeatField(
        find.byType(FastCircularProgressIndicator),
      );
      expect(seatField, findsOneWidget);
      expect(inSeatField(find.text(LearningTrackStrings.all)), findsOneWidget);
      expect(seatSpinner, findsOneWidget);
      expect(seatArrow, findsNothing);
      expect(
        tester.widget<InkWell>(inSeatField(find.byType(InkWell))).onTap,
        isNull,
      );
      final loadingFieldBounds = tester.getRect(seatField);
      final spinnerCenter = tester.getCenter(seatSpinner);
      seatsResponse.complete(
        _json([
          {'uuid': 'seat-1', 'title': 'Training Seat'},
        ]),
      );
      await tester.pumpAndSettle();
      expect(seatSpinner, findsNothing);
      expect(seatArrow, findsOneWidget);
      expect(tester.getRect(seatField), loadingFieldBounds);
      expect(tester.getCenter(seatArrow), spinnerCenter);
      await _tapText(tester, LearningTrackStrings.all, first: true);
      await _tapText(tester, 'Training Seat');
      await _tapText(tester, LearningTrackStrings.all);
      await _tapText(tester, LearningTrackStrings.triggers['no_automation']!);
      await _tapText(tester, AppStrings.done);
      expect(requests.last.url.queryParameters, containsPair('job', 'seat-1'));
      expect(
        requests.last.url.queryParameters,
        containsPair('schedule', 'no_automation'),
      );

      await tester.enterText(find.byType(TextField), 'manual');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(
        requests.last.url.queryParameters,
        containsPair('search', 'manual'),
      );

      await _tapText(tester, 'Manual Track');
      await tester.tap(deadline);
      await tester.pumpAndSettle();
      expect(deadline.hitTestable(), findsOneWidget);
      expect(find.byType(LearningTrackCreateScreen), findsNothing);

      expect(find.text(LearningTrackStrings.edit), findsNothing);
      await tester.drag(manualTrack, const Offset(-175, 0));
      await tester.pumpAndSettle();
      for (final label in [
        LearningTrackStrings.edit,
        LearningTrackStrings.assign,
      ]) {
        expect(
          find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Material &&
                  widget.color == AppColors.secondaryColor,
            ),
          ),
          findsOneWidget,
        );
      }
      await _tapText(tester, LearningTrackStrings.edit);
      expect(find.byType(LearningTrackCreateScreen), findsOneWidget);
      expect(find.text(LearningTrackStrings.saveChanges), findsOneWidget);
      expect(find.text('Manual Track'), findsOneWidget);
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();
      expect(find.text(LearningTrackStrings.edit), findsNothing);

      await tester.drag(manualTrack, const Offset(-175, 0));
      await tester.pumpAndSettle();
      await _tapText(tester, LearningTrackStrings.assign);
      expect(requests.last.url.queryParameters, {'job': 'seat-1'});
      await _tapText(tester, 'Avery Brooks');
      await _tapText(tester, LearningTrackStrings.sendNow, settle: false);
      final dialog = find.byType(Dialog);
      expect(dialog, findsOneWidget);
      Finder inDialog(Finder matching) =>
          find.descendant(of: dialog, matching: matching);
      expect(
        inDialog(find.text(LearningTrackStrings.reassignTitle)),
        findsOneWidget,
      );
      expect(
        inDialog(find.text(LearningTrackStrings.reassignPrompt)),
        findsOneWidget,
      );
      expect(inDialog(find.byType(Icon)), findsNothing);
      final surface = tester.widget<Dialog>(dialog).child! as DecoratedBox;
      final decoration = surface.decoration as BoxDecoration;
      expect(decoration.border, AppDialogStyle.border);
      expect(decoration.gradient, isA<LinearGradient>());
      final cancel = inDialog(find.byType(OutlinedButton));
      final reassign = inDialog(find.byType(AppGradientActionButton));
      expect(tester.getCenter(cancel).dy, tester.getCenter(reassign).dy);
      expect(tester.getSize(cancel), tester.getSize(reassign));
      expect(
        tester.getTopRight(cancel).dx,
        lessThan(tester.getTopLeft(reassign).dx),
      );
      await _tapText(tester, LearningTrackStrings.cancel);
      expect(dialog, findsNothing);
      expect(
        find.text(LearningTrackStrings.sendTo).hitTestable(),
        findsOneWidget,
      );
      expect(requests.any((request) => request.method == 'PUT'), isFalse);
      await _tapText(tester, LearningTrackStrings.sendNow, settle: false);
      await _tapText(tester, LearningTrackStrings.reassign);

      final assign = requests.singleWhere((request) => request.method == 'PUT');
      expect(assign.url.path, endsWith('/track-1/assign/'));
      expect(jsonDecode(assign.body), {
        'uuid': 'track-1',
        'profile': 'person-1',
      });
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  testWidgets(
    'Team members go directly to personal tracks including later pages',
    (tester) async {
      final requests = <http.Request>[];
      respond = (request) async {
        requests.add(request);
        if (request.url.path.endsWith('/track_assignments/1/')) {
          return _json({'items': []});
        }
        final page = request.url.queryParameters['page'];
        return _json({
          'next': page == null
              ? 'https://api.example.com/my_tracks/?page=2'
              : null,
          'results': [
            {
              'name': page == null ? 'First Track' : 'Next Track',
              'uuid': page ?? '1',
              'status': page == null ? 'pending' : 'non_compliant',
            },
          ],
        });
      };

      await http.runWithClient(() async {
        await _pumpTracks(tester, owner: false);
        expect(requests, hasLength(2));
        expect(
          requests.every((request) => request.url.path.endsWith('/my_tracks/')),
          isTrue,
        );
        expect(find.text('First Track'), findsOneWidget);
        expect(find.text('Next Track'), findsOneWidget);
        expect(find.text(LearningTrackStrings.catalog), findsNothing);
        await _tapText(tester, 'Next Track');
        expect(
          find.text(LearningTrackStrings.accessRestricted),
          findsOneWidget,
        );
        expect(find.byType(SnackBar), findsNothing);
        expect(requests, hasLength(2));
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        await _tapText(tester, 'First Track');
        _expectNoTapHighlight(tester, find.byType(AppBackButton));
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );
}

void _expectNoTapHighlight(WidgetTester tester, Finder control) {
  final response = find
      .descendant(
        of: control,
        matching: find.byWidgetPredicate((widget) => widget is InkResponse),
        matchRoot: true,
      )
      .first;
  final ink = tester.widget<InkResponse>(response);
  final theme = Theme.of(tester.element(response));
  expect(ink.splashFactory ?? theme.splashFactory, NoSplash.splashFactory);
  expect(
    ink.overlayColor?.resolve({WidgetState.pressed}) ??
        ink.highlightColor ??
        theme.highlightColor,
    Colors.transparent,
  );
}

void _expectStartOnStyle(WidgetTester tester, String value, Color color) {
  final text = tester.widget<Text>(find.text(value));
  expect(text.style?.fontWeight, FontWeight.w600);
  expect(text.style?.color, color);
}

Future<void> _pumpTracks(WidgetTester tester, {required bool owner}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final manager = AppManager.instance;
  final user = User(
    uuid: 'user',
    organizationUuid: 'organization',
    isOwner: owner,
  );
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

Future<void> _tapText(
  WidgetTester tester,
  String label, {
  bool first = false,
  bool settle = true,
}) async {
  final matches = find.text(label);
  final finder = first ? matches.first : matches.last;
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void _expectMemberStatusStyle(
  WidgetTester tester,
  Finder status, {
  bool compliant = false,
}) {
  final foreground = compliant
      ? AppColors.learningTrackCompliantForeground
      : AppColors.hex6546cc;
  final background = compliant
      ? AppColors.learningTrackCompliantBackground
      : AppColors.hexe8f2ff;
  final decoration =
      tester
              .widget<DecoratedBox>(
                find.descendant(
                  of: status,
                  matching: find.byType(DecoratedBox),
                ),
              )
              .decoration
          as BoxDecoration;
  final label = tester.widget<Text>(
    find.descendant(of: status, matching: find.byType(Text)),
  );
  expect(decoration.color, background);
  expect(decoration.border, Border.all(color: foreground));
  expect(label.style?.color, foreground);
}

Future<void> _revealCancel(WidgetTester tester, Finder assignment) async {
  await tester.ensureVisible(assignment);
  await tester.drag(assignment, const Offset(-130, 0));
  await tester.pumpAndSettle();
  final action = find.widgetWithText(
    LearningTrackSwipeAction,
    LearningTrackStrings.cancel,
  );
  expect(action.hitTestable(), findsOneWidget);
  expect(tester.widget<LearningTrackSwipeAction>(action).color, AppColors.red1);
}

http.Response _team() => _json({
  'total_profiles': 2,
  'counts': {
    'total_pending': 0,
    'total_non_compliants': 1,
    'total_compliants': 1,
  },
  'profiles': [
    {
      'uuid': 'person-1',
      'first_name': 'Avery',
      'last_name': 'Brooks',
      'status': 'non_compliant',
      'non_compliant_count': 1,
    },
    {
      'uuid': 'person-2',
      'first_name': 'Jordan',
      'last_name': 'Smith',
      'status': 'compliant',
      'non_compliant_count': 0,
    },
  ],
});

http.Response _json(Object value, [int status = 200]) =>
    http.Response(jsonEncode(value), status);
