import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/diagnostics_service.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/document/document_controller.dart';
import '../../engine/persistence/attachment_service.dart';
import '../../engine/persistence/project_repository.dart';

/// Manages files attached to the open official letter: import, integrity
/// verification, notes, export, insert-image-to-page and smart-field sync.
class AttachmentsSheet extends StatefulWidget {
  final DocumentController controller;
  final ProjectRepository repository;
  final VoidCallback? onChanged;

  const AttachmentsSheet({
    super.key,
    required this.controller,
    required this.repository,
    this.onChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required DocumentController controller,
    required ProjectRepository repository,
    VoidCallback? onChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AttachmentsSheet(
        controller: controller,
        repository: repository,
        onChanged: onChanged,
      ),
    );
  }

  @override
  State<AttachmentsSheet> createState() => _AttachmentsSheetState();
}

class _AttachmentsSheetState extends State<AttachmentsSheet> {
  final Map<String, AttachmentIntegrityReport> _reports = {};
  bool _busy = false;
  bool _syncSmartField = true;

  @override
  void initState() {
    super.initState();
    _verifyAll();
  }

  Future<void> _verifyAll() async {
    final service = widget.repository.attachments;
    for (final att in widget.controller.document.attachments) {
      final report = await service.verify(att);
      if (!mounted) return;
      setState(() => _reports[att.id] = report);
    }
  }

  Future<void> _pickAndImport() async {
    List<PlatformFile>? files;
    try {
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: 'اختر المرفقات',
        allowMultiple: true,
        withData: true,
        type: FileType.custom,
        allowedExtensions: AttachmentService.allowedExtensions
            .map((e) => e.substring(1))
            .toList(),
      );
      if (result == null || result.files.isEmpty) return;
      files = result.files;
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('attachments.pick', error, stack);
      _showError('تعذر فتح منتقي الملفات: $error');
      return;
    }

