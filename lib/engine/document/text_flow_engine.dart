import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:uuid/uuid.dart';

import '../../core/diagnostics_service.dart';
import '../../domain/document_models.dart';
import '../rendering/document_renderer.dart';

/// Result of measuring how many characters of a text element fit in a box.
class TextFitResult {
  /// Inclusive start offset in UTF-16 code units of the source string.
  final int start;

  /// Exclusive end offset (trimmed of trailing split whitespace).
  final int end;

  /// Offset where the next chunk starts (past inter-chunk whitespace).
  final int nextStart;

  /// Rendered height in millimetres of `text.substring(start, end)`.
  final double heightMm;

  const TextFitResult({
    required this.start,
    required this.end,
    required this.nextStart,
    required this.heightMm,
  });
}

/// Deterministic multi-page text flow for official letters.
///
/// * Uses the exact same [DocumentRenderer.buildElementTextPainter] layout as
///   the canvas and PDF exporter (at a fixed zoom-independent measurement
///   scale), splitting only at visual line boundaries.
/// * Source pages are the single source of truth: continuation pages carry
///   [DocPage.flowSourcePageId] and [DocPage.flowSequence], reuse stable IDs,
///   mirror page chrome (letterhead/frame/footer), and relocate the closing /
///   signature / stamp / CC tail block beneath the final body chunk.
/// * Editing any chunk (on page 1 or a continuation page) splices back into
///   the source element's string range `[start, end)` losslessly, after which
///   [reconcile] re-paginates.
/// * Shrinking text below the overflow threshold automatically collapses
///   surplus continuation pages while preserving user-added elements on them.
class TextFlowEngine {
  TextFlowEngine._();

  static const _uuid = Uuid();
  static const double measurePxPerMm = 10.0;
  static const int maxContinuationPages = 60;
  static const String managedKey = 'flowManaged';
  static const String sourceElementKey = 'flowSourceElement';
  static const String roleKey = 'flowRole';
  static const String startKey = 'flowCharStart';
  static const String endKey = 'flowCharEnd';
  static const String origIdKey = 'flowOrigId';
  static const String origYKey = 'flowOrigY';
  static const String origGroupIdKey = 'flowOrigGroupId';
  static const String continuationFieldKey = 'body_continuation';

  static const Set<String> _chromeFieldKeys = {
    'ministry',
    'ministry_en',
    'ministry_logo',
    'national_emblem',
    'basmalah',
    'watermark',
    'footer',
    'kurdish_header',
    'directorate_meta',
    'school_meta',
    'issuer_ar',
  };

  static bool isFlowable(DocElement el) {
    if (el.type != ElementType.text || !el.visible) return false;
    if (el.metadata['noFlow'] == true) return false;
    if (el.metadata['flowable'] == true) return true;
    return el.fieldKey == 'body';
  }

  static bool isManagedFlowElement(DocElement el) =>
      el.metadata[managedKey] == true;

  static bool isFlowBodyChunk(DocElement el) =>
      el.metadata[managedKey] == true && el.metadata[roleKey] == 'body';

  static bool hasFlowRange(DocElement el) =>
      el.metadata[startKey] is num && el.metadata[endKey] is num;

  /// The string shown in an in-place editor for [el] (full text for ordinary
  /// elements; the page's visible slice for flowed source/chunk elements).
  static String editableTextOf(DocElement el) =>
      isFlowBodyChunk(el) ? el.text : el.visibleText;

  /// Measures the rendered height (mm) of [text] inside [el]'s width.
  static double measureTextHeightMm(DocElement el, String text) {
    final tp = DocumentRenderer.buildElementTextPainter(
      el,
      text.isEmpty ? ' ' : text,
      measurePxPerMm,
    );
    return text.isEmpty ? 0.0 : tp.height / measurePxPerMm;
  }

