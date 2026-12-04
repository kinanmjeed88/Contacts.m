import type { DocumentProject, Page } from '../core/types';
import { inspectPageQuality, type QualityIssue } from '../core/validation';
import type { TextLayoutResult } from './textLayout';
import { renderPage } from './renderer';

const NO_IMAGES = { get: () => undefined };

/**
 * Measure-only layout pass on an 8×8 scratch canvas (no image decoding, negligible memory).
 * Font widths in px divided by pxPerMm yield identical millimeter line breaks to any export DPI.
 */
export function measurePageLayouts(page: Page, project: DocumentProject): Map<string, TextLayoutResult> {
  if (typeof document === 'undefined') return new Map();
  const canvas = document.createElement('canvas');
  canvas.width = 8;
  canvas.height = 8;
  const ctx = canvas.getContext('2d');
  if (!ctx) return new Map();
  const { textLayouts } = renderPage(ctx, page, { pxPerMm: 96 / 25.4, images: NO_IMAGES, forExport: true }, project.assets);
  return textLayouts;
}

export function runProjectPreflight(project: DocumentProject, targetDpi = 300, pageIds?: ReadonlySet<string>): QualityIssue[] {
  const issues: QualityIssue[] = [];
  for (const page of project.pages) {
    if (pageIds && !pageIds.has(page.id)) continue;
    const layouts = measurePageLayouts(page, project);
    issues.push(...inspectPageQuality(project, page, layouts, targetDpi));
  }
  return issues;
}
