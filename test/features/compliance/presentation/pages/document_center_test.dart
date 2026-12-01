import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sparrowkaizen/core/constants/app_colors.dart';
import 'package:sparrowkaizen/core/constants/app_strings.dart';
import 'package:sparrowkaizen/core/managers/app_manager.dart';
import 'package:sparrowkaizen/core/managers/models/company_details.dart';
import 'package:sparrowkaizen/core/network/api_endpoints.dart';
import 'package:sparrowkaizen/core/network/api_processor.dart';
import 'package:sparrowkaizen/core/preference/app_preference.dart';
import 'package:sparrowkaizen/core/widgets/app_gradient_action_button.dart';
import 'package:sparrowkaizen/core/widgets/app_listing_search_bar.dart';
import 'package:sparrowkaizen/core/widgets/app_listing_tabs.dart';
import 'package:sparrowkaizen/core/widgets/app_overlay_close_button.dart';
import 'package:sparrowkaizen/core/widgets/app_selection_sheet.dart';
import 'package:sparrowkaizen/core/widgets/fast_circular_progress.dart';
import 'package:sparrowkaizen/features/compliance/presentation/document_center_strings.dart';
import 'package:sparrowkaizen/features/compliance/presentation/pages/document/compliance_document_full_screen_image.dart';
import 'package:sparrowkaizen/features/compliance/presentation/pages/document/compliance_document_upload_sheet.dart';
import 'package:sparrowkaizen/features/compliance/presentation/pages/document/full_screen_doc.dart';
import 'package:sparrowkaizen/features/compliance/presentation/widgets/document_card.dart';
import 'package:sparrowkaizen/features/compliance/presentation/widgets/document_center_widgets.dart';
import 'package:sparrowkaizen/features/login/domain/entities/user.dart';
import 'package:sparrowkaizen/routes/app_router.dart';

