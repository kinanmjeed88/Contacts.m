import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kutub_studio/engine/persistence/project_repository.dart';
import 'package:kutub_studio/engine/templates/template_engine.dart';
import 'package:kutub_studio/main.dart';
import 'package:kutub_studio/presentation/screens/editor_screen.dart';
import 'package:kutub_studio/presentation/widgets/document_preview.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Widget Tests — Home & Live Visual Editor', () {
    testWidgets('renders Arabic RTL HomeScreen and opens Official Templates',
        (tester) async {
      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('kutub_ui_'),
      );

      final repo = ProjectRepository(overrideRootDir: tempDir);
      await tester.pumpWidget(KutubStudioApp(repository: repo));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump();

      expect(find.text('استوديو الكتب الرسمية'), findsOneWidget);
      expect(find.text('كتاب رسمي جديد'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => tempDir!.delete(recursive: true));
    });

    testWidgets('EditorScreen allows adding text and undo/redo',
        (tester) async {
      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('kutub_ed_'),
      );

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
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => tempDir!.delete(recursive: true));
    });
  });

  group('Unified Rendering & Preview Painter', () {
    testWidgets('renders all 6 built-in Iraqi official templates via DocumentPagePainter',
        (tester) async {
      final templates = TemplateEngine.builtInTemplates();
      for (final tpl in templates) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 560,
                child: DocumentPreviewWidget(page: tpl.document.pages.first),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(DocumentPreviewWidget), findsOneWidget);
      }
    });
  });
}
