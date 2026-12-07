import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/arabic_text.dart';
import '../../domain/document_models.dart';
import '../../domain/phrase_bank.dart';
import '../../domain/smart_fields.dart';

enum SearchScope { all, projects, elements, templates, phrases, attachments }

enum SearchResultKind { project, element, template, phrase, attachment }

extension SearchScopeLabel on SearchScope {
  String get labelAr {
    switch (this) {
      case SearchScope.all:
        return 'الكل';
      case SearchScope.projects:
        return 'المشاريع';
      case SearchScope.elements:
        return 'عناصر الكتاب الحالي';
      case SearchScope.templates:
        return 'النماذج';
      case SearchScope.phrases:
        return 'العبارات';
      case SearchScope.attachments:
        return 'المرفقات';
    }
  }
}

class SearchSnippet {
  final String text;
  final int highlightStart;
  final int highlightEnd;

  const SearchSnippet({
    required this.text,
    required this.highlightStart,
    required this.highlightEnd,
  });
}

class GlobalSearchHit {
  final SearchResultKind kind;
  final String id;
  final String title;
  final String subtitle;
  final double score;
  final SearchSnippet? snippet;
  final String? projectId;
  final int? pageIndex;
  final String? elementId;
  final PhraseItem? phrase;

  const GlobalSearchHit({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.score,
    this.snippet,
    this.projectId,
    this.pageIndex,
    this.elementId,
    this.phrase,
  });
}

class _IndexedEntry {
  final SearchResultKind kind;
  final String id;
  final String title;
  final NormalizedText titleNorm;
  final String subtitle;
  final String content;
  final NormalizedText contentNorm;
  final DateTime recency;
  final String? projectId;
  final int? pageIndex;
  final String? elementId;
  final PhraseItem? phrase;

  _IndexedEntry({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.content,
    required this.recency,
    this.projectId,
    this.pageIndex,
    this.elementId,
    this.phrase,
  })  : titleNorm = ArabicTextNormalizer.normalizeWithMap(title),
        contentNorm = ArabicTextNormalizer.normalizeWithMap(content);
}

/// In-memory weighted full-text index across projects, current-document
/// elements, templates, phrase bank and attachments.
class GlobalSearchIndex {
  static const int _maxContentCharsPerProject = 24000;

  final List<_IndexedEntry> _entries = [];
  int _version = 0;

  int get entryCount => _entries.length;
  int get version => _version;

  void rebuild({
    List<OfficialDocument> projects = const [],
    List<OfficialTemplate> templates = const [],
    List<PhraseItem> customPhrases = const [],
    OfficialDocument? activeDocument,
  }) {
    _entries.clear();

    for (final doc in projects) {
      _indexProject(doc, isActive: doc.id == activeDocument?.id);
    }
    if (activeDocument != null &&
        !projects.any((p) => p.id == activeDocument.id)) {
      _indexProject(activeDocument, isActive: true);
    }

    for (final tpl in templates) {
      final content = [
        tpl.description,
        tpl.ministryNameAr ?? '',
        tpl.directorateName ?? '',
        tpl.category,
      ].where((s) => s.trim().isNotEmpty).join(' • ');
      _entries.add(
        _IndexedEntry(
          kind: SearchResultKind.template,
          id: tpl.id,
          title: tpl.name,
          subtitle: [
            if (tpl.ministryNameAr != null && tpl.ministryNameAr!.isNotEmpty)
              tpl.ministryNameAr!,
            tpl.category,
          ].join(' • '),
          content: content,
          recency: tpl.document.updatedAt,
        ),
      );
    }

    for (final phrase in [...customPhrases, ...PhraseBank.builtIn]) {
      _entries.add(
        _IndexedEntry(
          kind: SearchResultKind.phrase,
          id: phrase.id,
          title: phrase.title,
          subtitle: 'بنك العبارات • ${phrase.category.labelAr}',
          content: phrase.text,
          recency: DateTime.fromMillisecondsSinceEpoch(0),
          phrase: phrase,
        ),
      );
    }
    _version++;
  }

