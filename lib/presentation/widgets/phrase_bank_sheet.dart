import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../core/diagnostics_service.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../domain/phrase_bank.dart';
import '../../domain/smart_fields.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/persistence/project_repository.dart';
import 'package:collection/collection.dart';

/// Ready-made official correspondence phrase bank with custom user phrases,
/// persistent favourites, and caret / semantic-slot / element insertion.
class PhraseBankSheet extends StatefulWidget {
  final DocumentController controller;
  final ProjectRepository repository;
  final bool Function(String text)? insertAtCaret;
  final DocElement? selectedElement;

  const PhraseBankSheet({
    super.key,
    required this.controller,
    required this.repository,
    this.insertAtCaret,
    this.selectedElement,
  });

  static Future<void> show(
    BuildContext context, {
    required DocumentController controller,
    required ProjectRepository repository,
    bool Function(String text)? insertAtCaret,
    DocElement? selectedElement,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => PhraseBankSheet(
        controller: controller,
        repository: repository,
        insertAtCaret: insertAtCaret,
        selectedElement: selectedElement,
      ),
    );
  }

  @override
  State<PhraseBankSheet> createState() => _PhraseBankSheetState();
}

class _PhraseBankSheetState extends State<PhraseBankSheet> {
  static const _uuid = Uuid();
  final TextEditingController _searchController = TextEditingController();

  List<PhraseItem> _custom = [];
  Set<String> _favorites = {};
  PhraseCategory? _category;
  bool _favoritesOnly = false;
  String _query = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final custom = await widget.repository.loadCustomPhrases();
      final prefs = await widget.repository.loadWorkspacePreferences();
      if (!mounted) return;
      final favRaw = prefs['favoritePhraseIds'] as List<dynamic>? ?? const [];
      setState(() {
        _custom = custom;
        _favorites = favRaw.map((e) => e.toString()).toSet();
        _loading = false;
      });
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('phrase_bank.load', error, stack);
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _persistCustom() async {
    try {
      await widget.repository.saveCustomPhrases(_custom);
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('phrase_bank.save', error, stack);
    }
  }

  Future<void> _toggleFavorite(String id) async {
    setState(() {
      if (!_favorites.add(id)) _favorites.remove(id);
    });
    try {
      await widget.repository.updateWorkspacePreference(
        'favoritePhraseIds',
        _favorites.toList(),
      );
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('phrase_bank.fav', error, stack);
    }
  }

  String _resolve(String text) => SmartFieldBinder.resolveTokens(
        text,
        SmartFieldBinder.extractValues(widget.controller.document),
        SmartFieldBinder.extractManualFields(widget.controller.document),
      );

  void _insertPrimary(PhraseItem item) {
    final resolved = _resolve(item.text);
    if (widget.insertAtCaret != null && widget.insertAtCaret!(resolved)) {
      Navigator.of(context).pop();
      return;
    }
    final selected = widget.selectedElement;
    if (selected != null && selected.type == ElementType.text && !selected.locked) {
      widget.controller.insertPhrase(
        item,
        intoElementId: selected.id,
        append: item.category != PhraseCategory.greetings &&
            item.category != PhraseCategory.closings &&
            item.category != PhraseCategory.addressee,
      );
    } else {
      final slot = item.effectiveTargetField ?? SmartFieldId.body;
      widget.controller.insertPhrase(
        item,
        targetField: slot,
        append: slot == SmartFieldId.body || slot == SmartFieldId.cc,
      );
    }
    Navigator.of(context).pop();
  }

  void _insertIntoSlot(PhraseItem item, {required bool append}) {
    widget.controller.insertPhrase(
      item,
      targetField: item.effectiveTargetField ?? SmartFieldId.body,
      append: append,
    );
    Navigator.of(context).pop();
  }

  Future<void> _saveSelectedAsPhrase() async {
    final el = widget.selectedElement;
    if (el == null || el.text.trim().isEmpty) return;
    final def = SmartFieldBinder.definitionForKey(el.fieldKey);
    final created = await _openEditorDialog(
      initial: PhraseItem(
        id: _uuid.v4(),
        category: PhraseCategory.custom,
        title: el.name,
        text: el.text.trim(),
        isCustom: true,
        targetField: def?.id,
      ),
    );
    if (created == null) return;
    setState(() => _custom.insert(0, created));
    await _persistCustom();
  }

  Future<PhraseItem?> _openEditorDialog({required PhraseItem initial}) {
    return showDialog<PhraseItem>(
      context: context,
      builder: (_) => _PhraseEditDialog(initial: initial),
    );
  }

