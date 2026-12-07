import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart' hide DiagnosticLevel;
import 'package:flutter/services.dart' hide DiagnosticLevel;

import '../../core/constants.dart';
import '../../core/diagnostics_service.dart';
import '../../core/theme.dart';
import '../../engine/export/export_engine.dart';

/// Diagnostic error & event log viewer with report copy/export and filtering.
class DiagnosticsSheet extends StatefulWidget {
  const DiagnosticsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const DiagnosticsSheet(),
    );
  }

  @override
  State<DiagnosticsSheet> createState() => _DiagnosticsSheetState();
}

class _DiagnosticsSheetState extends State<DiagnosticsSheet> {
  DiagnosticLevel? _filter;
  bool _exporting = false;

  Future<void> _copyReport() async {
    final report = await DiagnosticsService.instance.buildReport();
    await Clipboard.setData(ClipboardData(text: report));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ تقرير التشخيص الكامل إلى الحافظة')),
    );
  }

  Future<void> _exportReport() async {
    setState(() => _exporting = true);
    try {
      final report = await DiagnosticsService.instance.buildReport();
      final result = await ExportEngine.saveWithDialog(
        bytes: Uint8List.fromList(utf8.encode(report)),
        documentName: 'KutubStudio_Diagnostics',
        extension: 'txt',
        dialogTitle: 'حفظ تقرير التشخيص',
      );
      if (!mounted || result == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ التقرير: ${result.fileName}')),
      );
    } catch (error, stack) {
      DiagnosticsService.instance
          .captureError('diagnostics.export', error, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تصدير التقرير: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _clearLog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح سجل التشخيص'),
        content: const Text(
          'سيتم حذف جميع السجلات المحفوظة على هذا الجهاز. هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('مسح'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await DiagnosticsService.instance.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final size = MediaQuery.sizeOf(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: size.width > 760 ? 720.0 : size.width,
          maxHeight: size.height * 0.88,
        ),
        child: Material(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: ListenableBuilder(
            listenable: DiagnosticsService.instance,
            builder: (context, _) {
              final all = DiagnosticsService.instance.entries.reversed.toList();
              final filtered = _filter == null
                  ? all
                  : all.where((e) => e.level == _filter).toList();
              final errors =
                  all.where((e) => e.level == DiagnosticLevel.error).length;
              final warnings =
                  all.where((e) => e.level == DiagnosticLevel.warning).length;
              final active =
                  DiagnosticsService.instance.globalHandlersInstalled;

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Row(
                      children: [
                        Icon(Icons.bug_report_outlined, color: colors.primary),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'سجل الأخطاء والتشخيص',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'نسخ التقرير الكامل',
                          onPressed: _copyReport,
                          icon: const Icon(Icons.copy_all_outlined),
                        ),
                        IconButton(
                          tooltip: 'تصدير التقرير (.txt)',
                          onPressed: _exporting ? null : _exportReport,
                          icon: const Icon(Icons.save_alt_outlined),
                        ),
                        IconButton(
                          tooltip: 'مسح السجل',
                          onPressed:
                              all.isEmpty ? null : _clearLog,
                          icon: const Icon(Icons.delete_sweep_outlined),
                        ),
                        IconButton(
                          tooltip: 'إغلاق',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.subtleFill,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.circle,
                          size: 10,
                          color: active ? Colors.green : Colors.grey,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'مراقبة الأخطاء ${active ? 'نشطة' : 'غير مفعّلة'} • '
                            'الإصدار ${AppConstants.version} • ${Platform.operatingSystem}\n'
                            'لا يُرسل أي سجل خارج الجهاز تلقائياً.',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.secondaryText,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 50,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      children: [
                        _filterChip('الكل (${all.length})', null),
                        _filterChip('الأخطاء ($errors)', DiagnosticLevel.error),
                        _filterChip(
                          'التحذيرات ($warnings)',
                          DiagnosticLevel.warning,
                        ),
                        _filterChip('المعلومات', DiagnosticLevel.info),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.verified_outlined,
                                  size: 42,
                                  color: Colors.green.shade600,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  all.isEmpty
                                      ? 'السجل فارغ — لم تُسجّل أي أخطاء'
                                      : 'لا توجد سجلات ضمن هذا التصنيف',
                                  style: TextStyle(color: colors.secondaryText),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 6),
                            itemBuilder: (context, index) =>
                                _EntryCard(entry: filtered[index]),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _filterChip(String label, DiagnosticLevel? level) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 11.5)),
        selected: _filter == level,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => setState(() => _filter = level),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  final DiagnosticEntry entry;

  const _EntryCard({required this.entry});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (color, icon) = switch (entry.level) {
      DiagnosticLevel.error => (Colors.red.shade700, Icons.error_outline),
      DiagnosticLevel.warning =>
        (Colors.amber.shade800, Icons.warning_amber_outlined),
      DiagnosticLevel.info => (Colors.blueGrey.shade600, Icons.info_outline),
    };
    final t = entry.timestamp.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${t.year}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  Text(
                    entry.level.labelAr,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  Text(
                    entry.source,
                    style: TextStyle(fontSize: 11, color: colors.secondaryText),
                  ),
                  Text(
                    stamp,
                    style: TextStyle(fontSize: 10.5, color: colors.secondaryText),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SelectableText(
                entry.message,
                style: const TextStyle(fontSize: 12.5, height: 1.45),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'نسخ السجل',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.copy_outlined, size: 16),
          onPressed: () =>
              Clipboard.setData(ClipboardData(text: entry.format())),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
        color: color.withValues(alpha: 0.04),
      ),
      padding: const EdgeInsets.all(10),
      child: entry.stackTrace == null || entry.stackTrace!.trim().isEmpty
          ? header
          : ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              dense: true,
              title: header,
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'تفاصيل تتبّع المكدس (Stack trace)',
                  style: TextStyle(fontSize: 10.5, color: colors.secondaryText),
                ),
              ),
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colors.canvasBackdrop,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SelectableText(
                      entry.stackTrace!,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