  /// Splits `text.substring(start)` at the largest visual line boundary whose
  /// rendered height fits within [heightMm] (always consuming >= 1 line so
  /// pagination is guaranteed to make forward progress).
  static TextFitResult fitNextChunk({
    required DocElement el,
    required String text,
    required int start,
    required double heightMm,
  }) {
    final remaining = text.substring(start);
    if (remaining.isEmpty) {
      return TextFitResult(start: start, end: start, nextStart: start, heightMm: 0);
    }
    final heightPx = math.max(1.0, heightMm * measurePxPerMm);
    final fullPainter = DocumentRenderer.buildElementTextPainter(
      el,
      remaining,
      measurePxPerMm,
    );

    if (fullPainter.height <= heightPx + 0.05) {
      return TextFitResult(
        start: start,
        end: text.length,
        nextStart: text.length,
        heightMm: fullPainter.height / measurePxPerMm,
      );
    }

    final lineMetrics = fullPainter.computeLineMetrics();
    final totalLines = math.max(1, lineMetrics.length);

    bool fitsLines(int lines) {
      if (lines >= totalLines) return fullPainter.height <= heightPx + 0.05;
      final painter = DocumentRenderer.buildElementTextPainter(
        el,
        remaining,
        measurePxPerMm,
        maxLines: lines,
      );
      return painter.height <= heightPx + 0.05;
    }

    var low = 1;
    var high = totalLines;
    var best = 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (fitsLines(mid)) {
        best = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }

    var cut = 0;
    for (var i = 0; i < best && cut < remaining.length; i++) {
      final boundary =
          fullPainter.getLineBoundary(TextPosition(offset: cut));
      final next = boundary.end;
      if (next <= cut) break;
      cut = next;
    }
    if (cut <= 0) cut = math.min(remaining.length, 1);

    var localEnd = cut;
    while (localEnd > 0 && _isWhitespace(remaining.codeUnitAt(localEnd - 1))) {
      localEnd--;
    }
    var localNext = cut;
    while (localNext < remaining.length &&
        _isWhitespace(remaining.codeUnitAt(localNext))) {
      localNext++;
    }
    if (localEnd == 0 && localNext == 0) {
      localNext = math.min(remaining.length, cut);
    }

    final chunkText = remaining.substring(0, localEnd);
    final chunkHeight = measureTextHeightMm(el, chunkText);
    return TextFitResult(
      start: start,
      end: start + localEnd,
      nextStart: start + localNext,
      heightMm: chunkHeight,
    );
  }

  static bool _isWhitespace(int codeUnit) =>
      codeUnit == 0x20 ||
      codeUnit == 0x0A ||
      codeUnit == 0x0D ||
      codeUnit == 0x09 ||
      codeUnit == 0x00A0;

  /// Splices an edited chunk back into its source text element.
  ///
  /// Returns `null` when [editedElement] is not a managed body chunk whose
  /// source still exists.
  static OfficialDocument? mergeChunkEditIntoSource(
    OfficialDocument doc,
    DocElement editedElement,
  ) {
    final isChunk = isFlowBodyChunk(editedElement);
    if (!isChunk && (isManagedFlowElement(editedElement) || !hasFlowRange(editedElement))) {
      return null;
    }
    final sourceId = isChunk
        ? editedElement.metadata[sourceElementKey] as String?
        : editedElement.id;
    final start = (editedElement.metadata[startKey] as num?)?.toInt();
    final end = (editedElement.metadata[endKey] as num?)?.toInt();
    if (sourceId == null || start == null || end == null) return null;

    for (var p = 0; p < doc.pages.length; p++) {
      final page = doc.pages[p];
      if (page.flowSourcePageId != null) continue;
      final idx = page.elements.indexWhere((e) => e.id == sourceId);
      if (idx < 0) continue;
      final source = page.elements[idx];
      final full = source.text;
      final safeStart = start.clamp(0, full.length);
      final safeEnd = end.clamp(safeStart, full.length);
      final merged = full.replaceRange(
        safeStart,
        safeEnd,
        editedElement.text,
      );
      final elements = List<DocElement>.from(page.elements);
      elements[idx] = source.copyWith(text: merged);
      final pages = List<DocPage>.from(doc.pages);
      pages[p] = page.copyWith(elements: elements);
      return doc.copyWith(pages: pages);
    }
    return null;
  }

