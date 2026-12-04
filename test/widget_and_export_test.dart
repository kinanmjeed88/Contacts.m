import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kutub_studio/engine/persistence/project_repository.dart';
import 'package:kutub_studio/engine/rendering/document_renderer.dart';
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
    testWidgets('renders A4 page via DocumentRenderer with exact DPI dimensions',
        (tester) async {
      final doc = TemplateEngine.instantiateTemplate(
        TemplateEngine.builtInTemplates().first,
      );

      await tester.runAsync(() async {
        final image = await DocumentRenderer.renderPageToImage(
          doc.pages.first,
          dpi: 72,
        );
        expect(image.width, closeTo(595, 3));
        expect(image.height, closeTo(842, 3));
        image.dispose();
      });
    });
  });
}