  void _indexProject(OfficialDocument doc, {required bool isActive}) {
    final buffer = StringBuffer()
      ..writeln(doc.documentType)
      ..writeln(SmartFieldBinder.extractValues(doc).values.join('\n'))
      ..writeln(SmartFieldBinder.extractManualFields(doc).entries
          .map((e) => '${e.key} ${e.value}')
          .join('\n'));

    for (var p = 0; p < doc.pages.length; p++) {
      final page = doc.pages[p];
      for (final el in page.sortedElements) {
        final text = el.text;
        if (text.trim().isEmpty) continue;
        if (buffer.length < _maxContentCharsPerProject) {
          buffer.writeln(text);
        }
        if (isActive && el.visible) {
          final def = SmartFieldBinder.definitionForKey(el.fieldKey);
          _entries.add(
            _IndexedEntry(
              kind: SearchResultKind.element,
              id: '${doc.id}:${el.id}',
              title: def?.labelAr ?? el.name,
              subtitle: '${doc.name} • صفحة ${p + 1}',
              content: text,
              recency: doc.updatedAt,
              projectId: doc.id,
              pageIndex: p,
              elementId: el.id,
            ),
          );
        }
      }
      if (isActive && elTableHasText(page)) {
        for (final el in page.elements) {
          if (el.type != ElementType.table || !el.visible) continue;
          final flat = el.tableCellsFlattened();
          if (flat.isEmpty) continue;
          _entries.add(
            _IndexedEntry(
              kind: SearchResultKind.element,
              id: '${doc.id}:${el.id}:table',
              title: el.name,
              subtitle: '${doc.name} • جدول صفحة ${p + 1}',
              content: flat,
              recency: doc.updatedAt,
              projectId: doc.id,
              pageIndex: p,
              elementId: el.id,
            ),
          );
        }
      }
    }

    _entries.add(
      _IndexedEntry(
        kind: SearchResultKind.project,
        id: doc.id,
        title: doc.name,
        subtitle:
            '${doc.documentType} • ${doc.pages.length} ${doc.pages.length == 1 ? 'صفحة' : 'صفحات'}',
        content: buffer.toString(),
        recency: doc.updatedAt,
        projectId: doc.id,
      ),
    );

    for (final att in doc.attachments) {
      _entries.add(
        _IndexedEntry(
          kind: SearchResultKind.attachment,
          id: '${doc.id}:${att.id}',
          title: att.name,
          subtitle: 'مرفق في: ${doc.name}',
          content: att.note,
          recency: att.addedAt,
          projectId: doc.id,
        ),
      );
    }
  }

  static bool elTableHasText(DocPage page) =>
      page.elements.any((e) => e.type == ElementType.table && e.visible);

