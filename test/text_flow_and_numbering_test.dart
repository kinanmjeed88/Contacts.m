import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kutub_studio/domain/document_models.dart';
import 'package:kutub_studio/engine/document/document_controller.dart';
import 'package:kutub_studio/engine/document/text_flow_engine.dart';
import 'package:kutub_studio/engine/export/export_engine.dart';

OfficialDocument _buildLetter(String bodyText, {bool autoTextFlow = true}) {
  final now = DateTime(2026, 12, 5);
  return OfficialDocument(
    id: 'flow-doc',
    name: 'كتاب متعدد الصفحات',
    createdAt: now,
    updatedAt: now,
    autoTextFlow: autoTextFlow,
    showPageNumbers: true,
    pageNumberFormat: PageNumberFormat.pageOfTotalArabic,
    pages: [
      const DocPage(
        id: 'p1',
        name: 'صفحة 1',
        marginTopMm: 15,
        marginBottomMm: 15,
        elements: [
          DocElement(
            id: 'hdr',
            name: 'الترويسة',
            type: ElementType.text,
            x: 40,
            y: 12,
            width: 130,
            height: 22,
            locked: true,
            zIndex: 5,
            fieldKey: 'ministry',
            text: 'جمهورية العراق\nوزارة التربية',
            textStyle: DocTextStyle(fontSizeMm: 4.5, bold: true),
          ),
          DocElement(
            id: 'body1',
            name: 'المتن',
            type: ElementType.text,
            x: 20,
            y: 65,
            width: 170,
            height: 38,
            zIndex: 10,
            fieldKey: 'body',
            text: '',
            textStyle: DocTextStyle(fontSizeMm: 4.2, lineHeight: 1.35),
          ),
          DocElement(
            id: 'closing1',
            name: 'الخاتمة',
            type: ElementType.text,
            x: 20,
            y: 232,
            width: 170,
            height: 10,
            zIndex: 11,
            fieldKey: 'closing',
            text: 'وتفضلوا بقبول فائق الاحترام والتقدير.',
          ),
          DocElement(
            id: 'sig1',
            name: 'التوقيع',
            type: ElementType.text,
            x: 120,
            y: 245,
            width: 70,
            height: 20,
            zIndex: 12,
            fieldKey: 'signature',
            text: 'مدير عام التربية\nعلي حسن',
          ),
        ],
      ),
    ],
  ).letBody(bodyText);
}

extension on OfficialDocument {
  OfficialDocument letBody(String text) {
    final p = pages.first;
    return copyWith(
      pages: [
        p.copyWith(
          elements: p.elements
              .map((e) => e.id == 'body1' ? e.copyWith(text: text) : e)
              .toList(),
        ),
        ...pages.skip(1),
      ],
    );
  }
}