  /// Recomputes all continuation pages for [doc].
  ///
  /// Returns the *same instance* when nothing changed, so callers can safely
  /// invoke it on every commit without generating spurious undo entries or
  /// notify storms.
  static OfficialDocument reconcile(OfficialDocument doc) {
    if (doc.pages.isEmpty) return doc;
    if (!doc.autoTextFlow) return _detachAllFlows(doc);

    final existingContinuations = <String, List<DocPage>>{};
    for (final page in doc.pages) {
      final src = page.flowSourcePageId;
      if (src != null) {
        existingContinuations.putIfAbsent(src, () => []).add(page);
      }
    }

    final nextPages = <DocPage>[];

    for (final page in doc.pages) {
      if (page.flowSourcePageId != null) {
        if (!doc.pages.any((p) => p.id == page.flowSourcePageId)) {
          // Orphaned continuation (its source page was deleted): promote it to
          // a normal editable page rather than discarding user content.
          nextPages.add(_promoteToNormalPage(page, nextPages.length + 1));
        }
        continue;
      }

      final oldChain = existingContinuations[page.id] ?? const <DocPage>[];
      final flowEl = _findOverflowingBody(page);
      if (flowEl == null) {
        _collapseSourceChain(page, oldChain, nextPages);
        continue;
      }

      final built = _buildChain(
        page: page,
        flowElement: flowEl,
        oldChain: oldChain,
      );
      nextPages.addAll(built);
    }

    // Renumber display names consistently without touching stable IDs.
    for (var i = 0; i < nextPages.length; i++) {
      final expectedName = 'صفحة ${i + 1}';
      if (nextPages[i].name.startsWith('صفحة ') &&
          nextPages[i].name != expectedName) {
        nextPages[i] = nextPages[i].copyWith(name: expectedName);
      }
    }

    if (_samePages(doc.pages, nextPages)) return doc;
    return doc.copyWith(pages: nextPages);
  }

  /// Collapses a flow chain back into its source page: restores any relocated
  /// tail elements (keeping edits made to the last page's copies), strips range
  /// markers from the source body, and retains only continuation pages that
  /// hold user-added (non-managed) elements.
  static void _collapseSourceChain(
    DocPage page,
    List<DocPage> oldChain,
    List<DocPage> out,
  ) {
    final stripped = _stripSourceFlowMarkers(page);
    final existingIds = stripped.elements.map((e) => e.id).toSet();
    final restoredTail = <DocElement>[];
    for (final cont in oldChain) {
      for (final el in cont.elements) {
        if (!isManagedFlowElement(el) || el.metadata[roleKey] != 'tail') {
          continue;
        }
        final restored = _restoreTailElement(el);
        if (existingIds.add(restored.id)) {
          restoredTail.add(restored);
        }
      }
    }
    out.add(
      restoredTail.isEmpty
          ? stripped
          : stripped.copyWith(
              elements: [...stripped.elements, ...restoredTail],
            ),
    );

    // Preserve any user-added elements that lived on collapsed pages.
    for (final oldCont in oldChain) {
      final extras = oldCont.elements
          .where((e) => !isManagedFlowElement(e))
          .toList();
      if (extras.isNotEmpty) {
        out.add(
          oldCont.copyWith(
            elements: extras,
            clearFlowSource: true,
            flowSequence: 0,
            name: 'صفحة ${out.length + 1}',
          ),
        );
      }
    }
  }

  static DocElement _restoreTailElement(DocElement el) {
    final origId = el.metadata[origIdKey] as String?;
    final origY = (el.metadata[origYKey] as num?)?.toDouble();
    final origGroup = el.metadata[origGroupIdKey] as String?;
    return el.copyWith(
      id: origId ?? el.id,
      y: origY ?? el.y,
      groupId: origGroup,
      clearGroupId: origGroup == null,
      metadata: _withoutFlowKeys(el.metadata),
    );
  }