  Future<void> _createNew() async {
    final created = await _openEditorDialog(
      initial: PhraseItem(
        id: _uuid.v4(),
        category: PhraseCategory.custom,
        title: '',
        text: '',
        isCustom: true,
        targetField: SmartFieldId.body,
      ),
    );
    if (created == null) return;
    setState(() {
      _custom.insert(0, created);
      _category = PhraseCategory.custom;
      _favoritesOnly = false;
    });
    await _persistCustom();
  }

  Future<void> _editCustom(PhraseItem item) async {
    final updated = await _openEditorDialog(initial: item);
    if (updated == null) return;
    setState(() {
      final idx = _custom.indexWhere((e) => e.id == item.id);
      if (idx >= 0) _custom[idx] = updated;
    });
    await _persistCustom();
  }

  Future<void> _deleteCustom(PhraseItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف العبارة'),
        content: Text('هل تريد حذف "${item.title}" من عباراتك المحفوظة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _custom.removeWhere((e) => e.id == item.id));
    await _persistCustom();
  }

  Future<void> _duplicateToCustom(PhraseItem item) async {
    final copy = PhraseItem(
      id: _uuid.v4(),
      category: item.category,
      title: '${item.title} (نسخة معدلة)',
      text: item.text,
      isCustom: true,
      targetField: item.targetField,
    );
    final edited = await _openEditorDialog(initial: copy);
    if (edited == null) return;
    setState(() => _custom.insert(0, edited));
    await _persistCustom();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final size = MediaQuery.sizeOf(context);
    final items = PhraseBank.filter(
      customPhrases: _custom,
      query: _query,
      category: _category,
      favoriteIds: _favorites,
      favoritesOnly: _favoritesOnly,
    );
    final selected = widget.selectedElement;
    final hasSelectedText =
        selected != null && selected.type == ElementType.text && !selected.locked;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: size.width > 780 ? 740.0 : size.width,
          maxHeight: size.height * 0.88,
        ),
        child: Material(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    Icon(Icons.format_quote_outlined, color: colors.primary),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'بنك العبارات الرسمية الجاهزة',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (hasSelectedText)
                      TextButton.icon(
                        onPressed: _saveSelectedAsPhrase,
                        icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                        label: const Text(
                          'حفظ المحدد',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    FilledButton.tonalIcon(
                      key: const ValueKey('new-custom-phrase-button'),
                      onPressed: _createNew,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('عبارة جديدة', style: TextStyle(fontSize: 12)),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  key: const ValueKey('phrase-search-field'),
                  controller: _searchController,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText: 'ابحث في العبارات (تحية، إشارة، استعجال، خاتمة…)',
                    border: const OutlineInputBorder(),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                ),
              ),
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  children: [
                    _chip(
                      label: 'الكل',
                      icon: Icons.apps_outlined,
                      selected: _category == null && !_favoritesOnly,
                      onTap: () => setState(() {
                        _category = null;
                        _favoritesOnly = false;
                      }),
                    ),
                    _chip(
                      label: 'المفضلة (${_favorites.length})',
                      icon: Icons.star_outline,
                      selected: _favoritesOnly,
                      onTap: () => setState(() {
                        _favoritesOnly = !_favoritesOnly;
                        if (_favoritesOnly) _category = null;
                      }),
                    ),
                    for (final cat in PhraseCategory.values)
                      if (cat != PhraseCategory.custom || _custom.isNotEmpty)
                        _chip(
                          label: cat == PhraseCategory.custom
                              ? '${cat.labelAr} (${_custom.length})'
                              : cat.labelAr,
                          selected: _category == cat && !_favoritesOnly,
                          onTap: () => setState(() {
                            _category = cat;
                            _favoritesOnly = false;
                          }),
                        ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : items.isEmpty
                        ? Center(
                            child: Text(
                              'لا توجد عبارات مطابقة',
                              style: TextStyle(color: colors.secondaryText),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: items.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) => _buildCard(
                              items[index],
                              colors,
                              hasSelectedText,
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip({
    required String label,
    IconData? icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: FilterChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        avatar: icon == null ? null : Icon(icon, size: 15),
        selected: selected,
        onSelected: (_) => onTap(),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _buildCard(
    PhraseItem item,
    AppThemeColors colors,
    bool hasSelectedText,
  ) {
    final isFav = _favorites.contains(item.id);
    final slot = item.effectiveTargetField;
    final slotLabel = slot == null
        ? null
        : SmartFieldBinder.definitions
            .where((d) => d.id == slot)
            .map((d) => d.labelAr)
            .firstOrNull;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.subtleFill,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          slotLabel == null
                              ? item.category.labelAr
                              : '${item.category.labelAr} → $slotLabel',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: colors.secondaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    isFav ? Icons.star : Icons.star_outline,
                    size: 19,
                    color: isFav ? Colors.amber.shade700 : null,
                  ),
                  onPressed: () => _toggleFavorite(item.id),
                ),
                PopupMenuButton<String>(
                  tooltip: 'خيارات العبارة',
                  icon: const Icon(Icons.more_vert, size: 18),
                  onSelected: (action) {
                    switch (action) {
                      case 'replace':
                        _insertIntoSlot(item, append: false);
                      case 'body':
                        widget.controller.insertPhrase(
                          item,
                          targetField: SmartFieldId.body,
                          append: true,
                        );
                        Navigator.of(context).pop();
                      case 'element':
                        if (widget.selectedElement != null) {
                          widget.controller.insertPhrase(
                            item,
                            intoElementId: widget.selectedElement!.id,
                            append: false,
                          );
                          Navigator.of(context).pop();
                        }
                      case 'copy':
                        Clipboard.setData(ClipboardData(text: _resolve(item.text)));
                      case 'duplicate':
                        _duplicateToCustom(item);
                      case 'edit':
                        _editCustom(item);
                      case 'delete':
                        _deleteCustom(item);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'replace',
                      child: Text('استبدال الحقل المقترح'),
                    ),
                    const PopupMenuItem(
                      value: 'body',
                      child: Text('إلحاق بمتن الكتاب'),
                    ),
                    if (hasSelectedText)
                      const PopupMenuItem(
                        value: 'element',
                        child: Text('استبدال نص العنصر المحدد'),
                      ),
                    const PopupMenuItem(
                      value: 'copy',
                      child: Text('نسخ النص'),
                    ),
                    const PopupMenuItem(
                      value: 'duplicate',
                      child: Text('تعديل نسخة في عباراتي'),
                    ),
                    if (item.isCustom) ...[
                      const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                      const PopupMenuItem(value: 'delete', child: Text('حذف')),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            SelectableText(
              _resolve(item.text),
              style: const TextStyle(fontSize: 13, height: 1.65),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.tonalIcon(
                key: ValueKey('insert-phrase-${item.id}'),
                onPressed: () => _insertPrimary(item),
                icon: const Icon(Icons.input_outlined, size: 16),
                label: Text(
                  hasSelectedText
                      ? 'إدراج في المؤشر / العنصر'
                      : 'إدراج في الحقل',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhraseEditDialog extends StatefulWidget {
  final PhraseItem initial;

  const _PhraseEditDialog({required this.initial});

  @override
  State<_PhraseEditDialog> createState() => _PhraseEditDialogState();
}

class _PhraseEditDialogState extends State<_PhraseEditDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _textController;
  late PhraseCategory _category;
  SmartFieldId? _targetField;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initial.title);
    _textController = TextEditingController(text: widget.initial.text);
    _category = widget.initial.category;
    _targetField = widget.initial.targetField;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('حفظ عبارة في عباراتي'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const ValueKey('phrase-edit-title'),
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'عنوان مختصر للعبارة',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('phrase-edit-text'),
                controller: _textController,
                minLines: 4,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'نص العبارة (يمكن استخدام {{number}} و {{date}})',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<PhraseCategory>(
                value: _category,
                decoration: const InputDecoration(
                  labelText: 'التصنيف',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: PhraseCategory.values
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(c.labelAr, style: const TextStyle(fontSize: 13)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _category = v;
                    _targetField = v.suggestedField;
                  });
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _targetField?.name ?? 'auto',
                decoration: const InputDecoration(
                  labelText: 'الحقل المقترح عند الإدراج',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<String>(
                    value: 'auto',
                    child: Text('تلقائي حسب التصنيف', style: TextStyle(fontSize: 13)),
                  ),
                  ...SmartFieldBinder.definitions.map(
                    (d) => DropdownMenuItem<String>(
                      value: d.id.name,
                      child: Text(d.labelAr, style: const TextStyle(fontSize: 13)),
                    ),
                  ),
                ],
                onChanged: (v) {
                  setState(() {
                    _targetField = v == null || v == 'auto'
                        ? null
                        : SmartFieldId.values
                            .where((f) => f.name == v)
                            .firstOrNull;
                  });
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          key: const ValueKey('phrase-edit-save'),
          onPressed: () {
            final text = _textController.text.trim();
            if (text.isEmpty) return;
            final title = _titleController.text.trim();
            Navigator.of(context).pop(
              widget.initial.copyWith(
                title: title.isEmpty
                    ? (text.length > 28 ? '${text.substring(0, 28)}…' : text)
                    : title,
                text: text,
                category: _category,
                targetField: _targetField,
                clearTargetField: _targetField == null,
                isCustom: true,
              ),
            );
          },
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
