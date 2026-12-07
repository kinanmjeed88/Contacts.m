import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kutub_studio/core/diagnostics_service.dart';
import 'package:kutub_studio/domain/document_models.dart';
import 'package:kutub_studio/domain/phrase_bank.dart';
import 'package:kutub_studio/domain/smart_fields.dart';
import 'package:kutub_studio/engine/document/document_controller.dart';
import 'package:kutub_studio/engine/persistence/project_repository.dart';
import 'package:kutub_studio/engine/rendering/document_renderer.dart';
import 'package:kutub_studio/engine/search/global_search_service.dart';
import 'package:kutub_studio/engine/templates/template_engine.dart';
import 'package:kutub_studio/presentation/screens/editor_screen.dart';
import 'package:kutub_studio/presentation/widgets/diagnostics_sheet.dart';
import 'package:kutub_studio/presentation/widgets/global_search_palette.dart';
import 'package:kutub_studio/presentation/widgets/multi_selection_toolbar.dart';
import 'package:kutub_studio/presentation/widgets/phrase_bank_sheet.dart';
import 'package:kutub_studio/presentation/widgets/smart_fields_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

OfficialDocument _docWithElements(List<DocElement> elements) {
  final now = DateTime(2026, 12, 5);
  return OfficialDocument(
    id: 'multi-doc',
    name: 'اختبار التحديد المتعدد',
    createdAt: now,
    updatedAt: now,
    pages: [DocPage(id: 'pg1', name: 'صفحة 1', elements: elements)],
  );
}

DocElement _box(
  String id,
  double x,
  double y, {
  double w = 30,
  double h = 12,
  bool locked = false,
  String? groupId,
  String text = 'نص',
}) =>
    DocElement(
      id: id,
      name: id,
      type: ElementType.text,
      x: x,
      y: y,
      width: w,
      height: h,
      locked: locked,
      groupId: groupId,
      text: text,
    );