String _collapseWs(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const paragraph =
      'نود إعلامكم بأن الملاك التدريسي في المدارس الابتدائية والثانوية '
      'قد أكمل جميع متطلبات التدقيق الإداري والمالي للعام الدراسي الحالي '
      'ويرجى تزويدنا بالكشوفات التفصيلية خلال مدة أقصاها خمسة عشر يوماً. ';
  final longText = List<String>.filled(22, paragraph).join('\n');
  const shortText = 'نود إعلامكم باستكمال جميع الإجراءات المطلوبة.';

  group('TextFlowEngine multi-page growth & shrink', () {
    test('long body flows into continuation pages with chrome and tail', () {
      final doc = _buildLetter(longText);
      final flowed = TextFlowEngine.reconcile(doc);

      expect(flowed.pages.length, greaterThanOrEqualTo(3));
      final page1 = flowed.pages.first;
      final sourceBody = page1.elements.firstWhere((e) => e.id == 'body1');

      // Source always retains FULL text; only its visible slice is clipped.
      expect(sourceBody.text, longText);
      expect(TextFlowEngine.hasFlowRange(sourceBody), isTrue);
      expect(sourceBody.visibleText.length, lessThan(longText.length));

      // Every visible chunk concatenated reproduces the complete letter body.
      final visibleParts = <String>[
        sourceBody.visibleText,
        for (final p in flowed.pages.skip(1))
          ...p.elements
              .where(TextFlowEngine.isFlowBodyChunk)
              .map((e) => e.visibleText),
      ];
      expect(
        _collapseWs(visibleParts.join(' ')),
        _collapseWs(longText),
      );

      // Continuation pages mirror locked letterhead, exclude tail until last.
      for (final cont in flowed.pages.skip(1)) {
        expect(cont.flowSourcePageId, 'p1');
        expect(
          cont.elements.any(
            (e) => e.metadata[TextFlowEngine.roleKey] == 'chrome' &&
                e.text.contains('وزارة التربية'),
          ),
          isTrue,
        );
      }
      final middlePage = flowed.pages[1];
      expect(
        middlePage.elements.any((e) => e.fieldKey == 'closing'),
        isFalse,
      );
      final lastPage = flowed.pages.last;
      final lastChunk =
          lastPage.elements.firstWhere(TextFlowEngine.isFlowBodyChunk);
      final tailClosing =
          lastPage.elements.firstWhere((e) => e.fieldKey == 'closing');
      expect(
        tailClosing.y,
        greaterThanOrEqualTo(lastChunk.y + lastChunk.height - 1.0),
      );
      // Page 1 no longer paints the tail while the body overflows.
      expect(page1.elements.any((e) => e.id == 'closing1'), isFalse);

      // Idempotent: reconciling again returns the identical instance.
      expect(identical(TextFlowEngine.reconcile(flowed), flowed), isTrue);
    });

    test('shrinking body collapses continuation pages and restores tail', () {
      final flowed = TextFlowEngine.reconcile(_buildLetter(longText));
      expect(flowed.pages.length, greaterThan(1));

      final shrunk = TextFlowEngine.reconcile(flowed.letBody(shortText));
      expect(shrunk.pages.length, 1);
      final page = shrunk.pages.single;
      expect(page.flowSourcePageId, isNull);
      final body = page.elements.firstWhere((e) => e.id == 'body1');
      expect(body.text, shortText);
      expect(TextFlowEngine.hasFlowRange(body), isFalse);
      expect(body.visibleText, shortText);
      expect(page.elements.any((e) => e.id == 'closing1'), isTrue);
      expect(page.elements.any((e) => e.id == 'sig1'), isTrue);
      expect(page.elements.any(TextFlowEngine.isManagedFlowElement), isFalse);
    });

    test('preserves user-added elements on collapsed continuation pages', () {
      final flowed = TextFlowEngine.reconcile(_buildLetter(longText));
      final cont = flowed.pages[1];
      const note = DocElement(
        id: 'user-note',
        name: 'ملاحظة المستخدم',
        type: ElementType.text,
        x: 30,
        y: 250,
        width: 80,
        height: 10,
        text: 'ختم الوارد',
      );
      final withNote = flowed.copyWith(
        pages: [
          flowed.pages[0],
          cont.copyWith(elements: [...cont.elements, note]),
          ...flowed.pages.skip(2),
        ],
      );
      final shrunk = TextFlowEngine.reconcile(withNote.letBody(shortText));
      expect(shrunk.pages.length, 2);
      expect(shrunk.pages[0].elements.any((e) => e.id == 'body1'), isTrue);
      expect(shrunk.pages[1].flowSourcePageId, isNull);
      expect(
        shrunk.pages[1].elements.map((e) => e.id),
        ['user-note'],
      );
    });

    test('disabling autoTextFlow detaches managed flow pages', () {
      final flowed = TextFlowEngine.reconcile(_buildLetter(longText));
      final disabled =
          TextFlowEngine.reconcile(flowed.copyWith(autoTextFlow: false));
      expect(disabled.pages.length, 1);
      final body =
          disabled.pages.single.elements.firstWhere((e) => e.id == 'body1');
      expect(body.text, longText);
      expect(TextFlowEngine.hasFlowRange(body), isFalse);
    });
  });

  group('DocumentController flow editing & single-step undo', () {
    test('editing page-1 slice splices into full source with ONE undo step', () {
      final ctrl = DocumentController(_buildLetter(longText));
      expect(ctrl.document.pages.length, greaterThan(1));
      final undoDepthBefore = ctrl.document;

      ctrl.startEditingText('body1');
      final editing = ctrl.activePage.elements.firstWhere((e) => e.id == 'body1');
      final slice = TextFlowEngine.editableTextOf(editing);
      expect(slice, editing.visibleText);
      expect(slice.length, lessThan(longText.length));

      ctrl.updateElementTextSlice(editing, 'تمهيد معدل: $slice');
      ctrl.updateElementTextSlice(editing, 'تمهيد نهائي: $slice');
      expect(ctrl.canUndo, isFalse, reason: 'typing must not spam undo stack');

      ctrl.stopEditingText();
      expect(ctrl.canUndo, isTrue);
      final source = ctrl.document.pages.first.elements
          .firstWhere((e) => e.id == 'body1');
      expect(source.text, startsWith('تمهيد نهائي: '));
      expect(source.text.length, greaterThan(longText.length));

      ctrl.undo();
      final reverted = ctrl.document.pages.first.elements
          .firstWhere((e) => e.id == 'body1');
      expect(reverted.text, undoDepthBefore.pages.first.elements
          .firstWhere((e) => e.id == 'body1')
          .text);
    });

    test('editing a continuation chunk merges back into source body', () {
      final ctrl = DocumentController(_buildLetter(longText));
      ctrl.selectPage(1);
      final chunk = ctrl.activePage.elements
          .firstWhere(TextFlowEngine.isFlowBodyChunk);
      ctrl.startEditingText(chunk.id);
      final openChunk = ctrl.activePage.elements
          .firstWhere((e) => e.id == chunk.id);
      ctrl.updateElementTextSlice(openChunk, 'إضافة من الصفحة الثانية. ${openChunk.text}');
      ctrl.stopEditingText();

      final source = ctrl.document.pages.first.elements
          .firstWhere((e) => e.id == 'body1');
      expect(source.text, contains('إضافة من الصفحة الثانية.'));
      expect(source.text, contains(paragraph.split(' ').take(4).join(' ')));
    });
  });

  group('Page numbering & 300-DPI export fidelity', () {
    test('PageNumberFormat renders all official styles and round-trips JSON', () {
      expect(PageNumberFormat.pageOfTotal.format(2, 5), 'صفحة 2 من 5');
      expect(PageNumberFormat.pageOfTotal.format(1, 1), 'صفحة 1');
      expect(PageNumberFormat.numberOnly.format(3, 5), '3');
      expect(PageNumberFormat.dashNumber.format(2, 5), '- 2 -');
      expect(PageNumberFormat.slashArabic.format(2, 5), '٢ / ٥');
      expect(PageNumberFormat.pageOfTotalArabic.format(2, 5), 'صفحة ٢ من ٥');

      final doc = _buildLetter(shortText).copyWith(
        pageNumberFormat: PageNumberFormat.dashNumber,
      );
      final restored = OfficialDocument.fromJson(doc.toJson());
      expect(restored.showPageNumbers, isTrue);
      expect(restored.pageNumberFormat, PageNumberFormat.dashNumber);
    });

    testWidgets('exports flowed & numbered pages as exact A4 300-DPI PNG/JPEG/PDF',
        (tester) async {
      final flowed = TextFlowEngine.reconcile(_buildLetter(longText));
      final firstPage = flowed.pages.first;

      final png = await tester.runAsync(
        () => ExportEngine.exportPageToPngBytes(
          firstPage,
          dpi: 300,
          pageNumber: 1,
          totalPages: flowed.pages.length,
          showPageNumbers: true,
          pageNumberFormat: flowed.pageNumberFormat,
        ),
      );
      expect(png, isNotNull);
      final decoded = img.decodePng(png!);
      expect(decoded, isNotNull);
      expect(decoded!.width, (210 / 25.4 * 300).round());
      expect(decoded.height, (297 / 25.4 * 300).round());
      // Bottom margin contains dark page-number pixels.
      var darkBottomPixels = 0;
      for (var y = decoded.height - 90; y < decoded.height - 20; y++) {
        for (var x = decoded.width ~/ 2 - 220; x < decoded.width ~/ 2 + 220; x++) {
          if (img.getLuminance(decoded.getPixel(x, y)) < 170) {
            darkBottomPixels++;
          }
        }
      }
      expect(darkBottomPixels, greaterThan(10));

      final jpeg = await tester.runAsync(
        () => ExportEngine.exportPageToJpegBytes(
          firstPage,
          dpi: 300,
          quality: 90,
          pageNumber: 1,
          totalPages: flowed.pages.length,
          showPageNumbers: true,
          pageNumberFormat: PageNumberFormat.dashNumber,
        ),
      );
      expect(jpeg, isNotNull);
      expect(jpeg![0], 0xFF);
      expect(jpeg[1], 0xD8);

      final pdf = await tester.runAsync(
        () => ExportEngine.exportDocumentToPdfBytes(flowed, dpi: 150),
      );
      expect(pdf, isNotNull);
      expect(String.fromCharCodes(pdf!.take(5)), '%PDF-');
      final pdfText = String.fromCharCodes(pdf);
      expect(pdfText.trimRight().endsWith('%%EOF'), isTrue);
      expect(pdf.length, greaterThan(8000 * flowed.pages.length));
    });
  });
}
