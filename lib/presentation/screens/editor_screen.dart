import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/persistence/project_repository.dart';
import '../../engine/rendering/document_renderer.dart';
import '../../engine/templates/ministry_catalog.dart';
import '../widgets/editor_canvas.dart';
import '../widgets/element_properties_toolbar.dart';
import '../widgets/export_dialog.dart';
import '../widgets/frame_picker_dialog.dart';
import '../widgets/inspector_panel.dart';
import '../widgets/layers_sheet.dart';
import '../widgets/official_logo_picker.dart';
import '../widgets/table_editing_bar.dart';
import '../widgets/text_formatting_toolbar.dart';

class EditorScreen extends StatefulWidget {
  final OfficialDocument initialDocument;
  final ProjectRepository repository;
  final bool enableAutoSave;

  const EditorScreen({
    super.key,
    required this.initialDocument,
    required this.repository,
    this.enableAutoSave = true,
  });

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final DocumentController _controller;
  Timer? _autoSaveTimer;
  String _statusText = 'جاهز للتحرير';

  @override
  void initState() {
    super.initState();
    _controller = DocumentController(widget.initialDocument);
    _controller.addListener(_onControllerChanged);
    _preloadCurrentPage();
    if (widget.enableAutoSave) {
      _autoSaveTimer = Timer.periodic(
        const Duration(seconds: 25),
        (_) => _autoSaveIfDirty(),
      );
    }
  }

  Future<void> _preloadCurrentPage() async {
    await DocumentRenderer.preloadPageImages(_controller.activePage);
    if (mounted) setState(() {});
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _autoSaveIfDirty() async {
    if (!_controller.isDirty) return;
    try {
      await widget.repository.saveProject(_controller.document);
      _controller.markSaved();
      if (mounted) {
        setState(() => _statusText = 'تم الحفظ التلقائي بنجاح');
      }
    } catch (_) {
      // Non-fatal auto-save failure
    }
  }

  Future<void> _saveNow() async {
    try {
      await widget.repository.saveProject(_controller.document);
      _controller.markSaved();
      if (mounted) {
        setState(() => _statusText = 'تم حفظ المشروع بنجاح');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ المشروع بأمان')),
        );
      }
    } catch (e) {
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
        sourceFilePath: path,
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
    showDialog<void>(
      context: context,
      builder: (_) => ExportDialog(
        document: _controller.document,
        activePageIndex: _controller.activePageIndex,
      ),
    );
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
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

    return Scaffold(
      appBar: AppBar(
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
                  child: Text('•', style: TextStyle(color: AppTheme.accentGold)),
                ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: 'تراجع (Undo)',
            onPressed: _controller.canUndo ? _controller.undo : null,
          ),
          IconButton(
            icon: const Icon(Icons.redo),
            tooltip: 'إعادة (Redo)',
            onPressed: _controller.canRedo ? _controller.redo : null,
          ),
          IconButton(
            icon: const Icon(Icons.save_outlined),
            tooltip: 'حفظ المشروع',
            onPressed: _saveNow,
          ),
          IconButton(
            icon: const Icon(Icons.bookmark_add_outlined),
            tooltip: 'حفظ كقالب',
            onPressed: _saveAsTemplate,
          ),
          // Requirement 6: layers are a single fixed, always-visible button.
          IconButton(
            icon: const Icon(Icons.layers_outlined),
            tooltip: 'الطبقات',
            onPressed: _showLayersSheet,
          ),
          // Requirement 5: properties are directly reachable from the top bar.
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'الخصائص والطبقات',
            onPressed: () => _showInspector(context, initialTab: 0),
          ),
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            tooltip: 'تصدير / طباعة',
            onPressed: _openExport,
          ),
        ],
      ),
      body: Column(
        children: [
          // Secondary Quick Tools Strip
          _buildQuickToolsBar(),
          const Divider(height: 1),

          // Contextual bars: text formatting, table editors, generic properties.
          if (selected != null && _controller.editingElementId == null)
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
                onOpenInspector: () => _showInspector(context, initialTab: 0),
              ),
          if (selected != null && _controller.editingElementId == null)
            const Divider(height: 1),

          // Main Workspace
          Expanded(
            child: Row(
              children: [
                // Tools Rail
                _buildElementToolbox(),
                const VerticalDivider(width: 1),

                // Central Live Visual Canvas
                Expanded(
                  child: EditorCanvas(controller: _controller),
                ),

                // Docked Inspector on Desktop
                if (isWide) ...[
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
          const Divider(height: 1),
          _buildBottomBar(),
        ],
      ),
      floatingActionButton: isWide
          ? FloatingActionButton.extended(
              onPressed: _showNewElementSheet,
              tooltip: 'إضافة عنصر جديد',
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('إضافة عنصر'),
            )
          : null,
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
    return Container(
      height: 44,
      color: colors.toolbar,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          if (docSpec != null)
            _toolChip(
              icon: Icons.account_tree_outlined,
              label: dirName ?? 'الجهة / الدائرة التابعة',
              selected: dirName != null && dirName != docSpec.nameAr,
              onTap: _showDirectorateSwitcher,
            ),
          _toolChip(
            icon: Icons.text_fields,
            label: 'إضافة نص',
            onTap: () => _controller.addTextElement(),
          ),
          _toolChip(
            icon: Icons.image_outlined,
            label: 'شعار / ختم / صورة',
            onTap: _showImageSourceSheet,
          ),
          _toolChip(
            icon: Icons.horizontal_rule,
            label: 'خط فاصل',
            onTap: () => _controller.addLineElement(),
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
            onTap: _controller.hasClipboard ? _controller.pasteClipboard : null,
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
    );
  }

  Widget _toolChip({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
    bool selected = false,
  }) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      child: ActionChip(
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
          Text(
            '${(_controller.zoom * 100).round()}%',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
