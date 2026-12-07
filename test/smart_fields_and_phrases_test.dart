import 'package:flutter_test/flutter_test.dart';
import 'package:kutub_studio/core/arabic_text.dart';
import 'package:kutub_studio/domain/document_models.dart';
import 'package:kutub_studio/domain/phrase_bank.dart';
import 'package:kutub_studio/domain/smart_fields.dart';
import 'package:kutub_studio/engine/document/document_controller.dart';
import 'package:kutub_studio/engine/search/global_search_service.dart';
import 'package:kutub_studio/engine/templates/template_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ArabicTextNormalizer', () {
    test('strips diacritics, tatweel and unifies alef/ya/ta marbuta forms', () {
      final normalized = ArabicTextNormalizer.normalize(
        'إِشَارَةً إلى وَزَارَةِ التَّرْبِيَةِ',
      );
      expect(normalized, contains('اشاره'));
      expect(normalized, isNot(contains('َ')));
      expect(normalized, isNot(contains('ّ')));
      expect(ArabicTextNormalizer.normalize('مـوسـم'), 'موسم');
      expect(ArabicTextNormalizer.normalize('إدارة أسماء آمنة'), 'اداره اسماء امنه');
      expect(ArabicTextNormalizer.normalize('مديرية'), 'مديريه');
    });

    test('mapRange maps normalized match offsets back to original text', () {
      const original = 'إلى المُوَظَّفِينَ الكِرَام';
      final mapped = ArabicTextNormalizer.normalizeWithMap(original);
      final idx = mapped.text.indexOf('الموظفين');
      expect(idx, greaterThanOrEqualTo(0));
      final range = mapped.mapRange(idx, idx + 'الموظفين'.length);
      expect(
        ArabicTextNormalizer.normalize(
          original.substring(range.$1, range.$2),
        ),
        'الموظفين',
      );
      expect(mapped.text.substring(idx, idx + 8), 'الموظفين');
    });

    test('tokenize splits whitespace and drops empty tokens', () {
      expect(ArabicTextNormalizer.tokenize('  كتاب   رسمي\n2026 '), [
        'كتاب',
        'رسمي',
        '2026',
      ]);
    });
  });

  group('SmartFieldBinder', () {
    test('formats dates in western and Arabic-Indic digits', () {
      final date = DateTime(2026, 12, 5);
      expect(SmartFieldBinder.formatDate(date), '2026/12/05');
      expect(
        SmartFieldBinder.formatDate(date, arabicDigits: true),
        '٢٠٢٦/١٢/٠٥',
      );
      expect(
        SmartFieldBinder.normalizeDigits('١٢٣٤٥٦٧٨٩٠'),
        '1234567890',
      );
    });

    test('extracts values from built-in templates and applies semantic edits',
        () {
      final tpl = TemplateEngine.builtInTemplates()
          .firstWhere((t) => t.referenceImageAsset == null);
      final doc = TemplateEngine.instantiateTemplate(tpl);
      final ctrl = DocumentController(doc);

      ctrl.applySmartFields({
        SmartFieldId.number: '4521',
        SmartFieldId.date: '2026/12/05',
        SmartFieldId.subject: 'تأييد استمرار بالخدمة',
        SmartFieldId.addressee: 'وزارة المالية / دائرة الموازنة',
        SmartFieldId.greeting: 'تحية طيبة،',
        SmartFieldId.body: 'نود إعلامكم بأن المنتسب مستمر بالخدمة الفعلية.',
        SmartFieldId.signerTitle: 'مدير عام',
        SmartFieldId.signerName: 'علي حسن',
      }, manualFields: {
        'مدرسة': 'ثانوية الفرات',
      });

      final allText = ctrl.document.pages
          .expand((p) => p.elements)
          .map((e) => e.text)
          .join('\n');
      expect(allText, contains('4521'));
      expect(allText, contains('م / تأييد استمرار بالخدمة'));
      expect(allText, contains('علي حسن'));
      expect(ctrl.canUndo, isTrue);

      final extracted = SmartFieldBinder.extractValues(ctrl.document);
      expect(extracted[SmartFieldId.subject], contains('تأييد استمرار'));
      expect(extracted[SmartFieldId.signerName], 'علي حسن');
    });

    test('resolves built-in and custom {{manual}} tokens inside body', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final createdBody = ctrl.addTextElement(
        text: 'إلى {{جهة}} بخصوص {{subject}} رقم {{number}} و {{school_code}}',
        width: 150,
        height: 40,
      );
      final body = createdBody.copyWith(fieldKey: 'body');
      ctrl.updateElement(body);
      ctrl.applySmartFields(
        {
          SmartFieldId.number: '77',
          SmartFieldId.subject: 'إيفاد',
        },
        manualFields: {'school_code': 'IQ-1001', 'جهة': 'المديرية العامة'},
      );
      final updated = ctrl.activePage.elements.firstWhere((e) => e.id == body.id);
      expect(updated.text, 'إلى المديرية العامة بخصوص إيفاد رقم 77 و IQ-1001');
      expect(
        SmartFieldBinder.extractManualFields(ctrl.document)['school_code'],
        'IQ-1001',
      );
    });

    test('targeted quick-fill rewrites only the selected semantic element', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final createdSubject = ctrl.addTextElement(text: 'م / موضوع قديم');
      final subjectEl = createdSubject.copyWith(fieldKey: 'subject');
      ctrl.updateElement(subjectEl);
      final other = ctrl.addTextElement(text: 'نص آخر يبقى كما هو');
      ctrl.applySmartFields(
        {SmartFieldId.subject: 'منح إجازة'},
        targetElementId: subjectEl.id,
      );
      expect(
        ctrl.activePage.elements.firstWhere((e) => e.id == subjectEl.id).text,
        contains('م / منح إجازة'),
      );
      expect(
        ctrl.activePage.elements.firstWhere((e) => e.id == other.id).text,
        'نص آخر يبقى كما هو',
      );
    });
  });

  group('PhraseBank', () {
    test('ships categorized official phrases with semantic target fields', () {
      expect(PhraseBank.builtIn.length, greaterThanOrEqualTo(30));
      final greetings = PhraseBank.filter(
        customPhrases: const [],
        category: PhraseCategory.greetings,
      );
      expect(greetings, isNotEmpty);
      expect(
        greetings.every((p) => p.effectiveTargetField == SmartFieldId.greeting),
        isTrue,
      );
      final closings = PhraseBank.filter(
        customPhrases: const [],
        category: PhraseCategory.closings,
      );
      expect(closings.first.effectiveTargetField, SmartFieldId.closing);
    });

    test('searches without diacritics and filters favorites and custom items', () {
      const custom = PhraseItem(
        id: 'c1',
        category: PhraseCategory.custom,
        title: 'تعميم عَاجِل',
        text: 'يُرجى مُرَاجَعَةُ شُعْبَةِ الحساباتِ خِلَالَ يَوْمَيْنِ.',
        isCustom: true,
      );
      final bySearch = PhraseBank.filter(
        customPhrases: [custom],
        query: 'مراجعه شعبه',
      );
      expect(bySearch.map((p) => p.id), contains('c1'));

      final favs = PhraseBank.filter(
        customPhrases: [custom],
        favoriteIds: {'c1'},
        favoritesOnly: true,
      );
      expect(favs.length, 1);

      final saved = PhraseItem.fromJson(custom.toJson());
      expect(saved.text, custom.text);
      expect(saved.isCustom, isTrue);
    });

    test('controller inserts phrases into body, CC slot or selected element', () {
      final ctrl = DocumentController(TemplateEngine.createBlankDocument());
      final created = ctrl.addTextElement(
        text: 'النص الأول.',
        width: 140,
        height: 60,
      );
      final body = created.copyWith(fieldKey: 'body');
      ctrl.updateElement(body);
      final phrase = PhraseBank.builtIn.firstWhere(
        (p) => p.category == PhraseCategory.requests,
      );
      ctrl.insertPhrase(phrase, targetField: SmartFieldId.body, append: true);
      final bodyText =
          ctrl.activePage.elements.firstWhere((e) => e.id == body.id).text;
      expect(bodyText, startsWith('النص الأول.'));
      expect(bodyText, contains(phrase.text.split(' ').take(2).join(' ')));
    });
  });

  group('GlobalSearchIndex & GlobalSearchController', () {
    test('matches diacritic-insensitive across all scopes and ranks titles',
        () async {
      final project = TemplateEngine.createBlankDocument(name: 'كتاب إيفاد 2026');
      final att = DocAttachment(
        id: 'a1',
        name: 'أمر تعيين.pdf',
        storedName: 'x/a1.pdf',
        sizeBytes: 10,
        extension: '.pdf',
        addedAt: DateTime(2026, 1, 1),
        sha256: 'abc',
      );
      final withBody = project.copyWith(
        attachments: [att],
        pages: [
          project.pages.first.copyWith(
            elements: [
              ...project.pages.first.elements,
              const DocElement(
                id: 'body1',
                name: 'المتن',
                type: ElementType.text,
                x: 20,
                y: 80,
                width: 160,
                height: 60,
                fieldKey: 'body',
                text: 'إِشَارَةً إلى كتابكم المُرَقَّمِ ٤٥٥ نُوَافِيكُم بالمُوَافَقَةِ',
              ),
            ],
          ),
        ],
      );
      final tpl = TemplateEngine.builtInTemplates().take(5).toList();
      const phrase = PhraseItem(
        id: 'ph1',
        category: PhraseCategory.requests,
        title: 'طلب تَزْوِيد',
        text: 'يرجى تزويدنا بالكشوفات التفصيلية.',
        isCustom: true,
      );

      final index = GlobalSearchIndex();
      index.rebuild(
        projects: [withBody],
        templates: tpl,
        customPhrases: [phrase],
        activeDocument: withBody,
      );
      expect(index.entryCount, greaterThan(5));

      final projectHits = index.search('ايفاد', scope: SearchScope.projects);
      expect(projectHits.single.kind, SearchResultKind.project);
      expect(projectHits.single.projectId, withBody.id);

      final elementHits = index.search('اشاره كتابكم', scope: SearchScope.elements);
      expect(elementHits, isNotEmpty);
      expect(elementHits.first.kind, SearchResultKind.element);
      expect(elementHits.first.elementId, 'body1');
      expect(elementHits.first.snippet, isNotNull);
      final snip = elementHits.first.snippet!;
      expect(snip.highlightEnd, greaterThan(snip.highlightStart));
      expect(snip.highlightEnd, lessThanOrEqualTo(snip.text.length));

      final attHits = index.search('تعيين', scope: SearchScope.attachments);
      expect(attHits.single.kind, SearchResultKind.attachment);
      expect(attHits.single.projectId, withBody.id);

      final phraseHits = index.search('تزويدنا', scope: SearchScope.phrases);
      expect(phraseHits, isNotEmpty);
      expect(
        phraseHits.every((h) => h.kind == SearchResultKind.phrase),
        isTrue,
      );
      expect(phraseHits.map((h) => h.phrase?.id), contains('ph1'));

      final tplHits = index.search('وزارة', scope: SearchScope.templates);
      expect(tplHits, isNotEmpty);
      expect(
        tplHits.every((h) => h.kind == SearchResultKind.template),
        isTrue,
      );

      final controller = GlobalSearchController();
      controller.updateIndex(
        projects: [withBody],
        templates: tpl,
        customPhrases: [phrase],
        activeDocument: withBody,
      );
      controller.setQuery('ايفاد');
      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(controller.results, isNotEmpty);
      controller.setQuery('تزويدنا', immediate: true);
      expect(controller.results, isNotEmpty);
      expect(
        controller.results.every((h) => h.kind == SearchResultKind.phrase),
        isTrue,
      );
      expect(controller.results.map((h) => h.id), contains('ph1'));
      controller.dispose();
    });
  });
}
