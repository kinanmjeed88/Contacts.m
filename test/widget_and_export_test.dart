import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kutub_studio/core/constants.dart';
import 'package:kutub_studio/domain/document_models.dart';
import 'package:kutub_studio/engine/persistence/project_repository.dart';
import 'package:kutub_studio/engine/templates/template_engine.dart';
import 'package:kutub_studio/main.dart';
import 'package:kutub_studio/presentation/screens/editor_screen.dart';
import 'package:kutub_studio/presentation/widgets/document_preview.dart';
import 'package:kutub_studio/presentation/widgets/element_properties_toolbar.dart';
import 'package:kutub_studio/presentation/widgets/text_formatting_toolbar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Widget Tests — Home & Live Visual Editor', () {
    testWidgets(
        'renders Arabic RTL HomeScreen without reference-image gallery',
        (tester) async {
      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('kutub_ui_'),
      );

      final repo = ProjectRepository(overrideRootDir: tempDir);
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KutubStudioApp(repository: repo));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump();

      expect(find.text('استوديو الكتب الرسمية'), findsOneWidget);
      // Requirement 1/2: the header no longer hosts a launcher icon nor a
      // "new book" button — only the floating action button does.
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byTooltip('كتاب رسمي جديد'), findsOneWidget);
      expect(find.byType(AppBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(Image),
        ),
        findsNothing,
      );
      // Reference image gallery must be completely removed
      expect(find.textContaining('الصور المرجعية'), findsNothing);
      expect(find.textContaining('تصميم من صورة مرجعية'), findsNothing);
      expect(
        find.text(
          'النماذج الرسمية (${TemplateEngine.builtInTemplates().length})',
        ),
        findsOneWidget,
      );

      await tester.runAsync(() => tempDir!.delete(recursive: true));
    });

    testWidgets(
        'Contextual TextFormattingToolbar appears ONLY when a text element is selected',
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
            child: EditorScreen(
              initialDocument: doc,
              repository: repo,
              enableAutoSave: false,
            ),
          ),
        ),
      );
      await tester.pump();

      // Initially no text is selected => toolbar must be hidden
      expect(find.byType(TextFormattingToolbar), findsNothing);

      // Adding a text element selects it => toolbar must appear
      expect(find.text('إضافة نص'), findsOneWidget);
      await tester.tap(find.text('إضافة نص'));
      await tester.pump();

      expect(find.byType(TextFormattingToolbar), findsOneWidget);
      expect(find.byTooltip('تراجع (Undo)'), findsOneWidget);

      // Requirement 5: selecting a non-text element shows its own properties
      // strip in the header instead of the text toolbar.
      await tester.tap(find.text('خط فاصل'));
      await tester.pump();
      expect(find.byType(TextFormattingToolbar), findsNothing);
      expect(find.byType(ElementPropertiesToolbar), findsOneWidget);

      await tester.runAsync(() => tempDir!.delete(recursive: true));
    });

    testWidgets(
        'Mobile BottomSheet InspectorPanel is reactive and switches tabs immediately',
        (tester) async {
      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('kutub_mob_'),
      );

      final repo = ProjectRepository(overrideRootDir: tempDir);
      final doc = TemplateEngine.instantiateTemplate(
        TemplateEngine.builtInTemplates().first,
      );

      // Narrow mobile viewport
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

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

      // Open mobile inspector BottomSheet
      await tester.tap(find.byTooltip('الخصائص والطبقات'));
      await tester.pumpAndSettle();

      expect(find.text('الخصائص'), findsOneWidget);
      expect(find.text('الطبقات'), findsOneWidget);

      // Switch to Layers tab inside BottomSheet and verify immediate update
      await tester.tap(find.text('الطبقات'));
      await tester.pumpAndSettle();

      // Layers panel lists elements from the template
      expect(find.byIcon(Icons.visibility_outlined), findsWidgets);

      await tester.runAsync(() => tempDir!.delete(recursive: true));
    });
  });

  group('Unified Rendering, Official Templates & 6 Arabic Fonts', () {
    test('registers all 6 official Arabic fonts', () {
      expect(AppConstants.availableFonts.length, 6);
      for (final font in AppConstants.availableFonts) {
        expect(AppConstants.fontLabels.containsKey(font), isTrue);
      }
    });

    testWidgets(
        'renders all 19 reference models and every ministry model via DocumentPagePainter',
        (tester) async {
      final templates = TemplateEngine.builtInTemplates();
      final ids = templates.map((t) => t.id).toSet();
      expect(ids.length, templates.length);

      final referenceTemplates = templates
          .where((t) => t.referenceImageAsset != null)
          .toList();
      expect(
        referenceTemplates.length,
        TemplateEngine.legacyReferenceTemplateCount,
      );
      final seenMinistries = <String>{};
      final sample = <OfficialTemplate>[
        ...referenceTemplates,
        for (final t in templates)
          if (t.ministryId != null && seenMinistries.add(t.ministryId!)) t,
      ];

      for (final tpl in sample) {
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
