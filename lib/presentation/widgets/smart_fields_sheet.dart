import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/diagnostics_service.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../domain/smart_fields.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/document/text_flow_engine.dart';
import '../../engine/persistence/project_repository.dart';

/// Smart quick-fill form for semantic letter fields plus free-form manual
/// custom fields (`{{token}}`), with live page-fit feedback for the body.
class SmartFieldsSheet extends StatefulWidget {
  final DocumentController controller;
  final ProjectRepository? repository;
  final DocElement? targetElement;
  final VoidCallback? onOpenPhraseBank;

  const SmartFieldsSheet({
    super.key,
    required this.controller,
    this.repository,
    this.targetElement,
    this.onOpenPhraseBank,
  });

  static Future<void> show(
    BuildContext context, {
    required DocumentController controller,
    ProjectRepository? repository,
    DocElement? targetElement,
    VoidCallback? onOpenPhraseBank,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SmartFieldsSheet(
        controller: controller,
        repository: repository,
        targetElement: targetElement,
        onOpenPhraseBank: onOpenPhraseBank,
      ),
    );
  }

  @override
  State<SmartFieldsSheet> createState() => _SmartFieldsSheetState();
}

class _SmartFieldsSheetState extends State<SmartFieldsSheet> {
  final Map<SmartFieldId, TextEditingController> _fieldControllers = {};
  final List<({TextEditingController key, TextEditingController value})>
      _manualRows = [];
  final TextEditingController _newKeyController = TextEditingController();
  final TextEditingController _newValueController = TextEditingController();

  late DocElement? _target;
  Timer? _fitDebounce;
  _BodyFitStatus? _fitStatus;
  String? _customKeyError;

  @override
  void initState() {
    super.initState();
    _target = widget.targetElement;
    final doc = widget.controller.document;
    final values = SmartFieldBinder.extractValues(doc);
    for (final def in SmartFieldBinder.definitions) {
      _fieldControllers[def.id] =
          TextEditingController(text: values[def.id] ?? '');
    }
    final manual = SmartFieldBinder.extractManualFields(doc);
    for (final entry in manual.entries) {
      _manualRows.add((
        key: TextEditingController(text: entry.key),
        value: TextEditingController(text: entry.value),
      ));
    }
    _fieldControllers[SmartFieldId.body]!.addListener(_scheduleFitCheck);
    _fieldControllers[SmartFieldId.greeting]!.addListener(_scheduleFitCheck);
    _fieldControllers[SmartFieldId.bodyOutro]!.addListener(_scheduleFitCheck);
    _scheduleFitCheck();
  }

  @override
  void dispose() {
    _fitDebounce?.cancel();
    for (final c in _fieldControllers.values) {
      c.dispose();
    }
    for (final row in _manualRows) {
      row.key.dispose();
      row.value.dispose();
    }
    _newKeyController.dispose();
    _newValueController.dispose();
    super.dispose();
  }

  DocElement? get _bodyElement {
    for (final page in widget.controller.document.pages) {
      if (page.flowSourcePageId != null) continue;
      for (final el in page.elements) {
        if (el.fieldKey == 'body') return el;
      }
    }
    return null;
  }

  void _scheduleFitCheck() {
    _fitDebounce?.cancel();
    _fitDebounce = Timer(const Duration(milliseconds: 140), _computeFitStatus);
  }

  void _computeFitStatus() {
    if (!mounted) return;
    final bodyEl = _bodyElement;
    if (bodyEl == null) {
      setState(() => _fitStatus = null);
      return;
    }
    final values = _currentValues();
    final composed = SmartFieldBinder.composeElementText(bodyEl, values);
    final needed = TextFlowEngine.measureTextHeightMm(bodyEl, composed);
    setState(() {
      _fitStatus = _BodyFitStatus(
        neededMm: needed,
        availableMm: bodyEl.height,
        autoFlow: widget.controller.document.autoTextFlow,
      );
    });
  }

  Map<SmartFieldId, String> _currentValues() => {
        for (final e in _fieldControllers.entries) e.key: e.value.text.trim(),
      };