void main() {
  late _DocumentCenterBackend backend;
  final client = MockClient((request) async {
    if (request.method == 'DELETE') await backend.deleteGate?.future;
    if (request.method == 'GET') await backend.refreshGate?.future;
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

  void expectNoTapHighlight(WidgetTester tester, Finder control) {
    final response = find
        .descendant(
          of: control,
          matching: find.byWidgetPredicate((widget) => widget is InkResponse),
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

  Future<void> closeDetails(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
  }

  void cachePreview(String url, {int height = 160}) {
    final provider = CachedNetworkImageProvider(url);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(Colors.white, BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(320, height);
    picture.dispose();
    final cache = PaintingBinding.instance.imageCache;
    cache.putIfAbsent(
      provider,
      () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image))),
    );
    addTearDown(() => cache.evict(provider));
  }

  void setupPendingPersonalFile() {
    const url = 'https://uploads.example.test/personal-evidence.jpg';
    backend.requiresExpiry = false;
    backend.previewUrl = url;
    backend.personalDocuments = [
      _DocumentCenterBackend._assignment(
        _DocumentCenterBackend.assignmentId,
        'Personal document',
        status: 'pending_approval',
        latest: {
          'uuid': 'version-1',
          'name': 'Personal evidence',
          'doc_url': url,
          'description': 'Personal submission details',
          'status': 'pending_approval',
        },
      ),
    ];
    cachePreview(url, height: 960);
  }

  Future<void> expectPurpleInputOutline(
    WidgetTester tester,
    Finder field,
  ) async {
    await tap(tester, field);
    final decoration = tester.widget<InputDecorator>(
      find.descendant(of: field, matching: find.byType(InputDecorator)),
    );
    expect(decoration.isFocused, isTrue);
    expect(
      decoration.decoration.focusedBorder?.borderSide.color,
      AppColors.secondaryColor,
    );
  }

  Future<void> expectPurpleSearchOutline(
    WidgetTester tester,
    Finder field,
  ) async {
    final search = find.ancestor(
      of: field,
      matching: find.byType(AppListingSearchBar),
    );
    final outline = find.descendant(
      of: search,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).border is Border,
      ),
    );
    Color borderColor() {
      final decoration =
          tester.widget<Container>(outline).decoration as BoxDecoration;
      return (decoration.border! as Border).top.color;
    }

    expect(borderColor(), AppColors.fieldBorder.withValues(alpha: 0.2));
    await tap(tester, field);
    expect(borderColor(), AppColors.secondaryColor);
  }

  final tabStrip = find.byType(AppListingTabs);
  final createDocument = find.byTooltip(DocumentCenterStrings.create);
  Finder tab(String label) =>
      find.descendant(of: tabStrip, matching: find.text(label));
  Future<void> openTab(WidgetTester tester, String label) =>
      tap(tester, tab(label));

  Iterable<String> tabLabels(WidgetTester tester) =>
      tester.widget<AppListingTabs>(tabStrip).tabs.map((item) => item.title);

  String selectedTab(WidgetTester tester) => tester
      .widget<AppListingTabs>(tabStrip)
      .tabs
      .singleWhere((item) => item.isSelected)
      .title;

  final sheet = find.byType(AppSelectionSheet);
  Finder inSheet(Finder matching) =>
      find.descendant(of: sheet, matching: matching);
  Finder documentType(String name) => find.ancestor(
    of: find.text('Document Name: $name'),
    matching: find.byType(ListTile),
  );

  testWidgets('Document Center tabs keep their rows during pull to refresh', (
    tester,
  ) async {
    Future<void> refreshAndCheck(String title) async {
      final row = find.text(title);
      final scrollView = find.ancestor(
        of: row,
        matching: find.byType(CustomScrollView),
      );
      final rowPosition = tester.getTopLeft(row);
      final loadsBeforeRefresh = backend.requests.length;
      final gate = backend.refreshGate = Completer<void>();

      try {
        await tester.dragFrom(
          tester.getTopLeft(scrollView) + const Offset(40, 64),
          const Offset(0, 280),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(FastCircularProgressIndicator), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(row, findsOneWidget);
        expect(tester.getTopLeft(row), rowPosition);
      } finally {
        backend.refreshGate = null;
        gate.complete();
      }
      await tester.pumpAndSettle();
      expect(backend.requests.length, greaterThan(loadsBeforeRefresh));
      expect(find.byType(FastCircularProgressIndicator), findsNothing);
      expect(row, findsOneWidget);
    }

    await http.runWithClient(() async {
      await openCenter(tester);
      await refreshAndCheck('Alex Team');
      await openTab(tester, DocumentCenterStrings.documents);
      await refreshAndCheck('Document Name: Licences');
      await openTab(tester, DocumentCenterStrings.mine);
      await refreshAndCheck('My certification');

      await openTab(tester, DocumentCenterStrings.team);
      await tap(tester, find.text('Alex Team'));
      await refreshAndCheck('Immunization compliance');
    }, () => client);
  });

  testWidgets('owners start on Team and can search personal documents', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await openCenter(tester, size: const Size(320, 660));
      expect(tabLabels(tester), [
        DocumentCenterStrings.team,
        DocumentCenterStrings.documents,
        DocumentCenterStrings.mine,
      ]);
      expect(selectedTab(tester), DocumentCenterStrings.team);
      expectNoTapHighlight(tester, tabStrip);
      expect(createDocument.hitTestable(), findsOneWidget);
      expect(find.text('Alex Team'), findsOneWidget);
      expect(
        backend.requests.single.url.path,
        endsWith(ApiEndPoints.documentComplianceStatus),
      );

      await tester.drag(find.byType(TabBarView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(selectedTab(tester), DocumentCenterStrings.documents);

      await openTab(tester, DocumentCenterStrings.mine);
      expect(selectedTab(tester), DocumentCenterStrings.mine);
      final labelBounds = tester.getRect(tab(DocumentCenterStrings.mine));
      final stripBounds = tester.getRect(tabStrip);
      expect(labelBounds.left, greaterThanOrEqualTo(stripBounds.left));
      expect(labelBounds.right, lessThanOrEqualTo(stripBounds.right));
      expect(find.text('My certification'), findsOneWidget);
      expect(find.text('My safety policy'), findsOneWidget);
      expect(find.textContaining('Due by'), findsOneWidget);
      await expectPurpleSearchOutline(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'certification');
      await tester.pumpAndSettle();
      expect(find.text('My safety policy'), findsNothing);
      expect(find.text('My certification'), findsOneWidget);
      await tap(tester, find.byTooltip(AppStrings.clearSearch));

      await tap(tester, find.byTooltip(DocumentCenterStrings.seatProfiles));
      expectNoTapHighlight(
        tester,
        inSheet(find.widgetWithText(FilledButton, AppStrings.done)),
      );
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

  testWidgets('the owner role starts on Team Members without the owner flag', (
    tester,
  ) async {
    final manager = AppManager.instance;
    manager.updateCurrentUser(
      manager.currentUser!.copyWith(isOwner: false, roles: const ['owner']),
    );
    await http.runWithClient(() async {
      await openCenter(tester);
      expect(tabLabels(tester), [
        DocumentCenterStrings.team,
        DocumentCenterStrings.documents,
        DocumentCenterStrings.mine,
      ]);
      expect(selectedTab(tester), DocumentCenterStrings.team);
      expect(find.text('Alex Team'), findsOneWidget);
    }, () => client);
  });

  testWidgets('My Documents displays expiry dates from the personal listing', (
    tester,
  ) async {
    backend.personalDocuments = [
      {
        'uuid': 'formatted',
        'name': 'Formatted expiry',
        'hasExpiry': true,
        'latestDocument': {'expiryDate': 'Dec 30, 2027'},
        'latest_document': {'expiry_date': '2027-02-01'},
        'expiryDate': '2027-01-01',
      },
      {
        'uuid': 'latest-upload',
        'name': 'Latest upload expiry',
        'expiry': true,
        'latest_document': {'expiry_date': '15 Apr, 2028'},
      },
      {
        'uuid': 'disabled',
        'name': 'Expiry disabled',
        'hasExpiry': false,
        'latestDocument': {'expiryDate': '2029-12-30'},
      },
      {
        'uuid': 'date-only',
        'name': 'Expiry date only',
        'latestDocument': {'expireyDate': '2030-05-20'},
      },
    ];

    await http.runWithClient(() async {
      await openCenter(tester);
      await openTab(tester, DocumentCenterStrings.mine);

      void expectDate(String name, String date) {
        final card = find.ancestor(
          of: find.text(name),
          matching: find.byType(DocumentCard),
        );
        expect(
          find.descendant(of: card, matching: find.text(date)),
          findsOneWidget,
        );
      }

      expectDate('Formatted expiry', 'Expires Dec 30, 2027');
      expectDate('Latest upload expiry', 'Expires Apr 15, 2028');
      expectDate('Expiry disabled', DocumentCenterStrings.noExpiry);
      expectDate('Expiry date only', 'Expires May 20, 2030');
    }, () => client);
  });

  testWidgets('expiry timestamps display in My Documents and version details', (
    tester,
  ) async {
    const previewUrl = 'https://uploads.example.test/timestamped-document.jpg';
    backend.personalDocuments = [
      {
        'uuid': _DocumentCenterBackend.assignmentId,
        'created_at': '1795100870000',
        'status': 'expiring_soon',
        'latest_document': {
          'uuid': 'version-1',
          'name': 'AI Tech stack.jpeg',
          'expiry_date': '1795996800000',
          'doc_url': previewUrl,
          'status': 'approved',
        },
        'name': 'PRM',
        'has_expiry': true,
      },
    ];
    backend.versionLookupFails = true;
    cachePreview(previewUrl);

    await http.runWithClient(() async {
      await openCenter(tester);
      await openTab(tester, DocumentCenterStrings.mine);
      expect(find.text('Expires Nov 30, 2026'), findsOneWidget);
      await tap(tester, find.text(DocumentCenterStrings.view));
      await tap(tester, find.byTooltip(DocumentCenterStrings.details));
      expect(find.text('Nov 30, 2026'), findsOneWidget);
      expect(find.text(DocumentCenterStrings.noDate), findsNothing);

      backend.versionLookupFails = false;
      backend.versionExpiry = 1796083200000;
      await tap(tester, find.text(AppStrings.actionRetry));
      expect(find.text('Dec 1, 2026'), findsOneWidget);
    }, () => client);
  });

  testWidgets('My Documents upload uses the Document Center expiry calendar', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await openCenter(tester);
      await openTab(tester, DocumentCenterStrings.mine);
      final card = find.ancestor(
        of: find.text('My certification'),
        matching: find.byType(DocumentCard),
      );
      await tap(
        tester,
        find.descendant(of: card, matching: find.text(AppStrings.uploadDoc)),
      );
      await tap(tester, find.byTooltip(AppStrings.selectExpiryDate));

      final dialog = find.byType(DatePickerDialog);
      final dialogContext = tester.element(dialog);
      final localizations = MaterialLocalizations.of(dialogContext);
      final colors = Theme.of(dialogContext).colorScheme;
      expect(colors.onSurface, AppColors.textPrimary);
      expect(colors.primary, AppColors.secondaryColor);
      expect(
        tester
            .widget<Dialog>(
              find.descendant(of: dialog, matching: find.byType(Dialog)),
            )
            .backgroundColor,
        AppColors.surfaceDark,
      );
      await tap(tester, find.byTooltip(localizations.inputDateModeButtonLabel));
      await expectPurpleInputOutline(
        tester,
        find.descendant(of: dialog, matching: find.byType(TextField)),
      );
    }, () => client);
  });

  testWidgets('My Documents shows submission details and owner edit actions', (
    tester,
  ) async {
    setupPendingPersonalFile();
    backend.previousVersions = [
      {'uuid': 'version-0', 'name': 'Older submission'},
    ];
    backend.versionLookupFails = true;
    await http.runWithClient(() async {
      await openCenter(tester);
      await openTab(tester, DocumentCenterStrings.mine);
      await tap(tester, find.text(DocumentCenterStrings.view));

      final details = find.text('Personal submission details');
      final preview = find.byType(DocumentFilePreview);
      final reject = find.text(DocumentCenterStrings.reject);
      final accept = find.text(DocumentCenterStrings.accept);
      expect(details, findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      final previewBounds = tester.getRect(preview);
      final screenSize = tester.view.physicalSize;
      final appBarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
      expect(
        previewBounds,
        Rect.fromLTRB(0, appBarBottom, screenSize.width, screenSize.height),
      );
      final renderedImage = find.descendant(
        of: preview,
        matching: find.byWidgetPredicate(
          (widget) => widget is RawImage && widget.image != null,
        ),
      );
      final image = tester.widget<RawImage>(renderedImage);
      expect(image.fit, BoxFit.contain);
      expect(tester.getSize(renderedImage).height, previewBounds.height - 8);

      await tap(tester, find.byTooltip(DocumentCenterStrings.details));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Personal evidence'), findsOneWidget);
      expect(details, findsOneWidget);
      backend.versionLookupFails = false;
      await tap(tester, find.text(AppStrings.actionRetry));
      expect(find.text('Uploaded evidence'), findsOneWidget);
      expect(find.text(DocumentCenterStrings.versionHistory), findsNothing);
      expect(find.text('Older submission'), findsNothing);
      expect(find.byTooltip(DocumentCenterStrings.edit), findsOneWidget);
      expect(find.byTooltip(AppStrings.actionDelete), findsOneWidget);

      await closeDetails(tester);
      expect(tester.getRect(preview), previewBounds);
      expect(details, findsNothing);
      expect(accept, findsNothing);
      expect(reject, findsNothing);
      expect(backend.writes, isEmpty);
    }, () => client);
  });

  testWidgets('team members can view their submission details and file', (
    tester,
  ) async {
    AppManager.instance.updateCurrentUser(
      User(
        uuid: 'team-member',
        organizationUuid: 'org',
        roles: ['team_member'],
      ),
    );
    setupPendingPersonalFile();
    await http.runWithClient(() async {
      await openCenter(tester);
      await openTab(tester, DocumentCenterStrings.mine);
      await tap(tester, find.text(DocumentCenterStrings.view));

      expect(find.text('Personal submission details'), findsNothing);
      await tap(tester, find.byTooltip(DocumentCenterStrings.details));
      expect(find.text('Personal evidence'), findsOneWidget);
      expect(find.text('Personal submission details'), findsOneWidget);
      expect(find.byType(DocumentFilePreview), findsOneWidget);
      expect(find.text(DocumentCenterStrings.accept), findsNothing);
      expect(find.text(DocumentCenterStrings.reject), findsNothing);
      expect(find.byTooltip(DocumentCenterStrings.edit), findsNothing);
      expect(backend.writes, isEmpty);
    }, () => client);
  });

  for (final tabLabel in [
    DocumentCenterStrings.mine,
    DocumentCenterStrings.team,
  ]) {
    testWidgets('$tabLabel View fills the screen and scrolls through a PDF', (
      tester,
    ) async {
      final fromTeam = tabLabel == DocumentCenterStrings.team;
      const url = 'https://uploads.example.test/evidence.PDF?token=test';
      backend.previewUrl = url;
      backend.approved = !fromTeam;
      backend.personalDocuments = [
        _DocumentCenterBackend._assignment(
          _DocumentCenterBackend.assignmentId,
          'Personal PDF',
          latest: {
            'uuid': 'version-1',
            'doc_url': url,
            'status': 'approved',
            'description': 'Current submission details',
          },
        ),
      ];
      backend.previousVersions = [
        {'uuid': 'version-0', 'name': 'Older submission'},
      ];

      // Supply page geometry without requiring the native PDFium library.
      final entryFunctions = PdfrxEntryFunctions.instance;
      final cacheDirectory = Pdfrx.cacheDirectoryPath;
      PdfrxEntryFunctions.instance = _PdfTestEngine();
      Pdfrx.cacheDirectoryPath ??= Directory.systemTemp.path;
      addTearDown(() {
        PdfrxEntryFunctions.instance = entryFunctions;
        Pdfrx.cacheDirectoryPath = cacheDirectory;
      });
      final file = _TestPdf();
      final document = PdfDocumentRefUri(Uri.parse(url)).resolveListenable();
      final release = document.addListener(() {});
      addTearDown(release);
      document.setDocument(file);

      await http.runWithClient(() async {
        const size = Size(320, 660);
        await openCenter(tester, size: size);
        await openTab(tester, tabLabel);
        if (fromTeam) await tap(tester, find.text('Alex Team'));
        await tap(tester, find.text(DocumentCenterStrings.view));

        final pdf = find.byType(PdfViewer);
        final appBarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
        expect(tester.getTopLeft(pdf), Offset(0, appBarBottom));
        final accept = find.widgetWithText(
          AppGradientActionButton,
          DocumentCenterStrings.accept,
        );
        final reject = find.widgetWithText(
          AppGradientActionButton,
          DocumentCenterStrings.reject,
        );
        expect(accept.hitTestable(), fromTeam ? findsOneWidget : findsNothing);
        expect(reject.hitTestable(), fromTeam ? findsOneWidget : findsNothing);
        final pdfBottom = fromTeam
            ? tester.getTopLeft(accept).dy - 8
            : size.height;
        expect(tester.getSize(pdf), Size(size.width, pdfBottom - appBarBottom));
        expect(
          find.ancestor(of: pdf, matching: find.byType(Scrollable)),
          findsNothing,
        );
        expect(find.text(DocumentCenterStrings.versionHistory), findsNothing);
        expect(find.text('Older submission'), findsNothing);

        final converter = tester.state(pdf) as PdfViewerCoordinateConverter;
        final viewContext = tester.element(pdf);
        final pageWidth = file.pages.first.width;
        final pageTop = converter.offsetToLocal(viewContext, Offset.zero)!;
        final pageRight = converter.offsetToLocal(
          viewContext,
          Offset(pageWidth, 0),
        )!;
        expect(pageRight.dx - pageTop.dx, closeTo(size.width, 0.1));
        await tester.drag(pdf, const Offset(0, -320));
        await tester.pumpAndSettle();
        expect(
          converter.offsetToLocal(viewContext, Offset.zero)!.dy,
          lessThan(pageTop.dy),
        );
        final pageHeight = file.pages.first.height;
        final secondPageTop = converter.offsetToLocal(
          viewContext,
          Offset(0, pageHeight),
        )!;
        expect(
          secondPageTop.dy,
          inInclusiveRange(0, tester.getSize(pdf).height),
        );

        final details = find.text(
          fromTeam
              ? DocumentCenterStrings.noDescription
              : 'Current submission details',
        );
        expect(details, findsNothing);
        await tap(tester, find.byTooltip(DocumentCenterStrings.details));
        expect(details, findsOneWidget);
        expect(find.text(DocumentCenterStrings.versionHistory), findsNothing);
        expect(find.text('Older submission'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.takeException(), isNull);
      }, () => client);
    });
  }

  testWidgets(
    'loads all catalog pages and creates, edits, and deletes document types',
    (tester) async {
      await http.runWithClient(() async {
        await openCenter(tester);
        await openTab(tester, DocumentCenterStrings.mine);
        await openTab(tester, DocumentCenterStrings.documents);
        final personalLoads = backend.personalLoads;
        final licences = documentType('Licences');
        final safetyPolicy = documentType('Safety policy');
        expect(licences, findsOneWidget);
        expect(safetyPolicy, findsOneWidget);
        expect(
          find.descendant(
            of: licences,
            matching: find.text('Applies To: Coordinator'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: licences,
            matching: find.text('Expiration: Required'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: safetyPolicy,
            matching: find.text('Applies To: Reception'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: safetyPolicy,
            matching: find.text('Expiration: Not Required'),
          ),
          findsOneWidget,
        );
        expect(
          backend.requests.map(
            (request) => request.url.queryParameters['page'],
          ),
          contains('2'),
        );

        expect(
          find.ancestor(of: createDocument, matching: find.byType(AppBar)),
          findsOneWidget,
        );
        expect(find.text(DocumentCenterStrings.create), findsNothing);
        await openTab(tester, DocumentCenterStrings.mine);
        await tap(tester, createDocument);
        expect(
          inSheet(find.text(DocumentCenterStrings.create)),
          findsOneWidget,
        );
        final expiryToggle = inSheet(find.byType(SwitchListTile));
        final expirySwitch = inSheet(find.byType(Switch));
        expectNoTapHighlight(tester, expiryToggle);
        expect(
          SwitchTheme.of(
            tester.element(expirySwitch),
          ).overlayColor?.resolve({WidgetState.pressed}),
          Colors.transparent,
        );
        final expiryTile = tester.widget<SwitchListTile>(expiryToggle);
        expect(expiryTile.value, isFalse);
        expect(expiryTile.inactiveThumbColor, Colors.white);
        expect(expiryTile.tileColor, AppColors.surfaceDark);
        expect(expiryTile.shape, isA<RoundedRectangleBorder>());
        final switchColors = Theme.of(tester.element(expirySwitch)).colorScheme;
        expect(
          expirySwitch,
          paints
            ..rrect(
              color: switchColors.surfaceContainerHighest.withValues(
                alpha: 0.12,
              ),
            )
            ..rrect(color: switchColors.onSurface.withValues(alpha: 0.12))
            ..rrect(color: Colors.white),
        );
        final selectedSwitchPaint = paints
          ..rrect(color: Colors.white.withAlpha(0x80))
          ..rrect(color: Colors.transparent)
          ..rrect(color: Colors.white);
        final expiryLabel = inSheet(
          find.text('Document will require expiration date'),
        );
        expect(expiryLabel, findsOneWidget);
        final documentName = inSheet(
          find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.decoration?.labelText ==
                    AppStrings.complianceDocumentName,
          ),
        );
        final seatSearch = inSheet(
          find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.decoration?.hintText == AppStrings.seatProfileSearchHint,
          ),
        );
        await expectPurpleInputOutline(tester, documentName);
        await tester.enterText(documentName, 'Training evidence');
        await expectPurpleSearchOutline(tester, seatSearch);
        await tester.enterText(seatSearch, ' COORD ');
        await tester.pumpAndSettle();
        expect(inSheet(find.text('Reception')), findsNothing);
        await tap(tester, inSheet(find.text('Coordinator')));
        await tester.enterText(seatSearch, 'no results');
        await tester.pumpAndSettle();
        expect(
          find.text(DocumentCenterStrings.noMatchingSeats),
          findsOneWidget,
        );
        await tap(tester, inSheet(find.byTooltip(AppStrings.clearSearch)));
        expect(inSheet(find.text('Coordinator')), findsOneWidget);
        expect(inSheet(find.text('Reception')), findsOneWidget);
        await tester.enterText(seatSearch, 'recep');
        await tester.pumpAndSettle();
        expect(inSheet(find.text('Coordinator')), findsNothing);
        await tap(tester, expiryLabel);
        expect(expirySwitch, selectedSwitchPaint);
        await tap(tester, inSheet(find.text(DocumentCenterStrings.save)));
        expect(backend.personalLoads, greaterThan(personalLoads));
        expect(backend.writes.single.$3, {
          'name': 'Training evidence',
          'all_jobs': false,
          'expiry': true,
          'jobs': ['coordinator'],
        });

        expect(selectedTab(tester), DocumentCenterStrings.mine);
        await openTab(tester, DocumentCenterStrings.documents);
        final edit = find.byTooltip(DocumentCenterStrings.edit);
        final delete = find.byTooltip(AppStrings.actionDelete);
        expect(edit, findsNothing);
        expect(delete, findsNothing);
        await tester.drag(
          documentType('Training evidence'),
          const Offset(-170, 0),
        );
        await tester.pumpAndSettle();
        expect(selectedTab(tester), DocumentCenterStrings.documents);
        expect(delete.hitTestable(), findsOneWidget);
        expect(backend.writes, hasLength(1));
        await tap(tester, edit);
        expect(tester.widget<SwitchListTile>(expiryToggle).onChanged, isNull);
        expect(expirySwitch, selectedSwitchPaint);
        await tester.enterText(documentName, 'Updated evidence');
        await tap(tester, inSheet(find.text(DocumentCenterStrings.save)));
        expect(backend.writes.last.$1, 'PATCH');
        expect(backend.writes.last.$3, {
          'name': 'Updated evidence',
          'all_jobs': false,
          'jobs': ['coordinator'],
        });

        await tester.drag(
          documentType('Updated evidence'),
          const Offset(-170, 0),
        );
        await tester.pumpAndSettle();
        await tap(tester, delete);
        expect(find.text(DocumentCenterStrings.deleteType), findsOneWidget);
        expectNoTapHighlight(
          tester,
          find.widgetWithText(TextButton, AppStrings.actionDelete),
        );
        expect(backend.writes, hasLength(2));
        final deletion = backend.deleteGate = Completer<void>();
        await tester.tap(find.text(AppStrings.actionDelete));
        await tester.pump(const Duration(milliseconds: 300));
        deletion.complete();
        await tester.pumpAndSettle();
        expect(backend.writes.last.$1, 'DELETE');
        expect(documentType('Updated evidence'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets(
    'shows expiry and reviews an uploaded image under the document title',
    (tester) async {
      backend.usesAssignmentExpiry = true;
      backend.previewUrl = 'https://uploads.example.test/evidence.jpg';
      backend.previousVersions = [
        {'uuid': 'version-0', 'name': 'Older submission'},
      ];
      cachePreview(backend.previewUrl!);

      await http.runWithClient(() async {
        await openCenter(tester, size: const Size(320, 660));
        const bottomInset = 24.0;
        tester.view.padding = const FakeViewPadding(bottom: bottomInset);
        addTearDown(tester.view.resetPadding);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        await openTab(tester, DocumentCenterStrings.team);
        expect(find.text('1 · 50%'), findsNWidgets(2));
        await tester.enterText(find.byType(TextField), 'Alex');
        await tester.pumpAndSettle();
        expect(find.text('Jamie Team'), findsNothing);
        await tap(tester, find.text('Alex Team'));
        expectNoTapHighlight(tester, find.byType(AppBar));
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
        double listBottom(Finder cardTitle) => tester
            .getBottomLeft(
              find.ancestor(
                of: cardTitle,
                matching: find.byType(CustomScrollView),
              ),
            )
            .dy;
        final screenBottom = tester.view.physicalSize.height;
        expect(listBottom(find.text('Immunization compliance')), screenBottom);
        expect(find.text('Expires Apr 15, 2028'), findsOneWidget);
        final expiring = find.byWidgetPredicate(
          (widget) =>
              widget is DocumentCenterStatusChip &&
              widget.status == 'expiring_soon',
        );
        final chip = tester.widget<DecoratedBox>(
          find.descendant(of: expiring, matching: find.byType(DecoratedBox)),
        );
        final chipDecoration = chip.decoration as BoxDecoration;
        const orange = Color(0xFFA85200);
        expect(chipDecoration.color, const Color(0xFFFFF4D3));
        expect(chipDecoration.border, Border.all(color: orange));
        expect(
          tester.widget<Text>(find.text('Expiring Soon')).style?.color,
          orange,
        );
        expect(find.text(DocumentCenterStrings.versionHistory), findsNothing);
        expect(find.byType(DocumentCenterTabBar), findsNothing);
        expect(find.byType(TabBarView), findsNothing);
        final memberRequest = backend.requests.singleWhere(
          (request) => request.url.path.endsWith(
            ApiEndPoints.memberDocumentCompliances(
              _DocumentCenterBackend.memberId,
            ),
          ),
        );
        expect(memberRequest.url.queryParameters['page'], '1');
        expect(
          memberRequest.url.queryParameters.containsKey('status'),
          isFalse,
        );
        await tap(tester, find.text(DocumentCenterStrings.view));
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Immunization compliance'),
          ),
          findsOneWidget,
        );
        expect(find.text(DocumentCenterStrings.versionHistory), findsNothing);
        expect(find.text('Older submission'), findsNothing);
        expect(find.text('Apr 15, 2028'), findsNothing);
        final preview = find.byType(DocumentFilePreview);
        expect(
          tester.widget<DocumentFilePreview>(preview).url,
          backend.previewUrl,
        );
        expect(
          tester
              .widgetList<RawImage>(
                find.descendant(of: preview, matching: find.byType(RawImage)),
              )
              .any((widget) => widget.image != null),
          isTrue,
        );
        await tap(tester, find.byTooltip(DocumentCenterStrings.details));
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.text('Uploaded evidence'), findsOneWidget);
        expect(find.text('Apr 15, 2028'), findsOneWidget);
        expect(find.text(DocumentCenterStrings.noDescription), findsOneWidget);
        await closeDetails(tester);

        final reject = find.widgetWithText(
          AppGradientActionButton,
          DocumentCenterStrings.reject,
        );
        final accept = find.widgetWithText(
          AppGradientActionButton,
          DocumentCenterStrings.accept,
        );
        expectNoTapHighlight(tester, accept);
        expectNoTapHighlight(
          tester,
          find.widgetWithIcon(IconButton, Icons.info_outline),
        );
        final rejectBounds = tester.getRect(reject);
        final acceptBounds = tester.getRect(accept);
        final appBarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
        expect(
          tester.getRect(preview),
          Rect.fromLTRB(
            0,
            appBarBottom,
            tester.view.physicalSize.width,
            acceptBounds.top - 8,
          ),
        );
        expect(rejectBounds.size, acceptBounds.size);
        expect(rejectBounds.top, acceptBounds.top);
        expect(
          rejectBounds.bottom,
          lessThanOrEqualTo(screenBottom - bottomInset),
        );
        expect(rejectBounds.right, lessThan(acceptBounds.left));
        final rejectButton = tester.widget<AppGradientActionButton>(reject);
        expect(rejectButton.foregroundColor, AppColors.secondaryColor);
        expect(rejectButton.gradientColors, [
          AppColors.cardBg,
          AppColors.hex1b1e27,
        ]);
        expect(
          rejectButton.borderColor,
          AppColors.fieldBorder.withValues(alpha: 0.28),
        );
        expect(
          tester.widget<AppGradientActionButton>(accept).borderColor,
          AppColors.secondaryColor,
        );
        await tap(tester, accept);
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
        expect(tester.getBottomLeft(preview).dy, screenBottom - bottomInset);
        await tap(tester, find.byTooltip(DocumentCenterStrings.details));
        expect(find.text('Approved'), findsOneWidget);
        await closeDetails(tester);

        final refresh = backend.refreshGate = Completer<void>();
        try {
          Navigator.of(tester.element(preview)).pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(
            find.text(DocumentCenterStrings.documentDetails),
            findsOneWidget,
          );
          expect(
            find.text('Immunization compliance').hitTestable(),
            findsOneWidget,
          );
          expect(find.text('Expiring Soon'), findsOneWidget);
          expect(find.byType(FastCircularProgressIndicator), findsNothing);
          backend.usesAssignmentExpiry = false;
          backend.uploaded = true;
        } finally {
          backend.refreshGate = null;
          refresh.complete();
        }
        await tester.pumpAndSettle();
        expect(find.text('Compliant'), findsOneWidget);
        expect(find.text('Expiring Soon'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets(
    'document version inputs align multiline labels, keep purple focus, and reject with a reason',
    (tester) async {
      await http.runWithClient(() async {
        await openCenter(tester);
        await tap(tester, find.text('Alex Team'));
        await tap(tester, find.text(DocumentCenterStrings.view));
        await tap(tester, find.byTooltip(DocumentCenterStrings.details));
        await tap(tester, find.byTooltip(DocumentCenterStrings.edit));

        final versionFields = inSheet(find.byType(TextField));
        expect(tester.widget<TextField>(versionFields.first).maxLength, 150);
        void expectLabelAtStart(Finder field, String label) {
          final placeholder = find.descendant(
            of: field,
            matching: find.text(label),
          );
          final input = find.descendant(
            of: field,
            matching: find.byType(EditableText),
          );
          final inputStart = tester.getTopLeft(input);
          final firstLineBottom =
              inputStart.dy +
              tester
                  .state<EditableTextState>(input)
                  .renderEditable
                  .preferredLineHeight;
          expect(tester.getTopLeft(placeholder).dx, closeTo(inputStart.dx, 1));
          expect(tester.getCenter(placeholder).dy, lessThan(firstLineBottom));
        }

        expectLabelAtStart(
          versionFields.last,
          AppStrings.complianceDocumentDescription,
        );
        await expectPurpleInputOutline(tester, versionFields.first);
        await expectPurpleInputOutline(tester, versionFields.last);
        final expiryButton = inSheet(find.byType(OutlinedButton));
        expectNoTapHighlight(tester, expiryButton);
        final dateLabel = find.descendant(
          of: expiryButton,
          matching: find.text('Apr 15, 2028'),
        );
        final calendarIcon = find.descendant(
          of: expiryButton,
          matching: find.byIcon(Icons.calendar_today_outlined),
        );
        final buttonSurface = tester.widget<Material>(
          find.descendant(of: expiryButton, matching: find.byType(Material)),
        );
        final buttonShape = buttonSurface.shape as RoundedRectangleBorder;
        expect(buttonSurface.color, Colors.transparent);
        expect(buttonShape.borderRadius, BorderRadius.circular(12));
        expect(buttonShape.side.color, AppColors.lightPurple1);
        expect(
          DefaultTextStyle.of(tester.element(dateLabel)).style.color,
          AppColors.lightPurple1,
        );
        expect(tester.widget<Icon>(calendarIcon).color, AppColors.lightPurple1);
        await tap(tester, expiryButton);

        final calendar = find.byType(DatePickerDialog);
        expect(
          DatePickerTheme.of(
            tester.element(find.text('15')),
          ).dayOverlayColor?.resolve({WidgetState.pressed}),
          Colors.transparent,
        );
        Finder inCalendar(Finder matching) =>
            find.descendant(of: calendar, matching: matching);
        expect(
          tester
              .widget<Dialog>(inCalendar(find.byType(Dialog)))
              .backgroundColor,
          AppColors.surfaceDark,
        );
        expect(
          tester.widget<Text>(inCalendar(find.text('14'))).style?.color,
          AppColors.textPrimary,
        );
        ShapeDecoration dayDecoration(String day) =>
            tester
                    .widget<Ink>(
                      find.ancestor(
                        of: inCalendar(find.text(day)),
                        matching: find.byType(Ink),
                      ),
                    )
                    .decoration
                as ShapeDecoration;
        const selectedDayShape = RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        );
        expect(dayDecoration('15').shape, selectedDayShape);
        await tap(tester, inCalendar(find.text('14')));
        expect(dayDecoration('14').shape, selectedDayShape);
        expect(dayDecoration('15').color, isNull);
        final localizations = MaterialLocalizations.of(
          tester.element(calendar),
        );
        await tap(tester, inCalendar(find.text('April 2028')));
        expect(
          tester.widget<Text>(inCalendar(find.text('2029'))).style?.color,
          AppColors.textSecondary,
        );
        await tap(
          tester,
          find.byTooltip(localizations.inputDateModeButtonLabel),
        );
        expect(
          tester
              .widget<EditableText>(inCalendar(find.byType(EditableText)))
              .style
              .color,
          AppColors.textPrimary,
        );
        await expectPurpleInputOutline(
          tester,
          inCalendar(find.byType(TextField)),
        );
        await tap(tester, find.text(localizations.cancelButtonLabel));
        Navigator.of(tester.element(sheet)).pop();
        await tester.pumpAndSettle();
        await closeDetails(tester);

        await tap(tester, find.text(DocumentCenterStrings.reject));
        expectLabelAtStart(versionFields, DocumentCenterStrings.reason);
        await expectPurpleInputOutline(tester, versionFields);
        await tester.enterText(versionFields, 'The file is incomplete.');
        await tap(tester, inSheet(find.text(DocumentCenterStrings.reject)));
        expect(backend.writes.single.$3, {
          'status': 'rejected',
          'reason': 'The file is incomplete.',
        });
        expect(find.text('The file is incomplete.'), findsNothing);
        await tap(tester, find.byTooltip(DocumentCenterStrings.details));
        expect(find.text('Rejected'), findsOneWidget);
        expect(find.text('The file is incomplete.'), findsOneWidget);
        expect(find.text(DocumentCenterStrings.accept), findsNothing);
      }, () => client);
    },
  );

  Future<void> verifyMemberUpload(
    WidgetTester tester, {
    required bool hasExpiry,
    required bool isImage,
  }) async {
    backend.missingDocument = true;
    backend.requiresExpiry = hasExpiry;
    final directory = Directory.systemTemp.createTempSync('team-document-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final fileName = isImage ? 'license.png' : 'license.pdf';
    final fileContents = isImage
        ? File('lib/assets/images/google_g.png').readAsBytesSync()
        : ascii.encode('%PDF-1.4\n%%EOF');
    final file = File('${directory.path}/$fileName')
      ..writeAsBytesSync(fileContents);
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
      expectNoTapHighlight(tester, submit);
      final expiryField = find.ancestor(
        of: find.byTooltip(AppStrings.selectExpiryDate),
        matching: find.byType(TextField),
      );
      expect(expiryField, hasExpiry ? findsOneWidget : findsNothing);
      final name = find.byKey(const ValueKey('compliance-document-name'));
      final description = find.byKey(
        const ValueKey('compliance-document-description'),
      );
      expect(name, findsNothing);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tap(
        tester,
        find.descendant(
          of: uploadSheet,
          matching: find.byType(AppOverlayCloseButton),
        ),
      );
      expect(uploadSheet, findsNothing);
      expect(backend.writes, isEmpty);
      await tap(tester, uploadAction);

      final uploadLabel = find.text(AppStrings.clickToUploadDocument);
      expect(find.text(AppStrings.uploadFileFormat), findsOneWidget);
      expect(find.text(AppStrings.uploadMaxFileSize), findsOneWidget);
      await tap(tester, uploadLabel);
      final source = find.text(
        isImage
            ? AppStrings.complianceSelectImage
            : AppStrings.complianceSelectPdf,
      );
      await tester.ensureVisible(source);
      await tester.pumpAndSettle();
      final sourceTile = find
          .ancestor(of: source, matching: find.byType(InkWell))
          .first;
      expect(sourceTile.hitTestable(), findsOneWidget);
      final selectFile = tester.widget<InkWell>(sourceTile).onTap!;
      await tester.runAsync(selectFile as Future<void> Function());
      await tester.pumpAndSettle();
      expect(uploadLabel, findsNothing);

      final preview = find.byKey(
        const ValueKey('compliance-selected-document-preview'),
      );
      expect(tester.getSize(preview).height, isImage ? 200 : 260);
      if (isImage) {
        final image = find.descendant(
          of: preview,
          matching: find.byType(Image),
        );
        expect(tester.widget<Image>(image).fit, BoxFit.contain);
        await tap(tester, image);
        final fullScreen = find.byType(ComplianceDocumentFullScreenImage);
        expect(fullScreen, findsOneWidget);
        Navigator.of(tester.element(fullScreen)).pop();
        await tester.pumpAndSettle();
      } else {
        expect(
          find.descendant(
            of: preview,
            matching: find.byIcon(Icons.picture_as_pdf_rounded),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: preview, matching: find.text(fileName)),
          findsOneWidget,
        );
      }

      final changeFile = find.widgetWithText(
        TextButton,
        AppStrings.complianceChangeFile,
      );
      await tap(tester, changeFile);
      expect(source, findsOneWidget);
      Navigator.of(tester.element(source)).pop();
      await tester.pumpAndSettle();

      expect(picker.type, isImage ? FileType.image : FileType.custom);
      expect(picker.extensions, isImage ? isNull : ['pdf']);
      final nameField = tester.widget<TextField>(name);
      expect(nameField.controller!.text, fileName);
      expect(nameField.maxLength, 150);
      expect(tester.widget<TextField>(description).maxLength, 300);
      await tester.ensureVisible(name);
      await tester.enterText(name, 'Professional license');
      if (hasExpiry) {
        await tap(tester, find.text(AppStrings.submit));
        expect(find.text(AppStrings.expiryDateRequired), findsOneWidget);
        expect(backend.writes, isEmpty);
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
          {'key': 'document_compliance', 'file_name': fileName},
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
      expect(
        binaryUpload.headers['content-type'],
        isImage ? 'image/png' : 'application/pdf',
      );
      expect(binaryUpload.bodyBytes, fileContents);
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
    'previews and uploads a team PDF with its required expiration date',
    (tester) async {
      await verifyMemberUpload(tester, hasExpiry: true, isImage: false);
    },
  );

  testWidgets('previews and uploads a team image without an expiration date', (
    tester,
  ) async {
    await verifyMemberUpload(tester, hasExpiry: false, isImage: true);
  });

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
        expect(tabLabels(tester), [
          DocumentCenterStrings.documents,
          DocumentCenterStrings.mine,
        ]);
        expect(selectedTab(tester), DocumentCenterStrings.documents);
        await expectPurpleSearchOutline(tester, find.byType(TextField));
        expect(createDocument, findsNothing);
        await tester.drag(documentType('Licences'), const Offset(-300, 0));
        await tester.pumpAndSettle();
        expect(find.byTooltip(DocumentCenterStrings.edit), findsNothing);
        expect(find.byTooltip(AppStrings.actionDelete), findsNothing);
        expect(selectedTab(tester), DocumentCenterStrings.mine);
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

class _PdfTestEngine extends Fake implements PdfrxEntryFunctions {
  @override
  Future<void> init() async {}
}

class _TestPdf extends Fake implements PdfDocument {
  @override
  final pages = List<PdfPage>.generate(3, (index) => _TestPdfPage(index + 1));

  @override
  PdfPermissions? get permissions => null;

  @override
  Stream<PdfDocumentEvent> get events => const Stream.empty();

  @override
  Future<void> loadPagesProgressively<T>({
    PdfPageLoadingCallback<T>? onPageLoadProgress,
    T? data,
    Duration loadUnitDuration = const Duration(milliseconds: 250),
  }) async {}

  @override
  Future<void> dispose() async {}
}

class _TestPdfPage extends Fake implements PdfPage {
  _TestPdfPage(this.pageNumber);

  @override
  final int pageNumber;

  @override
  double get width => 400;

  @override
  double get height => 900;

  @override
  bool get isLoaded => false;

  @override
  PdfPageRenderCancellationToken createCancellationToken() =>
      _TestRenderToken();

  @override
  Future<PdfImage?> render({
    int x = 0,
    int y = 0,
    int? width,
    int? height,
    double? fullWidth,
    double? fullHeight,
    int? backgroundColor,
    PdfPageRotation? rotationOverride,
    PdfAnnotationRenderingMode annotationRenderingMode =
        PdfAnnotationRenderingMode.annotationAndForms,
    int flags = PdfPageRenderFlags.none,
    PdfPageRenderCancellationToken? cancellationToken,
  }) async => null;
}

class _TestRenderToken implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;

  @override
  void cancel() => isCanceled = true;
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
  List<Map<String, Object?>> previousVersions = const [];
  Completer<void>? refreshGate;
  List<Map<String, Object?>>? personalDocuments;
  bool approved = false;
  String? rejectionReason;
  bool missingDocument = false;
  bool requiresExpiry = true;
  bool uploaded = false;
  bool usesAssignmentExpiry = false;
  bool versionLookupFails = false;
  Object versionExpiry = '2028-04-15';
  String? previewUrl;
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
    if (endpoint == ApiEndPoints.myDocumentCompliances) {
      expect(query['page'], '1');
    }
    return switch (endpoint) {
      ApiEndPoints.myDocumentCompliances => _json(
        _page(
          personalDocuments ??
              [
                _assignment('my-cert', 'My certification', expiry: true),
                _assignment('my-policy', 'My safety policy', seat: reception),
              ],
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
        _page([
          _assignment(
            assignmentId,
            'Immunization compliance',
            status: !requiresExpiry
                ? null
                : usesAssignmentExpiry
                ? 'expiring_soon'
                : uploaded
                ? 'compliant'
                : missingDocument
                ? 'non_compliant'
                : 'pending_approval',
            expiry: requiresExpiry,
            expiryDate: usesAssignmentExpiry ? '2028-04-15' : null,
            latest: missingDocument && !uploaded ? null : _version,
          ),
        ]),
      ),
      '${ApiEndPoints.documentComplianceAssignments}$assignmentId/documents/' =>
        versionLookupFails
            ? http.Response('{}', 503)
            : _json([_version, ...previousVersions]),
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
      approved = body['status'] == 'approved';
      rejectionReason = body['reason'] as String?;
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
    if (!usesAssignmentExpiry)
      'expiry_date': uploaded ? newExpiry : versionExpiry,
    if (previewUrl != null) 'doc_url': previewUrl,
    'status': !requiresExpiry
        ? null
        : rejectionReason != null
        ? 'rejected'
        : approved || uploaded
        ? 'approved'
        : 'pending_approval',
    if (rejectionReason != null) 'reason': rejectionReason,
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
    String? expiryDate,
    String? status = 'pending_submission',
    Map<String, String> seat = coordinator,
    Map<String, Object?>? latest,
  }) => {
    'uuid': id,
    'name': name,
    if (expiryDate == null) 'has_expiry': expiry else 'hasExpiry': expiry,
    if (expiryDate != null) 'expiryDate': expiryDate,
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
