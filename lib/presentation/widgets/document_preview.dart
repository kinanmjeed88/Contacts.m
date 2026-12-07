import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../domain/document_models.dart';
import '../../engine/rendering/document_renderer.dart';

class DocumentPreviewWidget extends StatelessWidget {
  final DocPage page;
  final double? maxWidth;
  final bool showPageNumbers;
  final int pageNumber;
  final int totalPages;
  final PageNumberFormat pageNumberFormat;

  const DocumentPreviewWidget({
    super.key,
    required this.page,
    this.maxWidth,
    this.showPageNumbers = false,
    this.pageNumber = 1,
    this.totalPages = 1,
    this.pageNumberFormat = PageNumberFormat.pageOfTotal,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = maxWidth ?? constraints.maxWidth;
        final availH = constraints.maxHeight;
        final aspect = page.widthMm / page.heightMm;

        double w = availW.isFinite ? availW : 160;
        double h = w / aspect;
        if (availH.isFinite && h > availH) {
          h = availH;
          w = h * aspect;
        }
        final pxPerMm = w / page.widthMm;

        return Center(
          child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x26000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
              border: Border.all(color: colors.border, width: 0.6),
            ),
            child: CustomPaint(
              size: Size(w, h),
              painter: DocumentPagePainter(
                page: page,
                pxPerMm: pxPerMm,
                includeEditorGuides: false,
                showPageNumbers: showPageNumbers,
                pageNumber: pageNumber,
                totalPages: totalPages,
                pageNumberFormat: pageNumberFormat,
                repaint: DocumentRenderer.cacheRevision,
              ),
            ),
          ),
        );
      },
    );
  }
}
