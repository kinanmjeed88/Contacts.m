import 'document_models.dart';

/// Semantic slots understood across all 425 built-in templates and any
/// user-created element carrying a matching [DocElement.fieldKey].
enum SmartFieldId {
  number,
  date,
  addressee,
  subject,
  greeting,
  body,
  bodyOutro,
  closing,
  signerTitle,
  signerName,
  cc,
  attachments,
  ministry,
  ministryEn,
  directorate,
}

class SmartFieldDefinition {
  final SmartFieldId id;
  final String labelAr;
  final String hintAr;
  final bool multiline;
  final Set<String> templateKeys;

  const SmartFieldDefinition({
    required this.id,
    required this.labelAr,
    required this.hintAr,
    required this.templateKeys,
    this.multiline = false,
  });
}

/// Stateless, deterministic binding between semantic field values and the
/// `fieldKey` tags embedded in template elements.
///
/// Prefixes, bullet styles, numeral scripts (Western vs Arabic-Indic) and
/// greeting/outro wrappers present in the template are preserved rather than
/// overwritten. Values are persisted in `document.metadata['smartFields']` and
/// custom manual fields in `document.metadata['manualFields']`.
class SmartFieldBinder {
  SmartFieldBinder._();

  static const String metadataKey = 'smartFields';
  static const String manualMetadataKey = 'manualFields';

