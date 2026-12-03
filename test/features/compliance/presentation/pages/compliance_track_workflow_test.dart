import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sparrowkaizen/core/constants/app_strings.dart';
import 'package:sparrowkaizen/core/managers/app_manager.dart';
import 'package:sparrowkaizen/core/managers/models/company_billing_details.dart';
import 'package:sparrowkaizen/core/network/api_endpoints.dart';
import 'package:sparrowkaizen/core/network/api_processor.dart';
import 'package:sparrowkaizen/core/preference/app_preference.dart';
import 'package:sparrowkaizen/core/widgets/app_gradient_action_button.dart';
import 'package:sparrowkaizen/features/compliance/presentation/pages/training/certificate_screen.dart';
import 'package:sparrowkaizen/features/compliance/presentation/providers/compliance_quiz_controller.dart';
import 'package:sparrowkaizen/features/login/domain/entities/user.dart';
import 'package:sparrowkaizen/features/training/presentation/controllers/training_module_controller.dart';
import 'package:sparrowkaizen/features/training/presentation/widgets/training_assignment_layout.dart';
import 'package:sparrowkaizen/routes/app_router.dart';

import '../../../training/fixtures/tiptap_sop_fixture.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreference.init();
    await AppPreference.setAuthToken('test-token');
    ApiCallExecutor.clearGetCache();
    AppManager.instance.resetSessionState();
    AppManager.instance.updateCurrentUser(User(uuid: 'learner'));
    AppManager.instance.saveBillingDetails(
      CompanyBillingDetails.fromApiJson({'status': 'paid'}),
    );
  });

  tearDown(AppManager.instance.resetSessionState);

  testWidgets('learner can pause, resume, retake, and finish a track', (
    tester,
  ) async {
    final backend = _TrackBackend();
    final sop = TiptapSopFixture();
    final client = MockClient(backend.respond);
    addTearDown(client.close);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> tapText(String label) async {
      final control = find.text(label).hitTestable();
      expect(control, findsOneWidget);
      await tester.tap(control);
      // The submitting lesson keeps a loader mounted behind the results dialog.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
    }

    Future<void> openTab(String label) async {
      await tester.tap(
        find.descendant(of: find.byType(TabBar), matching: find.text(label)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> openQuiz() async {
      await openTab(AppStrings.trainingSopTab);
      await tapText(AppStrings.trainingTakeQuiz);
    }

    final submit = find.widgetWithText(
      AppGradientActionButton,
      AppStrings.trainingSubmitQuiz,
    );
    ComplianceQuizController quiz() =>
        tester.element(submit).read<ComplianceQuizController>();

    await http.runWithClient(() async {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: AppManager.instance,
          child: Provider<TrainingSopEditorFactory>.value(
            value: sop.create,
            child: MaterialApp(
              initialRoute: AppRouter.learningTracks,
              onGenerateRoute: AppRouter.onGenerateRoute,
              onGenerateInitialRoutes: (route) => [
                AppRouter.onGenerateRoute(RouteSettings(name: route)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tapText('Safety Track');
      await tapText('Foundation');
      await openTab(AppStrings.trainingSopTab);
      expect(sop.editors.single.editable, isFalse);
      expect(sop.editors.single.html, _TrackBackend.foundationSop);
      expect(find.text(AppStrings.trainingCreateWithAi), findsNothing);
      expect(backend.assignmentRequests, isEmpty);

      await openTab(AppStrings.trainingAssignmentTab);
      expect(find.byType(TrainingAssignmentReadingPanel), findsOneWidget);
      expect(find.text('Foundation assignment'), findsOneWidget);
      expect(
        find.text('Prepare the checklist.', findRichText: true),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.text(AppStrings.trainingGenerateAssignment), findsNothing);
      expect(backend.assignmentRequests, ['foundation']);

      await openQuiz();
      await tapText(AppStrings.start);

      expect(tester.widget<AppGradientActionButton>(submit).onTap, isNull);
      await tapText('Check the checklist');
      await tester.pump(const Duration(seconds: 2));
      await tapText(AppStrings.trainingTrackModules);
      await tapText(AppStrings.trainingPauseQuizCancel);
      expect(backend.paused, isEmpty);
      expect(
        quiz().selectedOptionUuid('foundation-question'),
        'foundation-correct',
      );
      await tapText(AppStrings.trainingTrackModules);
      await tapText(AppStrings.trainingPauseQuizConfirm);
      expect(backend.paused['current_answers'], {
        'foundation-question': 'foundation-correct',
      });
      expect(backend.paused['time_spent'], greaterThanOrEqualTo(2));

      await tapText('Foundation');
      await openQuiz();
      await tapText(AppStrings.resume);
      expect(
        quiz().selectedOptionUuid('foundation-question'),
        'foundation-correct',
      );
      await tapText(AppStrings.trainingSubmitQuiz);
      expect(
        find.text('Quiz submission has failed, please try again!'),
        findsOneWidget,
      );
      await tapText('OK');
      expect(
        quiz().selectedOptionUuid('foundation-question'),
        'foundation-correct',
      );
      await tapText(AppStrings.trainingSubmitQuiz);
      await tapText('Review Quiz');
      expect(find.text('Selected: Check the checklist'), findsOneWidget);
      await tapText('Close');
      await tapText('Next Module');
      expect(backend.detailRequests.last, 'practice');
      await openTab(AppStrings.trainingAssignmentTab);
      expect(find.text('Practice assignment'), findsOneWidget);
      expect(find.text('Foundation assignment'), findsNothing);
      expect(backend.assignmentRequests, ['foundation']);

      await openQuiz();
      await tapText(AppStrings.start);
      await tapText('Skip the checks');
      await tapText(AppStrings.trainingSubmitQuiz);
      await tapText('Retake Quiz');
      await tapText(AppStrings.start);
      expect(quiz().selectedOptionUuid('practice-question'), isNull);
      expect(tester.widget<AppGradientActionButton>(submit).onTap, isNull);
      await tapText('Check the checklist');
      await tapText(AppStrings.trainingSubmitQuiz);
      await tapText('View Certificate');
      expect(find.byType(CertificateScreen), findsOneWidget);
      expect(find.text(AppStrings.complianceCertificateTitle), findsOneWidget);
      expect(backend.certificateRequests, 1);
      expect(find.text('Safety Track'), findsOneWidget);
      tester.view.physicalSize = const Size(320, 568);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      await tester.drag(
        find.descendant(
          of: find.byType(CertificateScreen),
          matching: find.byType(SingleChildScrollView),
        ),
        const Offset(0, -220),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text('Status: Pass', findRichText: true).hitTestable(),
        findsOneWidget,
      );
      await tapText(AppStrings.backToModules);
      expect(find.text('Practice'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });
}

class _TrackBackend {
  static const _assignmentId = 'assignment';
  static const _titles = {'foundation': 'Foundation', 'practice': 'Practice'};
  static const foundationSop =
      '<div data-sop-template="reference-v1">'
      '<h1 data-sop-role="title">Foundation instructions</h1><p>A<br><br>B</p></div>';

  final paused = <String, Object?>{};
  final resultAnswers = <String, String>{};
  final detailRequests = <String>[];
  final assignmentRequests = <String>[];
  bool _failNextSubmit = true;
  int certificateRequests = 0;

  bool _passed(String module) => resultAnswers[module] == '$module-correct';

  Map<String, Object?> _module(String module) => {
    'uuid': module,
    'title': _titles[module],
    'status': _passed(module) ? 'passed' : 'pending',
    'training_document': module == 'foundation'
        ? foundationSop
        : {'text': '<p>Practice instructions</p>'},
    if (module == 'practice')
      'training_assignment': {
        'title': 'Practice assignment',
        'instructions': '<p>Review the procedure.</p>',
      },
  };

  Map<String, Object?> _question(String module) => {
    'uuid': '$module-question',
    'question': 'What should you do first?',
    'options': [
      {'uuid': '$module-correct', 'text': 'Check the checklist'},
      {'uuid': '$module-wrong', 'text': 'Skip the checks'},
    ],
  };

  Future<http.Response> respond(http.Request request) async {
    final path = request.url.path.replaceFirst(ApiEndPoints.version, '');
    final assignment = ApiEndPoints.learningTrackAssignmentDetail(
      _assignmentId,
    );
    if (path == ApiEndPoints.myLearningTracks) {
      return _json({
        'results': [
          {'uuid': _assignmentId, 'name': 'Safety Track', 'status': 'pending'},
        ],
      });
    }
    if (path == assignment) {
      return _json({
        'name': 'Safety Track',
        'passing_percentage': 80,
        'items': [
          {'uuid': 'foundation', 'training_module': _module('foundation')},
          {
            'uuid': 'break',
            'break_point': {'title': 'Checkpoint'},
          },
          {'uuid': 'practice', 'training_module': _module('practice')},
        ],
      });
    }
    if (path == ApiEndPoints.complianceCertificate(_assignmentId)) {
      certificateRequests++;
      expect(_passed('foundation') && _passed('practice'), isTrue);
      return _json({'track_name': 'Safety Track', 'percentage': 100});
    }
    if (path == ApiEndPoints.trainingModuleAssignment('foundation')) {
      expect(request.method, 'GET');
      assignmentRequests.add('foundation');
      return _json({
        'uuid': 'foundation-assignment',
        'title': 'Foundation assignment',
        'instructions': '<p>Prepare the checklist.</p>',
      });
    }
    if (path.startsWith('${assignment}items/')) {
      final module = path.split('/').last;
      detailRequests.add(module);
      return _json({'uuid': module, 'training_module': _module(module)});
    }
    final parts = path.split('/').where((part) => part.isNotEmpty).toList();
    final action = parts.last;
    final module = parts[parts.length - 2].replaceFirst('attempt-', '');
    switch (action) {
      case 'questions':
        final wasPaused =
            module == 'foundation' && paused.isNotEmpty && !_passed(module);
        return _json({
          'questions': [_question(module)],
          'time_spent': wasPaused ? paused['time_spent'] : 0,
          if (wasPaused) 'temporary_answers': paused['current_answers'],
          if (wasPaused) 'quiz_attempt_uuid': 'attempt-$module',
        });
      case 'start_quiz':
        expect(request.method, 'PUT');
        return _json({'uuid': 'attempt-$module'});
      case 'pause':
        expect(request.method, 'PUT');
        paused.addAll(
          (jsonDecode(request.body) as Map).cast<String, Object?>(),
        );
        return _json({});
      case 'submit':
        expect(request.method, 'PUT');
        if (_failNextSubmit) {
          _failNextSubmit = false;
          return _json({}, status: 503);
        }
        final submission = jsonDecode(request.body) as Map;
        final answers = submission['current_answers'] as Map;
        resultAnswers[module] = answers['$module-question']! as String;
        return _json({});
      case 'quiz_result':
        return _json({
          'uuid': 'result-$module',
          'is_passed': _passed(module),
          'completion_percentage': _passed(module) ? 100 : 0,
          'correct_answers': _passed(module) ? 1 : 0,
          'total_questions': 1,
          'question_responses': [
            if (resultAnswers.containsKey(module))
              {
                ..._question(module),
                'selected_option': resultAnswers[module],
                'is_correct': _passed(module),
              },
          ],
        });
    }
    throw StateError('Unexpected track request: $path');
  }

  http.Response _json(Object body, {int status = 200}) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}
