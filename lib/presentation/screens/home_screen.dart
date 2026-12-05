import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/theme_controller.dart';
import '../../domain/document_models.dart';
import '../../engine/persistence/project_repository.dart';
import '../../engine/templates/template_engine.dart';
import '../widgets/document_preview.dart';
import '../widgets/flip_coin_theme_switch.dart';
import 'editor_screen.dart';

class HomeScreen extends StatefulWidget {
  final ProjectRepository repository;
  final ThemeController? themeController;

  const HomeScreen({
    super.key,
    required this.repository,
    this.themeController,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedSection = 0;
  String _searchQuery = '';
  List<OfficialDocument> _projects = [];
  List<OfficialTemplate> _customTemplates = [];
  List<AssetItem> _assets = [];
  late final List<OfficialTemplate> _builtInTemplates;
  late final ThemeController _themeController;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _builtInTemplates = TemplateEngine.builtInTemplates();
    _themeController = widget.themeController ?? ThemeController.instance;
    _refreshData();
  }

  Future<void> _refreshData() async {
    setState(() => _loading = true);
    try {
      final projects = await widget.repository.listProjects();
      final customTemplates = await widget.repository.listCustomTemplates();
      final assets = await widget.repository.listAssets();
      if (mounted) {
        setState(() {
          _projects = projects;
          _customTemplates = customTemplates;
          _assets = assets;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEditor(OfficialDocument doc) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorScreen(
          initialDocument: doc,
          repository: widget.repository,
        ),
      ),
    );
    await _refreshData();
  }

  Future<void> _showNewBookDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إنشاء كتاب رسمي جديد'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.description_outlined,
                    color: ctx.appColors.primary),
                title: const Text('صفحة فارغة (A4)'),
                subtitle: const Text('ابدأ بتصميم كتاب رسمي من الصفر'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openEditor(TemplateEngine.createBlankDocument());
                },
              ),
              ListTile(
                leading: Icon(Icons.auto_awesome_mosaic_outlined,
                    color: AppTheme.accentGold),
                title: const Text('اختيار نموذج رسمي جاهز'),
                subtitle: Text(
                    '${_builtInTemplates.length} نموذجاً عراقياً رسمياً قابلاً للتحرير الكامل'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _selectedSection = 1);
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmarks_outlined,
                    color: Colors.indigo),
                title: const Text('من قوالبي المحفوظة'),
                subtitle: Text('${_customTemplates.length} قالب محفوظ'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _selectedSection = 2);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _importAssetFromDisk() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      dialogTitle: 'استيراد شعار أو ختم أو توقيع',
    );
    if (result == null || result.files.single.path == null) return;
    await widget.repository.importAsset(
      sourceFilePath: result.files.single.path!,
      name: result.files.single.name,
      category: 'شعارات وأختام',
    );
    await _refreshData();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 820;

