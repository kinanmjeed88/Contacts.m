import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../domain/document_models.dart';
import '../../engine/export/export_engine.dart';

class ExportDialog extends StatefulWidget {
  final OfficialDocument document;
  final int activePageIndex;

  const ExportDialog({
    super.key,
    required this.document,
    required this.activePageIndex,
  });

  @override
  State<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<ExportDialog> {
  ExportFormat _format = ExportFormat.pdf;
  int _dpi = 200;
  int _jpegQuality = 92;
  bool _allPages = true;
  bool _busy = false;
  String? _statusMessage;

  Future<void> _performExport() async {
    setState(() {
      _busy = true;
      _statusMessage = 'جاري تجهيز الملف عبر محرك الرسم الموحد...';
    });

    try {
      final ext = switch (_format) {
        ExportFormat.png => 'png',
        ExportFormat.jpeg => 'jpg',
        ExportFormat.pdf => 'pdf',
      };

      final page = widget.document.pages[widget.activePageIndex];
      Uint8List bytes;

      switch (_format) {
        case ExportFormat.png:
          bytes = await ExportEngine.exportPageToPngBytes(page, dpi: _dpi);
          break;
        case ExportFormat.jpeg:
          bytes = await ExportEngine.exportPageToJpegBytes(
            page,
            dpi: _dpi,
            quality: _jpegQuality,
          );
          break;
        case ExportFormat.pdf:
          bytes = await ExportEngine.exportDocumentToPdfBytes(
            widget.document,
            dpi: _dpi,
            pageIndices: _allPages ? null : [widget.activePageIndex],
          );
          break;
      }

      String? savePath;
      try {
        savePath = await FilePicker.platform.saveFile(
          dialogTitle: 'حفظ الكتاب الرسمي',
          fileName: '${widget.document.name}.$ext',
          type: FileType.custom,
          allowedExtensions: [ext],
        );
      } catch (_) {
        savePath = null;
      }

      if (savePath == null || savePath.isEmpty) {
        final docsDir = await getApplicationDocumentsDirectory();
        savePath = p.join(
          docsDir.path,
          'KutubOfficialStudio',
          'exports',
          '${widget.document.name}_${DateTime.now().millisecondsSinceEpoch}.$ext',
        );
      }

      final file = await ExportEngine.saveExportToFile(
        bytes: bytes,
        filePath: savePath,
      );

      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = 'تم التصدير بنجاح إلى:\n${file.path}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = 'حدث خطأ أثناء التصدير: $e';
        });
      }
    }
  }

  Future<void> _performPrint() async {
    setState(() {
      _busy = true;
      _statusMessage = 'جاري إعداد الطباعة...';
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
          _statusMessage = 'تعذرت الطباعة: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.file_download_outlined),
          SizedBox(width: 8),
          Text('تصدير وطباعة الكتاب الرسمي'),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'صيغة التصدير',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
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
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text('الدقة (DPI): '),
                  const SizedBox(width: 8),
                  DropdownButton<int>(
                    value: _dpi,
                    items: const [
                      DropdownMenuItem(value: 150, child: Text('150 DPI (سريع)')),
                      DropdownMenuItem(value: 200, child: Text('200 DPI (قياسي)')),
                      DropdownMenuItem(value: 300, child: Text('300 DPI (طباعة عالية)')),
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
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    _statusMessage!,
                    style: const TextStyle(fontSize: 12),
                  ),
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
          label: const Text('تصدير'),
        ),
      ],
    );
  }
}
