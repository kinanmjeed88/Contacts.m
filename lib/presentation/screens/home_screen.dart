import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:collection/collection.dart';
import '../../core/constants.dart';
import '../../core/diagnostics_service.dart';
import '../../core/theme.dart';
import '../../core/theme_controller.dart';
import '../../domain/document_models.dart';
import '../../domain/phrase_bank.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/persistence/project_repository.dart';
import '../../engine/search/global_search_service.dart';
import '../../engine/templates/ministry_catalog.dart';
import '../../engine/templates/template_engine.dart';
import '../widgets/backup_section.dart';
import '../widgets/developer_info_card.dart';
import '../widgets/diagnostics_sheet.dart';
import '../widgets/document_preview.dart';
import '../widgets/editor_shortcuts.dart';
import '../widgets/flip_coin_theme_switch.dart';
import '../widgets/global_search_palette.dart';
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
  final TextEditingController _templateSearchCtrl = TextEditingController();
  String? _filterMinistryId;
  String? _filterDirectorateName;
  OfficialLetterKind? _filterLetterKind;
  bool _groupByMinistry = true;

  List<OfficialDocument> _projects = [];
  List<OfficialTemplate> _customTemplates = [];
  List<AssetItem> _assets = [];
  late final List<OfficialTemplate> _builtInTemplates;
  late final List<OfficialLogoEntry> _officialLogos;
  late final ThemeController _themeController;
  final GlobalSearchController _globalSearchController = GlobalSearchController();
  List<PhraseItem> _customPhrases = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _builtInTemplates = TemplateEngine.builtInTemplates();
    _officialLogos = IraqiMinistryCatalog.officialLogos();
    _themeController = widget.themeController ?? ThemeController.instance;
    _refreshData();
  }

  @override
  void dispose() {
    _globalSearchController.dispose();
    _templateSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        widget.repository.listProjects(),
        widget.repository.listCustomTemplates(),
        widget.repository.listAssets(),
        widget.repository.loadCustomPhrases(),
      ]);
      if (mounted) {
        setState(() {
          _projects = results[0] as List<OfficialDocument>;
          _customTemplates = results[1] as List<OfficialTemplate>;
          _assets = results[2] as List<AssetItem>;
          _customPhrases = results[3] as List<PhraseItem>;
          _loading = false;
        });
        _globalSearchController.updateIndex(
          projects: _projects,
          templates: [..._customTemplates, ..._builtInTemplates],
          customPhrases: _customPhrases,
        );
      }
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('home.refresh', error, stack);
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEditor(
    OfficialDocument doc, {
    int? revealPageIndex,
    String? revealElementId,
    bool openAttachments = false,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorScreen(
          initialDocument: doc,
          repository: widget.repository,
          initialRevealPageIndex: revealPageIndex,
          initialRevealElementId: revealElementId,
          openAttachmentsOnStart: openAttachments,
        ),
      ),
    );
    await _refreshData();
  }

  Future<void> _openGlobalSearch() async {
    await GlobalSearchPalette.show(
      context,
      controller: _globalSearchController,
      onSelected: _onGlobalSearchHit,
    );
  }

  Future<void> _onGlobalSearchHit(GlobalSearchHit hit) async {
    switch (hit.kind) {
      case SearchResultKind.project:
      case SearchResultKind.element:
      case SearchResultKind.attachment:
        final id = hit.projectId;
        if (id == null) return;
        final project = _projects.where((p) => p.id == id).firstOrNull;
        if (project != null) {
          await _openEditor(
            project,
            revealPageIndex: hit.kind == SearchResultKind.element
                ? hit.pageIndex
                : null,
            revealElementId: hit.kind == SearchResultKind.element
                ? hit.elementId
                : null,
            openAttachments: hit.kind == SearchResultKind.attachment,
          );
        }
      case SearchResultKind.template:
        final tplId = hit.id;
        final tpl = [..._customTemplates, ..._builtInTemplates]
            .where((t) => t.id == tplId)
            .firstOrNull;
        if (tpl != null) {
          await _openEditor(TemplateEngine.instantiateTemplate(tpl));
        }
      case SearchResultKind.phrase:
        final phrase = hit.phrase ??
            PhraseBank.filter(customPhrases: _customPhrases)
                .where((p) => p.id == hit.id)
                .firstOrNull;
        if (phrase != null && mounted) {
          await _showPhraseFromSearch(phrase);
        }
    }
  }

  Future<void> _showPhraseFromSearch(PhraseItem phrase) async {
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(phrase.title),
        content: SizedBox(
          width: 440,
          child: SelectableText(
            phrase.text,
            style: const TextStyle(fontSize: 14, height: 1.7),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إغلاق'),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(ctx).pop('copy'),
            icon: const Icon(Icons.copy_outlined, size: 16),
            label: const Text('نسخ'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop('new'),
            icon: const Icon(Icons.note_add_outlined, size: 16),
            label: const Text('كتاب جديد بهذه العبارة'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: phrase.text));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم نسخ العبارة إلى الحافظة')),
        );
      }
    } else if (action == 'new') {
      final doc = TemplateEngine.createBlankDocument();
      final ctrl = DocumentController(doc);
      ctrl.insertPhrase(phrase);
      final updated = ctrl.document;
      ctrl.dispose();
      await _openEditor(updated);
    }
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
                leading: const Icon(Icons.auto_awesome_mosaic_outlined,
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

    return Shortcuts(
      shortcuts: buildPrimaryModifierShortcuts(
        (key, {shift = false}) => const EditorGlobalSearchIntent(),
        const [LogicalKeyboardKey.keyK],
      ),
      child: Actions(
        actions: {
          EditorGlobalSearchIntent: CallbackAction<EditorGlobalSearchIntent>(
            onInvoke: (_) {
              unawaited(_openGlobalSearch());
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              // Requirement 2: the app icon is shown by the launcher only; the
              // in-app header keeps the title text without the square icon.
              title: const Text(
                AppConstants.appNameAr,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                IconButton(
                  key: const ValueKey('home-global-search-button'),
                  icon: const Icon(Icons.search),
                  tooltip: 'بحث شامل (Ctrl+K)',
                  onPressed: () => unawaited(_openGlobalSearch()),
                ),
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
            drawer:
                isWide ? null : Drawer(child: _buildNavList(closeDrawer: true)),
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
                  // Built-in templates (1) & settings/developer info (4) live
                  // entirely in memory; only disk-backed sections (0, 2, 3) wait
                  // for repository IO to finish.
                  child: _loading &&
                          (_selectedSection == 0 ||
                              _selectedSection == 2 ||
                              _selectedSection == 3)
                      ? const Center(child: CircularProgressIndicator())
                      : _buildCurrentSection(),
                ),
              ],
            ),
          ),
        ),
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
              setState(() {
                _selectedSection = i;
                _searchQuery = '';
                _templateSearchCtrl.clear();
              });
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
        return _buildBuiltInTemplatesSection();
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
        const SizedBox(height: 12),
        Material(
          color: context.appColors.surface,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: const ValueKey('home-global-search-bar'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => unawaited(_openGlobalSearch()),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.appColors.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.search, size: 20, color: context.appColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'ابحث في المشاريع والنماذج والعبارات والمرفقات…',
                      style: TextStyle(
                        fontSize: 13,
                        color: context.appColors.secondaryText,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: context.appColors.subtleFill,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Ctrl+K',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 11,
                        color: context.appColors.secondaryText,
                      ),
                    ),
                  ),
                ],
              ),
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
                          child: DocumentPreviewWidget(
                            page: doc.pages.first,
                            showPageNumbers: doc.showPageNumbers,
                            totalPages: doc.pages.length,
                            pageNumberFormat: doc.pageNumberFormat,
                          ),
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

  // -------------------------------------------------------- template browser

  bool _matchesSearch(OfficialTemplate t) {
    if (_searchQuery.isEmpty) return true;
    return t.name.contains(_searchQuery) ||
        t.category.contains(_searchQuery) ||
        t.description.contains(_searchQuery) ||
        (t.ministryNameAr?.contains(_searchQuery) ?? false) ||
        (t.directorateName?.contains(_searchQuery) ?? false) ||
        t.letterKind.labelAr.contains(_searchQuery);
  }

  bool _matchesBuiltInFilters(OfficialTemplate t) {
    if (_filterMinistryId != null && t.ministryId != _filterMinistryId) {
      return false;
    }
    if (_filterDirectorateName != null) {
      if (_filterDirectorateName == '__hq__') {
        if (t.directorateName != null) return false;
      } else if (t.directorateName != _filterDirectorateName) {
        return false;
      }
    }
    if (_filterLetterKind != null && t.letterKind != _filterLetterKind) {
      return false;
    }
    return _matchesSearch(t);
  }

  String _ministryDisplayName(String id, List<OfficialTemplate> all) {
    final spec = IraqiMinistryCatalog.byId(id);
    if (spec != null) return spec.nameAr;
    for (final t in all) {
      if (t.ministryId == id && t.ministryNameAr != null) {
        return t.ministryNameAr!;
      }
    }
    return id;
  }

  String? _ministryLogoAsset(String id) {
    final spec = IraqiMinistryCatalog.byId(id);
    if (spec != null) return spec.logoAsset;
    return IraqiMinistryCatalog.nationalEagleAsset;
  }

  void _resetTemplateFilters() {
    setState(() {
      _searchQuery = '';
      _templateSearchCtrl.clear();
      _filterMinistryId = null;
      _filterDirectorateName = null;
      _filterLetterKind = null;
      _groupByMinistry = true;
    });
  }

  Widget _buildBuiltInTemplatesSection() {
    final filtered =
        _builtInTemplates.where(_matchesBuiltInFilters).toList(growable: false);
    final showGrouped = _groupByMinistry &&
        _searchQuery.isEmpty &&
        _filterMinistryId == null &&
        _filterDirectorateName == null &&
        _filterLetterKind == null;

    return Column(
      children: [
        _buildBuiltInFilterHeader(resultCount: filtered.length),
        const Divider(height: 1),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.search_off_outlined,
                          size: 44, color: Colors.grey),
                      const SizedBox(height: 10),
                      const Text('لا توجد قوالب مطابقة لخيارات التصفية.'),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _resetTemplateFilters,
                        icon: const Icon(Icons.refresh),
                        label: const Text('إعادة تعيين التصفية'),
                      ),
                    ],
                  ),
                )
              : showGrouped
                  ? _buildGroupedByMinistryView(filtered)
                  : _buildTemplateGrid(filtered, isCustom: false),
        ),
      ],
    );
  }

  Widget _buildBuiltInFilterHeader({required int resultCount}) {
    final colors = context.appColors;
    final selectedSpec = IraqiMinistryCatalog.byId(_filterMinistryId);
    final selectedLabel = _filterMinistryId == null
        ? 'جميع الوزارات والهيئات'
        : _ministryDisplayName(_filterMinistryId!, _builtInTemplates);
    final hasFilters = _searchQuery.isNotEmpty ||
        _filterMinistryId != null ||
        _filterDirectorateName != null ||
        _filterLetterKind != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 220, maxWidth: 380),
                child: TextField(
                  controller: _templateSearchCtrl,
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText: 'ابحث باسم الوزارة، الدائرة، الموضوع أو نوع الكتاب...',
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _templateSearchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('ministry-filter-button'),
                onPressed: _showMinistryFilterDialog,
                icon: _filterMinistryId == null
                    ? const Icon(Icons.account_balance_outlined, size: 18)
                    : Image.asset(
                        _ministryLogoAsset(_filterMinistryId!)!,
                        width: 20,
                        height: 20,
                        fit: BoxFit.contain,
                      ),
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 230),
                  child: Text(
                    selectedLabel,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
              if (hasFilters)
                TextButton.icon(
                  onPressed: _resetTemplateFilters,
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                  label: const Text('مسح التصفية'),
                ),
            ],
          ),
          if (selectedSpec != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _directorateChip('مركز الوزارة والدوائر', null),
                  _directorateChip(
                    selectedSpec.isMinistry ? 'مركز الوزارة فقط' : 'مركز الهيئة فقط',
                    '__hq__',
                  ),
                  for (final d in selectedSpec.directorates)
                    _directorateChip(d.nameAr, d.nameAr),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: FilterChip(
                    avatar: const Icon(Icons.view_agenda_outlined, size: 16),
                    label: const Text('تجميع حسب الوزارة',
                        style: TextStyle(fontSize: 11.5)),
                    selected: _groupByMinistry,
                    onSelected: (v) => setState(() => _groupByMinistry = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    label:
                        const Text('كل الأنواع', style: TextStyle(fontSize: 11.5)),
                    selected: _filterLetterKind == null,
                    onSelected: (_) =>
                        setState(() => _filterLetterKind = null),
                  ),
                ),
                for (final kind in OfficialLetterKind.values)
                  if (kind != OfficialLetterKind.general &&
                      kind != OfficialLetterKind.internalMemo)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text(kind.labelAr,
                            style: const TextStyle(fontSize: 11.5)),
                        selected: _filterLetterKind == kind,
                        onSelected: (_) =>
                            setState(() => _filterLetterKind = kind),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$resultCount نموذجاً معروضاً من أصل ${_builtInTemplates.length} • '
            '${IraqiMinistryCatalog.entities.length} وزارة وهيئة اتحادية ودوائرها التابعة',
            style: TextStyle(fontSize: 11, color: colors.secondaryText),
          ),
        ],
      ),
    );
  }

  Widget _directorateChip(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 11.5)),
        selected: _filterDirectorateName == value,
        onSelected: (_) => setState(() => _filterDirectorateName = value),
      ),
    );
  }

  Widget _buildGroupedByMinistryView(List<OfficialTemplate> templates) {
    final grouped = <String, List<OfficialTemplate>>{};
    for (final t in templates) {
      final key = t.ministryId ?? t.category;
      grouped.putIfAbsent(key, () => []).add(t);
    }
    final orderedKeys = <String>[
      for (final e in IraqiMinistryCatalog.entities)
        if (grouped.containsKey(e.id)) e.id,
      for (final k in grouped.keys)
        if (IraqiMinistryCatalog.byId(k) == null) k,
    ];

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24, top: 8),
      itemCount: orderedKeys.length,
      itemBuilder: (context, index) {
        final key = orderedKeys[index];
        final list = grouped[key]!;
        final title = _ministryDisplayName(key, list);
        final spec = IraqiMinistryCatalog.byId(key);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Color(spec?.primaryColorValue ?? 0xFF0F2744)
                            .withValues(alpha: 0.25),
                      ),
                    ),
                    child: Image.asset(
                      _ministryLogoAsset(key)!,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          spec != null
                              ? '4 نماذج لمركز الجهة + ${spec.directorates.length * 2} نموذجاً للدوائر التابعة'
                              : 'نماذج مرجعية رسمية مطابقة للكتب العراقية',
                          style: TextStyle(
                            fontSize: 11,
                            color: context.appColors.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _filterMinistryId = key;
                      _filterDirectorateName = null;
                      _groupByMinistry = false;
                    }),
                    child: Text('عرض الكل (${list.length})'),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 352,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => SizedBox(
                  width: 232,
                  child: _buildTemplateCard(list[i], isCustom: false),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1, indent: 16, endIndent: 16),
          ],
        );
      },
    );
  }

  Future<void> _showMinistryFilterDialog() async {
    String query = '';
    final counts = <String, int>{};
    for (final t in _builtInTemplates) {
      if (t.ministryId != null) {
        counts[t.ministryId!] = (counts[t.ministryId!] ?? 0) + 1;
      }
    }

    final selected = await showDialog<String?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          bool matches(String name) =>
              query.isEmpty || name.contains(query);
          final ministries = IraqiMinistryCatalog.ministries
              .where((m) => matches(m.nameAr))
              .toList();
          final bodies = IraqiMinistryCatalog.entities
              .where((m) => !m.isMinistry && matches(m.nameAr))
              .toList();
          const extraIds = ['parliament', 'governorates', 'presidency'];
          final extras = extraIds
              .where((id) =>
                  counts.containsKey(id) &&
                  matches(_ministryDisplayName(id, _builtInTemplates)))
              .toList();

          Widget tile(String? id, String title, String subtitle) {
            return ListTile(
              dense: true,
              selected: _filterMinistryId == id,
              leading: id == null
                  ? const Icon(Icons.apps_outlined)
                  : Image.asset(
                      _ministryLogoAsset(id)!,
                      width: 34,
                      height: 34,
                      fit: BoxFit.contain,
                    ),
              title: Text(title, style: const TextStyle(fontSize: 13)),
              subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)),
              onTap: () => Navigator.of(ctx).pop(id ?? '__all__'),
            );
          }

          return AlertDialog(
            title: const Text('اختر الوزارة أو الجهة الرسمية',
                style: TextStyle(fontSize: 16)),
            contentPadding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            content: SizedBox(
              width: 460,
              height: 520,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: TextField(
                      decoration: const InputDecoration(
                        isDense: true,
                        prefixIcon: Icon(Icons.search, size: 20),
                        hintText: 'بحث عن وزارة أو هيئة...',
                      ),
                      onChanged: (v) =>
                          setDialogState(() => query = v.trim()),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      children: [
                        tile(
                          null,
                          'جميع الوزارات والهيئات',
                          '${_builtInTemplates.length} نموذجاً رسمياً',
                        ),
                        const Divider(height: 8),
                        const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 14, vertical: 4),
                          child: Text(
                            'الوزارات الاتحادية (25)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.accentGold,
                            ),
                          ),
                        ),
                        for (final m in ministries)
                          tile(
                            m.id,
                            m.nameAr,
                            '${counts[m.id] ?? 0} نموذجاً • ${m.directorates.length} دوائر تابعة',
                          ),
                        if (bodies.isNotEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 14, vertical: 4),
                            child: Text(
                              'الرئاسات والهيئات الاتحادية',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.accentGold,
                              ),
                            ),
                          ),
                          for (final m in bodies)
                            tile(
                              m.id,
                              m.nameAr,
                              '${counts[m.id] ?? 0} نموذجاً • ${m.directorates.length} دوائر تابعة',
                            ),
                        ],
                        if (extras.isNotEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 14, vertical: 4),
                            child: Text(
                              'جهات تشريعية ومحلية (نماذج مرجعية)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.accentGold,
                              ),
                            ),
                          ),
                          for (final id in extras)
                            tile(
                              id,
                              _ministryDisplayName(id, _builtInTemplates),
                              '${counts[id]} نموذجاً مرجعياً',
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('إلغاء'),
              ),
            ],
          );
        },
      ),
    );

    if (selected == null || !mounted) return; // dismissed without choosing
    setState(() {
      _filterMinistryId = selected == '__all__' ? null : selected;
      _filterDirectorateName = null;
      _groupByMinistry = false;
    });
  }

  Widget _buildTemplatesGrid(
    List<OfficialTemplate> templates, {
    required bool isCustom,
  }) {
    final filtered = templates.where(_matchesSearch).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'بحث في قوالبي المحفوظة...',
            ),
            onChanged: (v) => setState(() => _searchQuery = v.trim()),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      isCustom
                          ? 'لم تقم بحفظ أي قوالب مخصصة بعد. يمكنك حفظ أي كتاب كقالب من داخل المحرر.'
                          : 'لا توجد قوالب مطابقة للبحث.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : _buildTemplateGrid(filtered, isCustom: isCustom),
        ),
      ],
    );
  }

  Widget _buildTemplateGrid(
    List<OfficialTemplate> templates, {
    required bool isCustom,
  }) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 270,
        mainAxisExtent: 352,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
      ),
      itemCount: templates.length,
      itemBuilder: (context, index) =>
          _buildTemplateCard(templates[index], isCustom: isCustom),
    );
  }

  Widget _buildTemplateCard(
    OfficialTemplate tpl, {
    required bool isCustom,
  }) {
    final colors = context.appColors;
    final spec = IraqiMinistryCatalog.byId(tpl.ministryId);
    final logoAsset = tpl.ministryId == null
        ? null
        : _ministryLogoAsset(tpl.ministryId!);
    final basePillColor = Color(spec?.primaryColorValue ?? 0xFF0F2744);
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final pillColor = isDarkTheme
        ? (Color.lerp(basePillColor, Colors.white, 0.65) ?? basePillColor)
        : basePillColor;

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
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: colors.subtleFill,
                    padding: const EdgeInsets.all(10),
                    child: DocumentPreviewWidget(
                      page: tpl.document.pages.first,
                      showPageNumbers: tpl.document.showPageNumbers,
                      totalPages: tpl.document.pages.length,
                      pageNumberFormat: tpl.document.pageNumberFormat,
                    ),
                  ),
                  if (tpl.referenceImageAsset != null)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.accentGold.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'نموذج مرجعي',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 122,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (logoAsset != null) ...[
                          Image.asset(
                            logoAsset,
                            width: 20,
                            height: 20,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            tpl.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        if (isCustom)
                          InkWell(
                            onTap: () async {
                              await widget.repository
                                  .deleteCustomTemplate(tpl.id);
                              await _refreshData();
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(2),
                              child: Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: Colors.red,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: pillColor.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            tpl.letterKind == OfficialLetterKind.general
                                ? 'قالب رسمي'
                                : tpl.letterKind.labelAr,
                            style: TextStyle(
                              fontSize: 10,
                              color: pillColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            tpl.directorateName ?? tpl.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Expanded(
                      child: Text(
                        tpl.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          height: 1.35,
                          color: colors.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- assets

  Widget _buildAssetsSection() {
    final colors = context.appColors;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          sliver: SliverToBoxAdapter(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                const Text(
                  'مكتبة الشعارات الرسمية والأختام والتواقيع',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                ElevatedButton.icon(
                  onPressed: _importAssetFromDisk,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('استيراد أصل جديد'),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          sliver: SliverToBoxAdapter(
            child: Text(
              'الشعارات الرسمية العراقية المدمجة (${_officialLogos.length} شعاراً) — تعمل دون إنترنت وتُدرج من المحرر',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: colors.accent,
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 160,
              mainAxisExtent: 140,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final logo = _officialLogos[index];
                return Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _showOfficialLogoDetails(logo),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Image.asset(
                              logo.assetPath,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            logo.nameAr,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
              childCount: _officialLogos.length,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          sliver: SliverToBoxAdapter(
            child: Text(
              'أصولي المستوردة (${_assets.length})',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        if (_assets.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'لم تستورد أي أصول مخصصة بعد. استورد شعاراتك وأختامك وتواقيعك لاستخدامها في الكتب الرسمية.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index.isOdd) return const Divider(height: 1);
                final asset = _assets[index ~/ 2];
                return ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(asset.name),
                  subtitle: Text(asset.category),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () async {
                      final deleted =
                          await widget.repository.deleteAssetSafely(asset.id);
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
              childCount: _assets.length * 2 - 1,
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }

  void _showOfficialLogoDetails(OfficialLogoEntry logo) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(logo.nameAr, style: const TextStyle(fontSize: 15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 180,
              height: 180,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Image.asset(logo.assetPath, fit: BoxFit.contain),
            ),
            const SizedBox(height: 12),
            const Text(
              'شعار رسمي شفاف عالي الدقة مدمج في التطبيق. يمكنك إدراجه في أي كتاب من زر «الشعارات الرسمية للوزارات» داخل المحرر.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إغلاق'),
          ),
          if (logo.ministryId != null)
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                setState(() {
                  _selectedSection = 1;
                  _filterMinistryId = logo.ministryId;
                  _filterDirectorateName = null;
                  _groupByMinistry = false;
                });
              },
              icon: const Icon(Icons.auto_awesome_mosaic_outlined, size: 18),
              label: const Text('نماذج الجهة'),
            ),
        ],
      ),
    );
  }

  Widget _buildSettingsSection() {
    return ListView(
      key: const ValueKey('settings-scroll-view'),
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
        const SizedBox(height: 16),
        BackupSection(
          repository: widget.repository,
          themeController: _themeController,
          onRestored: _refreshData,
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            key: const ValueKey('settings-diagnostics-tile'),
            leading: const Icon(Icons.bug_report_outlined),
            title: const Text('سجل الأخطاء وتقرير الدعم الفني'),
            subtitle: const Text(
              'عرض الأخطاء المسجلة محلياً ونسخ أو تصدير تقرير تشخيصي كامل.',
            ),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => unawaited(DiagnosticsSheet.show(context)),
          ),
        ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: const DeveloperInfoSection(),
          ),
        ),
        const SizedBox(height: 12),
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
