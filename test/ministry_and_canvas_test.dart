import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kutub_studio/core/theme_controller.dart';
import 'package:kutub_studio/domain/document_models.dart';
import 'package:kutub_studio/engine/document/document_controller.dart';
import 'package:kutub_studio/engine/persistence/project_repository.dart';
import 'package:kutub_studio/engine/rendering/document_renderer.dart';
import 'package:kutub_studio/engine/templates/ministry_catalog.dart';
import 'package:kutub_studio/engine/templates/template_engine.dart';
import 'package:kutub_studio/main.dart';
import 'package:kutub_studio/presentation/screens/editor_screen.dart';
import 'package:kutub_studio/presentation/widgets/editor_canvas.dart';
import 'package:kutub_studio/presentation/widgets/flip_coin_theme_switch.dart';

/// Yields to real-async disk/asset decoding, then advances a bounded number of
/// fake frames. Unbounded `pumpAndSettle()` can starve real-time `rootBundle` /
/// `instantiateImageCodec` completions when dozens of template previews mount.
Future<void> settleWithRealIo(WidgetTester tester) async {
  // Interleave real IO yields with fake-zone microtask flushes: chained
  // repository awaits (`exists` -> `list` -> `read`) register their next real
  // IO step inside the fake zone when the previous continuation is pumped.
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Iraqi ministries, directorates & official logos', () {
    test('catalog covers all 25 ministries plus 4 federal bodies', () {
      expect(IraqiMinistryCatalog.ministries.length, 25);
      expect(IraqiMinistryCatalog.entities.length, 29);
      for (final e in IraqiMinistryCatalog.entities) {
        expect(e.directorates.length, 5, reason: e.id);
        expect(
          File(e.logoAsset).existsSync(),
          isTrue,
          reason: 'Missing logo file ${e.logoAsset}',
        );
      }
    });

    test('every ministry and directorate has a full set of editable letters',
        () {
      final templates = TemplateEngine.builtInTemplates();
      for (final m in IraqiMinistryCatalog.entities) {
        final ministryTemplates = templates
            .where(
              (t) =>
                  t.ministryId == m.id && t.referenceImageAsset == null,
            )
            .toList();
        expect(ministryTemplates.length, 14, reason: m.id);

        final kinds = ministryTemplates.map((t) => t.letterKind).toSet();
        expect(kinds, contains(OfficialLetterKind.outgoing));
        expect(kinds, contains(OfficialLetterKind.administrativeOrder));
        expect(kinds, contains(OfficialLetterKind.circular));
        expect(kinds, contains(OfficialLetterKind.directorateOutgoing));
        expect(kinds, contains(OfficialLetterKind.directorateOrder));

        for (final d in m.directorates) {
          final dirTemplates = ministryTemplates
              .where((t) => t.directorateName == d.nameAr)
              .toList();
          expect(dirTemplates.length, 2, reason: '${m.id}/${d.id}');
        }

        for (final tpl in ministryTemplates) {
          final elements = tpl.document.pages.first.elements;
          final bundledImages = elements
              .where(
                (e) => e.type == ElementType.image && e.isBundledAsset,
              )
              .toList();
          // Header logos + watermark must be real bundled PNG images.
          expect(bundledImages.length, greaterThanOrEqualTo(2));
          for (final img in bundledImages) {
            expect(img.imagePath, startsWith('assets/logos/'));
            expect(File(img.imagePath!).existsSync(), isTrue);
          }
          // Header placeholders must never remain generic circular seals.
          final headerSeals = elements.where(
            (e) =>
                e.type == ElementType.shape &&
                e.shapeKind == ShapeKind.emblemSeal &&
                !e.name.contains('ختم') &&
                e.fieldKey != 'ministry_logo',
          );
          expect(headerSeals, isEmpty);
        }
      }
    });

    test('all 19 legacy reference models carry bundled official logos', () {
      final legacy = TemplateEngine.builtInTemplates()
          .where((t) => t.referenceImageAsset != null)
          .toList();
      expect(legacy.length, TemplateEngine.legacyReferenceTemplateCount);
      var withBundledLogos = 0;
      for (final tpl in legacy) {
        final elements = tpl.document.pages.first.elements;
        final bundledLogos = elements.where(
          (e) => e.type == ElementType.image && e.isBundledAsset,
        );
        if (bundledLogos.isNotEmpty) withBundledLogos++;
        final placeholderSeals = elements.where(
          (e) =>
              e.type == ElementType.shape &&
              e.shapeKind == ShapeKind.emblemSeal &&
              !e.name.contains('ختم'),
        );
        expect(placeholderSeals, isEmpty, reason: tpl.id);
      }
      // Pure table forms (student status / council agenda) had no emblem in
      // their reference layout; all emblem-bearing models now use real logos.
      expect(withBundledLogos, greaterThanOrEqualTo(16));
    });

    testWidgets('ministry template exports via unified renderer with logos',
        (tester) async {
      final education = TemplateEngine.templatesForMinistry('education').first;
      await tester.runAsync(() async {
        await DocumentRenderer.preloadPageImages(
          education.document.pages.first,
        );
        final image = await DocumentRenderer.renderPageToImage(
          education.document.pages.first,
          dpi: 96,
        );
        expect(image.width, greaterThan(700));
        image.dispose();
      });
      expect(
        DocumentRenderer.getCachedImage('asset:assets/logos/education.png'),
        isNotNull,
      );
    });
  });

  group('DocumentController tools, frames & directorate switching', () {
    test('select & pan tools commit edits and manage selection', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final table = ctrl.addTableElement();
      expect(ctrl.isEditingTableCell, isTrue);

      ctrl.activatePanTool();
      expect(ctrl.canvasTool, CanvasTool.pan);
      expect(ctrl.isEditingTableCell, isFalse);
      expect(ctrl.selectedIds, isEmpty);

      ctrl.selectElement(table.id);
      expect(ctrl.canvasTool, CanvasTool.select);
      expect(ctrl.selectedIds, contains(table.id));

      ctrl.startEditingText(ctrl.addTextElement().id);
      expect(ctrl.editingElementId, isNotNull);
      ctrl.activateSelectTool();
      expect(ctrl.editingElementId, isNull);
      expect(ctrl.canvasTool, CanvasTool.select);
    });

    test('new decorative frame inserts behind content, never covering it', () {
      final tpl = TemplateEngine.templatesForMinistry('interior').first;
      final ctrl = DocumentController(TemplateEngine.instantiateTemplate(tpl));
      final minBefore = ctrl.activePage.elements
          .map((e) => e.zIndex)
          .reduce((a, b) => a < b ? a : b);
      final frame = ctrl.addFrameElement(frameKind: FrameKind.ornateCorners);
      expect(frame.zIndex, lessThan(minBefore));
      expect(ctrl.selectedIds, contains(frame.id));
    });

    test('applyDirectorateHeader updates AR/EN/footer & metadata in one undo',
        () {
      final tpl = TemplateEngine.templatesForMinistry('health').first;
      final ctrl = DocumentController(TemplateEngine.instantiateTemplate(tpl));
      expect(ctrl.canUndo, isFalse);

      ctrl.applyDirectorateHeader(
        directorateId: 'pharmacy',
        directorateAr: 'جمهورية العراق\nوزارة الصحة\nدائرة الأمور الصيدلانية',
        directorateLabelAr: 'دائرة الأمور الصيدلانية',
        headerEn: 'Republic of Iraq\nMinistry of Health\nPharmacy Department',
        footerText: 'بغداد - دائرة الأمور الصيدلانية',
      );
      expect(ctrl.canUndo, isTrue);
      expect(ctrl.document.metadata['directorateId'], 'pharmacy');
      expect(
        ctrl.document.metadata['directorateName'],
        'دائرة الأمور الصيدلانية',
      );
      final els = ctrl.activePage.elements;
      expect(
        els.firstWhere((e) => e.fieldKey == 'issuer_ar').text,
        contains('دائرة الأمور الصيدلانية'),
      );
      expect(
        els.firstWhere((e) => e.fieldKey == 'ministry_en').text,
        contains('Pharmacy Department'),
      );
      expect(
        els.firstWhere((e) => e.fieldKey == 'footer').text,
        contains('دائرة الأمور الصيدلانية'),
      );

      ctrl.undo();
      expect(ctrl.canUndo, isFalse);
      expect(ctrl.document.metadata.containsKey('directorateId'), isFalse);
    });
  });

  group('Live canvas locks page while manipulating elements', () {
    testWidgets('dragging resize handles & moving elements never pans page',
        (tester) async {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final el = ctrl.addTextElement(
        text: 'عنصر للاختبار',
        x: 60,
        y: 100,
        width: 80,
        height: 20,
      );

      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: EditorCanvas(controller: ctrl),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const ValueKey('page-locked-hint')), findsOneWidget);
      final paperFinder = find.byKey(const ValueKey('page-paper'));
      final pageOriginBefore = tester.getTopLeft(paperFinder);

      // 1. Resize from bottom-right handle.
      final handle = find.byKey(
        ValueKey('resize-handle-${el.id}-bottomRight'),
      );
      expect(handle, findsOneWidget);
      await tester.drag(handle, const Offset(60, 40));
      await tester.pump();

      final resized = ctrl.activePage.elements
          .firstWhere((e) => e.id == el.id);
      expect(resized.width, greaterThan(el.width));
      expect(resized.height, greaterThan(el.height));
      final pageOriginAfterResize = tester.getTopLeft(paperFinder);
      expect(
        (pageOriginAfterResize - pageOriginBefore).distance,
        lessThan(0.5),
        reason: 'The page must stay completely fixed during handle resize',
      );

      // 2. Drag from the element body's centre on screen.
      final overlay =
          find.byKey(ValueKey('element-overlay-${el.id}'));
      await tester.dragFrom(tester.getCenter(overlay), const Offset(-30, 25));
      await tester.pump();

      final moved = ctrl.activePage.elements.firstWhere((e) => e.id == el.id);
      expect(moved.x, lessThan(resized.x - 1.0));
      expect(moved.y, greaterThan(resized.y + 1.0));
      final pageOriginAfterMove = tester.getTopLeft(paperFinder);
      expect(
        (pageOriginAfterMove - pageOriginBefore).distance,
        lessThan(0.5),
        reason: 'The page must stay completely fixed while moving an element',
      );

      // 3. Even a short 15 px drag (< 36 px touch pan slop) moves the element
      // and still never pans the page.
      final beforeShort = ctrl.activePage.elements.firstWhere(
        (e) => e.id == el.id,
      );
      await tester.dragFrom(
        tester.getCenter(overlay),
        const Offset(12, -8),
      );
      await tester.pump();
      final afterShort = ctrl.activePage.elements.firstWhere(
        (e) => e.id == el.id,
      );
      expect(afterShort.x, greaterThan(beforeShort.x + 0.5));
      expect(afterShort.y, lessThan(beforeShort.y - 0.5));
      expect(
        (tester.getTopLeft(paperFinder) - pageOriginBefore).distance,
        lessThan(0.5),
      );
      // A sub-18 px drag keeps DoubleTapGestureRecognizer's 300 ms window
      // alive; let it expire before the test harness checks for timers.
      await tester.pump(const Duration(milliseconds: 350));
    });

    testWidgets(
        'dragging one element never drags other elements it passes over',
        (tester) async {
      // Regression: the transparent element hit box let the empty-paper
      // marquee listener underneath receive the same pointer-down, so dragging
      // an element also rubber-band-selected every element the finger crossed
      // and dragged them along. Only the pressed element may move.
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final dragged = ctrl.addTextElement(
        text: 'عنصر يُسحب',
        x: 40,
        y: 60,
        width: 70,
        height: 18,
      );
      final neighbour = ctrl.addTextElement(
        text: 'عنصر مجاور',
        x: 40,
        y: 130,
        width: 70,
        height: 18,
      );
      final neighbourStart = Offset(neighbour.x, neighbour.y);

      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: EditorCanvas(controller: ctrl)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // The canvas auto-fits the A4 sheet, so drive the gesture in page-mm
      // space through the live transform instead of guessing screen pixels.
      final painterFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is DocumentPagePainter,
      );
      final paperBox = tester.renderObject<RenderBox>(painterFinder);
      Offset atMm(double xMm, double yMm) => paperBox.localToGlobal(
            Offset(xMm * paperBox.size.width / ctrl.activePage.widthMm,
                yMm * paperBox.size.height / ctrl.activePage.heightMm),
          );

      ctrl.selectElement(dragged.id);
      await tester.pump();

      // Press the dragged element's centre and sweep straight down across the
      // neighbour (which sits 52 mm lower).
      final gesture = await tester.startGesture(
        atMm(75, 69),
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await tester.pump();
      await gesture.moveTo(atMm(75, 150));
      await tester.pump();
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 350));

      final moved = ctrl.activePage.elements.firstWhere(
        (e) => e.id == dragged.id,
      );
      final neighbourAfter = ctrl.activePage.elements.firstWhere(
        (e) => e.id == neighbour.id,
      );
      expect(
        moved.y,
        greaterThan(dragged.y + 30),
        reason: 'The element under the finger must follow the drag',
      );
      expect(
        Offset(neighbourAfter.x, neighbourAfter.y),
        neighbourStart,
        reason: 'Elements crossed by the dragged one must stay exactly put',
      );
      expect(
        ctrl.selectedIds,
        {dragged.id},
        reason: 'A drag must not marquee-select the elements it passes',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'live drag never re-flows text or relocates elements to other pages',
        (tester) async {
      // Regression: every pointer delta used to run TextFlowEngine.reconcile,
      // which classifies elements below the flowed body as its "tail" and moves
      // them onto the last continuation page. Crossing other elements while
      // dragging therefore shuffled them between pages mid-gesture.
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final bodyText =
          List.filled(60, 'سطر من متن الكتاب الرسمي الطويل. ').join();
      final body = ctrl.addTextElement(
        text: bodyText,
        x: 20,
        y: 60,
        width: 170,
        height: 40,
      );
      ctrl.setElementFlowable(body.id, true);
      final neighbour = ctrl.addTextElement(
        text: 'توقيع وختم',
        x: 20,
        y: 200,
        width: 70,
        height: 14,
      );

      // Let the initial pagination settle, then record where the neighbour
      // lives so the drag can be checked against it.
      ctrl.reflowText();
      final pagesBefore = ctrl.document.pages.length;
      final neighbourBefore = ctrl.document.pages
          .expand((p) => p.elements)
          .firstWhere((e) => e.id == neighbour.id);
      final totalElementsBefore =
          ctrl.document.pages.expand((p) => p.elements).length;

      // Dragging the body upwards changes the body bottom edge on every frame;
      // without the fix the element below it is repeatedly re-classified as the
      // flow tail and relocated between pages mid-gesture.
      final pagesSeen = <int>{};
      for (var i = 1; i <= 10; i++) {
        ctrl.dragElementsBy([body.id], 0, -1.5);
        pagesSeen.add(ctrl.document.pages.length);
      }

      expect(
        pagesSeen,
        {pagesBefore},
        reason: 'A live drag must not create or remove pages',
      );
      expect(
        ctrl.document.pages.expand((p) => p.elements).length,
        totalElementsBefore,
        reason: 'A live drag must not drop or duplicate elements',
      );
      expect(
        ctrl.document.pages
            .expand((p) => p.elements)
            .any((e) => e.id == neighbour.id),
        isTrue,
        reason: 'The neighbour element must stay on the document',
      );
      final neighbourMidDrag = ctrl.document.pages
          .expand((p) => p.elements)
          .firstWhere((e) => e.id == neighbour.id);
      expect(
        (neighbourMidDrag.x, neighbourMidDrag.y),
        (neighbourBefore.x, neighbourBefore.y),
        reason: 'While dragging, the neighbour must not be relocated',
      );

      // The gesture finishes with a single reconciliation pass, which is the
      // only place allowed to re-paginate.
      ctrl.reflowText();
      expect(ctrl.document.pages.length, pagesBefore);
      expect(tester.takeException(), isNull);
    });

    test('live drag moves only the elements captured at drag start', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final first = ctrl.addTextElement(text: 'الأول', x: 20, y: 40);
      final second = ctrl.addTextElement(text: 'الثاني', x: 20, y: 80);
      final third = ctrl.addTextElement(text: 'الثالث', x: 20, y: 120);
      final secondStart = Offset(second.x, second.y);
      final thirdStart = Offset(third.x, third.y);

      ctrl.selectElement(first.id);
      ctrl.recordSnapshotForDragStart();
      // Mid-gesture selection changes (stray marquee, group sync…) must not
      // recruit more elements into the drag.
      ctrl.selectElement(second.id);
      ctrl.dragElementsBy([first.id], 10, 5);

      final moved = ctrl.activePage.elements.firstWhere(
        (e) => e.id == first.id,
      );
      final secondAfter = ctrl.activePage.elements.firstWhere(
        (e) => e.id == second.id,
      );
      final thirdAfter = ctrl.activePage.elements.firstWhere(
        (e) => e.id == third.id,
      );
      expect(moved.x, 30);
      expect(moved.y, 45);
      expect(Offset(secondAfter.x, secondAfter.y), secondStart);
      expect(Offset(thirdAfter.x, thirdAfter.y), thirdStart);
    });

    testWidgets('first rail button activates Select tool and hand pans',
        (tester) async {
      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('kutub_rail_'),
      );
      final repo = ProjectRepository(overrideRootDir: tempDir);
      final doc = TemplateEngine.createBlankDocument();

      tester.view.physicalSize = const Size(1100, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: EditorScreen(
              initialDocument: doc,
              repository: repo,
              enableAutoSave: false,
            ),
          ),
        ),
      );
      await tester.pump();

      final selectBtn = find.byKey(const ValueKey('rail-تحديد وتحريك (V)'));
      final panBtn = find.byKey(const ValueKey('rail-تحريك الصفحة (H)'));
      expect(find.byTooltip('تحديد وتحريك (V)'), findsOneWidget);
      expect(find.byTooltip('تحريك الصفحة (H)'), findsOneWidget);
      expect(selectBtn, findsOneWidget);
      expect(panBtn, findsOneWidget);

      // Select button is visibly active in Select mode.
      expect(tester.widget<IconButton>(selectBtn).isSelected, isTrue);

      // Add text -> element selected -> page locked hint visible.
      await tester.tap(find.text('إضافة نص'));
      await tester.pump();
      expect(find.byKey(const ValueKey('page-locked-hint')), findsOneWidget);

      // Switch to hand tool -> selection cleared, page unlocked.
      await tester.tap(panBtn);
      await tester.pump();
      expect(find.byKey(const ValueKey('page-locked-hint')), findsNothing);
      expect(tester.widget<IconButton>(panBtn).isSelected, isTrue);
      expect(tester.widget<IconButton>(selectBtn).isSelected, isFalse);

      // Hand tool genuinely pans the page when dragging anywhere on canvas.
      final canvasCenter =
          tester.getCenter(find.byKey(const ValueKey('editor-canvas')));
      final paperFinder = find.byKey(const ValueKey('page-paper'));
      final beforePan = tester.getTopLeft(paperFinder);
      await tester.dragFrom(canvasCenter, const Offset(70, 45));
      // Settle InteractiveViewer fling inertia + double-tap-to-fit window.
      await tester.pumpAndSettle();
      expect(
        (tester.getTopLeft(paperFinder) - beforePan).distance,
        greaterThan(30),
        reason: 'Hand tool must pan the page',
      );

      // Switch back via the first button -> Select mode active again.
      await tester.tap(selectBtn);
      await tester.pump();
      expect(tester.widget<IconButton>(selectBtn).isSelected, isTrue);
      expect(tester.widget<IconButton>(panBtn).isSelected, isFalse);
      await tester.pump(const Duration(milliseconds: 350));

      await tester.runAsync(() => tempDir!.delete(recursive: true));
    });
  });

  group('HomeScreen ministry-classified template browser', () {
    testWidgets('filters templates by ministry and directorate', (tester) async {
      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('kutub_home_filter_'),
      );
      final repo = ProjectRepository(overrideRootDir: tempDir);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KutubStudioApp(repository: repo));
      await settleWithRealIo(tester);

      await tester.tap(
        find.text('النماذج الرسمية (${TemplateEngine.builtInTemplates().length})'),
      );
      await settleWithRealIo(tester);

      // Built-in templates never wait on disk-backed project loading.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        find.byKey(const ValueKey('ministry-filter-button')),
        findsOneWidget,
      );
      expect(find.text('وزارة الداخلية'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('ministry-filter-button')));
      await settleWithRealIo(tester);
      expect(find.text('اختر الوزارة أو الجهة الرسمية'), findsOneWidget);

      // Search inside the ministry directory so the target row is top-most.
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'وزارة الصحة',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.widgetWithText(ListTile, 'وزارة الصحة'));
      await settleWithRealIo(tester);

      // Directorate filter chips appear for the selected ministry.
      final hqChip = find.widgetWithText(ChoiceChip, 'مركز الوزارة فقط');
      expect(hqChip, findsOneWidget);
      await tester.tap(hqChip);
      await settleWithRealIo(tester);
      final expectedHqCount = TemplateEngine.builtInTemplates()
          .where((t) => t.ministryId == 'health' && t.directorateName == null)
          .length;
      expect(expectedHqCount, greaterThanOrEqualTo(4));
      expect(
        find.textContaining('$expectedHqCount نموذجاً معروضاً'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.runAsync(() => tempDir!.delete(recursive: true));
    });
  });

  group('Flip-coin theme switch crescent moon', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      ThemeController.instance.debugReset();
    });

    testWidgets('lands on non-mirrored crescent moon face in dark mode',
        (tester) async {
      final controller = ThemeController.instance;
      await controller.setMode(ThemeMode.light);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                appBar: AppBar(
                  actions: [
                    FlipCoinThemeSwitch(controller: controller, size: 40),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('coin-sun')), findsOneWidget);
      expect(find.byKey(const ValueKey('coin-moon')), findsNothing);

      // The day/night switch stays compact: the coin is never 44px any more.
      final coin = tester.getSize(find.byKey(const ValueKey('coin-sun')));
      expect(coin.width, lessThanOrEqualTo(40));

      await tester.tap(find.byKey(const ValueKey('flip-coin-theme-switch')));
      await tester.pump();

      expect(controller.isDarkMode, isTrue);
      expect(find.byKey(const ValueKey('coin-moon')), findsOneWidget);
      expect(find.byKey(const ValueKey('coin-sun')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('default coin diameter fits the compact app-bar plate',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              appBar: AppBar(
                actions: [
                  FlipCoinThemeSwitch(controller: ThemeController.instance),
                ],
              ),
            ),
          ),
        ),
      );

      final plate = tester.getSize(
        find.byKey(const ValueKey('flip-coin-theme-switch')),
      );
      // 30px coin + 2 * 2px plate = 34px — well under the 44px AppBar slot,
      // i.e. the switch now takes about half its previous footprint.
      expect(plate.width, lessThanOrEqualTo(36));
      expect(plate.height, lessThanOrEqualTo(36));
      expect(tester.takeException(), isNull);
    });
  });
}
