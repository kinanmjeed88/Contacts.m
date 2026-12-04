import type { jsPDF as JsPDFInstance } from 'jspdf';
import type { DocumentProject, Page } from '../core/types';
import { renderPageToDataUrl } from './exportImage';

export interface PdfExportOptions {
  dpi: number;
  lossless?: boolean;
  jpegQuality?: number;
  pageIds?: string[];
  onProgress?: (done: number, total: number) => void;
}

/**
 * Multi-page PDF exporter using physical millimeter page boxes and full-bleed high-DPI
 * renders produced by the exact same engine as the live editor and PNG/JPEG export.
 * This guarantees 1:1 visual parity for Arabic shaping, kashida, fonts, stamps and layers.
 */
export async function exportProjectToPdf(project: DocumentProject, options: PdfExportOptions): Promise<Blob> {
  const filter = options.pageIds ? new Set(options.pageIds) : null;
  const pages = project.pages.filter((p) => !filter || filter.has(p.id));
  if (!pages.length) throw new Error('لا توجد صفحات للتصدير.');
  // Lazy-load jsPDF only when PDF export is requested (keeps initial editor bundle lean)
  const { jsPDF } = await import('jspdf');

  let doc: JsPDFInstance | null = null;
  for (let i = 0; i < pages.length; i++) {
    const page: Page = pages[i];
    const w = page.size.widthMm;
    const h = page.size.heightMm;
    const orientation = w > h ? 'landscape' : 'portrait';
    if (!doc) {
      doc = new jsPDF({ orientation, unit: 'mm', format: [w, h], compress: true, putOnlyUsedFonts: true });
    } else {
      doc.addPage([w, h], orientation);
    }

    const { dataUrl } = await renderPageToDataUrl(
      project,
      page,
      options.dpi,
      options.lossless ? 'png' : 'jpeg',
      options.jpegQuality ?? 0.95,
    );
    doc.addImage(dataUrl, options.lossless ? 'PNG' : 'JPEG', 0, 0, w, h, undefined, 'FAST');
    options.onProgress?.(i + 1, pages.length);
  }

  if (!doc) throw new Error('تعذر إنشاء مستند PDF.');
  doc.setProperties({
    title: project.name,
    subject: 'كتاب رسمي',
    author: 'نظام رسمي',
    creator: 'Rasmi Official Letters Studio',
  });
  return doc.output('blob');
}