  static const List<SmartFieldDefinition> definitions = [
    SmartFieldDefinition(
      id: SmartFieldId.number,
      labelAr: 'رقم الكتاب',
      hintAr: 'مثال: 145 أو 12/ب/301',
      templateKeys: {'number_date', 'circular_number'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.date,
      labelAr: 'تاريخ الكتاب',
      hintAr: '2026/12/05',
      templateKeys: {
        'number_date',
        'circular_number',
        'signature',
        'signature_block',
      },
    ),
    SmartFieldDefinition(
      id: SmartFieldId.addressee,
      labelAr: 'الجهة المخاطبة (إلى)',
      hintAr: 'دائرة ... / قسم ...',
      templateKeys: {'addressee', 'recipient'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.subject,
      labelAr: 'الموضوع',
      hintAr: 'م / طلب ...',
      templateKeys: {'subject', 'order_title'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.greeting,
      labelAr: 'التحية الافتتاحية',
      hintAr: 'تحية طيبة وبعد،',
      templateKeys: {'greeting'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.body,
      labelAr: 'متن الكتاب',
      hintAr: 'اكتب نص الكتاب الرسمي هنا…',
      multiline: true,
      templateKeys: {'body'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.bodyOutro,
      labelAr: 'خاتمة المتن',
      hintAr: 'يرجى التفضل بالاطلاع وإنجاز ما يلزم ... مع التقدير.',
      multiline: true,
      templateKeys: {'body'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.closing,
      labelAr: 'العبارة الختامية',
      hintAr: 'وتفضلوا بقبول فائق الاحترام والتقدير ...',
      templateKeys: {'closing'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.signerTitle,
      labelAr: 'صفة الموقّع',
      hintAr: 'المدير العام',
      templateKeys: {'signature', 'signature_block'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.signerName,
      labelAr: 'اسم الموقّع',
      hintAr: 'الاسم الثلاثي',
      templateKeys: {'signature', 'signature_block'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.cc,
      labelAr: 'نسخة منه إلى',
      hintAr: 'كل جهة في سطر مستقل',
      multiline: true,
      templateKeys: {'cc', 'cc_list'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.attachments,
      labelAr: 'المرفقات',
      hintAr: 'لا يوجد / قائمة المرفقات',
      multiline: true,
      templateKeys: {'attachments'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.ministry,
      labelAr: 'اسم الجهة بالعربية',
      hintAr: 'وزارة ...',
      templateKeys: {'ministry', 'issuer_ar'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.ministryEn,
      labelAr: 'اسم الجهة بالإنجليزية',
      hintAr: 'Ministry of ...',
      templateKeys: {'ministry_en'},
    ),
    SmartFieldDefinition(
      id: SmartFieldId.directorate,
      labelAr: 'المديرية / التشكيل',
      hintAr: 'المديرية العامة لـ...',
      multiline: true,
      templateKeys: {'directorate_meta', 'school_meta'},
    ),
  ];

  static final Map<String, SmartFieldDefinition> _byTemplateKey = {
    for (final def in definitions)
      for (final key in def.templateKeys) key: def,
  };

  static SmartFieldDefinition? definitionForKey(String? fieldKey) =>
      fieldKey == null ? null : _byTemplateKey[fieldKey];

  static String defaultGreeting = 'تحية طيبة وبعد،';
  static String defaultOutro =
      'يرجى التفضل بالاطلاع وإنجاز ما يلزم وفق الضوابط والتعليمات النافذة ... مع التقدير.';

  static String formatDate(
    DateTime date, {
    bool arabicDigits = false,
    String separator = '/',
  }) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final raw = '$y$separator$m$separator$d';
    return arabicDigits ? toArabicDigits(raw) : raw;
  }

  static String toArabicDigits(String input) {
    const western = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const eastern = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var out = input;
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(western[i], eastern[i]);
    }
    return out;
  }

  static String normalizeDigits(String input) {
    const western = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const eastern = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var out = input;
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(eastern[i], western[i]);
    }
    return out;
  }

  static bool _hasArabicDigits(String s) => RegExp(r'[٠-٩]').hasMatch(s);

  static bool _isPlaceholder(String value) {
    final v = value.trim();
    if (v.isEmpty) return true;
    return RegExp(r'^[.\s/٠-٩0-9-]+$').hasMatch(v) ||
        v.contains('......') ||
        v == 'الاسم الكامل' ||
        v == 'الاسم الثلاثي' ||
        v == 'د. الاسم الكامل';
  }

  /// Reads persisted values overlaid on top of values parsed from the
  /// document's bound elements, so a freshly instantiated template opens with
  /// meaningful defaults in the quick-fill form.
  static Map<SmartFieldId, String> extractValues(OfficialDocument doc) {
    final result = <SmartFieldId, String>{};
    final raw = doc.metadata[metadataKey];
    if (raw is Map) {
      for (final entry in raw.entries) {
        for (final id in SmartFieldId.values) {
          if (id.name == entry.key && entry.value is String) {
            result[id] = entry.value as String;
          }
        }
      }
    }

    for (final page in doc.pages) {
      final isContinuation = page.flowSourcePageId != null;
      for (final el in page.elements) {
        // Source pages own body & chrome; flowed letters keep their editable
        // closing / signature / CC copies on the final continuation page.
        if (isContinuation && !_isRelocatedTail(el)) continue;
        final key = el.fieldKey;
        final text = el.text;
        if (key == null) continue;
        _parseElementInto(el, key, text, result);
      }
    }

    result.putIfAbsent(SmartFieldId.date, () => formatDate(DateTime.now()));
    return result;
  }

  static bool _isRelocatedTail(DocElement el) =>
      el.metadata['flowManaged'] == true && el.metadata['flowRole'] == 'tail';

  static Map<String, String> extractManualFields(OfficialDocument doc) {
    final raw = doc.metadata[manualMetadataKey];
    if (raw is! Map) return <String, String>{};
    return {
      for (final e in raw.entries)
        if (e.value != null) e.key.toString(): e.value.toString(),
    };
  }

  static void _parseElementInto(
    DocElement el,
    String key,
    String text,
    Map<SmartFieldId, String> out,
  ) {
    void putIfEmpty(SmartFieldId id, String? value) {
      if (value == null) return;
      final trimmed = value.trim();
      if (trimmed.isEmpty || out.containsKey(id)) return;
      out[id] = trimmed;
    }

    switch (key) {
      case 'number_date':
      case 'circular_number':
        for (final line in text.split('\n')) {
          if (line.contains('العدد') && !out.containsKey(SmartFieldId.number)) {
            final after = line.split(RegExp('العدد\\s*[:：]?')).last.trim();
            final candidate =
                after.replaceFirst(RegExp(r'^[^\d٠-٩]+/\s*'), '').trim();
            if (!_isPlaceholder(candidate)) {
              putIfEmpty(SmartFieldId.number, candidate);
            }
          } else if (line.contains('التاريخ') &&
              !out.containsKey(SmartFieldId.date)) {
            final after = line.split(RegExp('التاريخ\\s*[:：]?')).last.trim();
            if (!_isPlaceholder(after)) {
              putIfEmpty(SmartFieldId.date, after);
            }
          }
        }
        if (!text.contains('العدد') && !text.contains('التاريخ')) {
          if (!_isPlaceholder(text)) putIfEmpty(SmartFieldId.number, text);
        }
      case 'addressee':
      case 'recipient':
        if (!out.containsKey(SmartFieldId.addressee)) {
          var v = text.replaceFirst(RegExp(r'^إلى\s*/\s*'), '').trim();
          v = v.replaceFirst(RegExp(r'\s*/\s*المحترم(ون|ة|ين)\s*$'), '');
          putIfEmpty(SmartFieldId.addressee, v);
        }
      case 'subject':
      case 'order_title':
        if (!out.containsKey(SmartFieldId.subject)) {
          final v = text
              .replaceFirst(RegExp(r'^(م\s*/\s*|الموضوع\s*[:：]\s*)'), '')
              .trim();
          putIfEmpty(SmartFieldId.subject, v);
        }
      case 'greeting':
        putIfEmpty(SmartFieldId.greeting, text);
      case 'body':
        final parsed = splitBody(text);
        putIfEmpty(SmartFieldId.greeting, parsed.greeting);
        putIfEmpty(SmartFieldId.body, parsed.body);
        putIfEmpty(SmartFieldId.bodyOutro, parsed.outro);
      case 'closing':
        putIfEmpty(SmartFieldId.closing, text);
      case 'signature':
      case 'signature_block':
        final sig = parseSignature(text);
        putIfEmpty(SmartFieldId.signerTitle, sig.title);
        if (!_isPlaceholder(sig.name)) {
          putIfEmpty(SmartFieldId.signerName, sig.name);
        }
        if (sig.date.isNotEmpty && !_isPlaceholder(sig.date)) {
          putIfEmpty(SmartFieldId.date, sig.date);
        }
      case 'cc':
      case 'cc_list':
        if (!out.containsKey(SmartFieldId.cc)) {
          final lines = text.split('\n');
          final items = lines
              .skip(1)
              .map((l) => l.replaceFirst(RegExp(r'^\s*(?:[•\-*]|\d+[.)])\s*'), ''))
              .where((l) => l.trim().isNotEmpty)
              .join('\n');
          if (items.trim().isNotEmpty) putIfEmpty(SmartFieldId.cc, items);
        }
      case 'attachments':
        if (!out.containsKey(SmartFieldId.attachments)) {
          final v = text.replaceFirst(RegExp(r'^المرفقات\s*[:：]\s*'), '').trim();
          if (v.isNotEmpty && v != 'لا يوجد') {
            putIfEmpty(SmartFieldId.attachments, v);
          }
        }
      case 'ministry':
      case 'issuer_ar':
        putIfEmpty(SmartFieldId.ministry, text);
      case 'ministry_en':
        putIfEmpty(SmartFieldId.ministryEn, text);
      case 'directorate_meta':
      case 'school_meta':
        putIfEmpty(SmartFieldId.directorate, text);
    }
  }

  /// Splits a template body into (greeting, core body, outro) without losing
  /// custom user text. Only recognised boilerplate lines are peeled off.
  static ({String? greeting, String body, String? outro}) splitBody(
    String text,
  ) {
    final normalized = text.replaceAll('\r\n', '\n').trim();
    final paragraphs = normalized.split(RegExp(r'\n\s*\n'));
    if (paragraphs.isEmpty) return (greeting: null, body: '', outro: null);

    String? greeting;
    String? outro;
    var start = 0;
    var end = paragraphs.length;

    if (end > 1) {
      final first = paragraphs.first.trim();
      if (first.length <= 90 &&
          (first.startsWith('تحية') ||
              first.startsWith('السلام عليكم') ||
              first.startsWith('بعد التحية'))) {
        greeting = first;
        start = 1;
      }
    }
    if (end - start > 1) {
      final last = paragraphs.last.trim();
      if (last.length <= 260 &&
          (last.startsWith('يرجى التفضل') ||
              last.startsWith('يرجى إدامة') ||
              last.startsWith('شاكرين') ||
              last.startsWith('مع التقدير') ||
              last.startsWith('للتفضل'))) {
        outro = last;
        end -= 1;
      }
    }

    final core = paragraphs.sublist(start, end).join('\n\n').trim();
    return (greeting: greeting, body: core, outro: outro);
  }

  static ({String title, String name, String date}) parseSignature(String text) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return (title: '', name: '', date: '');
    bool looksLikeDate(String s) {
      final n = normalizeDigits(s);
      return RegExp(r'\d{4}\s*[/\-.]\s*\d{1,2}|\d\s*/\s*\d+\s*/\s*\d{4}')
              .hasMatch(n) ||
          RegExp(r'^\s*[/\s\d٠-٩]+$').hasMatch(n);
    }

    var lastIsDate = lines.length > 1 && looksLikeDate(lines.last);
    final date = lastIsDate ? lines.removeLast() : '';
    if (lines.length >= 2) {
      return (
        title: lines.first,
        name: lines.sublist(1).join(' '),
        date: date,
      );
    }
    return (title: lines.first, name: '', date: date);
  }

  /// Builds the text for a template-bound element from semantic [values].
  static String composeElementText(
    DocElement element,
    Map<SmartFieldId, String> values,
  ) {
    final original = element.text;
    final key = element.fieldKey;
    if (key == null) return original;

    String val(SmartFieldId id) => values[id]?.trim() ?? '';
    final arabic = _hasArabicDigits(original);

    switch (key) {
      case 'number_date':
      case 'circular_number':
        if (!original.contains('العدد') && !original.contains('التاريخ')) {
          return val(SmartFieldId.number).isEmpty
              ? original
              : val(SmartFieldId.number);
        }
        final lines = original.split('\n');
        final out = <String>[];
        var hasDateLine = false;
        for (final line in lines) {
          if (line.contains('العدد')) {
            final number = val(SmartFieldId.number);
            if (number.isNotEmpty) {
              final current =
                  line.split(RegExp('العدد\\s*[:：]?')).last.trim();
              final prefixMatch =
                  RegExp(r'^([^\d٠-٩]+/)\s*').firstMatch(current);
              final prefix = prefixMatch?.group(1)?.trim() ?? '';
              final cleanNumber = prefix.isNotEmpty &&
                      number.startsWith(prefix)
                  ? number.substring(prefix.length).trim()
                  : number;
              final colon = line.contains('：') ? '：' : ':';
              out.add(
                prefix.isEmpty
                    ? 'العدد$colon $cleanNumber'
                    : 'العدد$colon $prefix$cleanNumber',
              );
            } else {
              out.add(line);
            }
          } else if (line.contains('التاريخ')) {
            hasDateLine = true;
            final date = val(SmartFieldId.date);
            out.add(date.isEmpty
                ? line
                : 'التاريخ: ${_matchDigits(date, arabic)}');
          } else {
            out.add(line);
          }
        }
        if (!hasDateLine && val(SmartFieldId.date).isNotEmpty) {
          out.add('التاريخ: ${_matchDigits(val(SmartFieldId.date), arabic)}');
        }
        return out.join('\n');

      case 'addressee':
      case 'recipient':
        final target = val(SmartFieldId.addressee);
        if (target.isEmpty) return original;
        final hadTo = original.trimLeft().startsWith('إلى');
        final honorificMatch =
            RegExp(r'(\s*/\s*المحترم(?:ون|ة|ين))\s*$').firstMatch(original);
        var cleaned = target
            .replaceFirst(RegExp(r'^إلى\s*/\s*'), '')
            .replaceFirst(RegExp(r'\s*/\s*المحترم(ون|ة|ين)\s*$'), '')
            .trim();
        final buffer = StringBuffer();
        if (hadTo) buffer.write('إلى / ');
        buffer.write(cleaned);
        if (honorificMatch != null) buffer.write(honorificMatch.group(1));
        return buffer.toString();

      case 'subject':
      case 'order_title':
        final subject = val(SmartFieldId.subject);
        if (subject.isEmpty) return original;
        final cleaned = subject
            .replaceFirst(RegExp(r'^(م\s*/\s*|الموضوع\s*[:：]\s*)'), '')
            .trim();
        if (original.trimLeft().startsWith('م /') ||
            original.trimLeft().startsWith('م/')) {
          return 'م / $cleaned';
        }
        if (original.contains('الموضوع')) return 'الموضوع: $cleaned';
        return cleaned;

      case 'greeting':
        final g = val(SmartFieldId.greeting);
        return g.isEmpty ? original : g;

      case 'body':
        final touchesBody = values.containsKey(SmartFieldId.body) ||
            values.containsKey(SmartFieldId.greeting) ||
            values.containsKey(SmartFieldId.bodyOutro);
        if (!touchesBody) return original;
        final body = val(SmartFieldId.body);
        final parsed = splitBody(original);
        final explicitGreeting = val(SmartFieldId.greeting);
        final greeting = explicitGreeting.isNotEmpty
            ? explicitGreeting
            : (parsed.greeting ??
                (original.trim().isEmpty && body.isNotEmpty
                    ? defaultGreeting
                    : ''));
        final explicitOutro = val(SmartFieldId.bodyOutro);
        final outro = explicitOutro.isNotEmpty
            ? explicitOutro
            : (parsed.outro ?? '');
        final parts = <String>[
          if (greeting.isNotEmpty) greeting,
          if (body.isNotEmpty) body else parsed.body,
          if (outro.isNotEmpty) outro,
        ];
        return parts.where((p) => p.isNotEmpty).join('\n\n');

      case 'closing':
        final c = val(SmartFieldId.closing);
        return c.isEmpty ? original : c;

      case 'signature':
      case 'signature_block':
        final current = parseSignature(original);
        final title = val(SmartFieldId.signerTitle).isNotEmpty
            ? val(SmartFieldId.signerTitle)
            : current.title;
        final name = val(SmartFieldId.signerName).isNotEmpty
            ? val(SmartFieldId.signerName)
            : (_isPlaceholder(current.name) ? '' : current.name);
        final dateRaw = val(SmartFieldId.date).isNotEmpty
            ? _matchDigits(val(SmartFieldId.date), arabic)
            : current.date;
        return [
          if (title.isNotEmpty) title,
          if (name.isNotEmpty) name,
          if (dateRaw.isNotEmpty) dateRaw,
        ].join('\n');

      case 'cc':
      case 'cc_list':
        final cc = val(SmartFieldId.cc);
        if (cc.isEmpty) return original;
        final origLines = original.split('\n');
        final header = origLines.isNotEmpty &&
                origLines.first.contains('نسخة')
            ? origLines.first
            : 'نسخة منه إلى:';
        final bullet = original.contains('• ') ? '• ' : '- ';
        final items = cc
            .split('\n')
            .map((l) => l
                .replaceFirst(RegExp(r'^\s*(?:[•\-*]|\d+[.)])\s*'), '')
                .trim())
            .where((l) => l.isNotEmpty)
            .map((l) => '$bullet$l');
        return [header, ...items].join('\n');

      case 'attachments':
        final att = val(SmartFieldId.attachments);
        final content = att.isEmpty ? 'لا يوجد' : att;
        if (original.trimLeft().startsWith('المرفقات')) {
          return 'المرفقات: $content';
        }
        return content;

      case 'ministry':
      case 'issuer_ar':
        return val(SmartFieldId.ministry).isEmpty
            ? original
            : val(SmartFieldId.ministry);

      case 'ministry_en':
        return val(SmartFieldId.ministryEn).isEmpty
            ? original
            : val(SmartFieldId.ministryEn);

      case 'directorate_meta':
      case 'school_meta':
        return val(SmartFieldId.directorate).isEmpty
            ? original
            : val(SmartFieldId.directorate);
    }
    return original;
  }

  static String _matchDigits(String input, bool arabic) =>
      arabic ? toArabicDigits(input) : input;

  /// Replaces `{{token}}` placeholders with smart or manual field values.
  /// Unknown tokens are left untouched so partially filled drafts stay intact.
  static String resolveTokens(
    String text,
    Map<SmartFieldId, String> values,
    Map<String, String> manualFields,
  ) {
    if (!text.contains('{{')) return text;
    final lookup = <String, String>{
      for (final e in values.entries) e.key.name: e.value,
      for (final def in definitions)
        if ((values[def.id] ?? '').isNotEmpty) def.labelAr: values[def.id]!,
      ...manualFields,
    };
    return text.replaceAllMapped(RegExp(r'\{\{\s*([^{}]+?)\s*\}\}'), (match) {
      final key = match.group(1)!.trim();
      return lookup[key] ?? match.group(0)!;
    });
  }

  /// Applies [values] and [manualFields] to the document immutably.
  ///
  /// When [targetElementId] is provided, only that element is updated (manual
  /// targeted fill); otherwise every tagged element on non-continuation pages
  /// is updated and `{{...}}` tokens are resolved across all text elements.
  static OfficialDocument applyToDocument(
    OfficialDocument doc, {
    required Map<SmartFieldId, String> values,
    Map<String, String>? manualFields,
    String? targetElementId,
    bool resolveManualTokens = true,
  }) {
    final manual = manualFields ?? extractManualFields(doc);
    final serializedValues = <String, dynamic>{
      ...(doc.metadata[metadataKey] as Map<String, dynamic>? ?? const {}),
      for (final e in values.entries) e.key.name: e.value,
    };

    final pages = doc.pages.map((page) {
      final isContinuation = page.flowSourcePageId != null;
      var pageChanged = false;
      final elements = page.elements.map((el) {
        if (targetElementId != null && el.id != targetElementId) return el;
        if (el.type != ElementType.text) return el;
        // Managed body chunks & mirrored chrome are regenerated from their
        // source page; relocated tail elements stay editable on the last page.
        if (isContinuation &&
            el.metadata['flowManaged'] == true &&
            !_isRelocatedTail(el)) {
          return el;
        }
        final currentText = el.text;
        var nextText = currentText;
        final hasBinding =
            el.fieldKey != null && definitionForKey(el.fieldKey) != null;
        if (hasBinding) {
          nextText = composeElementText(el, values);
        }
        if (resolveManualTokens && nextText.contains('{{')) {
          nextText = resolveTokens(nextText, values, manual);
        }
        if (nextText == currentText) return el;
        pageChanged = true;
        return el.copyWith(text: nextText);
      }).toList();
      return pageChanged ? page.copyWith(elements: elements) : page;
    }).toList();

    return doc.copyWith(
      pages: pages,
      metadata: {
        ...doc.metadata,
        metadataKey: serializedValues,
        manualMetadataKey: manual,
      },
    );
  }

  /// Builds a human-readable summary of attached files for the `attachments`
  /// smart field.
  static String summarizeAttachments(OfficialDocument doc) {
    if (doc.attachments.isEmpty) return '';
    if (doc.attachments.length == 1) {
      final a = doc.attachments.first;
      return a.note.trim().isEmpty ? a.name : '${a.name} (${a.note.trim()})';
    }
    return doc.attachments
        .asMap()
        .entries
        .map((e) => '${e.key + 1}. ${e.value.name}')
        .join('\n');
  }
}
