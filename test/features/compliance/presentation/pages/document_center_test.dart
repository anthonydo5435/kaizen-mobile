import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sparrowkaizen/core/constants/app_colors.dart';
import 'package:sparrowkaizen/core/constants/app_strings.dart';
import 'package:sparrowkaizen/core/managers/app_manager.dart';
import 'package:sparrowkaizen/core/managers/models/company_details.dart';
import 'package:sparrowkaizen/core/network/api_endpoints.dart';
import 'package:sparrowkaizen/core/network/api_processor.dart';
import 'package:sparrowkaizen/core/preference/app_preference.dart';
import 'package:sparrowkaizen/core/widgets/app_listing_tabs.dart';
import 'package:sparrowkaizen/core/widgets/app_selection_sheet.dart';
import 'package:sparrowkaizen/features/compliance/presentation/document_center_strings.dart';
import 'package:sparrowkaizen/features/compliance/presentation/pages/document/compliance_document_upload_sheet.dart';
import 'package:sparrowkaizen/features/compliance/presentation/widgets/document_card.dart';
import 'package:sparrowkaizen/features/login/domain/entities/user.dart';
import 'package:sparrowkaizen/routes/app_router.dart';

void main() {
  late _DocumentCenterBackend backend;
  final client = MockClient((request) async {
    if (request.method == 'DELETE') await backend.deleteGate?.future;
    return backend.respond(request);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreference.init();
    await AppPreference.setAuthToken('test-token');
    await AppPreference.setSelectedOrganizationId('org');
    AppManager.instance.resetSessionState();
    AppManager.instance.updateCurrentUser(
      User(uuid: 'owner', organizationUuid: 'org', isOwner: true),
    );
    AppManager.instance.saveActiveCompany(
      CompanyDetails.fromApiJson({
        'uuid': 'company',
        'billing': {'status': 'paid'},
      }),
    );
    ApiCallExecutor.clearGetCache();
    backend = _DocumentCenterBackend();
  });
  tearDown(AppManager.instance.resetSessionState);
  tearDownAll(client.close);

  Future<void> openCenter(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: AppManager.instance,
        child: MaterialApp(
          initialRoute: AppRouter.compliance,
          onGenerateRoute: AppRouter.onGenerateRoute,
          onGenerateInitialRoutes: (route) => [
            AppRouter.onGenerateRoute(RouteSettings(name: route)),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder.hitTestable());
    await tester.pumpAndSettle();
  }

  final tabStrip = find.byType(AppListingTabs);
  Finder tab(String label) =>
      find.descendant(of: tabStrip, matching: find.text(label));
  Future<void> openTab(WidgetTester tester, String label) =>
      tap(tester, tab(label));

  String selectedTab(WidgetTester tester) => tester
      .widget<AppListingTabs>(tabStrip)
      .tabs
      .singleWhere((item) => item.isSelected)
      .title;

  final sheet = find.byType(AppSelectionSheet);
  Finder inSheet(Finder matching) =>
      find.descendant(of: sheet, matching: matching);

  testWidgets('preserves Compliances and loads searchable personal documents', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await openCenter(tester, size: const Size(320, 660));
      expect(
        tester.widget<AppListingTabs>(tabStrip).tabs.map((item) => item.title),
        [
          DocumentCenterStrings.compliances,
          DocumentCenterStrings.team,
          DocumentCenterStrings.documents,
          DocumentCenterStrings.mine,
        ],
      );
      expect(selectedTab(tester), DocumentCenterStrings.compliances);
      expect(find.text('Existing compliance'), findsOneWidget);
      expect(backend.requests, hasLength(1));

      await tester.drag(find.byType(TabBarView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(selectedTab(tester), DocumentCenterStrings.team);
      expect(tab(DocumentCenterStrings.team).hitTestable(), findsOneWidget);

      await openTab(tester, DocumentCenterStrings.mine);
      expect(selectedTab(tester), DocumentCenterStrings.mine);
      final labelBounds = tester.getRect(tab(DocumentCenterStrings.mine));
      final stripBounds = tester.getRect(tabStrip);
      expect(labelBounds.left, greaterThanOrEqualTo(stripBounds.left));
      expect(labelBounds.right, lessThanOrEqualTo(stripBounds.right));
      expect(find.text('My certification'), findsOneWidget);
      expect(find.text('My safety policy'), findsOneWidget);
      expect(find.textContaining('Due by'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'certification');
      await tester.pumpAndSettle();
      expect(find.text('My safety policy'), findsNothing);
      expect(find.text('My certification'), findsOneWidget);
      await tap(tester, find.byTooltip(AppStrings.clearSearch));

      await tap(tester, find.byTooltip(DocumentCenterStrings.seatProfiles));
      await tap(tester, inSheet(find.text('Reception')));
      await tap(tester, inSheet(find.text(AppStrings.done)));
      expect(find.text('My certification'), findsNothing);
      expect(find.text('My safety policy'), findsOneWidget);
      await tap(tester, find.text(AppStrings.uploadDoc));
      expect(find.byType(ComplianceDocumentUploadSheet), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    }, () => client);
  });

  testWidgets(
    'loads all catalog pages and creates, edits, and deletes document types',
    (tester) async {
      await http.runWithClient(() async {
        await openCenter(tester);
        await openTab(tester, DocumentCenterStrings.mine);
        await openTab(tester, DocumentCenterStrings.documents);
        final personalLoads = backend.personalLoads;
        expect(find.text('Licences'), findsOneWidget);
        expect(find.text('Safety policy'), findsOneWidget);
        expect(
          backend.requests.map(
            (request) => request.url.queryParameters['page'],
          ),
          contains('2'),
        );

        await tap(tester, find.text(DocumentCenterStrings.create));
        await tester.enterText(
          inSheet(find.byType(TextField)),
          'Training evidence',
        );
        await tap(tester, inSheet(find.text('Coordinator')));
        await tap(
          tester,
          inSheet(find.text(DocumentCenterStrings.requireExpiry)),
        );
        await tap(tester, inSheet(find.text(DocumentCenterStrings.save)));
        expect(backend.personalLoads, greaterThan(personalLoads));
        expect(backend.writes.single.$3, {
          'name': 'Training evidence',
          'all_jobs': false,
          'expiry': true,
          'jobs': ['coordinator'],
        });

        Finder menu(String name) => find.descendant(
          of: find.ancestor(
            of: find.text(name),
            matching: find.byType(ListTile),
          ),
          matching: find.byWidgetPredicate(
            (widget) => widget is PopupMenuButton,
          ),
        );
        await tap(tester, menu('Training evidence'));
        await tap(tester, find.text(DocumentCenterStrings.edit));
        expect(
          tester
              .widget<SwitchListTile>(inSheet(find.byType(SwitchListTile)))
              .onChanged,
          isNull,
        );
        await tester.enterText(
          inSheet(find.byType(TextField)),
          'Updated evidence',
        );
        await tap(tester, inSheet(find.text(DocumentCenterStrings.save)));
        expect(backend.writes.last.$1, 'PATCH');
        expect(backend.writes.last.$3, {
          'name': 'Updated evidence',
          'all_jobs': false,
          'jobs': ['coordinator'],
        });

        await tap(tester, menu('Updated evidence'));
        await tap(tester, find.text(AppStrings.actionDelete));
        expect(find.text(DocumentCenterStrings.deleteType), findsOneWidget);
        final deletion = backend.deleteGate = Completer<void>();
        await tester.tap(find.text(AppStrings.actionDelete));
        await tester.pump(const Duration(milliseconds: 300));
        deletion.complete();
        await tester.pumpAndSettle();
        expect(backend.writes.last.$1, 'DELETE');
        expect(find.text('Updated evidence'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets(
    'loads scoped team details, archives, and reviews an uploaded version',
    (tester) async {
      await http.runWithClient(() async {
        await openCenter(tester, size: const Size(320, 660));
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        await openTab(tester, DocumentCenterStrings.team);
        expect(find.text('1 · 50%'), findsNWidgets(2));
        await tester.enterText(find.byType(TextField), 'Alex');
        await tester.pumpAndSettle();
        expect(find.text('Jamie Team'), findsNothing);
        await tap(tester, find.text('Alex Team'));
        final avatar = find.byType(CircleAvatar);
        final role = find.text(DocumentCenterStrings.departmentLead);
        final name = find.text('Alex Team');
        final instructions = find.text(
          DocumentCenterStrings.reviewInstructions,
        );
        expect(
          tester.widget<CircleAvatar>(avatar).foregroundImage,
          const NetworkImage(_DocumentCenterBackend.memberImage),
        );
        expect(tester.widget<Text>(role).style?.color, AppColors.grey1);
        expect(
          tester.getBottomLeft(avatar).dy,
          lessThan(tester.getTopLeft(role).dy),
        );
        expect(
          tester.getBottomLeft(role).dy,
          lessThan(tester.getTopLeft(name).dy),
        );
        expect(
          tester.getBottomLeft(name).dy,
          lessThan(tester.getTopLeft(instructions).dy),
        );
        await tester.ensureVisible(instructions);
        await tester.pumpAndSettle();
        expect(instructions.hitTestable(), findsOneWidget);
        expect(find.text('Immunization compliance'), findsOneWidget);
        expect(find.text(DocumentCenterStrings.versionHistory), findsNothing);
        await openTab(tester, DocumentCenterStrings.archived);
        final archive = find.text('Archived policy');
        expect(archive, findsOneWidget);
        expect(
          find.descendant(
            of: find.ancestor(of: archive, matching: find.byType(DocumentCard)),
            matching: find.byType(FilledButton),
          ),
          findsNothing,
        );
        await openTab(tester, DocumentCenterStrings.allDocuments);
        await tap(tester, find.text(DocumentCenterStrings.view));
        expect(find.text(DocumentCenterStrings.versionHistory), findsOneWidget);
        expect(find.text('Uploaded evidence'), findsOneWidget);
        await tap(tester, find.text(DocumentCenterStrings.approve));
        await tap(tester, inSheet(find.text(DocumentCenterStrings.approve)));
        final write = backend.writes.single;
        expect(
          [write.$1, write.$2, write.$3],
          [
            'PATCH',
            ApiEndPoints.reviewComplianceDocument('member-assignment'),
            <String, Object?>{
              'status': 'approved',
              'expiry_date': '2028-04-15',
            },
          ],
        );
        expect(find.text('Approved'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  Future<void> verifyMemberUpload(
    WidgetTester tester, {
    required bool hasExpiry,
  }) async {
    backend.missingDocument = true;
    backend.requiresExpiry = hasExpiry;
    final directory = Directory.systemTemp.createTempSync('team-document-');
    addTearDown(() => directory.deleteSync(recursive: true));
    const fileContents = '%PDF-1.4\n%%EOF';
    final file = File('${directory.path}/license.pdf')
      ..writeAsStringSync(fileContents);
    final previousPicker = FilePickerPlatform.instance;
    addTearDown(() => FilePickerPlatform.instance = previousPicker);
    final picker = _DocumentFilePicker(file);
    FilePickerPlatform.instance = picker;
    final expiry = DateTime(DateTime.now().year + 1, 5, 12);
    final expiryValue = '${expiry.year}-05-12';

    await http.runWithClient(() async {
      await openCenter(tester, size: const Size(320, 660));
      await openTab(tester, DocumentCenterStrings.team);
      await tap(tester, find.text('Alex Team'));
      final uploadAction = find.text(DocumentCenterStrings.upload);
      await tap(tester, uploadAction);
      final uploadSheet = find.byType(ComplianceDocumentUploadSheet);
      final submit = find.descendant(
        of: uploadSheet,
        matching: find.byType(FilledButton),
      );
      final expiryField = find.descendant(
        of: uploadSheet,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText ==
                  DocumentCenterStrings.requiredExpirationDate,
        ),
      );
      expect(expiryField, hasExpiry ? findsOneWidget : findsNothing);
      final name = find.byKey(const ValueKey('compliance-document-name'));
      final description = find.byKey(
        const ValueKey('compliance-document-description'),
      );
      expect(name, findsNothing);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tap(tester, find.text(AppStrings.actionCancel));
      expect(uploadSheet, findsNothing);
      expect(backend.writes, isEmpty);
      await tap(tester, uploadAction);

      final chooseFile = find.ancestor(
        of: find.text(DocumentCenterStrings.chooseDocument),
        matching: find.byType(InkWell),
      );
      expect(chooseFile.hitTestable(), findsOneWidget);
      final selectFile = tester.widget<InkWell>(chooseFile).onTap!;
      await tester.runAsync(selectFile as Future<void> Function());
      await tester.pumpAndSettle();
      expect(picker.type, FileType.custom);
      expect(picker.extensions, ['jpeg', 'jpg', 'png', 'pdf']);
      final nameField = tester.widget<TextField>(name);
      expect(nameField.controller!.text, 'license.pdf');
      expect(nameField.maxLength, 300);
      expect(tester.widget<TextField>(description).maxLength, 500);
      expect(
        tester.widget<FilledButton>(submit).onPressed,
        hasExpiry ? isNull : isNotNull,
      );
      await tester.ensureVisible(name);
      await tester.enterText(name, 'Professional license');
      if (hasExpiry) {
        await tester.ensureVisible(description);
        await tester.enterText(description, 'Uploaded by the team lead');
        await tester.ensureVisible(expiryField);
        await tester.enterText(expiryField, expiryValue);
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final onUpload = tester.widget<FilledButton>(submit).onPressed!;
      await tester.runAsync(onUpload as Future<void> Function());
      await tester.pumpAndSettle();
      expect(backend.writes.map((write) => [write.$1, write.$2, write.$3]), [
        [
          'POST',
          ApiEndPoints.generatePreSignedUrl,
          {'key': 'document_compliance', 'file_name': 'license.pdf'},
        ],
        [
          'PUT',
          ApiEndPoints.uploadComplianceDocument(
            _DocumentCenterBackend.assignmentId,
          ),
          {
            'name': 'Professional license',
            'description': hasExpiry ? 'Uploaded by the team lead' : '',
            'doc_url': _DocumentCenterBackend.storageUrl,
            if (hasExpiry) 'expiry_date': expiryValue,
          },
        ],
      ]);
      final binaryUpload = backend.requests.singleWhere(
        (request) => request.url.host == 'uploads.example.test',
      );
      expect(binaryUpload.method, 'PUT');
      expect(binaryUpload.headers['content-type'], 'application/pdf');
      expect(binaryUpload.body, fileContents);
      expect(uploadSheet, findsNothing);
      expect(uploadAction, findsNothing);
      expect(find.text(DocumentCenterStrings.view), findsOneWidget);
      if (hasExpiry) {
        expect(
          find.text(
            DocumentCenterStrings.overallStatus(
              DocumentCenterStrings.compliant,
            ),
          ),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  }

  testWidgets(
    'uploads a missing team document with its required expiration date',
    (tester) async {
      await verifyMemberUpload(tester, hasExpiry: true);
    },
  );

  testWidgets(
    'uploads a missing team document without expiration when it is not required',
    (tester) async {
      await verifyMemberUpload(tester, hasExpiry: false);
    },
  );

  testWidgets(
    'team members retain personal access without team or catalog management controls',
    (tester) async {
      AppManager.instance.updateCurrentUser(
        User(
          uuid: 'team-member',
          organizationUuid: 'org',
          roles: ['team_member'],
        ),
      );
      await http.runWithClient(() async {
        await openCenter(tester);
        expect(tab(DocumentCenterStrings.team), findsNothing);
        await openTab(tester, DocumentCenterStrings.documents);
        expect(find.text(DocumentCenterStrings.create), findsNothing);
        expect(
          find.byWidgetPredicate((widget) => widget is PopupMenuButton),
          findsNothing,
        );
        await openTab(tester, DocumentCenterStrings.mine);
        expect(find.text('My certification'), findsOneWidget);
        expect(
          backend.requests.any(
            (request) => request.url.path.endsWith(
              ApiEndPoints.documentComplianceStatus,
            ),
          ),
          isFalse,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );
}

class _DocumentCenterBackend {
  static const coordinator = {'uuid': 'coordinator', 'title': 'Coordinator'};
  static const reception = {'uuid': 'reception', 'title': 'Reception'};
  static const memberId = 'member';
  static const memberImage = 'https://images.example.test/alex.png';
  static const assignmentId = 'member-assignment';
  static const storageUrl = 'https://uploads.example.test/license.pdf';
  final requests = <http.Request>[];
  final writes = <(String, String, Map<String, Object?>)>[];
  Map<String, Object?>? customType;
  bool approved = false;
  bool missingDocument = false;
  bool requiresExpiry = true;
  bool uploaded = false;
  String? newExpiry;
  Completer<void>? deleteGate;

  int get personalLoads => requests
      .where(
        (request) =>
            request.url.path.endsWith(ApiEndPoints.myDocumentCompliances) &&
            request.url.queryParameters.containsKey('page'),
      )
      .length;

  http.Response respond(http.Request request) {
    requests.add(request);
    if (request.url.host == 'uploads.example.test') {
      return http.Response('', 200);
    }
    expect(request.headers['organization-uuid'], 'org');
    final endpoint = request.url.path.replaceFirst(ApiEndPoints.version, '');
    final query = request.url.queryParameters;
    if (request.method != 'GET') {
      return _write(request, endpoint);
    }
    return switch (endpoint) {
      ApiEndPoints.myDocumentCompliances => _json(
        _page(
          query.containsKey('page')
              ? [
                  _assignment('my-cert', 'My certification', expiry: true),
                  _assignment('my-policy', 'My safety policy', seat: reception),
                ]
              : [_assignment('original', 'Existing compliance')],
        ),
      ),
      ApiEndPoints.complianceDocumentTypes => _json(
        query['page'] == '2'
            ? _page([
                _type('type-policy', 'Safety policy', seat: reception),
                if (customType != null) customType!,
              ])
            : _page([
                _type('type-licences', 'Licences', expiry: true),
              ], next: '?page=2'),
      ),
      ApiEndPoints.subordinateJobs => _json([coordinator, reception]),
      ApiEndPoints.documentComplianceStatus => _json({
        'total_profiles': 2,
        'counts': {
          'total_compliants': 0,
          'total_non_compliants': 1,
          'total_pending': 1,
        },
        'profiles': [
          {
            'uuid': memberId,
            'first_name': 'Alex',
            'last_name': 'Team',
            'non_compliant_count': uploaded ? 0 : 1,
            'status': uploaded ? 'compliant' : 'non_compliant',
          },
          {
            'uuid': 'other',
            'first_name': 'Jamie',
            'last_name': 'Team',
            'non_compliant_count': 0,
            'status': 'pending_submission',
          },
        ],
      }),
      'profiles/$memberId/get_jobs/' => _json({
        'image': memberImage,
        'jobs': [
          {'role': 'team_member', 'is_primary': false},
          {'role': 'dept_lead', 'is_primary': true},
        ],
      }),
      'profiles/$memberId/doc_compliances/' => _json(
        _page(
          query['status'] == 'no_longer_required'
              ? [
                  _assignment(
                    'archived-assignment',
                    'Archived policy',
                    status: 'no_longer_required',
                  ),
                ]
              : [
                  _assignment(
                    assignmentId,
                    'Immunization compliance',
                    status: !requiresExpiry
                        ? null
                        : uploaded
                        ? 'compliant'
                        : missingDocument
                        ? 'non_compliant'
                        : 'pending_approval',
                    expiry: requiresExpiry,
                    latest: missingDocument && !uploaded ? null : _version,
                  ),
                ],
        ),
      ),
      '${ApiEndPoints.documentComplianceAssignments}$assignmentId/documents/' =>
        _json([_version]),
      _ => throw StateError('Unexpected Document Center GET: $endpoint'),
    };
  }

  http.Response _write(http.Request request, String endpoint) {
    final body = request.body.isEmpty
        ? <String, Object?>{}
        : (jsonDecode(request.body) as Map).cast<String, Object?>();
    writes.add((request.method, endpoint, body));
    if (endpoint == ApiEndPoints.generatePreSignedUrl) {
      return _json({'signedUrl': '$storageUrl?signature=mock'});
    }
    if (endpoint == ApiEndPoints.uploadComplianceDocument(assignmentId)) {
      uploaded = true;
      newExpiry = body['expiry_date'] as String?;
      return _json(_version);
    }
    if (endpoint == ApiEndPoints.reviewComplianceDocument(assignmentId)) {
      approved = true;
      return _json({});
    }
    if (request.method == 'DELETE') {
      customType = null;
      return http.Response('', 204);
    }
    customType = _type(
      'custom-type',
      body['name']! as String,
      expiry: body['expiry'] == true || customType?['expiry'] == true,
    );
    return _json(customType);
  }

  Map<String, Object?> get _version => {
    'uuid': 'version-1',
    'name': uploaded ? 'Professional license' : 'Uploaded evidence',
    'expiry_date': uploaded ? newExpiry : '2028-04-15',
    'status': !requiresExpiry
        ? null
        : approved || uploaded
        ? 'approved'
        : 'pending_approval',
  };

  static Map<String, Object?> _type(
    String id,
    String name, {
    bool expiry = false,
    Map<String, String> seat = coordinator,
  }) => {
    'uuid': id,
    'name': name,
    'expiry': expiry,
    'all_jobs': false,
    'jobs': [seat],
  };

  static Map<String, Object?> _assignment(
    String id,
    String name, {
    bool expiry = false,
    String? status = 'pending_submission',
    Map<String, String> seat = coordinator,
    Map<String, Object?>? latest,
  }) => {
    'uuid': id,
    'name': name,
    'has_expiry': expiry,
    'status': status,
    'latest_document': latest,
    'created_at': '2026-11-20T12:00:00Z',
    'jobs': [seat],
  };

  static Map<String, Object?> _page(
    List<Map<String, Object?>> rows, {
    String? next,
  }) => {'results': rows, 'next': next};

  static http.Response _json(Object? data) => http.Response(
    jsonEncode(data),
    200,
    headers: {'content-type': 'application/json'},
  );
}

class _DocumentFilePicker extends FilePickerPlatform {
  _DocumentFilePicker(this.file);

  final File file;
  FileType? type;
  List<String>? extensions;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    this.type = type;
    extensions = allowedExtensions;
    return _DocumentFile(file.uri);
  }
}

final class _DocumentFile extends PlatformFile {
  _DocumentFile(this.uri);

  @override
  final Uri uri;

  @override
  String get name => uri.pathSegments.last;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
