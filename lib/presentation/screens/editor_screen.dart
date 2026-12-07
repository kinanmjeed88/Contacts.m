import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import 'package:collection/collection.dart';
import '../../core/diagnostics_service.dart';
import '../../core/theme.dart';
import '../../core/theme_controller.dart';
import '../../domain/document_models.dart';
import '../../domain/phrase_bank.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/persistence/project_repository.dart';
import '../../engine/rendering/document_renderer.dart';
import '../../engine/search/global_search_service.dart';
import '../../engine/templates/ministry_catalog.dart';
import '../../engine/templates/template_engine.dart';
import '../widgets/attachments_sheet.dart';
import '../widgets/backup_section.dart';
import '../widgets/diagnostics_sheet.dart';
import '../widgets/editor_canvas.dart';
import '../widgets/editor_shortcuts.dart';
import '../widgets/element_properties_toolbar.dart';
import '../widgets/export_dialog.dart';
import '../widgets/frame_picker_dialog.dart';
import '../widgets/global_search_palette.dart';
import '../widgets/inspector_panel.dart';
import '../widgets/layers_sheet.dart';
import '../widgets/multi_selection_toolbar.dart';
import '../widgets/official_logo_picker.dart';
import '../widgets/phrase_bank_sheet.dart';
import '../widgets/smart_fields_sheet.dart';
import '../widgets/table_editing_bar.dart';
import '../widgets/text_formatting_toolbar.dart';

class EditorScreen extends StatefulWidget {
  final OfficialDocument initialDocument;
  final ProjectRepository repository;
  final bool enableAutoSave;
  final int? initialRevealPageIndex;
  final String? initialRevealElementId;
  final bool openAttachmentsOnStart;

  const EditorScreen({
    super.key,
    required this.initialDocument,
    required this.repository,
    this.enableAutoSave = true,
    this.initialRevealPageIndex,
    this.initialRevealElementId,
    this.openAttachmentsOnStart = false,
  });

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final DocumentController _controller;
  final GlobalKey<EditorCanvasState> _canvasKey = GlobalKey<EditorCanvasState>();
  final GlobalSearchController _searchController = GlobalSearchController();
  Timer? _autoSaveTimer;
  String _statusText = 'جاهز للتحرير';
  bool _wasFocusMode = false;
  bool _searchIndexDirty = true;
  List<OfficialDocument> _cachedProjects = const [];
  List<OfficialTemplate> _cachedTemplates = const [];
  List<PhraseItem> _cachedPhrases = const [];
  int? _pendingRevealPage;
  String? _pendingRevealElementId;

