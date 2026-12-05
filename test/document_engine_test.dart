import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:kutub_studio/core/constants.dart';
import 'package:kutub_studio/domain/document_models.dart';
import 'package:kutub_studio/engine/document/document_controller.dart';
import 'package:kutub_studio/engine/export/export_engine.dart';
import 'package:kutub_studio/engine/persistence/project_repository.dart';
import 'package:kutub_studio/engine/templates/template_engine.dart';

void main() {
  group('Core Coordinates & A4 Standards', () {
    test('mm to px conversion at 300 DPI matches A4 physical dimensions', () {
      final wPx = AppConstants.mmToPxAtDpi(AppConstants.a4WidthMm, 300);
      final hPx = AppConstants.mmToPxAtDpi(AppConstants.a4HeightMm, 300);
      expect(wPx.round(), closeTo(2480, 2));
      expect(hPx.round(), closeTo(3508, 2));
      expect(AppConstants.pxToMmAtDpi(wPx, 300), closeTo(210.0, 0.01));
    });
  });

  group('Template Engine & Official Iraqi Models', () {
    test('provides all ministry/directorate models plus 19 reference models',
        () {
      final templates = TemplateEngine.builtInTemplates();
      // 29 entities × (4 HQ letters + 5 directorates × 2 letters) + 19 reference
      expect(templates.length, 29 * 14 + 19);
      final referenceCount =
          templates.where((t) => t.referenceImageAsset != null).length;
      expect(
        referenceCount,
        TemplateEngine.legacyReferenceTemplateCount,
      );
      for (final tpl in templates) {
        expect(tpl.document.pages, isNotEmpty);
        expect(tpl.document.pages.first.elements, isNotEmpty);
        expect(tpl.ministryId, isNotNull);
      }
    });

    test('instantiating a template clones unique IDs', () {
      final tpl = TemplateEngine.builtInTemplates().first;
      final doc1 = TemplateEngine.instantiateTemplate(tpl);
      final doc2 = TemplateEngine.instantiateTemplate(tpl);
      expect(doc1.id, isNot(equals(doc2.id)));
      expect(doc1.pages.first.id, isNot(equals(doc2.pages.first.id)));
    });

    test('reference overlay mode attaches reference image with editable layers',
        () {
      final doc = TemplateEngine.createFromReferenceImage(
        imagePath: 'IMG_20261204_141835_912.jpg',
        isBundled: true,
      );
      expect(doc.pages.first.showReferenceOverlay, isTrue);
      expect(doc.pages.first.referenceImagePath, 'IMG_20261204_141835_912.jpg');
      expect(doc.pages.first.elements.length, greaterThanOrEqualTo(4));
    });
  });

  group('Document Controller (Undo/Redo, Layers, Clipboard, Pages)', () {
    test('undo and redo preserve exact document state', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final initialCount = ctrl.activePage.elements.length;

      ctrl.addTextElement(text: 'إلى / وزارة التربية');
      expect(ctrl.activePage.elements.length, initialCount + 1);
      expect(ctrl.canUndo, isTrue);

      ctrl.undo();
      expect(ctrl.activePage.elements.length, initialCount);
      expect(ctrl.canRedo, isTrue);

      ctrl.redo();
      expect(ctrl.activePage.elements.length, initialCount + 1);
    });

    test('clipboard copy, paste, duplicate, lock, and delete', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final el = ctrl.addTextElement(text: 'م / إعمام');
      ctrl.copySelected();
      ctrl.pasteClipboard();
      expect(ctrl.activePage.elements.length, 3);

      ctrl.toggleElementLock(el.id);
      ctrl.selectElement(el.id);
      ctrl.deleteSelected(); // locked element must not be deleted
      expect(
        ctrl.activePage.elements.any((e) => e.id == el.id),
        isTrue,
      );
    });

    test('multi-page add, duplicate, orientation, and delete', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      expect(ctrl.document.pages.length, 1);

      ctrl.addPage();
      expect(ctrl.document.pages.length, 2);
      expect(ctrl.activePageIndex, 1);

      ctrl.toggleActivePageOrientation();
      expect(ctrl.activePage.isLandscape, isTrue);

      ctrl.duplicateActivePage();
      expect(ctrl.document.pages.length, 3);

      ctrl.deleteActivePage();
      expect(ctrl.document.pages.length, 2);
    });
  });

  group('Arabic Text & Unicode Integrity', () {
    test('preserves Arabic diacritics, mixed RTL/LTR, numerals, and JSON', () {
      const sample =
          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ — العدد: ٢٠٢٦/١٢/٠٤ (Ref: MOED-2026) — نسبة ٧٥٪.';
      final doc = TemplateEngine.createBlankDocument();
      final ctrl = DocumentController(doc);
      final el = ctrl.addTextElement(text: sample);

      final json = ctrl.document.toJson();
      final restored = OfficialDocument.fromJson(json);
      final restoredEl =
          restored.pages.first.elements.firstWhere((e) => e.id == el.id);
      expect(restoredEl.text, equals(sample));
      expect(restoredEl.textStyle.isRtl, isTrue);
    });
  });

  group('Atomic Persistence & Backup Recovery', () {
    test('saves, loads, and recovers from corrupted primary JSON via .bak',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('kutub_test_');
      addTearDown(() => tempDir.delete(recursive: true));

      final repo = ProjectRepository(overrideRootDir: tempDir);
      final doc = TemplateEngine.instantiateTemplate(
        TemplateEngine.builtInTemplates().first,
        customName: 'كتاب رسمي للاختبار',
      );

      await repo.saveProject(doc);
      // Save second time to create .bak
      await repo.saveProject(doc.copyWith(name: 'كتاب رسمي محدّث'));

      final loaded = await repo.loadProject(doc.id);
      expect(loaded, isNotNull);
      expect(loaded!.name, 'كتاب رسمي محدّث');

      // Simulate corruption of primary file
      final primaryFile =
          File('${tempDir.path}/projects/${doc.id}.kutub.json');
      await primaryFile.writeAsString('{CORRUPTED JSON');

      final recovered = await repo.loadProject(doc.id);
      expect(recovered, isNotNull);
      expect(recovered!.name, 'كتاب رسمي للاختبار');
    });
  });

  group('Performance Stress Test', () {
    test('handles 150 elements and 10 pages smoothly', () {
      final sw = Stopwatch()..start();
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      for (int p = 0; p < 9; p++) {
        ctrl.addPage();
      }
      for (int i = 0; i < 150; i++) {
        ctrl.addTextElement(
          text: 'عنصر نصي رقم $i',
          x: (i % 10) * 18.0,
          y: (i ~/ 10) * 15.0,
        );
      }
      final json = ctrl.document.toJson();
      final restored = OfficialDocument.fromJson(json);
      sw.stop();

      expect(restored.pages.length, 10);
      expect(restored.pages.last.elements.length, 150);
      expect(sw.elapsedMilliseconds, lessThan(4000));
    });
  });

  group('Exclusive Downloads Subfolder Export', () {
    test('saves PDF and image files exclusively inside Downloads/KutubOfficialStudio',
        () async {
      final mockDownloads = await Directory.systemTemp.createTemp('mock_dl_');
      try {
        final pdfFile = await ExportEngine.saveToDownloadsSubfolder(
          bytes: Uint8List.fromList([1, 2, 3, 4]),
          documentName: 'كتاب رسمي: إعمام/2026',
          extension: 'pdf',
          overrideDownloadsDir: mockDownloads,
        );
        final pngFile = await ExportEngine.saveToDownloadsSubfolder(
          bytes: Uint8List.fromList([5, 6, 7, 8]),
          documentName: 'كتاب رسمي',
          extension: 'png',
          overrideDownloadsDir: mockDownloads,
        );

        expect(await pdfFile.exists(), isTrue);
        expect(await pngFile.exists(), isTrue);
        expect(
          pdfFile.parent.path.endsWith(ExportEngine.downloadsSubfolderName),
          isTrue,
        );
        expect(
          pngFile.parent.path.endsWith(ExportEngine.downloadsSubfolderName),
          isTrue,
        );
        expect(pdfFile.path.endsWith('.pdf'), isTrue);
        expect(pngFile.path.endsWith('.png'), isTrue);
      } finally {
        await mockDownloads.delete(recursive: true);
      }
    });
  });
}
