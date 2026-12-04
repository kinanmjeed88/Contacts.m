import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/persistence/project_repository.dart';
import '../../engine/rendering/document_renderer.dart';
import '../widgets/editor_canvas.dart';
import '../widgets/export_dialog.dart';
import '../widgets/layers_panel.dart';
import '../widgets/properties_panel.dart';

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
  int _inspectorTab = 0; // 0 = Properties, 1 = Layers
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
      final tpl = OfficialTemplate(
        id: const Uuid().v4(),
        name: nameCtrl.text.trim().isEmpty
            ? 'قالب مخصص'
            : nameCtrl.text.trim(),
        category: catCtrl.text.trim().isEmpty ? 'قوالبي' : catCtrl.text.trim(),
        description: 'قالب رسمي محفوظ من قبل المستخدم',
        isBuiltIn: false,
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

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 960;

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
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            tooltip: 'تصدير / طباعة',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => ExportDialog(
                document: _controller.document,
                activePageIndex: _controller.activePageIndex,
              ),
            ),
          ),
          if (!isWide)
            IconButton(
              icon: const Icon(Icons.tune),
              tooltip: 'الخصائص والطبقات',
              onPressed: () => _showMobileInspector(context),
            ),
        ],
      ),
      body: Column(
        children: [
          // Secondary Quick Tools Strip
          _buildQuickToolsBar(),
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

                // Right/Left Docked Inspector on Desktop
                if (isWide) ...[
                  const VerticalDivider(width: 1),
                  SizedBox(
                    width: 300,
                    child: _buildInspectorPanel(),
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
    );
  }

  Widget _buildQuickToolsBar() {
    return Container(
      height: 44,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _toolChip(
            icon: Icons.text_fields,
            label: 'إضافة نص',
            onTap: () => _controller.addTextElement(),
          ),
          _toolChip(
            icon: Icons.image_outlined,
            label: 'شعار / ختم / صورة',
            onTap: _pickAndInsertImage,
          ),
          _toolChip(
            icon: Icons.horizontal_rule,
            label: 'خط فاصل',
            onTap: () => _controller.addLineElement(),
          ),
          _toolChip(
            icon: Icons.crop_square,
            label: 'إطار / شكل',
            onTap: () => _controller.addShapeElement(
              shapeKind: ShapeKind.doubleFrame,
              name: 'إطار رسمي',
              x: 12,
              y: 12,
              width: 186,
              height: 273,
              fillColorValue: 0x00000000,
            ),
          ),
          _toolChip(
            icon: Icons.table_chart_outlined,
            label: 'جدول',
            onTap: () => _controller.addTableElement(),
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      child: ActionChip(
        avatar: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        backgroundColor:
            selected ? const Color(0x220F2744) : const Color(0xFFF8FAFC),
        onPressed: onTap,
      ),
    );
  }

  Widget _buildElementToolbox() {
    return Container(
      width: 54,
      color: Colors.white,
      child: Column(
        children: [
          const SizedBox(height: 8),
          IconButton(
            icon: const Icon(Icons.near_me_outlined),
            tooltip: 'تحديد وتحريك',
            onPressed: _controller.stopEditingText,
          ),
          IconButton(
            icon: const Icon(Icons.title),
            tooltip: 'نص جديد',
            onPressed: () => _controller.addTextElement(),
          ),
          IconButton(
            icon: const Icon(Icons.add_photo_alternate_outlined),
            tooltip: 'إدراج صورة / ختم',
            onPressed: _pickAndInsertImage,
          ),
          IconButton(
            icon: const Icon(Icons.verified_outlined),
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
          IconButton(
            icon: const Icon(Icons.table_chart_outlined),
            tooltip: 'جدول رسمي',
            onPressed: () => _controller.addTableElement(),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.zoom_in),
            tooltip: 'تكبير',
            onPressed: _controller.zoomIn,
          ),
          IconButton(
            icon: const Icon(Icons.zoom_out),
            tooltip: 'تصغير',
            onPressed: _controller.zoomOut,
          ),
          IconButton(
            icon: const Icon(Icons.fit_screen_outlined),
            tooltip: 'الحجم الافتراضي 100%',
            onPressed: _controller.resetZoom,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildInspectorPanel() {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _inspectorTab = 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _inspectorTab == 0
                              ? AppTheme.primaryNavy
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: const Center(
                      child: Text(
                        'الخصائص',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _inspectorTab = 1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _inspectorTab == 1
                              ? AppTheme.primaryNavy
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: const Center(
                      child: Text(
                        'الطبقات',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: _inspectorTab == 0
                ? PropertiesPanel(controller: _controller)
                : LayersPanel(controller: _controller),
          ),
        ],
      ),
    );
  }

  void _showMobileInspector(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: _buildInspectorPanel(),
      ),
    );
  }

  Widget _buildBottomBar() {
    final pages = _controller.document.pages;
    return Container(
      height: 44,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          // Pages controls
          for (int i = 0; i < pages.length; i++)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: ChoiceChip(
                label: Text('صفحة ${i + 1}', style: const TextStyle(fontSize: 11)),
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
              icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
              tooltip: 'حذف الصفحة الحالية',
              onPressed: _controller.deleteActivePage,
            ),
          const Spacer(),
          Text(
            _statusText,
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
          const SizedBox(width: 12),
          Text(
            '${(_controller.zoom * 100).round()}%',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