  @override
  void initState() {
    super.initState();
    _controller = DocumentController(widget.initialDocument);
    _controller.addListener(_onControllerChanged);
    if (widget.initialRevealPageIndex != null) {
      _controller.selectPage(widget.initialRevealPageIndex!);
    }
    if (widget.initialRevealElementId != null) {
      _pendingRevealPage = widget.initialRevealPageIndex ?? 0;
      _pendingRevealElementId = widget.initialRevealElementId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _flushPendingReveal();
      });
    }
    if (widget.openAttachmentsOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_openAttachments());
      });
    }
    _preloadCurrentPage();
    unawaited(_loadSearchCorpus());
    if (widget.enableAutoSave) {
      _autoSaveTimer = Timer.periodic(
        const Duration(seconds: 25),
        (_) => _autoSaveIfDirty(),
      );
    }
  }

  Future<void> _loadSearchCorpus() async {
    try {
      final projects = await widget.repository.listProjects();
      final customTemplates = await widget.repository.listCustomTemplates();
      final phrases = await widget.repository.loadCustomPhrases();
      if (!mounted) return;
      _cachedProjects = projects;
      _cachedTemplates = [
        ...customTemplates,
        ...TemplateEngine.builtInTemplates(),
      ];
      _cachedPhrases = phrases;
      _rebuildSearchIndex();
    } catch (error, stack) {
      DiagnosticsService.instance
          .captureError('editor.searchCorpus', error, stack);
    }
  }

  void _rebuildSearchIndex() {
    _searchController.updateIndex(
      projects: _cachedProjects,
      templates: _cachedTemplates,
      customPhrases: _cachedPhrases,
      activeDocument: _controller.document,
    );
    _searchIndexDirty = false;
  }

  Future<void> _preloadCurrentPage() async {
    await DocumentRenderer.preloadPageImages(_controller.activePage);
    if (mounted) setState(() {});
  }

  void _onControllerChanged() {
    if (!mounted) return;
    if (_controller.isDirty) _searchIndexDirty = true;
    if (_controller.focusMode != _wasFocusMode) {
      _wasFocusMode = _controller.focusMode;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _canvasKey.currentState?.fitToPage(widthOnly: _controller.focusMode);
        }
      });
    }
    setState(() {});
    _flushPendingReveal();
  }

  void _flushPendingReveal() {
    final elementId = _pendingRevealElementId;
    final pageIndex = _pendingRevealPage;
    if (elementId == null || pageIndex == null) return;
    _pendingRevealElementId = null;
    _pendingRevealPage = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.selectPage(pageIndex);
      _controller.selectElement(elementId);
      _canvasKey.currentState?.revealElement(elementId);
    });
  }

  Future<void> _autoSaveIfDirty() async {
    if (!_controller.isDirty) return;
    if (_controller.editingElementId != null) _controller.stopEditingText();
    try {
      await widget.repository.saveProject(_controller.document);
      _controller.markSaved();
      if (mounted) {
        setState(() => _statusText = 'تم الحفظ التلقائي بنجاح');
      }
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('editor.autosave', error, stack);
    }
  }

  Future<void> _saveNow() async {
    if (_controller.editingElementId != null) _controller.stopEditingText();
    try {
      await widget.repository.saveProject(_controller.document);
      _controller.markSaved();
      if (mounted) {
        setState(() => _statusText = 'تم حفظ المشروع بنجاح');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ المشروع بأمان')),
        );
      }
    } catch (e, stack) {
      DiagnosticsService.instance.captureError('editor.save', e, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل الحفظ: $e')),
        );
      }
    }
  }

  Future<void> _saveAsTemplate() async {
    final nameCtrl = TextEditingController(
      text: 'قالب ${_controller.document.name}',
    );
    final catCtrl = TextEditingController(text: 'قوالبي');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حفظ كقالب رسمي مستقل'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'اسم القالب'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: catCtrl,
              decoration: const InputDecoration(labelText: 'التصنيف / الجهة'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حفظ القالب'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final meta = _controller.document.metadata;
      final ministryId = meta['ministryId'] as String?;
      final spec = IraqiMinistryCatalog.byId(ministryId);
      final tpl = OfficialTemplate(
        id: const Uuid().v4(),
        name: nameCtrl.text.trim().isEmpty
            ? 'قالب مخصص'
            : nameCtrl.text.trim(),
        category: catCtrl.text.trim().isEmpty ? 'قوالبي' : catCtrl.text.trim(),
        description: 'قالب رسمي محفوظ من قبل المستخدم',
        isBuiltIn: false,
        ministryId: ministryId,
        ministryNameAr: spec?.nameAr,
        directorateName: meta['directorateName'] as String?,
        document: _controller.document,
      );
      await widget.repository.saveCustomTemplate(tpl);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حفظ القالب "${tpl.name}" بنجاح')),
        );
      }
    }
  }

  Future<void> _pickAndInsertImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        dialogTitle: 'اختر شعاراً أو ختماً أو توقيعاً أو صورة',
      );
      if (result == null || result.files.single.path == null) return;
      final path = result.files.single.path!;
      final asset = await widget.repository.importAsset(
        path,
        name: result.files.single.name,
        category: 'صور وشعارات',
      );
      await DocumentRenderer.loadImage(asset.filePath, isBundled: false);
      _controller.addImageElement(
        imagePath: asset.filePath,
        isBundledAsset: false,
        assetId: asset.id,
        name: asset.name,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر استيراد الصورة: $e')),
        );
      }
    }
  }

  Future<void> _pickAndInsertOfficialLogo() async {
    final logo = await OfficialLogoPickerDialog.show(context);
    if (logo == null || !mounted) return;
    await DocumentRenderer.loadImage(logo.assetPath, isBundled: true);
    if (!mounted) return;

    final selected = _controller.primarySelectedElement;
    if (selected != null &&
        selected.type == ElementType.image &&
        !selected.locked) {
      // Replace the selected logo/watermark in place while preserving geometry.
      _controller.updateElement(
        selected.copyWith(
          name: logo.nameAr,
          imagePath: logo.assetPath,
          isBundledAsset: true,
          assetId: null,
        ),
      );
      setState(() => _statusText = 'تم استبدال الشعار بـ ${logo.nameAr}');
    } else {
      final el = _controller.addImageElement(
        imagePath: logo.assetPath,
        isBundledAsset: true,
        name: logo.nameAr,
        x: 164,
        y: 16,
        width: 24,
        height: 26,
      );
      // Tag header-placed logos so directorate switching recognises them.
      if (el.y < 45) {
        _controller.updateElement(el.copyWith(fieldKey: 'ministry_logo'));
      }
      setState(() => _statusText = 'تم إدراج ${logo.nameAr}');
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.account_balance_outlined,
                  color: AppTheme.accentGold),
              title: const Text('الشعارات الرسمية العراقية'),
              subtitle: Text(
                _controller.primarySelectedElement?.type == ElementType.image
                    ? 'استبدال الصورة المحددة بشعار وزارة أو نسر الجمهورية'
                    : 'إدراج شعار وزارة أو هيئة أو نسر الجمهورية (دون إنترنت)',
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickAndInsertOfficialLogo();
              },
            ),
            ListTile(
              leading: const Icon(Icons.upload_file_outlined),
              title: const Text('استيراد صورة من الجهاز'),
              subtitle: const Text('شعار مخصص، ختم، توقيع أو صورة مرفقة'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickAndInsertImage();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showDirectorateSwitcher() {
    final ministryId = _controller.document.metadata['ministryId'] as String?;
    final spec = IraqiMinistryCatalog.byId(ministryId);
    if (spec == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('هذا الكتاب غير مرتبط بوزارة من الدليل الوزاري.'),
        ),
      );
      return;
    }
    final currentDirId =
        _controller.document.metadata['directorateId'] as String?;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 12),
            children: [
              ListTile(
                leading: Image.asset(
                  spec.logoAsset,
                  width: 34,
                  height: 34,
                  fit: BoxFit.contain,
                ),
                title: Text(
                  'إصدار الكتاب باسم تشكيلات ${spec.nameAr}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  'يُحدَّث عنوان الجهة العربي والإنجليزي والتذييل فوراً في الصفحة الحالية',
                ),
              ),
              const Divider(height: 1),
              RadioListTile<String>(
                value: 'hq',
                groupValue: currentDirId ?? 'hq',
                title: Text('مركز ${spec.isMinistry ? 'الوزارة' : 'الهيئة'}'),
                subtitle: Text(spec.nameAr),
                onChanged: (_) {
                  Navigator.of(ctx).pop();
                  _applyDirectorateChoice(spec, null);
                },
              ),
              for (final d in spec.directorates)
                RadioListTile<String>(
                  value: d.id,
                  groupValue: currentDirId ?? 'hq',
                  title: Text(d.nameAr),
                  subtitle: Text('${d.nameEn} • ${d.headTitleAr}'),
                  onChanged: (_) {
                    Navigator.of(ctx).pop();
                    _applyDirectorateChoice(spec, d);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _applyDirectorateChoice(
    IraqiMinistrySpec spec,
    IraqiDirectorateSpec? d,
  ) {
    final arHeader = d == null
        ? 'جمهورية العراق\n${spec.nameAr}'
        : 'جمهورية العراق\n${spec.nameAr}\n${d.nameAr}';
    final enHeader = d == null
        ? 'Republic of Iraq\n${spec.nameEn}'
        : 'Republic of Iraq\n${spec.nameEn}\n${d.nameEn}';
    final footer =
        '${d == null ? 'بغداد - جمهورية العراق' : 'بغداد - ${d.nameAr}'}  •  '
        'البريد الرسمي: info@${spec.domain}  •  ${spec.website}';

    _controller.applyDirectorateHeader(
      directorateId: d?.id ?? 'hq',
      directorateAr: arHeader,
      directorateLabelAr: d?.nameAr ?? spec.nameAr,
      headerEn: enHeader,
      footerText: footer,
    );
    setState(() {
      _statusText = d == null
          ? 'تم اعتماد ترويسة مركز ${spec.nameAr}'
          : 'تم اعتماد ترويسة ${d.nameAr}';
    });
  }

  Future<void> _addTable() async {
    _controller.addTableElement();
  }

  Future<void> _renameDialog() async {
    final ctrl = TextEditingController(text: _controller.document.name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة تسمية الكتاب'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'عنوان المشروع'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (ok == true) {
      _controller.renameDocument(ctrl.text);
    }
  }

  void _openExport() {
    if (_controller.editingElementId != null) _controller.stopEditingText();
    showDialog<void>(
      context: context,
      builder: (_) => ExportDialog(
        document: _controller.document,
        activePageIndex: _controller.activePageIndex,
      ),
    );
  }

  Future<void> _openSmartFields({DocElement? targetElement}) async {
    if (_controller.editingElementId != null) _controller.stopEditingText();
    await SmartFieldsSheet.show(
      context,
      controller: _controller,
      repository: widget.repository,
      targetElement: targetElement,
      onOpenPhraseBank: _openPhraseBank,
    );
  }

  Future<void> _openPhraseBank() async {
    await PhraseBankSheet.show(
      context,
      controller: _controller,
      repository: widget.repository,
      insertAtCaret: _canvasKey.currentState?.insertTextAtCaret,
      selectedElement: _controller.primarySelectedElement,
    );
    _canvasKey.currentState?.restoreEditorFocus();
  }

  Future<void> _openAttachments() async {
    if (_controller.editingElementId != null) _controller.stopEditingText();
    await AttachmentsSheet.show(
      context,
      controller: _controller,
      repository: widget.repository,
      onChanged: () => setState(() => _statusText = 'تم تحديث المرفقات'),
    );
  }

  Future<void> _openGlobalSearch({bool documentOnly = false}) async {
    if (_controller.editingElementId != null) _controller.stopEditingText();
    if (_searchIndexDirty) _rebuildSearchIndex();
    await GlobalSearchPalette.show(
      context,
      controller: _searchController,
      initialScope:
          documentOnly ? SearchScope.elements : SearchScope.all,
      inEditor: true,
      onSelected: _onSearchHit,
    );
  }

  Future<void> _onSearchHit(GlobalSearchHit hit) async {
    switch (hit.kind) {
      case SearchResultKind.element:
        final pageIndex = hit.pageIndex ?? 0;
        final elementId = hit.elementId;
        if (elementId == null) return;
        final el = _controller.document.pages
            .expand((p) => p.elements)
            .where((e) => e.id == elementId)
            .firstOrNull;
        if (el != null && el.type == ElementType.text && el.fieldKey != null) {
          await _openSmartFields(targetElement: el);
          _pendingRevealPage = pageIndex;
          _pendingRevealElementId = elementId;
          _flushPendingReveal();
        } else {
          _controller.selectPage(pageIndex);
          _controller.selectElement(elementId);
          await Future<void>.delayed(const Duration(milliseconds: 20));
          if (mounted) _canvasKey.currentState?.revealElement(elementId);
        }
      case SearchResultKind.project:
        final projectId = hit.projectId;
        if (projectId == null || projectId == _controller.document.id) {
          await _openSmartFields();
          return;
        }
        if (_controller.isDirty) await _autoSaveIfDirty();
        try {
          final loaded = await widget.repository.loadProject(projectId);
          if (loaded != null && mounted) {
            await Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => EditorScreen(
                  initialDocument: loaded,
                  repository: widget.repository,
                  enableAutoSave: widget.enableAutoSave,
                ),
              ),
            );
          }
        } catch (error, stack) {
          DiagnosticsService.instance
              .captureError('search.openProject', error, stack);
        }
      case SearchResultKind.template:
        final templateId = hit.id;
        final tpl = _cachedTemplates.where((t) => t.id == templateId).firstOrNull;
        if (tpl != null && mounted) {
          final created = TemplateEngine.instantiateTemplate(tpl);
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => EditorScreen(
                initialDocument: created,
                repository: widget.repository,
                enableAutoSave: widget.enableAutoSave,
              ),
            ),
          );
        }
      case SearchResultKind.phrase:
        final phrase = hit.phrase ??
            PhraseBank.filter(customPhrases: _cachedPhrases)
                .where((p) => p.id == hit.id)
                .firstOrNull;
        if (phrase != null) {
          final handled =
              _canvasKey.currentState?.insertTextAtCaret(phrase.text) ?? false;
          if (!handled) {
            _controller.insertPhrase(phrase);
          }
        }
      case SearchResultKind.attachment:
        await _openAttachments();
    }
  }

  void _onMoreAction(String action) {
    switch (action) {
      case 'save_template':
        unawaited(_saveAsTemplate());
      case 'layers':
        _showLayersSheet();
      case 'toggle_focus':
        _controller.toggleFocusMode();
      case 'search':
        unawaited(_openGlobalSearch());
      case 'backup':
        unawaited(_backupCurrentThenAll());
      case 'restore':
        unawaited(_restoreBackup());
      case 'shortcuts':
        unawaited(_showShortcutsDialog());
      case 'diagnostics':
        unawaited(DiagnosticsSheet.show(context));
    }
  }

  Future<void> _backupCurrentThenAll() async {
    await _saveNow();
    if (!mounted) return;
    await BackupActions.createBackup(
      context,
      repository: widget.repository,
      placement: ExportPlacement.saveAs,
      themeController: ThemeController.instance,
    );
  }

  Future<void> _restoreBackup() async {
    final restored = await BackupActions.restoreBackup(
      context,
      repository: widget.repository,
      themeController: ThemeController.instance,
    );
    if (!restored || !mounted) return;
    try {
      final fresh =
          await widget.repository.loadProject(_controller.document.id);
      if (fresh != null && mounted) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => EditorScreen(
              initialDocument: fresh,
              repository: widget.repository,
              enableAutoSave: widget.enableAutoSave,
            ),
          ),
        );
      }
    } catch (error, stack) {
      DiagnosticsService.instance
          .captureError('backup.reloadEditor', error, stack);
    }
  }

  Future<void> _showShortcutsDialog() {
    const rows = <(String, String)>[
      ('Ctrl / ⌘ + S', 'حفظ المشروع الحالي'),
      ('Ctrl / ⌘ + E', 'تصدير PDF / PNG / JPEG'),
      ('Ctrl / ⌘ + K', 'البحث الشامل في الكل'),
      ('Ctrl / ⌘ + F', 'البحث في عناصر الوثيقة الحالية'),
      ('Ctrl / ⌘ + M', 'التعبئة الذكية السريعة'),
      ('Ctrl / ⌘ + B', 'فتح بنك العبارات الجاهزة'),
      ('F11', 'تبديل وضع التركيز'),
      ('Ctrl / ⌘ + A', 'تحديد كل عناصر الصفحة (غير المقفلة)'),
      ('Ctrl / ⌘ + Z / Shift+Z / Y', 'تراجع / إعادة'),
      ('Ctrl / ⌘ + C / X / V', 'نسخ / قص / لصق (يدعم النص من خارج التطبيق)'),
      ('Ctrl / ⌘ + D', 'تكرار العناصر المحددة'),
      ('Ctrl / ⌘ + G / Shift+G', 'تجميع / فك التجميع'),
      ('الأسهم', 'تحريك 1 مم • Shift: 5 مم • Alt: 0.2 مم'),
      ('Delete / Backspace', 'حذف العناصر المحددة'),
      ('V / H / Esc', 'أداة التحديد / اليد / إلغاء التحديد والخروج من التركيز'),
      ('سحب بالفأرة على الورق الفارغ', 'تحديد متعدد بمربع تحديد'),
      ('Ctrl أو Shift + نقر', 'إضافة أو إزالة عنصر من التحديد'),
    ];
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('دليل اختصارات لوحة المفاتيح'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (keyCombo, desc) in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: context.appColors.subtleFill,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            keyCombo,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(desc, style: const TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('حسناً'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _searchController.dispose();
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  bool get _isWide => MediaQuery.of(context).size.width >= 960;

  @override
  Widget build(BuildContext context) {
    final selected = _controller.primarySelectedElement;
    final colors = context.appColors;
    final isWide = _isWide;

    final focus = _controller.focusMode;
    final multiSelected = _controller.selectedIds.length > 1;

    return Shortcuts(
        shortcuts: <ShortcutActivator, Intent>{
          ...buildPrimaryModifierShortcuts(
            (key, {shift = false}) {
              if (key == LogicalKeyboardKey.keyS) return const EditorSaveIntent();
              if (key == LogicalKeyboardKey.keyE) {
                return const EditorExportIntent();
              }
              if (key == LogicalKeyboardKey.keyK) {
                return const EditorGlobalSearchIntent();
              }
              if (key == LogicalKeyboardKey.keyF) {
                return const EditorDocumentSearchIntent();
              }
              if (key == LogicalKeyboardKey.keyM) {
                return const EditorQuickFillIntent();
              }
              return const EditorPhraseBankIntent();
            },
            const [
              LogicalKeyboardKey.keyS,
              LogicalKeyboardKey.keyE,
              LogicalKeyboardKey.keyK,
              LogicalKeyboardKey.keyF,
              LogicalKeyboardKey.keyM,
              LogicalKeyboardKey.keyB,
            ],
          ),
          const SingleActivator(LogicalKeyboardKey.f11):
              const EditorToggleFocusIntent(),
        },
        child: Actions(
          actions: {
            EditorSaveIntent: CallbackAction<EditorSaveIntent>(
              onInvoke: (_) {
                unawaited(_saveNow());
                return null;
              },
            ),
            EditorExportIntent: CallbackAction<EditorExportIntent>(
              onInvoke: (_) {
                _openExport();
                return null;
              },
            ),
            EditorGlobalSearchIntent: CallbackAction<EditorGlobalSearchIntent>(
              onInvoke: (_) {
                _openGlobalSearch();
                return null;
              },
            ),
            EditorDocumentSearchIntent:
                CallbackAction<EditorDocumentSearchIntent>(
              onInvoke: (_) {
                _openGlobalSearch(documentOnly: true);
                return null;
              },
            ),
            EditorQuickFillIntent: CallbackAction<EditorQuickFillIntent>(
              onInvoke: (_) {
                if (selected != null && !isTextInputFocused()) {
                  unawaited(_openSmartFields(targetElement: selected));
                } else {
                  unawaited(_openSmartFields());
                }
                return null;
              },
            ),
            EditorPhraseBankIntent: CallbackAction<EditorPhraseBankIntent>(
              onInvoke: (_) {
                unawaited(_openPhraseBank());
                return null;
              },
            ),
            EditorToggleFocusIntent: CallbackAction<EditorToggleFocusIntent>(
              onInvoke: (_) {
                _controller.toggleFocusMode();
                return null;
              },
            ),
          },
          child: Focus(
            child: Scaffold(
              appBar: focus
                  ? null
                  : AppBar(
                      title: InkWell(
                        onTap: _renameDialog,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                _controller.document.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                            if (_controller.isDirty)
                              const Padding(
                                padding: EdgeInsets.only(right: 6),
                                child: Text(
                                  '•',
                                  style: TextStyle(color: AppTheme.accentGold),
                                ),
                              ),
                          ],
                        ),
                      ),
                      actions: [
                        IconButton(
                          icon: const Icon(Icons.undo),
                          tooltip: 'تراجع (Undo)',
                          onPressed:
                              _controller.canUndo ? _controller.undo : null,
                        ),
                        IconButton(
                          icon: const Icon(Icons.redo),
                          tooltip: 'إعادة (Redo)',
                          onPressed:
                              _controller.canRedo ? _controller.redo : null,
                        ),
                        IconButton(
                          icon: const Icon(Icons.save_outlined),
                          tooltip: 'حفظ المشروع (Ctrl+S)',
                          onPressed: _saveNow,
                        ),
                        if (MediaQuery.sizeOf(context).width >= 900) ...[
                          IconButton(
                            icon: const Icon(Icons.bookmark_add_outlined),
                            tooltip: 'حفظ كقالب',
                            onPressed: _saveAsTemplate,
                          ),
                          // Wide bars keep a dedicated layers shortcut; narrow
                          // bars expose it inside the overflow menu instead.
                          IconButton(
                            icon: const Icon(Icons.layers_outlined),
                            tooltip: 'الطبقات',
                            onPressed: _showLayersSheet,
                          ),
                        ],
                        // Properties remain directly reachable at every width.
                        IconButton(
                          icon: const Icon(Icons.tune),
                          tooltip: 'الخصائص والطبقات',
                          onPressed: () => _showInspector(context, initialTab: 0),
                        ),
                        if (MediaQuery.sizeOf(context).width >= 900)
                          IconButton(
                            icon: const Icon(Icons.center_focus_strong_outlined),
                            tooltip: 'وضع التركيز (F11)',
                            onPressed: _controller.toggleFocusMode,
                          ),
                        IconButton(
                          icon: const Icon(Icons.file_download_outlined),
                          tooltip: 'تصدير / طباعة (Ctrl+E)',
                          onPressed: _openExport,
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'المزيد',
                          icon: const Icon(Icons.more_vert),
                          onSelected: _onMoreAction,
                          itemBuilder: (_) => [
                            if (MediaQuery.sizeOf(context).width < 900) ...[
                              const PopupMenuItem(
                                value: 'save_template',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(Icons.bookmark_add_outlined),
                                  title: Text('حفظ كقالب'),
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'layers',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(Icons.layers_outlined),
                                  title: Text('الطبقات'),
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'toggle_focus',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.center_focus_strong_outlined,
                                  ),
                                  title: Text('وضع التركيز (F11)'),
                                ),
                              ),
                              const PopupMenuDivider(),
                            ],
                            const PopupMenuItem(
                              value: 'search',
                              child: ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.search),
                                title: Text('بحث شامل (Ctrl+K)'),
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'backup',
                              child: ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.backup_outlined),
                                title: Text('نسخة احتياطية شاملة'),
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'restore',
                              child: ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.restore_outlined),
                                title: Text('استعادة نسخة احتياطية'),
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'shortcuts',
                              child: ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.keyboard_outlined),
                                title: Text('دليل الاختصارات'),
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'diagnostics',
                              child: ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.bug_report_outlined),
                                title: Text('سجل التشخيص والدعم'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
              body: Column(
                children: [
                  if (focus) _buildFocusModeHeader(),
                  // Secondary Quick Tools Strip
                  if (!focus) ...[
                    _buildQuickToolsBar(),
                    const Divider(height: 1),
                  ],

                  // Contextual bars: multi-select, text, table, generic properties.
                  if (!focus && multiSelected) ...[
                    MultiSelectionToolbar(
                      controller: _controller,
                      onOpenInspector: () => _showInspector(context),
                    ),
                    const Divider(height: 1),
                  ] else if (!focus &&
                      selected != null &&
                      _controller.editingElementId == null) ...[
                    if (selected.type == ElementType.text)
                      TextFormattingToolbar(
                        controller: _controller,
                        element: selected,
                      )
                    else if (selected.type == ElementType.table)
                      TableEditingBar(controller: _controller, table: selected)
                    else
                      ElementPropertiesToolbar(
                        controller: _controller,
                        element: selected,
                        onOpenInspector: () =>
                            _showInspector(context, initialTab: 0),
                      ),
                    const Divider(height: 1),
                  ],

                  // Main Workspace
                  Expanded(
                    child: Row(
                      children: [
                        // Tools Rail
                        if (!focus) ...[
                          _buildElementToolbox(),
                          const VerticalDivider(width: 1),
                        ],

                        // Central Live Visual Canvas
                        Expanded(
                          child: EditorCanvas(
                            key: _canvasKey,
                            controller: _controller,
                          ),
                        ),

                        // Docked Inspector on Desktop
                        if (isWide && !focus) ...[
                          const VerticalDivider(width: 1),
                          SizedBox(
                            width: 300,
                            child: InspectorPanel(controller: _controller),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Pages & Zoom Status Bar
                  if (!focus) ...[
                    const Divider(height: 1),
                    _buildBottomBar(),
                  ],
                ],
              ),
              floatingActionButton: isWide && !focus
                  ? FloatingActionButton.extended(
                      onPressed: _showNewElementSheet,
                      tooltip: 'إضافة عنصر جديد',
                      backgroundColor: colors.accent,
                      foregroundColor: Colors.white,
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة عنصر'),
                    )
                  : null,
            ),
          ),
        ),
      );
  }

  Widget _buildFocusModeHeader() {
    final colors = context.appColors;
    final pages = _controller.document.pages;
    return Container(
      key: const ValueKey('focus-mode-bar'),
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.toolbar,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Icon(Icons.self_improvement_outlined, size: 18, color: colors.primary),
            const SizedBox(width: 6),
            const Text(
              'وضع التركيز',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 12),
            if (pages.length > 1) ...[
              IconButton(
                tooltip: 'الصفحة السابقة',
                visualDensity: VisualDensity.compact,
                onPressed: _controller.activePageIndex > 0
                    ? () => _controller.selectPage(_controller.activePageIndex - 1)
                    : null,
                icon: const Icon(Icons.chevron_right, size: 20),
              ),
              Text(
                'صفحة ${_controller.activePageIndex + 1} من ${pages.length}',
                style: const TextStyle(fontSize: 12),
              ),
              IconButton(
                tooltip: 'الصفحة التالية',
                visualDensity: VisualDensity.compact,
                onPressed: _controller.activePageIndex < pages.length - 1
                    ? () => _controller.selectPage(_controller.activePageIndex + 1)
                    : null,
                icon: const Icon(Icons.chevron_left, size: 20),
              ),
            ],
            const Spacer(),
            TextButton.icon(
              onPressed: () => unawaited(_openPhraseBank()),
              icon: const Icon(Icons.format_quote_outlined, size: 16),
              label: const Text('العبارات', style: TextStyle(fontSize: 12)),
            ),
            FilterChip(
              label: const Text('تعتيم المقاطع غير المتن', style: TextStyle(fontSize: 11)),
              selected: _controller.focusDimsNonBody,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => _controller.setFocusDimsNonBody(!_controller.focusDimsNonBody),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'ملاءمة الصفحة',
              visualDensity: VisualDensity.compact,
              onPressed: () => _canvasKey.currentState?.fitToPage(widthOnly: true),
              icon: const Icon(Icons.fit_screen_outlined, size: 19),
            ),
            IconButton(
              tooltip: 'حفظ (Ctrl+S)',
              visualDensity: VisualDensity.compact,
              onPressed: _saveNow,
              icon: const Icon(Icons.save_outlined, size: 19),
            ),
            IconButton(
              tooltip: 'تصدير',
              visualDensity: VisualDensity.compact,
              onPressed: _openExport,
              icon: const Icon(Icons.file_download_outlined, size: 19),
            ),
            TextButton.icon(
              key: const ValueKey('exit-focus-mode-button'),
              onPressed: _controller.toggleFocusMode,
              icon: const Icon(Icons.close_fullscreen, size: 16),
              label: const Text('إنهاء (Esc)', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ sheets/dialogs

  void _showLayersSheet() {
    LayersSheet.show(context, _controller);
  }

  void _showInspector(BuildContext context, {int initialTab = 0}) {
    // The layers button in the app bar is the single, always-visible entry
    // point; the properties tab is reachable from the toolbar button below.
    if (initialTab == 1) {
      _showLayersSheet();
      return;
    }
    if (_isWide) {
      // Desktop already docks the inspector, nothing to open.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لوحة الخصائص معروضة على يمين المحرر.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: InspectorPanel(
          controller: _controller,
          initialTab: initialTab,
        ),
      ),
    );
  }

  Future<void> _showNewElementSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.title),
              title: const Text('نص جديد'),
              onTap: () {
                Navigator.of(ctx).pop();
                _controller.addTextElement();
              },
            ),
            ListTile(
              leading: const Icon(Icons.filter_none),
              title: const Text('إطار رسمي (10 إطارات متنوعة)'),
              onTap: () {
                Navigator.of(ctx).pop();
                FramePickerDialog.show(context, _controller);
              },
            ),
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: const Text('جدول رسمي'),
              subtitle: const Text('يظهر محرر الخلايا مباشرة'),
              onTap: () {
                Navigator.of(ctx).pop();
                _addTable();
              },
            ),
            ListTile(
              leading: const Icon(Icons.horizontal_rule),
              title: const Text('خط فاصل'),
              onTap: () {
                Navigator.of(ctx).pop();
                _controller.addLineElement();
              },
            ),
            ListTile(
              leading: const Icon(Icons.add_photo_alternate_outlined),
              title: const Text('شعار / ختم / صورة'),
              subtitle: const Text('شعارات الوزارات الرسمية أو صورة من الجهاز'),
              onTap: () {
                Navigator.of(ctx).pop();
                _showImageSourceSheet();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickToolsBar() {
    final colors = context.appColors;
    final docSpec = IraqiMinistryCatalog.byId(
      _controller.document.metadata['ministryId'] as String?,
    );
    final dirName = _controller.document.metadata['directorateName'] as String?;
    // Core insertion chips stay first (leading edge in RTL) so they remain
    // visible without scrolling; SingleChildScrollView keeps every chip in the
    // widget tree regardless of viewport width.
    return Container(
      height: 44,
      color: colors.toolbar,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _toolChip(
              icon: Icons.text_fields,
              label: 'إضافة نص',
              onTap: () => _controller.addTextElement(),
            ),
            _toolChip(
              icon: Icons.horizontal_rule,
              label: 'خط فاصل',
              onTap: () => _controller.addLineElement(),
            ),
            _toolChip(
              icon: Icons.image_outlined,
              label: 'شعار / ختم / صورة',
              onTap: _showImageSourceSheet,
            ),
            _toolChip(
              icon: Icons.filter_none,
              label: 'إطار / شكل',
              onTap: () => FramePickerDialog.show(context, _controller),
            ),
            _toolChip(
              icon: Icons.table_chart_outlined,
              label: 'جدول',
              onTap: _addTable,
            ),
            const VerticalDivider(indent: 8, endIndent: 8),
            if (docSpec != null)
              _toolChip(
                icon: Icons.account_tree_outlined,
                label: dirName ?? 'الجهة / الدائرة التابعة',
                selected: dirName != null && dirName != docSpec.nameAr,
                onTap: _showDirectorateSwitcher,
              ),
            _toolChip(
              key: const ValueKey('quick-smart-fields'),
              icon: Icons.bolt_outlined,
              label: 'تعبئة ذكية',
              onTap: () => unawaited(_openSmartFields()),
            ),
            _toolChip(
              key: const ValueKey('quick-phrase-bank'),
              icon: Icons.format_quote_outlined,
              label: 'بنك العبارات',
              onTap: () => unawaited(_openPhraseBank()),
            ),
            _toolChip(
              key: const ValueKey('quick-attachments'),
              icon: Icons.attach_file,
              label: _controller.document.attachments.isEmpty
                  ? 'المرفقات'
                  : 'المرفقات (${_controller.document.attachments.length})',
              selected: _controller.document.attachments.isNotEmpty,
              onTap: () => unawaited(_openAttachments()),
            ),
            _toolChip(
              key: const ValueKey('quick-global-search'),
              icon: Icons.search,
              label: 'بحث',
              onTap: () => unawaited(_openGlobalSearch()),
            ),
            _toolChip(
              key: const ValueKey('quick-auto-flow'),
              icon: Icons.view_stream_outlined,
              label: 'تدفق المتن',
              selected: _controller.document.autoTextFlow,
              onTap: () {
                _controller.setAutoTextFlow(!_controller.document.autoTextFlow);
                setState(() {
                  _statusText = _controller.document.autoTextFlow
                      ? 'التدفق التلقائي للمتن مفعّل: يتمدد المتن لصفحات جديدة عند الحاجة'
                      : 'تم إيقاف التدفق التلقائي للمتن';
                });
              },
            ),
            _toolChip(
              key: const ValueKey('quick-page-numbers'),
              icon: Icons.pin_outlined,
              label: 'ترقيم الصفحات',
              selected: _controller.document.showPageNumbers,
              onTap: () => _controller.setShowPageNumbers(
                !_controller.document.showPageNumbers,
              ),
            ),
            if (_controller.document.showPageNumbers)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                child: PopupMenuButton<PageNumberFormat>(
                  key: const ValueKey('page-number-format-menu'),
                  tooltip: 'نمط ترقيم الصفحات',
                  initialValue: _controller.document.pageNumberFormat,
                  onSelected: _controller.setPageNumberFormat,
                  itemBuilder: (_) => PageNumberFormat.values
                      .map(
                        (f) => PopupMenuItem(
                          value: f,
                          child: Text(
                            f.labelAr,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      )
                      .toList(),
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.arrow_drop_down, size: 16),
                    label: Text(
                      _controller.document.pageNumberFormat.labelAr,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ),
              ),
            const VerticalDivider(indent: 8, endIndent: 8),
            _toolChip(
              icon: Icons.content_copy,
              label: 'نسخ',
              onTap: _controller.selectedIds.isEmpty
                  ? null
                  : _controller.copySelected,
            ),
            _toolChip(
              icon: Icons.content_paste,
              label: 'لصق',
              onTap: () => unawaited(_controller.pasteFromSystemClipboard()),
            ),
            _toolChip(
              icon: Icons.grid_on,
              label: 'الشبكة',
              selected: _controller.showGrid,
              onTap: _controller.toggleGrid,
            ),
            _toolChip(
              icon: Icons.straighten,
              label: 'المساطر',
              selected: _controller.showRulers,
              onTap: _controller.toggleRulers,
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolChip({
    Key? key,
    required IconData icon,
    required String label,
    VoidCallback? onTap,
    bool selected = false,
  }) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      child: ActionChip(
        key: key,
        avatar: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        backgroundColor:
            selected ? colors.primary.withValues(alpha: 0.14) : colors.subtleFill,
        onPressed: onTap,
      ),
    );
  }

  Widget _railToolButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool selected = false,
  }) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: IconButton(
        key: ValueKey('rail-$tooltip'),
        icon: Icon(icon, size: 21),
        tooltip: tooltip,
        isSelected: selected,
        color: selected ? colors.primary : colors.secondaryText,
        style: IconButton.styleFrom(
          backgroundColor:
              selected ? colors.primary.withValues(alpha: 0.16) : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: selected
                ? BorderSide(color: colors.primary.withValues(alpha: 0.55))
                : BorderSide.none,
          ),
        ),
        onPressed: onPressed,
      ),
    );
  }

  Widget _buildElementToolbox() {
    final colors = context.appColors;
    final isSelect = _controller.canvasTool == CanvasTool.select;
    return Container(
      width: 56,
      color: colors.toolbar,
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.of(context).size.height - 260,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 8),
              _railToolButton(
                icon: Icons.near_me_outlined,
                tooltip: 'تحديد وتحريك (V)',
                selected: isSelect,
                onPressed: () {
                  _controller.activateSelectTool();
                  setState(() {
                    _statusText =
                        'أداة التحديد: اختر أي عنصر لتحريكه أو تغيير حجمه مع تثبيت الورقة';
                  });
                },
              ),
              _railToolButton(
                icon: Icons.pan_tool_outlined,
                tooltip: 'تحريك الصفحة (H)',
                selected: !isSelect,
                onPressed: () {
                  _controller.activatePanTool();
                  setState(() {
                    _statusText =
                        'أداة اليد: اسحب لتحريك الورقة وقرّب/بعّد بحرية';
                  });
                },
              ),
              const Divider(indent: 10, endIndent: 10, height: 12),
              _railToolButton(
                icon: Icons.title,
                tooltip: 'نص جديد',
                onPressed: () => _controller.addTextElement(),
              ),
              _railToolButton(
                icon: Icons.add_photo_alternate_outlined,
                tooltip: 'إدراج صورة / شعار',
                onPressed: _showImageSourceSheet,
              ),
              _railToolButton(
                icon: Icons.account_balance_outlined,
                tooltip: 'الشعارات الرسمية للوزارات',
                onPressed: _pickAndInsertOfficialLogo,
              ),
              _railToolButton(
                icon: Icons.verified_outlined,
                tooltip: 'ختم دائري',
                onPressed: () => _controller.addShapeElement(
                  shapeKind: ShapeKind.emblemSeal,
                  name: 'ختم رسمي',
                  x: 40,
                  y: 185,
                  width: 34,
                  height: 34,
                  strokeColorValue: 0xFFB71C1C,
                  fillColorValue: 0x10B71C1C,
                ),
              ),
              _railToolButton(
                icon: Icons.table_chart_outlined,
                tooltip: 'جدول رسمي',
                onPressed: _addTable,
              ),
              _railToolButton(
                icon: Icons.filter_none,
                tooltip: 'إطارات رسمية',
                onPressed: () => FramePickerDialog.show(context, _controller),
              ),
              const Divider(indent: 10, endIndent: 10, height: 16),
              _railToolButton(
                icon: Icons.zoom_in,
                tooltip: 'تكبير',
                onPressed: _controller.zoomIn,
              ),
              _railToolButton(
                icon: Icons.zoom_out,
                tooltip: 'تصغير',
                onPressed: _controller.zoomOut,
              ),
              _railToolButton(
                icon: Icons.fit_screen_outlined,
                tooltip: 'الحجم الافتراضي 100%',
                onPressed: _controller.resetZoom,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final pages = _controller.document.pages;
    final colors = context.appColors;
    return Container(
      height: 44,
      color: colors.toolbar,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          // Scrollable pages controls (prevents overflow on narrow mobile screens)
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (int i = 0; i < pages.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: ChoiceChip(
                        label: Text(
                          'صفحة ${i + 1}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        selected: i == _controller.activePageIndex,
                        onSelected: (_) {
                          _controller.selectPage(i);
                          _preloadCurrentPage();
                        },
                      ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline, size: 18),
                    tooltip: 'إضافة صفحة',
                    onPressed: _controller.addPage,
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy_all_outlined, size: 18),
                    tooltip: 'تكرار الصفحة الحالية',
                    onPressed: _controller.duplicateActivePage,
                  ),
                  if (pages.length > 1)
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: Colors.red,
                      ),
                      tooltip: 'حذف الصفحة الحالية',
                      onPressed: _controller.deleteActivePage,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 0,
            child: Text(
              _statusText,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: colors.secondaryText),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'ملاءمة الصفحة في نافذة العرض',
            visualDensity: VisualDensity.compact,
            onPressed: () => _canvasKey.currentState?.fitToPage(),
            icon: const Icon(Icons.fit_screen_outlined, size: 18),
          ),
          Text(
            '${(_controller.zoom * 100).round()}%',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
