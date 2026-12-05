import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../engine/templates/ministry_catalog.dart';

/// Offline picker for the bundled official Iraqi logos (national coat of arms
/// plus all distinct ministry / federal-body emblems).
class OfficialLogoPickerDialog extends StatefulWidget {
  final String title;

  const OfficialLogoPickerDialog({
    super.key,
    this.title = 'الشعارات الرسمية العراقية المعتمدة',
  });

  static Future<OfficialLogoEntry?> show(
    BuildContext context, {
    String title = 'الشعارات الرسمية العراقية المعتمدة',
  }) {
    return showDialog<OfficialLogoEntry>(
      context: context,
      builder: (_) => OfficialLogoPickerDialog(title: title),
    );
  }

  @override
  State<OfficialLogoPickerDialog> createState() =>
      _OfficialLogoPickerDialogState();
}

class _OfficialLogoPickerDialogState extends State<OfficialLogoPickerDialog> {
  late final List<OfficialLogoEntry> _logos =
      IraqiMinistryCatalog.officialLogos();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final filtered = _logos.where((logo) {
      if (_query.isEmpty) return true;
      return logo.nameAr.contains(_query) || logo.id.contains(_query);
    }).toList();

    return AlertDialog(
      title: Text(
        widget.title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      content: SizedBox(
        width: 520,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              autofocus: false,
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 20),
                hintText: 'ابحث عن وزارة أو هيئة (${_logos.length} شعاراً)...',
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('لا توجد شعارات مطابقة'))
                  : GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 150,
                        mainAxisExtent: 142,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final logo = filtered[index];
                        return InkWell(
                          key: ValueKey('official-logo-${logo.id}'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => Navigator.of(context).pop(logo),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: colors.subtleFill,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color:
                                    Color(logo.colorValue).withValues(alpha: 0.3),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Image.asset(
                                      logo.assetPath,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) => Icon(
                                        Icons.shield_outlined,
                                        size: 40,
                                        color: Color(logo.colorValue),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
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
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إغلاق'),
        ),
      ],
    );
  }
}