  static OfficialDocument _detachAllFlows(OfficialDocument doc) {
    final hasFlow = doc.pages.any(
      (p) =>
          p.flowSourcePageId != null ||
          p.elements.any(
            (e) => isManagedFlowElement(e) || e.metadata.containsKey(endKey),
          ),
    );
    if (!hasFlow) return doc;
    final bySource = <String, List<DocPage>>{};
    for (final p in doc.pages) {
      final src = p.flowSourcePageId;
      if (src != null) bySource.putIfAbsent(src, () => []).add(p);
    }
    final sourceIds = doc.pages
        .where((p) => p.flowSourcePageId == null)
        .map((p) => p.id)
        .toSet();
    final pages = <DocPage>[];
    for (final p in doc.pages) {
      if (p.flowSourcePageId == null) {
        _collapseSourceChain(
          p,
          bySource[p.id] ?? const <DocPage>[],
          pages,
        );
      } else if (!sourceIds.contains(p.flowSourcePageId)) {
        pages.add(_promoteToNormalPage(p, pages.length + 1));
      }
    }
    for (var i = 0; i < pages.length; i++) {
      final expected = 'صفحة ${i + 1}';
      if (pages[i].name.startsWith('صفحة ') && pages[i].name != expected) {
        pages[i] = pages[i].copyWith(name: expected);
      }
    }
    return doc.copyWith(pages: pages);
  }

  static DocPage _promoteToNormalPage(DocPage page, int displayIndex) {
    final elements = page.elements.map((e) {
      if (!isManagedFlowElement(e)) return e;
      final isChrome = e.metadata[roleKey] == 'chrome';
      return e.copyWith(
        id: '${e.id}_detached',
        locked: isChrome ? e.locked : false,
        clearFieldKey: e.fieldKey == continuationFieldKey,
        metadata: _withoutFlowKeys(e.metadata),
      );
    }).toList();
    return page.copyWith(
      elements: elements,
      clearFlowSource: true,
      flowSequence: 0,
      name: 'صفحة $displayIndex',
    );
  }

  static DocPage _stripSourceFlowMarkers(DocPage page) {
    var changed = false;
    final elements = page.elements.map((e) {
      if (!e.metadata.containsKey(endKey)) return e;
      changed = true;
      return e.copyWith(metadata: _withoutFlowKeys(e.metadata));
    }).toList();
    return changed ? page.copyWith(elements: elements) : page;
  }

  static Map<String, dynamic> _withoutFlowKeys(Map<String, dynamic> metadata) {
    final copy = Map<String, dynamic>.from(metadata)
      ..remove(managedKey)
      ..remove(sourceElementKey)
      ..remove(roleKey)
      ..remove(startKey)
      ..remove(endKey)
      ..remove(origIdKey)
      ..remove(origYKey)
      ..remove(origGroupIdKey);
    return copy;
  }

  static DocElement? _findOverflowingBody(DocPage page) {
    DocElement? overflowing;
    for (final el in page.elements) {
      if (!isFlowable(el)) continue;
      final text = el.text;
      if (text.trim().isEmpty) continue;
      final heightMm = measureTextHeightMm(el, text);
      if (heightMm > el.height + 0.15) {
        if (overflowing != null) {
          DiagnosticsService.instance.warning(
            'text_flow',
            'الصفحة "${page.name}" تحتوي أكثر من حقل نصي قابل للتدفق؛ '
                'تم اعتماد الحقل الأخير "${el.name}".',
          );
        }
        // Pick the lowest overflowing flowable element on the page.
        if (overflowing == null || el.y >= overflowing.y) {
          overflowing = el;
        }
      }
    }
    return overflowing;
  }