    return Scaffold(
      appBar: AppBar(
        // Requirement 2: the app icon is shown by the launcher only; the
        // in-app header keeps the title text without the square icon.
        title: const Text(
          AppConstants.appNameAr,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          FlipCoinThemeSwitch(
            controller: _themeController,
            size: 44,
          ),
          const SizedBox(width: 6),
        ],
      ),
      // Requirement 1: a single floating "+" button, bottom-left corner.
      floatingActionButton: FloatingActionButton(
        heroTag: 'new-official-book',
        tooltip: 'كتاب رسمي جديد',
        onPressed: _showNewBookDialog,
        backgroundColor: AppTheme.accentGold,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add, size: 30),
      ),
      floatingActionButtonLocation:
          const _StartFloatFabLocationWithSafeArea(),
      drawer: isWide ? null : Drawer(child: _buildNavList(closeDrawer: true)),
      body: Row(
        children: [
          if (isWide)
            Container(
              width: 230,
              color: Theme.of(context).colorScheme.surface,
              child: _buildNavList(closeDrawer: false),
            ),
          if (isWide) const VerticalDivider(width: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _buildCurrentSection(),
          ),
        ],
      ),
    );
  }

  Widget _buildNavList({required bool closeDrawer}) {
    final colors = context.appColors;
    final items = [
      (Icons.dashboard_outlined, 'الرئيسية والمشاريع'),
      (Icons.auto_awesome_mosaic_outlined, 'النماذج الرسمية (${_builtInTemplates.length})'),
      (Icons.bookmarks_outlined, 'قوالبي'),
      (Icons.perm_media_outlined, 'مكتبة الأصول'),
      (Icons.settings_outlined, 'الإعدادات'),
    ];

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      children: [
        for (int i = 0; i < items.length; i++)
          ListTile(
            leading: Icon(
              items[i].$1,
              color: _selectedSection == i
                  ? colors.primary
                  : colors.secondaryText,
            ),
            title: Text(
              items[i].$2,
              style: TextStyle(
                fontWeight: _selectedSection == i
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
            selected: _selectedSection == i,
            selectedTileColor: colors.primary.withValues(alpha: 0.1),
            onTap: () {
              setState(() => _selectedSection = i);
              if (closeDrawer) Navigator.of(context).pop();
            },
          ),
      ],
    );
  }

  Widget _buildCurrentSection() {
    switch (_selectedSection) {
      case 0:
        return _buildProjectsSection();
      case 1:
        return _buildTemplatesGrid(_builtInTemplates, isCustom: false);
      case 2:
        return _buildTemplatesGrid(_customTemplates, isCustom: true);
      case 3:
        return _buildAssetsSection();
      case 4:
        return _buildSettingsSection();
      default:
        return _buildProjectsSection();
    }
  }

  Widget _buildProjectsSection() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Quick Start Banner (kept deep-navy in both themes on purpose: it is
        // the product's brand surface, not a neutral one.)
        Card(
          color: AppTheme.primaryNavy,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'نظام تصميم وإنتاج الكتب الرسمية العراقية',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'محرر بصري مباشر، محرك رسم موحد، قوالب رسمية قابلة للتحرير، وتصدير PDF / PNG / JPEG دون إنترنت.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentGold,
                  ),
                  onPressed: _showNewBookDialog,
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('إنشاء كتاب جديد'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Text(
              'مشاريعي الأخيرة (${_projects.length})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => setState(() => _selectedSection = 1),
              icon: const Icon(Icons.auto_awesome_mosaic_outlined, size: 18),
              label: const Text('تصفح النماذج الرسمية'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_projects.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  const Icon(Icons.folder_open_outlined,
                      size: 48, color: Colors.grey),
                  const SizedBox(height: 12),
                  const Text('لا توجد مشاريع محفوظة بعد'),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => _openEditor(
                      TemplateEngine.instantiateTemplate(
                        _builtInTemplates.first,
                      ),
                    ),
                    child: const Text('ابدأ بأول كتاب رسمي'),
                  ),
                ],
              ),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 260,
              childAspectRatio: 0.72,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
            ),
            itemCount: _projects.length,
            itemBuilder: (context, index) {
              final doc = _projects[index];
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openEditor(doc),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Container(
                          color: context.appColors.subtleFill,
                          padding: const EdgeInsets.all(10),
                          child: DocumentPreviewWidget(page: doc.pages.first),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    doc.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '${doc.pages.length} صفحة • ${doc.documentType}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: context.appColors.secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (action) async {
                                if (action == 'dup') {
                                  await widget.repository.duplicateProject(doc);
                                  await _refreshData();
                                } else if (action == 'del') {
                                  await widget.repository.deleteProject(doc.id);
                                  await _refreshData();
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'dup',
                                  child: Text('نسخ المشروع'),
                                ),
                                PopupMenuItem(
                                  value: 'del',
                                  child: Text(
                                    'حذف',
                                    style: TextStyle(color: Colors.red),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildTemplatesGrid(
    List<OfficialTemplate> templates, {
    required bool isCustom,
  }) {
    final filtered = templates.where((t) {
      if (_searchQuery.isEmpty) return true;
      return t.name.contains(_searchQuery) ||
          t.category.contains(_searchQuery) ||
          t.description.contains(_searchQuery);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'بحث في القوالب الرسمية حسب الجهة أو النوع...',
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    isCustom
                        ? 'لم تقم بحفظ أي قوالب مخصصة بعد. يمكنك حفظ أي كتاب كقالب من داخل المحرر.'
                        : 'لا توجد قوالب مطابقة للبحث.',
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 280,
                    childAspectRatio: 0.66,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final tpl = filtered[index];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _openEditor(
                          TemplateEngine.instantiateTemplate(tpl),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Container(
                                color: context.appColors.subtleFill,
                                padding: const EdgeInsets.all(10),
                                child: DocumentPreviewWidget(
                                  page: tpl.document.pages.first,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          tpl.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      if (isCustom)
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: Colors.red,
                                          ),
                                          onPressed: () async {
                                            await widget.repository
                                                .deleteCustomTemplate(tpl.id);
                                            await _refreshData();
                                          },
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    tpl.category,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: context.appColors.accent,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    tpl.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: context.appColors.secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAssetsSection() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Text(
                'مكتبة الشعارات والأختام والتواقيع',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: _importAssetFromDisk,
                icon: const Icon(Icons.upload_file),
                label: const Text('استيراد أصل جديد'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _assets.isEmpty
              ? const Center(
                  child: Text(
                    'مكتبة الأصول فارغة. استورد شعاراتك وأختامك وتواقيعك لاستخدامها في الكتب الرسمية.',
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _assets.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final asset = _assets[index];
                    return ListTile(
                      leading: const Icon(Icons.image_outlined),
                      title: Text(asset.name),
                      subtitle: Text(asset.category),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () async {
                          final deleted = await widget.repository
                              .deleteAssetSafely(asset.id);
                          if (!deleted && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'لا يمكن حذف هذا الأصل لأنه مستخدم في أحد المشاريع المحفوظة.',
                                ),
                              ),
                            );
                          }
                          await _refreshData();
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSettingsSection() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'إعدادات التطبيق',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'assets/icon/app_icon.png',
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                  ),
                ),
                title: const Text(AppConstants.appNameAr),
                subtitle: const Text(
                  'الإصدار ${AppConstants.version} • معرف التطبيق: ${AppConstants.applicationId}',
                ),
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.offline_bolt_outlined),
                title: Text('العمل دون اتصال بالإنترنت'),
                subtitle: Text(
                  'جميع وظائف التحرير والحفظ والقوالب والتصدير تعمل محلياً بالكامل.',
                ),
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.straighten_outlined),
                title: Text('معيار الصفحة الافتراضي'),
                subtitle: Text('A4 (210 × 297 ملم) بوحدات قياس منطقية مستقلة عن الشاشة.'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bottom-*start* floating action button (bottom-left in both text
/// directions) that also respects the status/navigation bar insets.
///
/// Flutter's [FloatingActionButtonLocation.startFloat] is direction aware and
/// therefore lands bottom-*right* in the app's forced RTL Directionality; the
/// product requirement is explicitly "bottom of the page, left side".
class _StartFloatFabLocationWithSafeArea extends FloatingActionButtonLocation {
  const _StartFloatFabLocationWithSafeArea();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final double contentBottom = scaffoldGeometry.contentBottom;
    final double bottomContentHeight =
        scaffoldGeometry.scaffoldSize.height - contentBottom;
    final double fabHeight = scaffoldGeometry.floatingActionButtonSize.height;
    final double snackBarHeight = scaffoldGeometry.snackBarSize.height;
    final double safeMargin = math.max(
      kFloatingActionButtonMargin,
      scaffoldGeometry.minViewPadding.bottom -
          bottomContentHeight +
          kFloatingActionButtonMargin,
    );
    double fabY = contentBottom - fabHeight - safeMargin;
    if (snackBarHeight > 0.0) {
      fabY = math.min(
        fabY,
        contentBottom - snackBarHeight - fabHeight - kFloatingActionButtonMargin,
      );
    }
    final double fabX =
        kFloatingActionButtonMargin + scaffoldGeometry.minInsets.left;
    return Offset(fabX, fabY);
  }

  @override
  String toString() => 'FloatingActionButtonLocation.startFloatSafeArea';
}
