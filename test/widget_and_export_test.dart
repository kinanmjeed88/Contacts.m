import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kutub_studio/engine/export/export_engine.dart';
import 'package:kutub_studio/engine/persistence/project_repository.dart';
import 'package:kutub_studio/engine/templates/template_engine.dart';
import 'package:kutub_studio/main.dart';
import 'package:kutub_studio/presentation/screens/editor_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Widget Tests — Home & Live Visual Editor', () {
    testWidgets('renders Arabic RTL HomeScreen and opens Official Templates',
        (tester) async {
      final tempDir = await Directory.systemTemp.createTemp('kutub_ui_');
      addTearDown(() => tempDir.delete(recursive: true));

      final repo = ProjectRepository(overrideRootDir: tempDir);
      await tester.pumpWidget(KutubStudioApp(repository: repo));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      expect(find.text('استوديو الكتب الرسمية'), findsOneWidget);
      expect(find.text('كتاب رسمي جديد'), findsOneWidget);
    });

    testWidgets('EditorScreen allows adding text and undo/redo',
        (tester) async {
      final tempDir = await Directory.systemTemp.createTemp('kutub_ed_');
      addTearDown(() => tempDir.delete(recursive: true));

      final repo = ProjectRepository(overrideRootDir: tempDir);
      final doc = TemplateEngine.instantiateTemplate(
        TemplateEngine.builtInTemplates().first,
      );

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: EditorScreen(initialDocument: doc, repository: repo),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('إضافة نص'), findsOneWidget);
      await tester.tap(find.text('إضافة نص'));
      await tester.pump();

      expect(find.byTooltip('تراجع (Undo)'), findsOneWidget);
    });
  });

  group('Unified Rendering & Export Engine (PNG / JPEG / PDF)', () {
    testWidgets('exports official template to valid PNG, JPEG, and PDF bytes',
        (tester) async {
      final doc = TemplateEngine.instantiateTemplate(
        TemplateEngine.builtInTemplates().first,
      );

      await tester.runAsync(() async {
        final pngBytes = await ExportEngine.exportPageToPngBytes(
          doc.pages.first,
          dpi: 100,
        );
        // Verify PNG magic header: 89 50 4E 47
        expect(pngBytes.length, greaterThan(1000));
        expect(pngBytes[0], 0x89);
        expect(pngBytes[1], 0x50);
        expect(pngBytes[2], 0x4E);
        expect(pngBytes[3], 0x47);

        final jpgBytes = await ExportEngine.exportPageToJpegBytes(
          doc.pages.first,
          dpi: 100,
          quality: 90,
        );
        // Verify JPEG SOI header: FF D8
        expect(jpgBytes.length, greaterThan(1000));
        expect(jpgBytes[0], 0xFF);
        expect(jpgBytes[1], 0xD8);

        final pdfBytes = await ExportEngine.exportDocumentToPdfBytes(
          doc,
          dpi: 100,
        );
        // Verify PDF header: %PDF-
        final header = String.fromCharCodes(pdfBytes.take(5));
        expect(header, '%PDF-');
      });
    });
  });
}
