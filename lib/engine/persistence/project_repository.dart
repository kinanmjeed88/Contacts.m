import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/diagnostics_service.dart';
import '../../domain/document_models.dart';
import '../../domain/phrase_bank.dart';
import 'attachment_service.dart';

class ProjectRepository {
  static const _uuid = Uuid();
  final Directory? _overrideRootDir;
  late final AttachmentService attachments = AttachmentService(this);

  ProjectRepository({Directory? overrideRootDir})
      : _overrideRootDir = overrideRootDir;

  /// Sanitises an identifier used as a file/folder name.
  static String sanitizeId(String id) {
    final clean = id.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    return clean.isEmpty ? _uuid.v4() : clean;
  }

  Future<Directory> rootDirectory() async {
    if (_overrideRootDir != null) {
      if (!await _overrideRootDir.exists()) {
        await _overrideRootDir.create(recursive: true);
      }
      return _overrideRootDir;
    }
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDir.path, 'KutubOfficialStudio'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> _projectsDir() => _subDir('projects');
  Future<Directory> _templatesDir() => _subDir('templates');
  Future<Directory> assetsDirectory() => _subDir('assets');
  Future<Directory> attachmentsDirectory() => _subDir('attachments');
  Future<Directory> settingsDirectory() => _subDir('settings');

  Future<Directory> _subDir(String name) async {
    final root = await rootDirectory();
    final dir = Directory(p.join(root.path, name));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  String _safeId(String id) => sanitizeId(id);

  /// Atomic safe write: write temp -> verify valid JSON -> backup previous -> replace.
  Future<void> atomicWriteJson(File target, Map<String, dynamic> data) async {
    final encoded = const JsonEncoder.withIndent('  ').convert(data);
    // Verify JSON round-trip before touching disk
    jsonDecode(encoded);

    if (!await target.parent.exists()) {
      await target.parent.create(recursive: true);
    }
    final tmp = File('${target.path}.tmp');
    final bak = File('${target.path}.bak');

    await tmp.writeAsString(encoded, flush: true);
    final verifyContent = await tmp.readAsString();
    jsonDecode(verifyContent);

    if (await target.exists()) {
      await target.copy(bak.path);
      // Windows refuses rename() over an existing file on some filesystems;
      // `.bak` already holds the previous good state if interrupted here.
      await target.delete();
    }
    await tmp.rename(target.path);
  }

  Future<Map<String, dynamic>?> safeReadJson(File target) async {
    try {
      if (await target.exists()) {
        final raw = await target.readAsString();
        return jsonDecode(raw) as Map<String, dynamic>;
      }
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('repository.read', error, stack);
      // Fall back to backup file if primary is corrupted
      final bak = File('${target.path}.bak');
      if (await bak.exists()) {
        try {
          final raw = await bak.readAsString();
          return jsonDecode(raw) as Map<String, dynamic>;
        } catch (bakError, bakStack) {
          DiagnosticsService.instance
              .captureError('repository.readBackup', bakError, bakStack);
          return null;
        }
      }
    }
    return null;
  }

  // --- Projects ---
  Future<void> saveProject(OfficialDocument doc) async {
    try {
      final dir = await _projectsDir();
      final file = File(p.join(dir.path, '${_safeId(doc.id)}.kutub.json'));
      await atomicWriteJson(file, doc.toJson());
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('repository.saveProject', error, stack);
      rethrow;
    }
  }

  Future<OfficialDocument?> loadProject(String id) async {
    final dir = await _projectsDir();
    final file = File(p.join(dir.path, '${_safeId(id)}.kutub.json'));
    final json = await safeReadJson(file);
    if (json == null) return null;
    return rebindLocalPaths(OfficialDocument.fromJson(json));
  }

  Future<List<OfficialDocument>> listProjects() async {
    final dir = await _projectsDir();
    final entities = await dir.list().toList();
    final docs = <OfficialDocument>[];
    for (final entity in entities) {
      if (entity is File && entity.path.endsWith('.kutub.json')) {
        final json = await safeReadJson(entity);
        if (json != null) {
          try {
            docs.add(await rebindLocalPaths(OfficialDocument.fromJson(json)));
          } catch (error, stack) {
            DiagnosticsService.instance.captureError(
              'repository.parseProject(${p.basename(entity.path)})',
              error,
              stack,
            );
          }
        }
      }
    }
    docs.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return docs;
  }

  Future<void> deleteProject(String id) async {
    final dir = await _projectsDir();
    final file = File(p.join(dir.path, '${_safeId(id)}.kutub.json'));
    final bak = File('${file.path}.bak');
    if (await file.exists()) await file.delete();
    if (await bak.exists()) await bak.delete();
    await attachments.deleteAllForDocument(id);
  }

  Future<OfficialDocument> duplicateProject(OfficialDocument doc) async {
    final now = DateTime.now();
    final newId = _uuid.v4();
    final clonedAttachments =
        await attachments.cloneForDocument(doc.attachments, newId);
    final copy = doc.copyWith(
      id: newId,
      name: '${doc.name} (نسخة)',
      createdAt: now,
      updatedAt: now,
      attachments: clonedAttachments,
    );
    await saveProject(copy);
    return copy;
  }

  // --- Custom Templates ---
  Future<void> saveCustomTemplate(OfficialTemplate template) async {
    final dir = await _templatesDir();
    final file = File(p.join(dir.path, '${_safeId(template.id)}.tpl.json'));
    await atomicWriteJson(file, template.toJson());
  }

  Future<List<OfficialTemplate>> listCustomTemplates() async {
    final dir = await _templatesDir();
    final entities = await dir.list().toList();
    final list = <OfficialTemplate>[];
    for (final entity in entities) {
      if (entity is File && entity.path.endsWith('.tpl.json')) {
        final json = await safeReadJson(entity);
        if (json != null) {
          try {
            list.add(OfficialTemplate.fromJson(json));
          } catch (error, stack) {
            DiagnosticsService.instance.captureError(
              'repository.parseTemplate(${p.basename(entity.path)})',
              error,
              stack,
            );
          }
        }
      }
    }
    return list;
  }

  Future<void> deleteCustomTemplate(String id) async {
    final dir = await _templatesDir();
    final file = File(p.join(dir.path, '${_safeId(id)}.tpl.json'));
    final bak = File('${file.path}.bak');
    if (await file.exists()) await file.delete();
    if (await bak.exists()) await bak.delete();
  }

  // --- Asset Library ---
  Future<File> _assetIndexFile() async {
    final dir = await assetsDirectory();
    return File(p.join(dir.path, 'assets_index.json'));
  }

  Future<List<AssetItem>> listAssets() async {
    final indexFile = await _assetIndexFile();
    final json = await safeReadJson(indexFile);
    if (json == null) return [];
    final items = json['items'] as List<dynamic>? ?? const [];
    final assetsDir = await assetsDirectory();
    return items.map((raw) {
      final item = AssetItem.fromJson(raw as Map<String, dynamic>);
      if (item.isBundled) return item;
      final local = File(p.join(assetsDir.path, p.basename(item.filePath)));
      return item.copyWith(filePath: local.path);
    }).toList();
  }

  Future<AssetItem> importAsset(
    String sourceFilePath, {
    required String name,
    required String category,
  }) async {
    final source = File(sourceFilePath);
    if (!await source.exists()) {
      throw const FileSystemException('الملف المحدد غير موجود');
    }
    final sizeBytes = await source.length();
    if (sizeBytes > 25 * 1024 * 1024) {
      throw const FileSystemException('حجم الملف يتجاوز الحد المسموح (25 MB)');
    }
    final dir = await assetsDirectory();
    final id = _uuid.v4();
    final ext = p.extension(sourceFilePath).toLowerCase();
    final allowedExts = {'.png', '.jpg', '.jpeg', '.webp'};
    final safeExt = allowedExts.contains(ext) ? ext : '.png';
    final dest = File(p.join(dir.path, '$id$safeExt'));
    await source.copy(dest.path);

    final item = AssetItem(
      id: id,
      name: name.trim().isEmpty
          ? p.basenameWithoutExtension(sourceFilePath)
          : name.trim(),
      category: category,
      filePath: dest.path,
      isBundled: false,
      createdAt: DateTime.now(),
    );

    final all = await listAssets();
    all.insert(0, item);
    await atomicWriteJson(await _assetIndexFile(), {
      'items': all.map((e) => e.toJson()).toList(),
    });
    return item;
  }

  Future<bool> isAssetUsedInProjects(String assetId) async {
    final projects = await listProjects();
    for (final doc in projects) {
      for (final page in doc.pages) {
        for (final el in page.elements) {
          if (el.assetId == assetId) return true;
        }
      }
    }
    return false;
  }

  Future<bool> deleteAssetSafely(String assetId) async {
    if (await isAssetUsedInProjects(assetId)) {
      return false; // Prevent deleting asset referenced in existing projects
    }
    final all = await listAssets();
    final matches = all.where((e) => e.id == assetId);
    final target = matches.isEmpty ? null : matches.first;
    if (target != null && !target.isBundled) {
      final f = File(target.filePath);
      if (await f.exists()) await f.delete();
    }
    all.removeWhere((e) => e.id == assetId);
    await atomicWriteJson(await _assetIndexFile(), {
      'items': all.map((e) => e.toJson()).toList(),
    });
    return true;
  }

  // --- Phrase bank & smart-field defaults ---
  Future<File> _phrasesFile() async =>
      File(p.join((await settingsDirectory()).path, 'custom_phrases.json'));

  Future<File> _preferencesFile() async =>
      File(p.join((await settingsDirectory()).path, 'workspace_prefs.json'));

  Future<List<PhraseItem>> loadCustomPhrases() async {
    final json = await safeReadJson(await _phrasesFile());
    final raw = json?['items'] as List<dynamic>? ?? const [];
    final result = <PhraseItem>[];
    for (final item in raw) {
      try {
        result.add(PhraseItem.fromJson(item as Map<String, dynamic>));
      } catch (error, stack) {
        DiagnosticsService.instance
            .captureError('repository.phrases', error, stack);
      }
    }
    return result;
  }

  Future<void> saveCustomPhrases(List<PhraseItem> phrases) async {
    await atomicWriteJson(await _phrasesFile(), {
      'items': phrases.map((e) => e.toJson()).toList(),
    });
  }

  /// Workspace preferences stored alongside projects so backups capture them:
  /// `favoritePhraseIds`, `smartFieldDefaults`, `themeMode`.
  Future<Map<String, dynamic>> loadWorkspacePreferences() async {
    return await safeReadJson(await _preferencesFile()) ?? <String, dynamic>{};
  }

  Future<void> saveWorkspacePreferences(Map<String, dynamic> prefs) async {
    await atomicWriteJson(await _preferencesFile(), prefs);
  }

  Future<void> updateWorkspacePreference(String key, Object? value) async {
    final prefs = await loadWorkspacePreferences();
    if (value == null) {
      prefs.remove(key);
    } else {
      prefs[key] = value;
    }
    await saveWorkspacePreferences(prefs);
  }

  // --- Portable path rebinding ---

  /// Resolves a possibly relocated local file path against the current root.
  ///
  /// * `repo://...` URIs (written inside backup archives) map under root.
  /// * Absolute paths from another device/install are remapped by basename
  ///   into `assets/` or `attachments/` when the original location no longer
  ///   exists, so restored letters never lose their logos or seals.
  Future<String> resolveLocalPath(String rawPath) async {
    final root = await rootDirectory();
    if (rawPath.startsWith('repo://')) {
      final rel = rawPath.substring('repo://'.length);
      return p.normalize(p.join(root.path, p.joinAll(rel.split('/'))));
    }
    if (await File(rawPath).exists()) return rawPath;
    final base = p.basename(rawPath);
    final normalized = rawPath.replaceAll('\\', '/');
    if (normalized.contains('/attachments/')) {
      final idx = normalized.lastIndexOf('/attachments/');
      final rel = normalized.substring(idx + 1);
      return p.join(root.path, p.joinAll(rel.split('/')));
    }
    return p.join((await assetsDirectory()).path, base);
  }

  Future<OfficialDocument> rebindLocalPaths(OfficialDocument doc) async {
    final hasLocalImages = doc.pages.any(
      (page) =>
          (page.referenceImagePath != null && !page.referenceIsBundled) ||
          page.elements.any(
            (el) => el.imagePath != null && !el.isBundledAsset,
          ),
    );
    if (!hasLocalImages) return doc;

    final root = await rootDirectory();
    final assetsDir = await assetsDirectory();
    String resolveSync(String rawPath) {
      if (rawPath.startsWith('repo://')) {
        final rel = rawPath.substring('repo://'.length);
        return p.normalize(p.join(root.path, p.joinAll(rel.split('/'))));
      }
      if (File(rawPath).existsSync()) return rawPath;
      final normalized = rawPath.replaceAll('\\', '/');
      if (normalized.contains('/attachments/')) {
        final idx = normalized.lastIndexOf('/attachments/');
        return p.join(root.path, p.joinAll(normalized.substring(idx + 1).split('/')));
      }
      return p.join(assetsDir.path, p.basename(rawPath));
    }

    var changed = false;
    final pages = <DocPage>[];
    for (final page in doc.pages) {
      var nextPage = page;
      if (page.referenceImagePath != null && !page.referenceIsBundled) {
        final resolved = resolveSync(page.referenceImagePath!);
        if (resolved != page.referenceImagePath) {
          nextPage = nextPage.copyWith(referenceImagePath: resolved);
          changed = true;
        }
      }
      var elChanged = false;
      final elements = <DocElement>[];
      for (final el in nextPage.elements) {
        if (el.imagePath != null && !el.isBundledAsset) {
          final resolved = resolveSync(el.imagePath!);
          if (resolved != el.imagePath) {
            elements.add(el.copyWith(imagePath: resolved));
            elChanged = true;
            changed = true;
            continue;
          }
        }
        elements.add(el);
      }
      if (elChanged) nextPage = nextPage.copyWith(elements: elements);
      pages.add(nextPage);
    }
    return changed ? doc.copyWith(pages: pages) : doc;
  }
}