  static List<DocPage> _buildChain({
    required DocPage page,
    required DocElement flowElement,
    required List<DocPage> oldChain,
  }) {
    final fullText = flowElement.text;
    final firstFit = fitNextChunk(
      el: flowElement,
      text: fullText,
      start: 0,
      heightMm: flowElement.height,
    );

    final chrome = <DocElement>[];
    final tail = <DocElement>[];
    for (final el in page.elements) {
      if (el.id == flowElement.id) continue;
      if (_isChrome(el)) {
        chrome.add(el);
      } else if (el.y >= flowElement.y + flowElement.height - 2.0) {
        tail.add(el);
      }
    }
    if (tail.isEmpty && oldChain.isNotEmpty) {
      // While flowed, the canonical tail lives on the last continuation page.
      // Recover it (with any user edits) so re-pagination stays idempotent.
      for (final cont in oldChain) {
        for (final el in cont.elements) {
          if (isManagedFlowElement(el) && el.metadata[roleKey] == 'tail') {
            final restored = _restoreTailElement(el);
            if (!tail.any((t) => t.id == restored.id)) tail.add(restored);
          }
        }
      }
    }
    final tailIds = tail.map((e) => e.id).toSet();

    double headerBottom = page.marginTopMm;
    double footerTop = page.heightMm - page.marginBottomMm;
    for (final c in chrome) {
      if (c.type == ElementType.frame ||
          c.type == ElementType.background ||
          c.fieldKey == 'watermark') {
        continue;
      }
      final bottom = c.y + c.height;
      if (c.y < flowElement.y && bottom > headerBottom && c.visible) {
        headerBottom = bottom;
      }
      if (c.fieldKey == 'footer' && c.visible && c.y < footerTop) {
        footerTop = c.y;
      }
    }

    final contTop = math.min(
      math.max(page.marginTopMm + 8.0, headerBottom + 7.0),
      page.heightMm * 0.35,
    );
    final contBottom = math.max(
      contTop + 30.0,
      math.min(page.heightMm - page.marginBottomMm - 4.0, footerTop - 4.0),
    );
    final midHeightMm = contBottom - contTop;

    double tailSpan = 0;
    double originalTailTop = flowElement.y + flowElement.height + 6.0;
    double originalTailBottom = originalTailTop;
    if (tail.isNotEmpty) {
      originalTailTop = tail.map((e) => e.y).reduce(math.min);
      originalTailBottom = tail.map((e) => e.y + e.height).reduce(math.max);
      tailSpan = math.max(0.0, originalTailBottom - originalTailTop);
    }
    final lastHeightMm = math.max(
      14.0,
      midHeightMm - (tailSpan > 0 ? tailSpan + 6.0 : 0.0),
    );

    final chunks = <TextFitResult>[firstFit];
    var cursor = firstFit.nextStart;
    while (cursor < fullText.length &&
        chunks.length - 1 < maxContinuationPages) {
      final midFit = fitNextChunk(
        el: flowElement,
        text: fullText,
        start: cursor,
        heightMm: midHeightMm,
      );
      if (midFit.nextStart <= cursor) break;
      if (midFit.nextStart >= fullText.length) {
        if (midFit.heightMm <= lastHeightMm + 0.15 || tail.isEmpty) {
          chunks.add(midFit);
          cursor = fullText.length;
          break;
        }
        // Last page must reserve room for the tail block: re-split this page
        // at the shorter height so the remainder moves to a true final page.
        final lastFit = fitNextChunk(
          el: flowElement,
          text: fullText,
          start: cursor,
          heightMm: lastHeightMm,
        );
        if (lastFit.nextStart <= cursor) break;
        chunks.add(lastFit);
        cursor = lastFit.nextStart;
      } else {
        chunks.add(midFit);
        cursor = midFit.nextStart;
      }
    }
    if (cursor < fullText.length) {
      DiagnosticsService.instance.warning(
        'text_flow',
        'تم بلوغ الحد الأقصى لصفحات التكملة ($maxContinuationPages) '
            'في "${page.name}".',
      );
    }

    // Keep the FULL text on the source element; `visibleText` clips painting
    // and inline editing to [startKey, endKey) on this page.
    final updatedFlow = flowElement.copyWith(
      metadata: {
        ...flowElement.metadata,
        startKey: firstFit.start,
        endKey: firstFit.end,
      },
    );
    // While overflow continues onto later pages, the closing/signature tail is
    // painted only beneath the final body chunk, never duplicated on page 1.
    final sourceElements = page.elements
        .where((e) => !tailIds.contains(e.id))
        .map((e) => e.id == flowElement.id ? updatedFlow : e)
        .toList();

    final result = <DocPage>[page.copyWith(elements: sourceElements)];
    final contCount = chunks.length - 1;
    final gapAboveTail = math.max(
      3.0,
      math.min(6.0, originalTailTop - (flowElement.y + flowElement.height)),
    );

    for (var seq = 1; seq <= contCount; seq++) {
      final chunk = chunks[seq];
      final isLast = seq == contCount;
      final oldPage = oldChain.firstWhere(
        (p) => p.flowSequence == seq,
        orElse: () => DocPage(id: _uuid.v4()),
      );
      final prefix = 'flow_${flowElement.id}_$seq';
      final elements = <DocElement>[];

      for (final c in chrome) {
        elements.add(
          c.copyWith(
            id: '${prefix}_chrome_${c.id}',
            locked: true,
            clearGroupId: true,
            metadata: {
              ..._withoutFlowKeys(c.metadata),
              managedKey: true,
              roleKey: 'chrome',
              sourceElementKey: flowElement.id,
            },
          ),
        );
      }

      final maxBodyHeight = contBottom - contTop;
      final usedBodyHeight = math.min(
        maxBodyHeight,
        math.max(8.0, chunk.heightMm),
      );
      elements.add(
        flowElement.copyWith(
          id: '${prefix}_body',
          name: 'متن الكتاب (تكملة $seq)',
          y: contTop,
          height: usedBodyHeight,
          text: fullText.substring(chunk.start, chunk.end),
          fieldKey: continuationFieldKey,
          clearGroupId: true,
          metadata: {
            ..._withoutFlowKeys(flowElement.metadata),
            managedKey: true,
            roleKey: 'body',
            sourceElementKey: flowElement.id,
            startKey: chunk.start,
            endKey: chunk.end,
          },
        ),
      );

      if (isLast && tail.isNotEmpty) {
        final bodyEnd = contTop + usedBodyHeight;
        var deltaY = (bodyEnd + gapAboveTail) - originalTailTop;
        final maxAllowedBottom = page.heightMm - page.marginBottomMm + 2.0;
        if (originalTailBottom + deltaY > maxAllowedBottom) {
          deltaY = maxAllowedBottom - originalTailBottom;
        }
        for (final t in tail) {
          elements.add(
            t.copyWith(
              id: '${prefix}_tail_${t.id}',
              y: t.y + deltaY,
              locked: t.locked,
              clearGroupId: true,
              metadata: {
                ..._withoutFlowKeys(t.metadata),
                managedKey: true,
                roleKey: 'tail',
                sourceElementKey: flowElement.id,
                origIdKey: t.id,
                origYKey: t.y,
                if (t.groupId != null) origGroupIdKey: t.groupId,
              },
            ),
          );
        }
      }

      // Keep user-added (non-managed) elements from the previous version of
      // this continuation page (or clamp the final page's extras onto it).
      final userExtras = <DocElement>[];
      if (oldPage.id.isNotEmpty) {
        userExtras.addAll(
          oldPage.elements.where((e) => !isManagedFlowElement(e)),
        );
      }
      if (isLast) {
        for (final extraOld in oldChain.where((p) => p.flowSequence > seq)) {
          userExtras.addAll(
            extraOld.elements.where((e) => !isManagedFlowElement(e)),
          );
        }
      }
      elements.addAll(userExtras);

      result.add(
        page.copyWith(
          id: oldPage.id,
          name: 'صفحة ${result.length + 1}',
          elements: elements,
          flowSourcePageId: page.id,
          flowSequence: seq,
        ),
      );
    }

    return result;
  }

  static bool _isChrome(DocElement el) {
    if (el.fieldKey != null && _chromeFieldKeys.contains(el.fieldKey)) {
      return true;
    }
    if (el.type == ElementType.frame || el.type == ElementType.background) {
      return true;
    }
    if (el.type == ElementType.image && el.metadata['repeatOnFlow'] == true) {
      return true;
    }
    return false;
  }

  static bool _samePages(List<DocPage> a, List<DocPage> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i]) &&
          jsonEncode(a[i].toJson()) != jsonEncode(b[i].toJson())) {
        return false;
      }
    }
    return true;
  }
}