Future<void> pumpFrames(WidgetTester tester, [int count = 4]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget _host(Widget child) => MaterialApp(
      locale: const Locale('ar'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});

  group('DocumentController multi-selection, alignment & clipboard', () {
    test('toggle, select-all and marquee respect locked/group/frame rules', () {
      final ctrl = DocumentController(
        _docWithElements([
          _box('a', 20, 40),
          _box('b', 70, 40),
          _box('locked', 110, 40, locked: true),
          const DocElement(
            id: 'hidden',
            name: 'hidden',
            type: ElementType.text,
            x: 10,
            y: 10,
            width: 20,
            height: 10,
            visible: false,
          ),
          const DocElement(
            id: 'border',
            name: 'border',
            type: ElementType.frame,
            x: 8,
            y: 8,
            width: 194,
            height: 281,
          ),
        ]),
      );

      ctrl.toggleElementSelection('a');
      ctrl.toggleElementSelection('b');
      expect(ctrl.selectedIds, {'a', 'b'});
      ctrl.toggleElementSelection('a');
      expect(ctrl.selectedIds, {'b'});

      ctrl.selectAllOnPage();
      expect(ctrl.selectedIds, {'a', 'b', 'border'});

      // Small marquee around a & b: page border must NOT be caught.
      ctrl.selectInRect(const Rect.fromLTWH(15, 35, 90, 25));
      expect(ctrl.selectedIds, {'a', 'b'});
      final bounds = ctrl.selectionBoundsMm!;
      expect(bounds.left, 20);
      expect(bounds.right, 100);
      expect(bounds.top, 40);
      expect(bounds.bottom, 52);

      // Group-aware marquee: touching one member selects its partner too.
      final grouped = DocumentController(
        _docWithElements([
          _box('g1', 20, 40, groupId: 'grp'),
          _box('g2', 140, 180, groupId: 'grp'),
        ]),
      );
      grouped.selectInRect(const Rect.fromLTWH(15, 35, 40, 20));
      expect(grouped.selectedIds, {'g1', 'g2'});
    });

    test('aligns to selection bounds and page margins with single undo', () {
      final ctrl = DocumentController(
        _docWithElements([
          _box('a', 20, 40, w: 20),
          _box('b', 70, 90, w: 30),
        ]),
      );
      ctrl.selectAllOnPage();
      ctrl.alignSelected(
        AlignmentAction.left,
        target: AlignmentTarget.selectionBounds,
      );
      expect(ctrl.activePage.elements[0].x, 20);
      expect(ctrl.activePage.elements[1].x, 20);

      ctrl.alignSelected(
        AlignmentAction.right,
        target: AlignmentTarget.pageMargins,
      );
      final page = ctrl.activePage;
      final rightEdge = page.widthMm - page.marginRightMm;
      expect(page.elements[0].x, closeTo(rightEdge - 20, 0.01));
      expect(page.elements[1].x, closeTo(rightEdge - 30, 0.01));
      ctrl.undo();
      expect(ctrl.activePage.elements[1].x, 20);
    });

    test('distributes 3 elements with equal horizontal and vertical gaps', () {
      final ctrl = DocumentController(
        _docWithElements([
          _box('a', 10, 20, w: 20, h: 10),
          _box('b', 45, 50, w: 20, h: 10),
          _box('c', 110, 100, w: 20, h: 10),
        ]),
      );
      ctrl.selectAllOnPage();
      ctrl.distributeSelected(DistributeAxis.horizontal);
      var els = ctrl.activePage.elements;
      final gap1 = els[1].x - (els[0].x + els[0].width);
      final gap2 = els[2].x - (els[1].x + els[1].width);
      expect(gap1, closeTo(gap2, 0.01));
      expect(els[0].x, 10);
      expect(els[2].x, 110);

      ctrl.distributeSelected(DistributeAxis.vertical);
      els = ctrl.activePage.elements;
      final vGap1 = els[1].y - (els[0].y + els[0].height);
      final vGap2 = els[2].y - (els[1].y + els[1].height);
      expect(vGap1, closeTo(vGap2, 0.01));
    });

    test('matches selected width/height to primary element', () {
      final ctrl = DocumentController(
        _docWithElements([
          _box('primary', 20, 40, w: 50, h: 18),
          _box('other', 80, 80, w: 25, h: 10),
        ]),
      );
      ctrl.selectElement('primary');
      ctrl.toggleElementSelection('other');
      ctrl.matchSelectedSize(width: true, height: true);
      expect(ctrl.activePage.elements[1].width, 50);
      expect(ctrl.activePage.elements[1].height, 18);
    });

    test('nudge moves all selected once per undo entry', () {
      final ctrl = DocumentController(
        _docWithElements([_box('a', 30, 40), _box('b', 80, 60)]),
      );
      ctrl.selectAllOnPage();
      ctrl.nudgeSelected(1.0, -0.5);
      ctrl.nudgeSelected(1.0, -0.5);
      expect(ctrl.activePage.elements[0].x, 32);
      expect(ctrl.activePage.elements[0].y, 39);
      ctrl.undo();
      expect(ctrl.activePage.elements[0].x, 31);
    });

    test('group-safe copy/paste remaps groupId and preserves relative offsets',
        () {
      final ctrl = DocumentController(
        _docWithElements([
          _box('g1', 40, 60, groupId: 'orig'),
          _box('g2', 90, 95, groupId: 'orig'),
        ]),
      );
      // Both were already grouped; select all & copy/paste.
      ctrl.selectAllOnPage();
      ctrl.copySelected();
      ctrl.pasteClipboard();
      final els = ctrl.activePage.elements;
      expect(els.length, 4);
      final p1 = els[2];
      final p2 = els[3];
      expect(p1.id, isNot('g1'));
      expect(p1.groupId, isNotNull);
      expect(p1.groupId, isNot('orig'));
      expect(p1.groupId, p2.groupId);
      expect(p2.x - p1.x, closeTo(50, 0.01));
      expect(p2.y - p1.y, closeTo(35, 0.01));
      expect(p1.x - els[0].x, closeTo(6, 0.01));
    });
  });

  group('New studio panels & editor integration', () {
    testWidgets('MultiSelectionToolbar aligns and groups selected elements',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final ctrl = DocumentController(
        _docWithElements([_box('a', 20, 40), _box('b', 80, 70)]),
      );
      ctrl.selectAllOnPage();

      await tester.pumpWidget(
        _host(ListenableBuilder(
          listenable: ctrl,
          builder: (_, __) => MultiSelectionToolbar(controller: ctrl),
        )),
      );
      await pumpFrames(tester, 1);

      expect(find.byKey(const ValueKey('multi-selection-toolbar')), findsOneWidget);
      expect(find.text('2 عناصر محددة'), findsOneWidget);

      final alignLeft = find.byTooltip('محاذاة لليسار');
      await tester.ensureVisible(alignLeft);
      await tester.tap(alignLeft);
      await pumpFrames(tester, 1);
      expect(ctrl.activePage.elements[0].x, 20);
      expect(ctrl.activePage.elements[1].x, 20);

      final groupBtn = find.byTooltip('تجميع (Ctrl+G)');
      await tester.ensureVisible(groupBtn);
      await tester.tap(groupBtn);
      await pumpFrames(tester, 1);
      expect(ctrl.activePage.elements[0].groupId, isNotNull);
      expect(
        ctrl.activePage.elements[0].groupId,
        ctrl.activePage.elements[1].groupId,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpFrames(tester, 2);
    });

    testWidgets('SmartFieldsSheet fills semantic fields in a modal route',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final temp = await tester.runAsync(
        () => Directory.systemTemp.createTemp('kutub_sf_'),
      );
      final repo = ProjectRepository(overrideRootDir: temp);
      final ctrl = DocumentController(
        TemplateEngine.instantiateTemplate(
          TemplateEngine.builtInTemplates()
              .firstWhere((t) => t.referenceImageAsset == null),
        ),
      );

      await tester.pumpWidget(
        _host(Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => SmartFieldsSheet.show(
                context,
                controller: ctrl,
                repository: repo,
              ),
              child: const Text('افتح التعبئة'),
            ),
          ),
        )),
      );
      await tester.tap(find.text('افتح التعبئة'));
      await pumpFrames(tester, 2); // builds the route & starts async loading
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await pumpFrames(tester, 4);

      final subjectFinder = find.byKey(const ValueKey('smart-field-subject'));
      await tester.ensureVisible(subjectFinder);
      await tester.enterText(subjectFinder, 'صرف مكافأة نهاية الخدمة');
      await pumpFrames(tester, 2);

      final applyFinder =
          find.byKey(const ValueKey('apply-smart-fields-button'));
      await tester.ensureVisible(applyFinder);
      await pumpFrames(tester, 1);
      await tester.tap(applyFinder);
      await pumpFrames(tester, 4);

      final allText = ctrl.document.pages
          .expand((p) => p.elements)
          .map((e) => e.text)
          .join('\n');
      expect(allText, contains('صرف مكافأة نهاية الخدمة'));

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpFrames(tester, 3);
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        await temp!.delete(recursive: true);
      });
    });

    testWidgets('PhraseBankSheet searches diacritic-free and inserts custom',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final temp = await tester.runAsync(
        () => Directory.systemTemp.createTemp('kutub_pb_'),
      );
      final repo = ProjectRepository(overrideRootDir: temp);
      await tester.runAsync(
        () => repo.saveCustomPhrases([
          const PhraseItem(
            id: 'custom-1',
            category: PhraseCategory.custom,
            title: 'مخاطبة عاجلة',
            text: 'يُرجى تَنْفِيذُ الطلب بصورة عاجلة جداً.',
            isCustom: true,
            targetField: SmartFieldId.body,
          ),
        ]),
      );
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());

      await tester.pumpWidget(
        _host(Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => PhraseBankSheet.show(
                context,
                controller: ctrl,
                repository: repo,
              ),
              child: const Text('افتح العبارات'),
            ),
          ),
        )),
      );
      await tester.tap(find.text('افتح العبارات'));
      await pumpFrames(tester, 2); // builds modal route so initState starts IO
      final insertKey = const ValueKey('insert-phrase-custom-1');
      var customLoaded = false;
      for (var attempt = 0; attempt < 10 && !customLoaded; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await pumpFrames(tester, 2);
        customLoaded = find.byKey(insertKey).evaluate().isNotEmpty;
      }
      expect(
        customLoaded,
        isTrue,
        reason: 'Custom phrases did not load. Diagnostics: '
            '${DiagnosticsService.instance.entries.map((e) => '${e.source}: ${e.message}').join(' | ')}',
      );

      await tester.enterText(
        find.byKey(const ValueKey('phrase-search-field')),
        'بصوره عاجله',
      );
      await pumpFrames(tester, 2);

      final insertBtn = find.byKey(insertKey);
      await tester.ensureVisible(insertBtn);
      await pumpFrames(tester, 1);
      await tester.tap(insertBtn);
      await pumpFrames(tester, 3);

      final texts = ctrl.document.pages
          .expand((p) => p.elements)
          .map((e) => e.text)
          .join('\n');
      expect(texts, contains('يُرجى تَنْفِيذُ الطلب بصورة عاجلة جداً.'));

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpFrames(tester, 3);
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        await temp!.delete(recursive: true);
      });
    });

    testWidgets('GlobalSearchPalette navigates results with keyboard',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final doc = TemplateEngine.createBlankDocument(name: 'مخاطبة رسمية 88');
      final searchCtrl = GlobalSearchController();
      searchCtrl.updateIndex(projects: [doc]);
      GlobalSearchHit? selected;

      await tester.pumpWidget(
        _host(GlobalSearchPalette(
          controller: searchCtrl,
          onSelected: (hit) => selected = hit,
        )),
      );
      await pumpFrames(tester, 1);

      await tester.enterText(
        find.byKey(const ValueKey('global-search-input')),
        'مخاطبة',
      );
      await pumpFrames(tester, 3);
      expect(find.byKey(const ValueKey('global-search-results')), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await pumpFrames(tester, 2);
      expect(selected?.projectId, doc.id);

      searchCtrl.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpFrames(tester, 3);
    });

    testWidgets('DiagnosticsSheet lists captured errors and filters levels',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      DiagnosticsService.instance.debugReset();
      addTearDown(DiagnosticsService.instance.debugReset);
      DiagnosticsService.instance.warning('test.source', 'تحذير تجريبي للوحة');
      DiagnosticsService.instance.captureError(
        'test.export',
        StateError('فشل تجريبي في التصدير'),
        StackTrace.current,
      );

      await tester.pumpWidget(_host(const DiagnosticsSheet()));
      await pumpFrames(tester, 2);

      final errorText = find.textContaining(
        'فشل تجريبي في التصدير',
        findRichText: true,
      );
      final warningText = find.textContaining(
        'تحذير تجريبي للوحة',
        findRichText: true,
      );
      expect(errorText, findsOneWidget);
      expect(warningText, findsOneWidget);

      await tester.tap(find.text('التحذيرات (1)'));
      await pumpFrames(tester, 2);
      expect(warningText, findsOneWidget);
      expect(errorText, findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpFrames(tester, 2);
    });

    testWidgets(
        'EditorScreen: Ctrl+A, Escape, F11 focus mode, and mouse marquee',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final temp = await tester.runAsync(
        () => Directory.systemTemp.createTemp('kutub_editor_'),
      );
      final repo = ProjectRepository(overrideRootDir: temp);
      final doc = _docWithElements([
        _box('box-a', 50, 90, w: 40, h: 20, text: 'أول'),
        _box('box-b', 120, 130, w: 40, h: 20, text: 'ثانٍ'),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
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
      await pumpFrames(tester, 3);

      // Ctrl+A selects both movable elements and shows MultiSelectionToolbar.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await pumpFrames(tester, 2);
      expect(find.byType(MultiSelectionToolbar), findsOneWidget);
      expect(find.text('2 عناصر محددة'), findsOneWidget);

      // Escape clears selection; F11 enters distraction-free focus mode.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await pumpFrames(tester, 2);
      expect(find.byType(MultiSelectionToolbar), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.f11);
      await pumpFrames(tester, 3);
      expect(find.byType(AppBar), findsNothing);
      expect(find.byKey(const ValueKey('focus-mode-bar')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('exit-focus-mode-button')));
      await pumpFrames(tester, 3);
      expect(find.byType(AppBar), findsOneWidget);

      // Compute live paper scale from the rendered DocumentPagePainter box
      // (the canvas auto-fits on first layout, so zoom is not necessarily 1x).
      final painterFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is DocumentPagePainter,
      );
      expect(painterFinder, findsOneWidget);
      final paperBox = tester.renderObject<RenderBox>(painterFinder);
      final paperSize = paperBox.size;
      final pxPerMm = paperSize.width / doc.pages.first.widthMm;
      // Map paper-mm points through the live InteractiveViewer transform.
      final startGlobal = paperBox.localToGlobal(
        Offset(35 * pxPerMm, 75 * pxPerMm),
      );
      final endGlobal = paperBox.localToGlobal(
        Offset(175 * pxPerMm, 165 * pxPerMm),
      );

      final gesture = await tester.startGesture(
        startGlobal,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await gesture.moveBy(const Offset(6, 6));
      await gesture.moveTo(endGlobal);
      await pumpFrames(tester, 1);
      expect(
        find.byKey(const ValueKey('marquee-selection-box')),
        findsOneWidget,
      );
      await gesture.up();
      await pumpFrames(tester, 3);
      expect(find.byType(MultiSelectionToolbar), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpFrames(tester, 4);
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        await temp!.delete(recursive: true);
      });
    });
  });
}