  Map<String, String> _currentManualFields() {
    final result = <String, String>{};
    for (final row in _manualRows) {
      final key = row.key.text.trim();
      if (key.isNotEmpty) result[key] = row.value.text;
    }
    return result;
  }

  void _addManualRow() {
    final key = _newKeyController.text
        .trim()
        .replaceAll(RegExp(r'[{}]'), '')
        .trim();
    if (key.isEmpty) {
      setState(() => _customKeyError = 'اكتب اسم الحقل أولاً');
      return;
    }
    if (_currentManualFields().containsKey(key) ||
        SmartFieldId.values.any((f) => f.name == key)) {
      setState(() => _customKeyError = 'اسم الحقل مستخدم مسبقاً');
      return;
    }
    setState(() {
      _customKeyError = null;
      _manualRows.add((
        key: TextEditingController(text: key),
        value: TextEditingController(text: _newValueController.text),
      ));
      _newKeyController.clear();
      _newValueController.clear();
    });
  }

  Future<void> _saveDefaults() async {
    final repo = widget.repository;
    if (repo == null) return;
    final values = _currentValues();
    final defaults = <String, String>{
      for (final id in [
        SmartFieldId.signerTitle,
        SmartFieldId.signerName,
        SmartFieldId.ministry,
        SmartFieldId.ministryEn,
        SmartFieldId.directorate,
        SmartFieldId.greeting,
        SmartFieldId.closing,
        SmartFieldId.bodyOutro,
      ])
        if ((values[id] ?? '').isNotEmpty) id.name: values[id]!,
    };
    try {
      await repo.updateWorkspacePreference('smartFieldDefaults', defaults);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ القيم الافتراضية للتعبئة السريعة')),
      );
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('smart_fields.defaults', error, stack);
    }
  }

  Future<void> _loadDefaults() async {
    final repo = widget.repository;
    if (repo == null) return;
    try {
      final prefs = await repo.loadWorkspacePreferences();
      final raw = prefs['smartFieldDefaults'];
      if (raw is! Map) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('لا توجد قيم افتراضية محفوظة بعد')),
          );
        }
        return;
      }
      setState(() {
        for (final id in SmartFieldId.values) {
          final v = raw[id.name];
          if (v is String && v.isNotEmpty) {
            _fieldControllers[id]?.text = v;
          }
        }
      });
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('smart_fields.defaults', error, stack);
    }
  }

  void _apply() {
    final values = _currentValues();
    widget.controller.applySmartFields(
      values,
      manualFields: _currentManualFields(),
      targetElementId: _target?.id,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final width = MediaQuery.sizeOf(context).width;
    final sheetWidth = width > 760 ? 720.0 : width;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: sheetWidth, maxHeight: maxHeight),
        child: Material(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(colors),
              if (_target != null) _buildTargetBanner(colors),
              Flexible(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  children: [
                    _section(
                      title: 'بيانات الكتاب الأساسية',
                      icon: Icons.description_outlined,
                      initiallyExpanded: true,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _field(SmartFieldId.number)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _field(
                                SmartFieldId.date,
                                suffix: IconButton(
                                  tooltip: 'تاريخ اليوم',
                                  icon: const Icon(Icons.today_outlined, size: 19),
                                  onPressed: () {
                                    final sample = widget.controller.document.pages
                                        .first.elements
                                        .map((e) => e.text)
                                        .join(' ');
                                    final arabic =
                                        RegExp(r'[٠-٩]').hasMatch(sample);
                                    _fieldControllers[SmartFieldId.date]!.text =
                                        SmartFieldBinder.formatDate(
                                      DateTime.now(),
                                      arabicDigits: arabic,
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        _field(SmartFieldId.addressee),
                        _field(SmartFieldId.subject),
                      ],
                    ),
                    _section(
                      title: 'نص الكتاب',
                      icon: Icons.subject_outlined,
                      initiallyExpanded: true,
                      children: [
                        if (_fitStatus != null) _buildFitBanner(colors),
                        Row(
                          children: [
                            Expanded(child: _field(SmartFieldId.greeting)),
                            if (widget.onOpenPhraseBank != null) ...[
                              const SizedBox(width: 6),
                              Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: IconButton.filledTonal(
                                  tooltip: 'بنك العبارات الجاهزة',
                                  onPressed: widget.onOpenPhraseBank,
                                  icon: const Icon(Icons.format_quote_outlined),
                                ),
                              ),
                            ],
                          ],
                        ),
                        _field(SmartFieldId.body, minLines: 5, maxLines: 10),
                        _field(SmartFieldId.bodyOutro, minLines: 2, maxLines: 4),
                        _field(SmartFieldId.closing),
                      ],
                    ),
                    _section(
                      title: 'التوقيع والنسخ والمرفقات',
                      icon: Icons.draw_outlined,
                      initiallyExpanded: false,
                      children: [
                        Row(
                          children: [
                            Expanded(child: _field(SmartFieldId.signerTitle)),
                            const SizedBox(width: 10),
                            Expanded(child: _field(SmartFieldId.signerName)),
                          ],
                        ),
                        _field(SmartFieldId.cc, minLines: 2, maxLines: 5),
                        _field(
                          SmartFieldId.attachments,
                          minLines: 1,
                          maxLines: 4,
                          suffix: IconButton(
                            tooltip:
                                'مزامنة تلقائية من قائمة المرفقات (${widget.controller.document.attachments.length})',
                            icon: const Icon(Icons.sync_outlined, size: 19),
                            onPressed: () {
                              _fieldControllers[SmartFieldId.attachments]!.text =
                                  SmartFieldBinder.summarizeAttachments(
                                widget.controller.document,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    _section(
                      title: 'الترويسة والجهة',
                      icon: Icons.account_balance_outlined,
                      initiallyExpanded: false,
                      children: [
                        _field(SmartFieldId.ministry),
                        _field(SmartFieldId.ministryEn, ltr: true),
                        _field(SmartFieldId.directorate, minLines: 1, maxLines: 3),
                      ],
                    ),
                    _buildManualSection(colors),
                  ],
                ),
              ),
              const Divider(height: 1),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (widget.repository != null) ...[
                        TextButton.icon(
                          onPressed: _loadDefaults,
                          icon: const Icon(Icons.download_done_outlined, size: 18),
                          label: const Text('الافتراضيات'),
                        ),
                        TextButton.icon(
                          onPressed: _saveDefaults,
                          icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                          label: const Text('حفظ كافتراضي'),
                        ),
                      ],
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('إلغاء'),
                      ),
                      FilledButton.icon(
                        key: const ValueKey('apply-smart-fields-button'),
                        onPressed: _apply,
                        icon: const Icon(Icons.auto_fix_high, size: 18),
                        label: Text(
                          _target == null ? 'تطبيق التعبئة' : 'تطبيق على العنصر',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppThemeColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.auto_awesome_outlined, color: colors.primary),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'التعبئة الذكية السريعة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  'تُحدّث حقول القالب تلقائياً مع الحفاظ على البادئات والتحية والختام',
                  style: TextStyle(fontSize: 11.5),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'إغلاق',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _buildTargetBanner(AppThemeColors colors) {
    final el = _target!;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.my_location_outlined, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'وضع الملء اليدوي الموجّه: ${el.name}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _target = null),
            child: const Text('تطبيق على الكل', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildFitBanner(AppThemeColors colors) {
    final status = _fitStatus!;
    final fits = status.fits;
    final color = fits
        ? Colors.green.shade700
        : (status.autoFlow ? Colors.amber.shade800 : Colors.red.shade700);
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            fits
                ? Icons.check_circle_outline
                : (status.autoFlow
                    ? Icons.auto_stories_outlined
                    : Icons.warning_amber_outlined),
            size: 17,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              fits
                  ? 'النص مناسب لمساحة المتن في الصفحة الحالية'
                  : status.autoFlow
                      ? 'النص أطول من المساحة — سيتدفق تلقائياً إلى صفحات تكملة مع نقل التوقيع للصفحة الأخيرة'
                      : 'النص أطول من مساحة المتن وتدفق النص متوقف',
              style: TextStyle(fontSize: 11.5, color: color),
            ),
          ),
          if (!fits && !status.autoFlow)
            TextButton(
              onPressed: () {
                widget.controller.setAutoTextFlow(true);
                _computeFitStatus();
              },
              child: const Text('تفعيل', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _section({
    required String title,
    required IconData icon,
    required bool initiallyExpanded,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.appColors.border),
      ),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        leading: Icon(icon, size: 20),
        title: Text(
          title,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: children,
      ),
    );
  }

  Widget _field(
    SmartFieldId id, {
    int minLines = 1,
    int? maxLines = 1,
    Widget? suffix,
    bool ltr = false,
  }) {
    final def = SmartFieldBinder.definitions.firstWhere((d) => d.id == id);
    final multiline = def.multiline || minLines > 1;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextField(
        key: ValueKey('smart-field-${id.name}'),
        controller: _fieldControllers[id],
        minLines: multiline ? minLines : 1,
        maxLines: multiline ? (maxLines ?? 5) : 1,
        textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
        textAlign: ltr ? TextAlign.left : TextAlign.right,
        style: const TextStyle(fontSize: 13.5, height: 1.5),
        decoration: InputDecoration(
          labelText: def.labelAr,
          hintText: def.hintAr,
          isDense: true,
          border: const OutlineInputBorder(),
          suffixIcon: suffix,
        ),
      ),
    );
  }

  Widget _buildManualSection(AppThemeColors colors) {
    return _section(
      title: 'حقول يدوية مخصصة (${_manualRows.length})',
      icon: Icons.tune_outlined,
      initiallyExpanded: _target != null || _manualRows.isNotEmpty,
      children: [
        const SizedBox(height: 4),
        Text(
          'أنشئ أي حقل مخصص واكتب رمزه داخل أي نص بصيغة {{اسم_الحقل}} ليُملأ تلقائياً.',
          style: TextStyle(fontSize: 11.5, color: colors.secondaryText),
        ),
        for (var i = 0; i < _manualRows.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 130,
                  child: TextField(
                    controller: _manualRows[i].key,
                    readOnly: true,
                    style: const TextStyle(fontSize: 12.5),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                      labelText: 'الحقل',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _manualRows[i].value,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                      labelText: 'القيمة',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'نسخ الرمز {{${_manualRows[i].key.text}}}',
                  icon: const Icon(Icons.content_copy, size: 17),
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: '{{${_manualRows[i].key.text}}}'),
                    );
                  },
                ),
                IconButton(
                  tooltip: 'حذف الحقل',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () {
                    setState(() {
                      final removed = _manualRows.removeAt(i);
                      removed.key.dispose();
                      removed.value.dispose();
                    });
                  },
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 130,
                child: TextField(
                  key: const ValueKey('new-manual-field-key'),
                  controller: _newKeyController,
                  style: const TextStyle(fontSize: 12.5),
                  decoration: InputDecoration(
                    isDense: true,
                    border: const OutlineInputBorder(),
                    labelText: 'اسم الحقل',
                    hintText: 'مثال: اسم_الموظف',
                    errorText: _customKeyError,
                  ),
                  onSubmitted: (_) => _addManualRow(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _newValueController,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                    labelText: 'القيمة',
                  ),
                  onSubmitted: (_) => _addManualRow(),
                ),
              ),
              IconButton.filledTonal(
                key: const ValueKey('add-manual-field-button'),
                tooltip: 'إضافة الحقل',
                onPressed: _addManualRow,
                icon: const Icon(Icons.add, size: 19),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BodyFitStatus {
  final double neededMm;
  final double availableMm;
  final bool autoFlow;

  const _BodyFitStatus({
    required this.neededMm,
    required this.availableMm,
    required this.autoFlow,
  });

  bool get fits => neededMm <= availableMm + 0.15;
}