  List<GlobalSearchHit> search(
    String query, {
    SearchScope scope = SearchScope.all,
    int limit = 50,
    String? currentDocumentId,
  }) {
    final normalizedQuery = ArabicTextNormalizer.normalize(query).trim();
    if (normalizedQuery.isEmpty) return const [];
    final tokens = ArabicTextNormalizer.tokenize(normalizedQuery);

    final hits = <GlobalSearchHit>[];
    for (final entry in _entries) {
      if (!_matchesScope(entry.kind, scope)) continue;

      double score = 0;
      var allMatched = true;
      int? firstContentMatchStart;
      int? firstContentMatchEnd;

      for (final token in tokens) {
        final titleIdx = entry.titleNorm.text.indexOf(token);
        final contentIdx =
            token.length >= 2 || titleIdx < 0
                ? entry.contentNorm.text.indexOf(token)
                : -1;

        if (titleIdx < 0 && contentIdx < 0) {
          allMatched = false;
          break;
        }

        if (titleIdx == 0) {
          score += 90;
        } else if (titleIdx > 0 &&
            (titleIdx == 0 || entry.titleNorm.text[titleIdx - 1] == ' ')) {
          score += 65;
        } else if (titleIdx > 0) {
          score += 45;
        }
        if (contentIdx >= 0) {
          score += titleIdx >= 0 ? 8 : 25;
          final matchStart = firstContentMatchStart ?? contentIdx;
          firstContentMatchStart = matchStart;
          firstContentMatchEnd = matchStart + token.length;
        }
      }
      if (!allMatched) continue;

      if (entry.titleNorm.text == normalizedQuery) score += 80;
      if (entry.kind == SearchResultKind.element) score += 6;
      if (entry.projectId != null && entry.projectId == currentDocumentId) {
        score += 5;
      }

      SearchSnippet? snippet;
      if (firstContentMatchStart != null && firstContentMatchEnd != null) {
        snippet = _buildSnippet(
          entry.content,
          entry.contentNorm,
          firstContentMatchStart,
          firstContentMatchEnd,
        );
      }

      hits.add(
        GlobalSearchHit(
          kind: entry.kind,
          id: entry.id,
          title: entry.title,
          subtitle: entry.subtitle,
          score: score,
          snippet: snippet,
          projectId: entry.projectId,
          pageIndex: entry.pageIndex,
          elementId: entry.elementId,
          phrase: entry.phrase,
        ),
      );
    }

    hits.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.title.compareTo(b.title);
    });
    return hits.length <= limit ? hits : hits.sublist(0, limit);
  }

  static bool _matchesScope(SearchResultKind kind, SearchScope scope) {
    if (scope == SearchScope.all) return true;
    switch (scope) {
      case SearchScope.projects:
        return kind == SearchResultKind.project;
      case SearchScope.elements:
        return kind == SearchResultKind.element;
      case SearchScope.templates:
        return kind == SearchResultKind.template;
      case SearchScope.phrases:
        return kind == SearchResultKind.phrase;
      case SearchScope.attachments:
        return kind == SearchResultKind.attachment;
      case SearchScope.all:
        return true;
    }
  }

  static SearchSnippet _buildSnippet(
    String source,
    NormalizedText norm,
    int normStart,
    int normEnd,
  ) {
    final (srcStart, srcEnd) = norm.mapRange(normStart, normEnd);
    if (srcEnd <= srcStart) {
      final preview = source.replaceAll('\n', ' ').trim();
      final cut = math.min(preview.length, 90);
      return SearchSnippet(
        text: preview.substring(0, cut),
        highlightStart: 0,
        highlightEnd: 0,
      );
    }
    const contextChars = 42;
    var windowStart = math.max(0, srcStart - contextChars);
    var windowEnd = math.min(source.length, srcEnd + contextChars);

    // Expand to clean word/newline boundaries where possible.
    while (windowStart > 0 &&
        srcStart - windowStart < contextChars + 12 &&
        !_isBoundary(source.codeUnitAt(windowStart - 1))) {
      windowStart--;
    }
    while (windowEnd < source.length &&
        windowEnd - srcEnd < contextChars + 12 &&
        !_isBoundary(source.codeUnitAt(windowEnd))) {
      windowEnd++;
    }

    final rawSlice = source
        .substring(windowStart, windowEnd)
        .replaceAll(RegExp(r'\s+'), ' ');
    // Recompute whitespace-collapsed offsets relative to srcStart/srcEnd.
    int collapsedLength(int from, int to) {
      if (to <= from) return 0;
      return source
          .substring(from, to)
          .replaceAll(RegExp(r'\s+'), ' ')
          .length;
    }

    final prefixLen = collapsedLength(windowStart, srcStart);
    final matchLen = math.max(1, collapsedLength(srcStart, srcEnd));
    final prefix = windowStart > 0 ? '…' : '';
    final suffix = windowEnd < source.length ? '…' : '';
    final hlStart = prefix.length + prefixLen;
    return SearchSnippet(
      text: '$prefix$rawSlice$suffix',
      highlightStart: hlStart.clamp(0, prefix.length + rawSlice.length),
      highlightEnd: (hlStart + matchLen)
          .clamp(hlStart, prefix.length + rawSlice.length),
    );
  }

  static bool _isBoundary(int unit) =>
      unit == 0x20 || unit == 0x0A || unit == 0x0D || unit == 0x09;
}

extension on DocElement {
  String tableCellsFlattened() {
    final rows = safeTableRows;
    final cols = safeTableCols;
    final buffer = StringBuffer();
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final t = tableCellText(r, c);
        if (t.trim().isNotEmpty) buffer.writeln(t);
      }
    }
    return buffer.toString();
  }
}

/// Debounced search state shared by the global search palette.
class GlobalSearchController extends ChangeNotifier {
  final GlobalSearchIndex _index = GlobalSearchIndex();
  final Duration debounce;

  Timer? _debounceTimer;
  String _query = '';
  SearchScope _scope = SearchScope.all;
  List<GlobalSearchHit> _results = const [];
  String? _currentDocumentId;

  GlobalSearchController({this.debounce = const Duration(milliseconds: 100)});

  String get query => _query;
  SearchScope get scope => _scope;
  List<GlobalSearchHit> get results => _results;
  GlobalSearchIndex get index => _index;

  void updateIndex({
    List<OfficialDocument> projects = const [],
    List<OfficialTemplate> templates = const [],
    List<PhraseItem> customPhrases = const [],
    OfficialDocument? activeDocument,
  }) {
    _currentDocumentId = activeDocument?.id;
    _index.rebuild(
      projects: projects,
      templates: templates,
      customPhrases: customPhrases,
      activeDocument: activeDocument,
    );
    _runSearch();
  }

  void setQuery(String value, {bool immediate = false}) {
    _query = value;
    _debounceTimer?.cancel();
    if (immediate || value.trim().isEmpty) {
      _runSearch();
      return;
    }
    _debounceTimer = Timer(debounce, _runSearch);
  }

  void setScope(SearchScope value) {
    if (_scope == value) return;
    _scope = value;
    _debounceTimer?.cancel();
    _runSearch();
  }

  void _runSearch() {
    _results = _index.search(
      _query,
      scope: _scope,
      currentDocumentId: _currentDocumentId,
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }
}
