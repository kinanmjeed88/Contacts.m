import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../domain/document_models.dart';

class ProjectRepository {
  static const _uuid = Uuid();
  final Directory? _overrideRootDir;

  ProjectRepository({Directory? overrideRootDir})
      : _overrideRootDir = overrideRootDir;

  Future<Directory> _rootDir() async {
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

  Future<Directory> _projectsDir() async {
    final root = await _rootDir();
    final dir = Directory(p.join(root.path, 'projects'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<Directory> _templatesDir() async {
    final root = await _rootDir();
    final dir = Directory(p.join(root.path, 'templates'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<Directory> _assetsDir() async {
    final root = await _rootDir();
    final dir = Directory(p.join(root.path, 'assets'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  String _safeId(String id) {
    final clean = id.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    return clean.isEmpty ? _uuid.v4() : clean;
  }

  /// Atomic safe write: write temp -> verify valid JSON -> backup previous -> replace
  Future<void> _atomicWriteJson(File target, Map<String, dynamic> data) async {
    final encoded = const JsonEncoder.withIndent('  ').convert(data);
    // Verify JSON round-trip before touching disk
    jsonDecode(encoded);

    final tmp = File('${target.path}.tmp');
    final bak = File('${target.path}.bak');

    await tmp.writeAsString(encoded, flush: true);
    final verifyContent = await tmp.readAsString();
    jsonDecode(verifyContent);

    if (await target.exists()) {
      await target.copy(bak.path);
    }
    await tmp.rename(target.path);
  }

  Future<Map<String, dynamic>?> _safeReadJson(File target) async {
    try {
      if (await target.exists()) {
        final raw = await target.readAsString();
        return jsonDecode(raw) as Map<String, dynamic>;
      }
    } catch (_) {
      // Fall back to backup file if primary is corrupted
      final bak = File('${target.path}.bak');
      if (await bak.exists()) {
        try {
          final raw = await bak.readAsString();
          return jsonDecode(raw) as Map<String, dynamic>;
        } catch (_) {
          return null;
        }
      }
    }
    return null;
  }

  // --- Projects ---
  Future<void> saveProject(OfficialDocument doc) async {
    final dir = await _projectsDir();
    final file = File(p.join(dir.path, '${_safeId(doc.id)}.kutub.json'));
    await _atomicWriteJson(file, doc.toJson());
  }

  Future<OfficialDocument?> loadProject(String id) async {
    final dir = await _projectsDir();
    final file = File(p.join(dir.path, '${_safeId(id)}.kutub.json'));
    final json = await _safeReadJson(file);
    if (json == null) return null;
    return OfficialDocument.fromJson(json);
  }

  Future<List<OfficialDocument>> listProjects() async {
    final dir = await _projectsDir();
    final entities = await dir.list().toList();
    final docs = <OfficialDocument>[];
    for (final entity in entities) {
      if (entity is File && entity.path.endsWith('.kutub.json')) {
        final json = await _safeReadJson(entity);
        if (json != null) {
          docs.add(OfficialDocument.fromJson(json));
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
  }

  Future<OfficialDocument> duplicateProject(OfficialDocument doc) async {
    final now = DateTime.now();
    final copy = doc.copyWith(
      id: _uuid.v4(),
      name: '${doc.name} (نسخة)',
      createdAt: now,
      updatedAt: now,
    );
    await saveProject(copy);
    return copy;
  }

  // --- Custom Templates ---
  Future<void> saveCustomTemplate(OfficialTemplate template) async {
    final dir = await _templatesDir();
    final file = File(p.join(dir.path, '${_safeId(template.id)}.tpl.json'));
    await _atomicWriteJson(file, template.toJson());
  }

  Future<List<OfficialTemplate>> listCustomTemplates() async {
    final dir = await _templatesDir();
    final entities = await dir.list().toList();
    final list = <OfficialTemplate>[];
    for (final entity in entities) {
      if (entity is File && entity.path.endsWith('.tpl.json')) {
        final json = await _safeReadJson(entity);
        if (json != null) {
          list.add(OfficialTemplate.fromJson(json));
        }
      }
    }
    return list;
  }

  Future<void> deleteCustomTemplate(String id) async {
    final dir = await _templatesDir();
    final file = File(p.join(dir.path, '${_safeId(id)}.tpl.json'));
    if (await file.exists()) await file.delete();
  }

  // --- Asset Library ---
  Future<File> _assetIndexFile() async {
    final dir = await _assetsDir();
    return File(p.join(dir.path, 'assets_index.json'));
  }

  Future<List<AssetItem>> listAssets() async {
    final indexFile = await _assetIndexFile();
    final json = await _safeReadJson(indexFile);
    if (json == null) return [];
    final items = json['items'] as List<dynamic>? ?? const [];
    return items
        .map((e) => AssetItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AssetItem> importAsset({
    required String sourceFilePath,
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
    final dir = await _assetsDir();
    final id = _uuid.v4();
    final ext = p.extension(sourceFilePath).toLowerCase();
    final allowedExts = {'.png', '.jpg', '.jpeg', '.webp'};
    final safeExt = allowedExts.contains(ext) ? ext : '.png';
    final dest = File(p.join(dir.path, '$id$safeExt'));
    await source.copy(dest.path);

    final item = AssetItem(
      id: id,
      name: name.trim().isEmpty ? p.basenameWithoutExtension(sourceFilePath) : name.trim(),
      category: category,
      filePath: dest.path,
      isBundled: false,
      createdAt: DateTime.now(),
    );

    final all = await listAssets();
    all.insert(0, item);
    await _atomicWriteJson(await _assetIndexFile(), {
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
    await _atomicWriteJson(await _assetIndexFile(), {
      'items': all.map((e) => e.toJson()).toList(),
    });
    return true;
  }
}
