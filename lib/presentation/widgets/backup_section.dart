import 'package:flutter/material.dart';

import '../../core/diagnostics_service.dart';
import '../../core/theme.dart';
import '../../core/theme_controller.dart';
import '../../domain/document_models.dart';
import '../../engine/persistence/attachment_service.dart';
import '../../engine/persistence/backup_service.dart';
import '../../engine/persistence/project_repository.dart';

/// Shared backup & restore flows used by both Home Settings and the Editor.
class BackupActions {
  BackupActions._();

  static Future<void> createBackup(
    BuildContext context, {
    required ProjectRepository repository,
    required ExportPlacement placement,
    ThemeController? themeController,
    bool includeDiagnostics = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    _showBlockingProgress(context, 'جاري تجميع المشاريع والمرفقات والإعدادات…');
    try {
      final service = BackupService(repository);
      final result = await service.exportBackup(
        placement: placement,
        includeDiagnostics: includeDiagnostics,
        themeMode: themeController?.mode.name,
      );
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      if (result == null) return;
      await repository.updateWorkspacePreference(
        'lastBackupAt',
        DateTime.now().toIso8601String(),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text('تم حفظ النسخة الاحتياطية: ${result.fileName}'),
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('backup.ui.create', error, stack);
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        _showError(context, 'تعذر إنشاء النسخة الاحتياطية: $error');
      }
    }
  }

  static Future<bool> restoreBackup(
    BuildContext context, {
    required ProjectRepository repository,
    ThemeController? themeController,
  }) async {
    try {
      final bytes = await BackupService.pickBackupBytes();
      if (bytes == null || !context.mounted) return false;

      final service = BackupService(repository);
      final BackupInspection inspection;
      try {
        inspection = await service.inspectBackup(bytes);
      } on BackupFormatException catch (e) {
        if (context.mounted) _showError(context, e.messageAr);
        return false;
      }
      if (!context.mounted) return false;

      final replace = await _confirmRestore(context, inspection);
      if (replace == null || !context.mounted) return false;

      _showBlockingProgress(
        context,
        'جاري التحقق من البصمات واستعادة البيانات بأمان…',
      );
      final summary = await service.restoreBackup(
        bytes,
        replaceExistingProjects: replace,
      );
      if (summary.restoredThemeMode != null && themeController != null) {
        for (final mode in ThemeMode.values) {
          if (mode.name == summary.restoredThemeMode) {
            await themeController.setMode(mode);
          }
        }
      }
      await repository.updateWorkspacePreference(
        'lastRestoreAt',
        DateTime.now().toIso8601String(),
      );
      if (!context.mounted) return true;
      Navigator.of(context, rootNavigator: true).pop();
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle_outline, color: Colors.green, size: 36),
          title: const Text('اكتملت الاستعادة بنجاح'),
          content: Text(
            '• المشاريع المستعادة: ${summary.projectsRestored}\n'
            '• النماذج المخصصة: ${summary.templatesRestored}\n'
            '• ملفات المرفقات: ${summary.attachmentsRestored}\n'
            '• المواد والشعارات: ${summary.assetsRestored}\n'
            '• العبارات المحفوظة: ${summary.customPhrasesRestored}',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('حسناً'),
            ),
          ],
        ),
      );
      return true;
    } on BackupFormatException catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        _showError(context, e.messageAr);
      }
      return false;
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('backup.ui.restore', error, stack);
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).maybePop();
        _showError(context, 'حدث خطأ أثناء الاستعادة: $error');
      }
      return false;
    }
  }

  static Future<bool?> _confirmRestore(
    BuildContext context,
    BackupInspection inspection,
  ) {
    var replace = false;
    final t = inspection.createdAt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    final dateLabel = '${t.year}/${two(t.month)}/${two(t.day)} — '
        '${two(t.hour)}:${two(t.minute)}';

    return showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('تأكيد استعادة النسخة الاحتياطية'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _infoRow('تاريخ الإنشاء', dateLabel),
                  _infoRow('إصدار التطبيق', inspection.appVersion),
                  _infoRow('المشاريع', '${inspection.projectCount}'),
                  _infoRow('النماذج المخصصة', '${inspection.templateCount}'),
                  _infoRow('المرفقات', '${inspection.attachmentCount}'),
                  _infoRow('المواد والشعارات', '${inspection.assetCount}'),
                  _infoRow('العبارات المحفوظة', '${inspection.customPhraseCount}'),
                  _infoRow(
                    'الحجم بعد فك الضغط',
                    AttachmentService.formatSize(inspection.totalUncompressedBytes),
                  ),
                  for (final warning in inspection.warnings)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        warning,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  const SizedBox(height: 12),
                  RadioListTile<bool>(
                    value: false,
                    groupValue: replace,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'دمج آمن (موصى به)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text(
                      'يضيف محتوى النسخة ويحدّث المشاريع المتطابقة دون حذف مشاريعك الأخرى.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    onChanged: (v) => setDialogState(() => replace = v ?? false),
                  ),
                  RadioListTile<bool>(
                    value: true,
                    groupValue: replace,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'استبدال المشاريع والمرفقات الحالية',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text(
                      'يستبدل المشاريع والنماذج المخصصة والمرفقات الحالية بمحتوى النسخة.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    onChanged: (v) => setDialogState(() => replace = v ?? false),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton.icon(
              key: const ValueKey('confirm-restore-backup'),
              onPressed: () => Navigator.of(ctx).pop(replace),
              icon: const Icon(Icons.restore, size: 18),
              label: const Text('استعادة الآن'),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5))),
          Text(
            value,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  static void _showBlockingProgress(BuildContext context, String message) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(message, style: const TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _showError(BuildContext context, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.error_outline, color: Colors.red.shade700, size: 32),
        title: const Text('تعذرت العملية'),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('حسناً'),
          ),
        ],
      ),
    );
  }
}

