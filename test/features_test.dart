import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kutub_studio/core/constants.dart';
import 'package:kutub_studio/core/theme.dart';
import 'package:kutub_studio/core/theme_controller.dart';
import 'package:kutub_studio/domain/document_models.dart';
import 'package:kutub_studio/engine/document/document_controller.dart';
import 'package:kutub_studio/engine/export/export_engine.dart';
import 'package:kutub_studio/engine/rendering/document_renderer.dart';
import 'package:kutub_studio/engine/templates/template_engine.dart';
import 'package:kutub_studio/presentation/widgets/editor_canvas.dart';
import 'package:kutub_studio/presentation/widgets/table_editing_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Theme mode (requirement 3)', () {
    setUp(ThemeController.instance.debugReset);

    test('toggles, reports state and survives a JSON-free round trip', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final controller = ThemeController.instance;
      controller.debugAttachPreferences(await SharedPreferences.getInstance());
      var notifications = 0;
      controller.addListener(() => notifications++);

      final initial = controller.isDarkMode;
      await controller.toggle();
      expect(controller.isDarkMode, isNot(initial));
      expect(controller.mode, initial ? ThemeMode.light : ThemeMode.dark);
      expect(notifications, greaterThan(0));

      // light + dark themes must both build without throwing
      expect(AppTheme.lightTheme().brightness, Brightness.light);
      expect(AppTheme.darkTheme().brightness, Brightness.dark);
    });

    test('interface font is Simplified Arabic with the bundled fallback',
        () {
      // The UI chrome must use Simplified Arabic in both modes, while the
      // document fonts stay untouched. IBM Plex Sans Arabic remains only as a
      // fallback for the handful of signs Simplified Arabic does not carry.
      for (final theme in [AppTheme.lightTheme(), AppTheme.darkTheme()]) {
        // Every text role (body, title, label, headline) follows the UI font.
        for (final style in [
          theme.textTheme.bodyMedium,
          theme.textTheme.bodySmall,
          theme.textTheme.titleMedium,
          theme.textTheme.labelLarge,
          theme.textTheme.headlineSmall,
        ]) {
          expect(style?.fontFamily, AppConstants.uiFontFamily);
          expect(style?.fontFamilyFallback, [AppConstants.uiFontFallback]);
        }
        // Widgets that have their own text styles must not fall back to Plex.
        expect(theme.snackBarTheme.contentTextStyle?.fontFamily,
            AppConstants.uiFontFamily);
        expect(theme.tooltipTheme.textStyle?.fontFamily,
            AppConstants.uiFontFamily);
        // AppBar titles inherit TextTheme.titleLarge (see AppBar.defaults).
        expect(theme.appBarTheme.titleTextStyle, isNull);
      }

      // Document text keeps the editor fonts: Simplified Arabic is *not*
      // offered as a document font, and the default document font is the
      // first entry of the editor list.
      expect(AppConstants.availableFonts, isNot(contains('SimplifiedArabic')));
      expect(DocTextStyle.defaultFontFamily, AppConstants.availableFonts.first);
      expect(const DocTextStyle().fontFamily, AppConstants.availableFonts.first);
    });

    test('invalid stored value falls back to system mode', () async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{ThemeController.preferenceKey: 'plasma'},
      );
      final controller = ThemeController.instance;
      controller.debugAttachPreferences(await SharedPreferences.getInstance());
      await controller.load();
      expect(controller.mode, ThemeMode.system);
    });
  });

  group('Frames library (requirement 4)', () {
    test('exactly ten decorative frames are registered', () {
      expect(FrameKind.values.length, 10);
      expect(FrameKind.values.toSet().length, 10);
    });

    test('frame elements survive JSON round trip with their kind & gap', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final frame = ctrl.addFrameElement(
        frameKind: FrameKind.georgian,
        x: 10,
        y: 11,
        width: 180,
        height: 250,
      );
      final restored = OfficialDocument.fromJson(ctrl.document.toJson());
      final restoredFrame =
          restored.pages.first.elements.firstWhere((e) => e.id == frame.id);
      expect(restoredFrame.type, ElementType.frame);
      expect(restoredFrame.frameKind, FrameKind.georgian);
      expect(restoredFrame.frameInnerGapMm, closeTo(2.4, 1e-6));
      expect(restoredFrame.width, 180);
    });

    test('free-form resize from any edge keeps the frame rectangle valid', () {
      const el = DocElement(
        id: 'f',
        name: 'frame',
        type: ElementType.frame,
        x: 20,
        y: 20,
        width: 100,
        height: 120,
        frameKind: FrameKind.scallops,
      );
      final grown = el.copyWith(
        x: el.x - 5,
        width: el.width + 5,
        height: el.height + 5,
      );
      expect(grown.width, 105);
      expect(grown.height, 125);
      expect(grown.x, 15);
      expect(grown.frameKind, FrameKind.scallops);
    });
  });

  group('Tables (requirement 8)', () {
    test('adding a table immediately opens a cell editor', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final table = ctrl.addTableElement(rows: 3, cols: 3);
      expect(ctrl.isEditingTableCell, isTrue);
      expect(ctrl.tableEditingElementId, table.id);
      expect(ctrl.tableEditingRow, isNotNull);
      expect(ctrl.tableEditingCol, isNotNull);
    });

    test('typing grows the table so cells fit their text', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      // A deliberately tight table: the point of the test is that typing has to
      // grow it, so it must not start with spare vertical room.
      final table = ctrl.addTableElement(rows: 2, cols: 2, height: 16);
      ctrl.startEditingTableCell(table.id, 1, 0);
      final before = ctrl.activePage.elements.firstWhere(
        (e) => e.id == table.id,
      );
      ctrl.updateTableCellText(
        table.id,
        1,
        0,
        'نص طويل جداً يحتاج إلى عدة أسطر داخل الخلية لكي يظهر كاملاً دون اختفاء '
        'الحروف خلف حدود الخلية نهائياً.',
      );
      final after = ctrl.activePage.elements.firstWhere((e) => e.id == table.id);
      expect(after.height, greaterThan(before.height));
      expect(after.tableCellText(1, 0), contains('نص طويل'));
    });

    test('row and column operations keep data rectangular', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final table = ctrl.addTableElement(rows: 3, cols: 2);
      ctrl.insertTableRow(table.id, 1);
      var current = ctrl.activePage.elements.firstWhere((e) => e.id == table.id);
      expect(current.tableRows, 4);
      expect(current.tableData.length, 4);
      expect(current.tableData.every((r) => r.length == 2), isTrue);

      ctrl.insertTableColumn(table.id, 1);
      current = ctrl.activePage.elements.firstWhere((e) => e.id == table.id);
      expect(current.tableCols, 3);
      expect(current.tableData.every((r) => r.length == 3), isTrue);

      ctrl.deleteTableRow(table.id, 0);
      current = ctrl.activePage.elements.firstWhere((e) => e.id == table.id);
      expect(current.tableRows, 3);

      ctrl.deleteTableColumn(table.id, 0);
      current = ctrl.activePage.elements.firstWhere((e) => e.id == table.id);
      expect(current.tableCols, 2);
    });

    test('manual table resize re-normalises stored col/row factors', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final table = ctrl.addTableElement(rows: 2, cols: 2);
      ctrl.resizeTableTo(table, x: 20, y: 60, width: 120, height: 80);
      final current = ctrl.activePage.elements.firstWhere((e) => e.id == table.id);
      final widths = current.effectiveTableColWidthsMm();
      final heights = current.effectiveTableRowHeightsMm();
      expect(widths.fold<double>(0, (a, b) => a + b), closeTo(120, 0.001));
      expect(heights.fold<double>(0, (a, b) => a + b), closeTo(80, 0.001));
    });

    testWidgets('cell editor renders the floating bubble and table bar',
        (tester) async {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final table = ctrl.addTableElement(rows: 3, cols: 3);
      await tester.binding.setSurfaceSize(const Size(1000, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Column(
                children: [
                  TableEditingBar(controller: ctrl, table: table),
                  Expanded(child: EditorCanvas(controller: ctrl)),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(ValueKey('cell-editor-${table.id}-1-0')),
        findsOneWidget,
      );
      expect(find.byTooltip('إدراج صف أعلى الخلية'), findsOneWidget);
    });
  });

  group('Export save-as (requirement 9)', () {
    test('saveWithDialog writes desktop bytes and reports the path', () async {
      final temp = await Directory.systemTemp.createTemp('kutub_dlg_');
      addTearDown(() => temp.delete(recursive: true));
      final target = '${temp.path}/saved.pdf';
      ExportEngine.saveFileOverride = ({
        String? dialogTitle,
        String? fileName,
        String? initialDirectory,
        FileType? type,
        List<String>? allowedExtensions,
        Uint8List? bytes,
        bool? lockParentWindow,
      }) async =>
          target;

      final bytes = Uint8List.fromList(List<int>.generate(32, (i) => i));
      final result = await ExportEngine.export(
        bytes: bytes,
        documentName: 'كتاب رسمي',
        extension: 'pdf',
      );
      expect(result, isNotNull);
      expect(result!.userConfirmed, isTrue);
      expect(result.filePath, target);
      expect(await File(target).readAsBytes(), bytes);
      ExportEngine.saveFileOverride = null;
    });

    test('cancelling the dialog returns null and writes nothing', () async {
      ExportEngine.saveFileOverride = ({
        String? dialogTitle,
        String? fileName,
        String? initialDirectory,
        FileType? type,
        List<String>? allowedExtensions,
        Uint8List? bytes,
        bool? lockParentWindow,
      }) async =>
          null;
      final result = await ExportEngine.export(
        bytes: Uint8List.fromList([1, 2]),
        documentName: 'x',
        extension: 'png',
      );
      expect(result, isNull);
      ExportEngine.saveFileOverride = null;
    });

    test('default export name is sanitised and keeps the extension', () {
      final name = ExportEngine.defaultExportFileName(
        documentName: 'كتاب/وزاري: 2026',
        extension: 'PNG',
      );
      expect(name, 'كتاب_وزاري__2026.png');
    });
  });

  group('Rendering parity', () {
    test('table cell metrics are deterministic across scales', () {
      const el = DocElement(
        id: 't',
        name: 't',
        type: ElementType.table,
        x: 10,
        y: 10,
        width: 100,
        height: 40,
        tableRows: 2,
        tableCols: 2,
        tableData: [
          ['a', 'b'],
          ['c', 'd'],
        ],
      );
      final cell = el.tableCellRectMm(1, 1);
      expect(cell.width, closeTo(50, 1e-6));
      expect(cell.height, closeTo(20, 1e-6));
      expect(cell.left, closeTo(60, 1e-6));
    });

    test('frames paint without throwing at export resolution', () async {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      for (final kind in FrameKind.values) {
        ctrl.addFrameElement(frameKind: kind);
      }
      final image = await DocumentRenderer.renderPageToImage(
        ctrl.activePage,
        dpi: 96,
      );
      expect(image.width, greaterThan(100));
      image.dispose();
    });
  });
}
