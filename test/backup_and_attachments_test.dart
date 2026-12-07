import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kutub_studio/core/diagnostics_service.dart';
import 'package:kutub_studio/domain/document_models.dart';
import 'package:kutub_studio/domain/phrase_bank.dart';
import 'package:kutub_studio/domain/smart_fields.dart';
import 'package:kutub_studio/engine/persistence/attachment_service.dart';
import 'package:kutub_studio/engine/persistence/backup_service.dart';
import 'package:kutub_studio/engine/persistence/project_repository.dart';
import 'package:kutub_studio/engine/templates/template_engine.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final createdDirs = <Directory>[];

  Future<Directory> tempDir(String prefix) async {
    final dir = await Directory.systemTemp.createTemp(prefix);
    createdDirs.add(dir);
    return dir;
  }

  tearDownAll(() async {
    DiagnosticsService.instance.debugReset();
    for (final dir in createdDirs) {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    }
  });

  setUp(() {
    DiagnosticsService.instance.debugReset();
  });

  group('AttachmentService', () {
    test('imports, verifies SHA-256, detects tampering, exports and deletes',
        () async {
      final root = await tempDir('kutub_att_');
      final dl = await tempDir('kutub_att_dl_');
      final repo = ProjectRepository(overrideRootDir: root);
      final service = repo.attachments;

      final pdfBytes = Uint8List.fromList(utf8.encode('%PDF-1.7 test payload'));
      final imported = await service.importFiles(
        documentId: 'doc/1',
        inputs: [
          AttachmentInput(name: 'أمر إداري.pdf', bytes: pdfBytes),
          AttachmentInput(name: 'seal.png', bytes: Uint8List.fromList([1, 2, 3, 4])),
        ],
      );
      expect(imported.length, 2);
      expect(imported.first.extension, '.pdf');
      expect(imported.first.storedName, startsWith('attachments/doc_1/'));
      expect(imported.first.sha256, sha256.convert(pdfBytes).toString());
      expect(imported.last.isImage, isTrue);

      final ok = await service.verify(imported.first);
      expect(ok.isValid, isTrue);

      // Tamper with stored bytes -> hash & size checks fail.
      final file = await service.resolveFile(imported.first.storedName);
      await file.writeAsBytes(Uint8List.fromList([9, 9, 9]), flush: true);
      final bad = await service.verify(imported.first);
      expect(bad.exists, isTrue);
      expect(bad.isValid, isFalse);

      // Restore original content, export to downloads, then delete.
      await file.writeAsBytes(pdfBytes, flush: true);
      final exported = await service.exportAttachment(
        imported.first,
        placement: ExportPlacement.downloads,
        overrideDownloadsDir: dl,
      );
      expect(exported, isNotNull);
      final exportedFile = File(exported!.filePath!);
      expect(await exportedFile.readAsBytes(), pdfBytes);

      await service.deleteAttachment(imported.first);
      expect(await file.exists(), isFalse);
      expect((await service.verify(imported.first)).isValid, isFalse);
    });

    test('rejects traversal paths, unsupported extensions and oversized files',
        () async {
      final root = await tempDir('kutub_att_sec_');
      final service = ProjectRepository(overrideRootDir: root).attachments;

      expect(
        () => service.resolveFile('../outside.pdf'),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        () => service.resolveFile('attachments/../../outside.pdf'),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        () => service.importFiles(
          documentId: 'd1',
          inputs: [
            AttachmentInput(
              name: 'virus.exe',
              bytes: Uint8List.fromList([1, 2]),
            ),
          ],
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        () => service.importFiles(
          documentId: 'd1',
          inputs: [
            AttachmentInput(
              name: 'huge.zip',
              bytes: Uint8List(AttachmentService.maxFileBytes + 1),
            ),
          ],
        ),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('clones attachments for duplicated documents and syncs smart field',
        () async {
      final root = await tempDir('kutub_att_clone_');
      final service = ProjectRepository(overrideRootDir: root).attachments;
      final imported = await service.importFiles(
        documentId: 'docA',
        inputs: [
          AttachmentInput(name: 'كتاب.pdf', bytes: Uint8List.fromList([5, 6, 7])),
        ],
      );
      final cloned = await service.cloneForDocument(imported, 'docB');
      expect(cloned.single.id, isNot(imported.single.id));
      expect(cloned.single.storedName, startsWith('attachments/docB/'));
      expect((await service.verify(cloned.single)).isValid, isTrue);

      var doc = TemplateEngine.createBlankDocument();
      doc = AttachmentService.withUpdatedAttachmentList(doc, cloned);
      expect(doc.attachments.length, 1);
      expect(
        SmartFieldBinder.extractValues(doc)[SmartFieldId.attachments],
        contains('كتاب.pdf'),
      );
    });
  });

  group('BackupService (.kutubbackup)', () {
    Future<({ProjectRepository repo, OfficialDocument doc, Uint8List bytes})>
        buildPopulatedBackup() async {
      final root = await tempDir('kutub_bk_src_');
      final repo = ProjectRepository(overrideRootDir: root);

      // 1. Imported asset + project using it as an element image + attachment.
      final rawImage = File(p.join(root.path, 'source_logo.png'));
      await rawImage.writeAsBytes(Uint8List.fromList([137, 80, 78, 71, 1, 2, 3]));
      final asset = await repo.importAsset(
        rawImage.path,
        name: 'شعار الدائرة',
        category: 'شعارات',
      );

      final atts = await repo.attachments.importFiles(
        documentId: 'proj1',
        inputs: [
          AttachmentInput(
            name: 'أمر تكليف.pdf',
            bytes: Uint8List.fromList([37, 80, 68, 70, 10, 20]),
          ),
        ],
      );

      var doc = TemplateEngine.createBlankDocument(name: 'كتاب إداري 102');
      doc = doc.copyWith(
        id: 'proj1',
        showPageNumbers: true,
        pageNumberFormat: PageNumberFormat.slashArabic,
        attachments: atts,
        pages: [
          doc.pages.first.copyWith(
            elements: [
              ...doc.pages.first.elements,
              DocElement(
                id: 'logo-el',
                name: 'الشعار',
                type: ElementType.image,
                x: 80,
                y: 10,
                width: 30,
                height: 30,
                imagePath: asset.filePath,
              ),
            ],
          ),
        ],
      );
      await repo.saveProject(doc);

      final tpl = OfficialTemplate(
        id: 'tpl1',
        name: 'قالب مخصص للمخاطبات',
        category: 'قوالبي',
        description: 'قالب اختباري',
        document: doc,
      );
      await repo.saveCustomTemplate(tpl);
      await repo.saveCustomPhrases([
        const PhraseItem(
          id: 'phrase-x',
          category: PhraseCategory.custom,
          title: 'عبارة مخصصة',
          text: 'يرجى الإيعاز بالتنفيذ حسب الأصول.',
          isCustom: true,
        ),
      ]);
      await repo.updateWorkspacePreference('smartFieldDefaults', {
        'signerName': 'كنان',
      });

      final service = BackupService(repo);
      final bytes = await service.createBackup(
        themeMode: 'dark',
        includeDiagnostics: true,
      );
      return (repo: repo, doc: doc, bytes: bytes);
    }

    test('inspect reports counts without touching disk', () async {
      final built = await buildPopulatedBackup();
      final inspection = await BackupService(built.repo).inspectBackup(built.bytes);
      expect(inspection.projectCount, 1);
      expect(inspection.templateCount, 1);
      expect(inspection.assetCount, 1);
      expect(inspection.attachmentCount, 1);
      expect(inspection.customPhraseCount, 1);
      expect(inspection.totalUncompressedBytes, greaterThan(0));
    });

    test('full cross-device round trip restores projects, templates, assets, '
        'attachments, phrases and preferences with rebound paths', () async {
      final built = await buildPopulatedBackup();
      final targetRoot = await tempDir('kutub_bk_dst_');
      final targetRepo = ProjectRepository(overrideRootDir: targetRoot);
      final targetService = BackupService(targetRepo);

      final summary = await targetService.restoreBackup(built.bytes);
      expect(summary.projectsRestored, 1);
      expect(summary.templatesRestored, 1);
      expect(summary.attachmentsRestored, 1);
      expect(summary.customPhrasesRestored, 1);
      expect(summary.restoredThemeMode, 'dark');

      final restored = await targetRepo.loadProject('proj1');
      expect(restored, isNotNull);
      expect(restored!.name, 'كتاب إداري 102');
      expect(restored.pageNumberFormat, PageNumberFormat.slashArabic);
      expect(
        (await targetRepo.attachments.verify(restored.attachments.single))
            .isValid,
        isTrue,
      );

      final logoEl =
          restored.pages.first.elements.firstWhere((e) => e.id == 'logo-el');
      expect(logoEl.imagePath, isNotNull);
      expect(p.isWithin(targetRoot.path, logoEl.imagePath!), isTrue);
      expect(await File(logoEl.imagePath!).exists(), isTrue);

      final templates = await targetRepo.listCustomTemplates();
      expect(templates.single.id, 'tpl1');
      final tplLogo = templates.single.document.pages.first.elements
          .firstWhere((e) => e.id == 'logo-el');
      expect(await File(tplLogo.imagePath!).exists(), isTrue);

      final phrases = await targetRepo.loadCustomPhrases();
      expect(phrases.single.id, 'phrase-x');
      final prefs = await targetRepo.loadWorkspacePreferences();
      expect(prefs['themeMode'], 'dark');
      expect(
        (prefs['smartFieldDefaults'] as Map)['signerName'],
        'كنان',
      );
    });

    test('merge keeps existing projects; replace removes them', () async {
      final built = await buildPopulatedBackup();
      final targetRoot = await tempDir('kutub_bk_mode_');
      final repo = ProjectRepository(overrideRootDir: targetRoot);
      final keep = TemplateEngine.createBlankDocument(name: 'مشروع حالي')
          .copyWith(id: 'local-only');
      await repo.saveProject(keep);

      final service = BackupService(repo);
      await service.restoreBackup(built.bytes, replaceExistingProjects: false);
      expect(await repo.loadProject('local-only'), isNotNull);
      expect(await repo.loadProject('proj1'), isNotNull);

      await service.restoreBackup(built.bytes, replaceExistingProjects: true);
      expect(await repo.loadProject('local-only'), isNull);
      expect(await repo.loadProject('proj1'), isNotNull);
    });

    test('rejects corrupted payloads and zip-slip entry names', () async {
      final built = await buildPopulatedBackup();
      final archive = ZipDecoder().decodeBytes(built.bytes);
      final manifestFile =
          archive.files.firstWhere((f) => f.name == 'manifest.json');
      final manifest = jsonDecode(
        utf8.decode(manifestFile.content as List<int>),
      ) as Map<String, dynamic>;

      // 1. Tamper a project byte without updating checksum.
      final tamperedArchive = Archive();
      for (final f in archive.files) {
        final data = Uint8List.fromList(f.content as List<int>);
        if (f.name == 'data/projects/proj1.kutub.json') {
          data[data.length - 3] ^= 0xFF;
        }
        tamperedArchive.addFile(ArchiveFile(f.name, data.length, data));
      }
      final tamperedBytes =
          Uint8List.fromList(ZipEncoder().encode(tamperedArchive)!);
      expect(
        () => BackupService(built.repo).restoreBackup(tamperedBytes),
        throwsA(isA<BackupFormatException>()),
      );

      // 2. Zip-slip entry with a matching manifest checksum must still fail.
      final evilData = Uint8List.fromList(utf8.encode('pwned'));
      final slipArchive = Archive();
      for (final f in archive.files) {
        if (f.name == 'manifest.json') continue;
        slipArchive.addFile(
          ArchiveFile(f.name, f.size, Uint8List.fromList(f.content as List<int>)),
        );
      }
      slipArchive.addFile(
        ArchiveFile('../evil.txt', evilData.length, evilData),
      );
      (manifest['checksums'] as Map<String, dynamic>)['../evil.txt'] =
          sha256.convert(evilData).toString();
      final manifestBytes = Uint8List.fromList(utf8.encode(jsonEncode(manifest)));
      slipArchive.addFile(
        ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
      );
      final slipBytes = Uint8List.fromList(ZipEncoder().encode(slipArchive)!);
      expect(
        () => BackupService(built.repo).restoreBackup(slipBytes),
        throwsA(isA<BackupFormatException>()),
      );
      final srcRoot = await built.repo.rootDirectory();
      expect(await File(p.join(srcRoot.parent.path, 'evil.txt')).exists(), isFalse);
      expect(await File(p.join(srcRoot.path, 'evil.txt')).exists(), isFalse);
    });

    test('mid-restore I/O failure rolls back every earlier change', () async {
      final built = await buildPopulatedBackup();
      final targetRoot = await tempDir('kutub_bk_rb_');
      final repo = ProjectRepository(overrideRootDir: targetRoot);

      final existing = TemplateEngine.createBlankDocument(name: 'الأصل')
          .copyWith(id: 'existing1');
      await repo.saveProject(existing);
      // The incoming backup also overwrites `existing1` before failing.
      await built.repo.saveProject(
        existing.copyWith(name: 'النسخة المعدلة من النسخة'),
      );
      final incomingBytes = await BackupService(built.repo).createBackup();
      await repo.saveCustomPhrases([
        const PhraseItem(
          id: 'orig-phrase',
          category: PhraseCategory.custom,
          title: 'أصلية',
          text: 'عبارة أصلية قبل الاستعادة',
          isCustom: true,
        ),
      ]);
      await repo.updateWorkspacePreference('themeMode', 'light');

      // Force a deterministic failure on template write AFTER attachments,
      // assets, projects and custom phrases have already been committed.
      final templatesDir = Directory(p.join(targetRoot.path, 'templates'));
      await templatesDir.create(recursive: true);
      final blocker = Directory(p.join(templatesDir.path, 'tpl1.tpl.json'));
      await blocker.create(recursive: true);
      await File(p.join(blocker.path, 'keep')).writeAsString('block');

      await expectLater(
        () => BackupService(repo).restoreBackup(incomingBytes),
        throwsA(isA<BackupFormatException>()),
      );

      // Rollback restored the exact pre-restore state:
      expect(await repo.loadProject('proj1'), isNull);
      expect((await repo.loadProject('existing1'))!.name, 'الأصل');
      final phrases = await repo.loadCustomPhrases();
      expect(phrases.map((e) => e.id), ['orig-phrase']);
      final attDir = await repo.attachmentsDirectory();
      final attFiles =
          await attDir.list(recursive: true).where((e) => e is File).toList();
      expect(attFiles, isEmpty);
      expect(
        (await repo.loadWorkspacePreferences())['themeMode'],
        'light',
      );
      // Staging & rollback working directories are cleaned up.
      final leftovers = await targetRoot
          .list()
          .where((e) => p.basename(e.path).startsWith('.restore_'))
          .toList();
      expect(leftovers, isEmpty);
    });
  });
}