    setState(() => _busy = true);
    try {
      final inputs = files
          .map((f) => AttachmentInput(name: f.name, bytes: f.bytes, path: f.path))
          .toList();
      final imported = await widget.repository.attachments.importFiles(
        documentId: widget.controller.document.id,
        inputs: inputs,
      );
      if (!mounted) return;
      widget.controller.updateAttachments(
        [...widget.controller.document.attachments, ...imported],
        syncSmartField: _syncSmartField,
      );
      widget.onChanged?.call();
      await _verifyAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تمت إضافة ${imported.length} مرفق بنجاح')),
        );
      }
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('attachments.import', error, stack);
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(DocAttachment att) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف المرفق'),
        content: Text('هل تريد حذف المرفق "${att.name}" من هذه الوثيقة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.repository.attachments.deleteAttachment(att);
      if (!mounted) return;
      widget.controller.updateAttachments(
        widget.controller.document.attachments
            .where((a) => a.id != att.id)
            .toList(),
        syncSmartField: _syncSmartField,
      );
      setState(() => _reports.remove(att.id));
      widget.onChanged?.call();
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('attachments.delete', error, stack);
      _showError(error.toString());
    }
  }

  Future<void> _editNote(DocAttachment att) async {
    final noteController = TextEditingController(text: att.note);
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('ملاحظة المرفق — ${att.name}'),
        content: TextField(
          controller: noteController,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'مثال: نسخة مصدقة من كتاب التعيين',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(noteController.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    noteController.dispose();
    if (next == null || !mounted) return;
    widget.controller.updateAttachments(
      widget.controller.document.attachments
          .map((a) => a.id == att.id ? a.copyWith(note: next) : a)
          .toList(),
      syncSmartField: false,
    );
    widget.onChanged?.call();
  }

  Future<void> _export(DocAttachment att, ExportPlacement placement) async {
    try {
      final result = await widget.repository.attachments.exportAttachment(
        att,
        placement: placement,
      );
      if (!mounted || result == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ المرفق: ${result.fileName}')),
      );
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('attachments.export', error, stack);
      _showError(error.toString());
    }
  }

  Future<void> _insertImageIntoPage(DocAttachment att) async {
    try {
      final file = await widget.repository.attachments.resolveFile(att.storedName);
      if (!mounted) return;
      widget.controller.addImageElement(
        imagePath: file.path,
        isBundledAsset: false,
        name: att.name,
      );
      widget.onChanged?.call();
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أُدرجت صورة المرفق في الصفحة الحالية')),
      );
    } catch (error, stack) {
      DiagnosticsService.instance.captureError('attachments.insert', error, stack);
      _showError(error.toString());
    }
  }

  void _resyncField() {
    widget.controller.updateAttachments(
      widget.controller.document.attachments,
      syncSmartField: true,
    );
    widget.onChanged?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تحديث حقل المرفقات في الكتاب')),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red.shade700),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final size = MediaQuery.sizeOf(context);
    final attachments = widget.controller.document.attachments;
    final totalBytes =
        attachments.fold<int>(0, (sum, a) => sum + a.sizeBytes);

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: size.width > 720 ? 680.0 : size.width,
          maxHeight: size.height * 0.85,
        ),
        child: Material(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    Icon(Icons.attach_file, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'إدارة المرفقات (${attachments.length})',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            attachments.isEmpty
                                ? 'PDF، صور، Word، Excel، نصوص، ZIP — بحد أقصى 25 MB للملف'
                                : 'الحجم الكلي: ${AttachmentService.formatSize(totalBytes)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      key: const ValueKey('add-attachments-button'),
                      onPressed: _busy ? null : _pickAndImport,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('إضافة مرفقات'),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              if (_busy) const LinearProgressIndicator(minHeight: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'مزامنة حقل المرفقات في الكتاب تلقائياً',
                          style: TextStyle(fontSize: 12.5),
                        ),
                        value: _syncSmartField,
                        onChanged: (v) => setState(() => _syncSmartField = v),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: attachments.isEmpty ? null : _resyncField,
                      icon: const Icon(Icons.sync, size: 16),
                      label: const Text('تحديث الآن', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: attachments.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.attachment_outlined,
                              size: 44,
                              color: colors.secondaryText,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'لا توجد مرفقات مضافة لهذا الكتاب',
                              style: TextStyle(color: colors.secondaryText),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: attachments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) =>
                            _buildAttachmentCard(attachments[index], colors),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttachmentCard(DocAttachment att, AppThemeColors colors) {
    final report = _reports[att.id];
    final valid = report?.isValid;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _attachmentLeading(att, colors),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    att.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${att.extension.toUpperCase().replaceFirst('.', '')} • '
                        '${AttachmentService.formatSize(att.sizeBytes)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.secondaryText,
                        ),
                      ),
                      if (valid != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              valid
                                  ? Icons.verified_outlined
                                  : Icons.error_outline,
                              size: 13,
                              color: valid ? Colors.green.shade700 : Colors.red,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              valid ? 'تم التحقق من السلامة' : 'الملف مفقود أو معدّل',
                              style: TextStyle(
                                fontSize: 10.5,
                                color:
                                    valid ? Colors.green.shade700 : Colors.red,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  if (att.note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        att.note,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.secondaryText,
                        ),
                      ),
                    ),
                  Wrap(
                    spacing: 2,
                    children: [
                      TextButton.icon(
                        onPressed: () => _export(att, ExportPlacement.saveAs),
                        icon: const Icon(Icons.save_alt_outlined, size: 15),
                        label: const Text('حفظ نسخة', style: TextStyle(fontSize: 11.5)),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            _export(att, ExportPlacement.downloads),
                        icon: const Icon(Icons.download_outlined, size: 15),
                        label: const Text('إلى التنزيلات', style: TextStyle(fontSize: 11.5)),
                      ),
                      if (att.isImage)
                        TextButton.icon(
                          onPressed: () => _insertImageIntoPage(att),
                          icon: const Icon(Icons.add_photo_alternate_outlined, size: 15),
                          label: const Text('إدراج في الصفحة', style: TextStyle(fontSize: 11.5)),
                        ),
                      TextButton.icon(
                        onPressed: () => _editNote(att),
                        icon: const Icon(Icons.note_alt_outlined, size: 15),
                        label: const Text('ملاحظة', style: TextStyle(fontSize: 11.5)),
                      ),
                      IconButton(
                        tooltip: 'حذف المرفق',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                        onPressed: () => _delete(att),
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
  }

  Widget _attachmentLeading(DocAttachment att, AppThemeColors colors) {
    if (att.isImage) {
      return FutureBuilder<File>(
        future: widget.repository.attachments.resolveFile(att.storedName),
        builder: (context, snapshot) {
          final file = snapshot.data;
          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 46,
              height: 46,
              child: file != null
                  ? Image.file(
                      file,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _fileIcon(att, colors),
                    )
                  : ColoredBox(color: colors.subtleFill),
            ),
          );
        },
      );
    }
    return _fileIcon(att, colors);
  }

  Widget _fileIcon(DocAttachment att, AppThemeColors colors) {
    final ext = att.extension;
    final (icon, color) = switch (ext) {
      '.pdf' => (Icons.picture_as_pdf_outlined, Colors.red.shade700),
      '.doc' || '.docx' || '.odt' || '.rtf' =>
        (Icons.description_outlined, Colors.blue.shade700),
      '.xls' || '.xlsx' || '.ods' =>
        (Icons.table_chart_outlined, Colors.green.shade700),
      '.zip' => (Icons.folder_zip_outlined, Colors.amber.shade800),
      _ => (Icons.insert_drive_file_outlined, colors.primary),
    };
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: color),
    );
  }
}