/// Settings card offering comprehensive backup export & restore.
class BackupSection extends StatefulWidget {
  final ProjectRepository repository;
  final ThemeController? themeController;
  final VoidCallback? onRestored;

  const BackupSection({
    super.key,
    required this.repository,
    this.themeController,
    this.onRestored,
  });

  @override
  State<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends State<BackupSection> {
  bool _includeDiagnostics = false;
  String? _lastBackupLabel;

  @override
  void initState() {
    super.initState();
    _loadLastBackup();
  }

  Future<void> _loadLastBackup() async {
    final prefs = await widget.repository.loadWorkspacePreferences();
    final raw = prefs['lastBackupAt'] as String?;
    final parsed = raw == null ? null : DateTime.tryParse(raw)?.toLocal();
    if (!mounted || parsed == null) return;
    String two(int v) => v.toString().padLeft(2, '0');
    setState(() {
      _lastBackupLabel =
          '${parsed.year}/${two(parsed.month)}/${two(parsed.day)} ${two(parsed.hour)}:${two(parsed.minute)}';
    });
  }

  Future<void> _restore() async {
    final restored = await BackupActions.restoreBackup(
      context,
      repository: widget.repository,
      themeController: widget.themeController,
    );
    if (restored) widget.onRestored?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 22,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'النسخ الاحتياطي الشامل والاستعادة',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'ملف واحد (.${BackupService.fileExtension}) يضم جميع المشاريع، النماذج المخصصة، '
              'مكتبة الشعارات والصور، مرفقات الكتب، العبارات المحفوظة والقيم الافتراضية، '
              'محمي ببصمات تحقق SHA-256 وقابل للنقل بين الأجهزة.',
              style: TextStyle(
                fontSize: 12,
                height: 1.55,
                color: colors.secondaryText,
              ),
            ),
            if (_lastBackupLabel != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'آخر نسخة احتياطية: $_lastBackupLabel',
                  style: TextStyle(fontSize: 11.5, color: colors.primary),
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'تضمين سجل التشخيص في النسخة (للدعم الفني)',
                style: TextStyle(fontSize: 12.5),
              ),
              value: _includeDiagnostics,
              onChanged: (v) => setState(() => _includeDiagnostics = v),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const ValueKey('create-backup-saveas'),
                  onPressed: () async {
                    await BackupActions.createBackup(
                      context,
                      repository: widget.repository,
                      placement: ExportPlacement.saveAs,
                      themeController: widget.themeController,
                      includeDiagnostics: _includeDiagnostics,
                    );
                    await _loadLastBackup();
                  },
                  icon: const Icon(Icons.backup_outlined, size: 18),
                  label: const Text('إنشاء نسخة وحفظ باسم…'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('create-backup-downloads'),
                  onPressed: () async {
                    await BackupActions.createBackup(
                      context,
                      repository: widget.repository,
                      placement: ExportPlacement.downloads,
                      themeController: widget.themeController,
                      includeDiagnostics: _includeDiagnostics,
                    );
                    await _loadLastBackup();
                  },
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('حفظ في مجلد التنزيلات'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('restore-backup-button'),
                  onPressed: _restore,
                  icon: const Icon(Icons.restore_outlined, size: 18),
                  label: const Text('استعادة من نسخة…'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
