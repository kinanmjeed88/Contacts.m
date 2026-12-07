import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/diagnostics_service.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/export/export_engine.dart';

class ExportDialog extends StatefulWidget {
  final OfficialDocument document;
  final int activePageIndex;

  /// Where the exported file should go. Defaults to the document preference.
  final ExportPlacement? initialPlacement;

  const ExportDialog({
    super.key,
    required this.document,
    required this.activePageIndex,
    this.initialPlacement,
  });

  @override
  State<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<ExportDialog> {
  ExportFormat _format = ExportFormat.pdf;
  late int _dpi;
  int _jpegQuality = 92;
  bool _allPages = true;
  bool _busy = false;
  late ExportPlacement _placement;
  String? _statusMessage;
  String? _lastSavedPath;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _dpi = widget.document.exportDpi;
    _jpegQuality = widget.document.jpegQuality;
    _placement = widget.initialPlacement ?? widget.document.exportPlacement;
  }

  String get _extension => switch (_format) {
        ExportFormat.png => 'png',
        ExportFormat.jpeg => 'jpg',
        ExportFormat.pdf => 'pdf',
      };

  Future<void> _performExport() async {
    setState(() {
      _busy = true;
      _isError = false;
      _statusMessage = 'جاري تجهيز الملف عبر محرك الرسم الموحد...';
    });

    try {
      final page = widget.document.pages[widget.activePageIndex];
      final List<int>? indices =
          _allPages ? null : <int>[widget.activePageIndex];

      final Uint8List bytes;
      if (_format == ExportFormat.pdf) {
        bytes = await ExportEngine.exportDocumentToPdfBytes(
          widget.document,
          dpi: _dpi,
          pageIndices: indices,
        );
      } else {
        bytes = await _exportSinglePageBytes(page);
      }

      if (!mounted) return;
      setState(() => _statusMessage = 'اختر مكان الحفظ من نافذة النظام...');

      final result = await _runWithUserFeedback(() => ExportEngine.export(
            bytes: bytes,
            documentName: widget.document.name,
            extension: _extension,
            placement: _placement,
          ));

      if (!mounted) return;
      if (result == null) {
        setState(() {
          _busy = false;
          _statusMessage = 'تم إلغاء عملية الحفظ.';
        });
        return;
      }
      setState(() {
        _busy = false;
        _lastSavedPath = result.filePath;
        _statusMessage = _placement == ExportPlacement.saveAs
            ? 'تم حفظ الملف بنجاح: ${result.fileName}'
            : 'تم حفظ الملف داخل مجلد التحميلات:\n${result.filePath}';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم حفظ الملف: ${result.fileName}'),
          action: result.filePath == null
              ? null
              : SnackBarAction(
                  label: 'نسخ المسار',
                  onPressed: () => Clipboard.setData(
                    ClipboardData(text: result.filePath!),
                  ),
                ),
        ),
      );
    } catch (e, stack) {
      DiagnosticsService.instance.captureError('export', e, stack);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _isError = true;
        _statusMessage = 'حدث خطأ أثناء التصدير: $e';
      });
    }
  }

  Future<Uint8List> _exportSinglePageBytes(DocPage page) {
    final total = widget.document.pages.length;
    final number = widget.activePageIndex + 1;
    final numbered = widget.document.showPageNumbers;
    final format = widget.document.pageNumberFormat;
    if (_format == ExportFormat.jpeg) {
      return ExportEngine.exportPageToJpegBytes(
        page,
        dpi: _dpi,
        quality: _jpegQuality,
        pageNumber: number,
        totalPages: total,
        showPageNumbers: numbered,
        pageNumberFormat: format,
      );
    }
    return ExportEngine.exportPageToPngBytes(
      page,
      dpi: _dpi,
      pageNumber: number,
      totalPages: total,
      showPageNumbers: numbered,
      pageNumberFormat: format,
    );
  }

  /// Awaits [action] but keeps the dialog responsive and surfaces a clear
  /// message if the host platform has no save dialog (some Linux builds).
  Future<ExportResult?> _runWithUserFeedback(
    Future<ExportResult?> Function() action,
  ) async {
    try {
      return await action();
    } on MissingPluginException {
      if (_placement == ExportPlacement.saveAs) {
        if (mounted) {
          setState(() {
            _placement = ExportPlacement.downloads;
            _statusMessage =
                'نافذة الحفظ غير مدعومة على هذه المنصة، سيتم الحفظ في مجلد التنزيلات.';
          });
        }
        return ExportEngine.export(
          bytes: await _rebuildBytes(),
          documentName: widget.document.name,
          extension: _extension,
          placement: ExportPlacement.downloads,
        );
      }
      rethrow;
    }
  }

  /// Re-encodes the file bytes for the fallback path.
  Future<Uint8List> _rebuildBytes() async {
    if (_format == ExportFormat.pdf) {
      return ExportEngine.exportDocumentToPdfBytes(
        widget.document,
        dpi: _dpi,
        pageIndices: _allPages ? null : <int>[widget.activePageIndex],
      );
    }
    final page = widget.document.pages[widget.activePageIndex];
    return _exportSinglePageBytes(page);
  }

  Future<void> _performPrint() async {
    setState(() {
      _busy = true;
      _statusMessage = 'جاري إعداد الطباعة...';
      _isError = false;
    });
    try {
      await ExportEngine.printDocument(widget.document, dpi: _dpi);
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = 'تم إرسال المستند إلى الطباعة.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _isError = true;
          _statusMessage = 'تعذرت الطباعة: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.file_download_outlined),
          SizedBox(width: 8),
          Expanded(child: Text('تصدير وطباعة الكتاب الرسمي')),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'صيغة التصدير',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              SegmentedButton<ExportFormat>(
                segments: const [
                  ButtonSegment(
                    value: ExportFormat.pdf,
                    label: Text('PDF'),
                    icon: Icon(Icons.picture_as_pdf_outlined),
                  ),
                  ButtonSegment(
                    value: ExportFormat.png,
                    label: Text('PNG'),
                    icon: Icon(Icons.image_outlined),
                  ),
                  ButtonSegment(
                    value: ExportFormat.jpeg,
                    label: Text('JPEG'),
                    icon: Icon(Icons.photo_outlined),
                  ),
                ],
                selected: {_format},
                onSelectionChanged: (v) => setState(() => _format = v.first),
              ),
              const SizedBox(height: 14),
              const Text(
                'مكان الحفظ',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              SegmentedButton<ExportPlacement>(
                segments: const [
                  ButtonSegment(
                    value: ExportPlacement.saveAs,
                    label: Text('حفظ باسم…'),
                    icon: Icon(Icons.save_as_outlined),
                  ),
                  ButtonSegment(
                    value: ExportPlacement.downloads,
                    label: Text('مجلد التنزيلات'),
                    icon: Icon(Icons.download_outlined),
                  ),
                ],
                selected: {_placement},
                onSelectionChanged: (v) => setState(() => _placement = v.first),
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.subtleFill,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      _placement == ExportPlacement.saveAs
                          ? Icons.folder_open_outlined
                          : Icons.folder_outlined,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _placement == ExportPlacement.saveAs
                            ? 'ستظهر نافذة النظام لاختيار المجلد والاسم (مدير الملفات).'
                            : 'سيُحفظ الملف مباشرة داخل: Downloads/${ExportEngine.downloadsSubfolderName}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Text('الدقة (DPI): '),
                  const SizedBox(width: 8),
                  DropdownButton<int>(
                    value: _dpi,
                    items: const [
                      DropdownMenuItem(
                        value: 150,
                        child: Text('150 DPI (سريع)'),
                      ),
                      DropdownMenuItem(
                        value: 200,
                        child: Text('200 DPI (قياسي)'),
                      ),
                      DropdownMenuItem(
                        value: 300,
                        child: Text('300 DPI (طباعة عالية)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _dpi = v);
                    },
                  ),
                ],
              ),
              if (_format == ExportFormat.jpeg) ...[
                const SizedBox(height: 8),
                Text('جودة JPEG: $_jpegQuality%'),
                Slider(
                  value: _jpegQuality.toDouble(),
                  min: 60,
                  max: 100,
                  divisions: 8,
                  onChanged: (v) => setState(() => _jpegQuality = v.round()),
                ),
              ],
              if (_format == ExportFormat.pdf &&
                  widget.document.pages.length > 1) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'تصدير جميع الصفحات (${widget.document.pages.length})',
                  ),
                  value: _allPages,
                  onChanged: (v) => setState(() => _allPages = v),
                ),
              ],
              if (_statusMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _isError
                        ? Colors.red.withValues(alpha: 0.12)
                        : colors.subtleFill,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    _statusMessage!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _isError ? Colors.red.shade700 : null,
                    ),
                  ),
                ),
              ],
              if (_lastSavedPath != null && Platform.isAndroid) ...[
                const SizedBox(height: 6),
                const Text(
                  'يمكنك العثور على الملف من تطبيق «الملفات» في الجهاز ضمن الموقع الذي اخترته.',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('إغلاق'),
        ),
        OutlinedButton.icon(
          onPressed: _busy ? null : _performPrint,
          icon: const Icon(Icons.print_outlined, size: 18),
          label: const Text('طباعة'),
        ),
        ElevatedButton.icon(
          onPressed: _busy ? null : _performExport,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.save_alt, size: 18),
          label: Text(_placement == ExportPlacement.saveAs ? 'حفظ باسم' : 'حفظ'),
        ),
      ],
    );
  }
}
