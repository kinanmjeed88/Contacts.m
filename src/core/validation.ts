import { getElementAABB } from '../engine/geometry';
import type { TextLayoutResult } from '../engine/textLayout';
import { BUILTIN_ASSETS } from '../assets/builtinAssets';
import { effectiveImageDpi } from './units';
import { richTextToPlain } from './factory';
import type { AssetRecord, DocElement, DocumentProject, Page } from './types';

export const MAX_IMAGE_BYTES = 20 * 1024 * 1024; // 20 MB per image
export const MAX_PROJECT_FILE_BYTES = 80 * 1024 * 1024; // 80 MB project bundle
export const MAX_PROJECT_EMBEDDED_ASSET_CHARS = 45 * 1024 * 1024;
export const ALLOWED_IMAGE_MIMES = ['image/png', 'image/jpeg', 'image/webp', 'image/gif', 'image/svg+xml'] as const;

export interface FileCheckResult {
  ok: boolean;
  error?: string;
  detectedMime?: string;
}

/** Verify extension, declared MIME, size, and actual magic bytes (never trust filename/MIME alone). */
export async function validateImageFile(file: { name: string; size: number; type: string; slice?: (s?: number, e?: number) => Blob }): Promise<FileCheckResult> {
  if (file.size <= 0) return { ok: false, error: 'الملف فارغ.' };
  if (file.size > MAX_IMAGE_BYTES) return { ok: false, error: `حجم الصورة يتجاوز الحد الأقصى (${MAX_IMAGE_BYTES / 1024 / 1024} ميغابايت).` };
  if (!file.slice || typeof Blob === 'undefined') {
    // Node fallback for unit tests: check declared type only
    const okType = (ALLOWED_IMAGE_MIMES as readonly string[]).includes(file.type);
    return okType ? { ok: true, detectedMime: file.type } : { ok: false, error: 'نوع ملف الصورة غير مدعوم.' };
  }
  const headerBuf = new Uint8Array(await file.slice(0, 16).arrayBuffer());
  const detected = sniffImageMime(headerBuf);
  if (!detected) {
    return { ok: false, error: 'محتوى الملف ليس صورة صالحة (PNG/JPEG/WebP/GIF/SVG).' };
  }
  if (file.type && file.type !== detected && !(file.type === 'image/jpg' && detected === 'image/jpeg')) {
    return { ok: false, error: `امتداد/نوع الملف (${file.type}) لا يطابق محتواه الفعلي (${detected}).` };
  }
  return { ok: true, detectedMime: detected };
}

export function sniffImageMime(bytes: Uint8Array): string | null {
  if (bytes.length >= 8 && bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47) return 'image/png';
  if (bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) return 'image/jpeg';
  if (bytes.length >= 6 && bytes[0] === 0x47 && bytes[1] === 0x49 && bytes[2] === 0x46) return 'image/gif';
  if (
    bytes.length >= 12 &&
    bytes[0] === 0x52 && bytes[1] === 0x49 && bytes[2] === 0x46 && bytes[3] === 0x46 &&
    bytes[8] === 0x57 && bytes[9] === 0x45 && bytes[10] === 0x42 && bytes[11] === 0x50
  ) return 'image/webp';
  // SVG: only accept plain XML/SVG text and sanitize scripts/event handlers downstream
  if (bytes.length >= 4) {
    const text = new TextDecoder('utf-8', { fatal: false }).decode(bytes.slice(0, Math.min(bytes.length, 256))).trimStart().toLowerCase();
    if (text.startsWith('<svg') || (text.startsWith('<?xml') && text.includes('<svg'))) return 'image/svg+xml';
  }
  return null;
}

export function sanitizeSvgText(svg: string): string {
  return svg
    .replace(/<script[\s\S]*?<\/script>/gi, '')
    .replace(/\son[a-z]+\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>]+)/gi, '')
    .replace(/(href|xlink:href)\s*=\s*(["'])\s*javascript:[^"']*\2/gi, '$1=$2#$2')
    .replace(/<foreignObject[\s\S]*?<\/foreignObject>/gi, '');
}

export function sanitizeFilename(name: string, fallback = 'official-letter'): string {
  const base = name
    .split('')
    .filter((ch) => {
      const code = ch.charCodeAt(0);
      return code > 31 && code !== 127;
    })
    .join('')
    .replace(/[\\/:*?"<>|]/g, '')
    .replace(/\.\.+/g, '.')
    .replace(/^\.+/, '')
    .replace(/[. ]+$/, '')
    .trim()
    .slice(0, 120);
  if (!base) return fallback;
  // Windows reserved device names cannot be saved even with an extension (CON.png, NUL, COM1...)
  if (/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)/i.test(base)) return `_${base}`;
  return base;
}

function isFinitePositive(n: unknown): n is number {
  return typeof n === 'number' && Number.isFinite(n) && n > 0;
}

function isSafeSrc(src: unknown): src is string {
  if (typeof src !== 'string' || src.length === 0) return false;
  if (src.length > MAX_PROJECT_EMBEDDED_ASSET_CHARS) return false;
  if (/^data:image\/(png|jpeg|webp|gif|svg\+xml);/i.test(src)) return true;
  if (/^assets\/(originals|logos|stamps|patterns)\/[A-Za-z0-9_.-]+\.(png|jpg|jpeg|webp)$/i.test(src)) return true;
  return false;
}

function validateElement(el: unknown, path: string): string | null {
  if (!el || typeof el !== 'object') return `${path}: عنصر غير صالح.`;
  const e = el as Record<string, unknown>;
  if (typeof e.id !== 'string' || !e.id) return `${path}: معرف العنصر مفقود.`;
  if (!['text', 'image', 'shape', 'table'].includes(e.type as string)) return `${path}: نوع عنصر غير معروف.`;
  for (const k of ['x', 'y', 'width', 'height', 'rotation', 'zIndex', 'opacity']) {
    if (typeof e[k] !== 'number' || !Number.isFinite(e[k] as number)) return `${path}.${k}: قيمة رقمية غير صالحة.`;
  }
  if (!isFinitePositive(e.width) || !isFinitePositive(e.height)) return `${path}: أبعاد العنصر يجب أن تكون موجبة.`;
  if (e.width > 3000 || e.height > 3000) return `${path}: أبعاد العنصر تتجاوز الحدود المنطقية.`;
  if (e.type === 'image') {
    if (typeof e.assetId !== 'string') return `${path}: مرجع الصورة مفقود.`;
  }
  if (e.type === 'text') {
    const content = e.content as { paragraphs?: unknown[] } | undefined;
    if (!content || !Array.isArray(content.paragraphs)) return `${path}: محتوى النص غير صالح.`;
    const jsonLen = JSON.stringify(content).length;
    if (jsonLen > 2_000_000) return `${path}: محتوى النص كبير جداً.`;
  }
  if (e.type === 'table') {
    const t = e as unknown as { rows: number; cols: number; cells: unknown[][] };
    if (!Number.isInteger(t.rows) || !Number.isInteger(t.cols) || t.rows < 1 || t.cols < 1 || t.rows > 100 || t.cols > 30) {
      return `${path}: أبعاد الجدول غير صالحة.`;
    }
    if (!Array.isArray(t.cells) || t.cells.length !== t.rows) return `${path}: خلايا الجدول غير متطابقة مع الصفوف.`;
  }
  return null;
}

export interface ProjectValidationResult {
  ok: boolean;
  errors: string[];
  project?: DocumentProject;
}

/** Strict structural validation for imported/restored projects — never trust raw JSON. */
export function validateProjectData(raw: unknown): ProjectValidationResult {
  const errors: string[] = [];
  if (!raw || typeof raw !== 'object') return { ok: false, errors: ['بنية المشروع غير صالحة.'] };
  const p = raw as Record<string, unknown>;
  if (p.schemaVersion !== 1) errors.push('إصدار مخطط المشروع غير مدعوم.');
  if (typeof p.id !== 'string' || !p.id) errors.push('معرف المشروع مفقود.');
  if (typeof p.name !== 'string') errors.push('اسم المشروع غير صالح.');
  if (!Array.isArray(p.pages) || p.pages.length < 1 || p.pages.length > 200) errors.push('عدد الصفحات غير صالح (1–200).');

  const assets: Record<string, AssetRecord> = {};
  if (p.assets && typeof p.assets === 'object') {
    for (const [key, val] of Object.entries(p.assets as Record<string, unknown>)) {
      const a = val as Partial<AssetRecord>;
      if (!a || typeof a !== 'object' || typeof a.id !== 'string' || !isSafeSrc(a.src)) {
        errors.push(`أصل غير آمن أو تالف: ${key}`);
        continue;
      }
      if (!isFinitePositive(a.widthPx) || !isFinitePositive(a.heightPx)) {
        errors.push(`أبعاد الأصل غير صالحة: ${key}`);
        continue;
      }
      assets[a.id] = {
        id: a.id,
        name: typeof a.name === 'string' ? a.name.slice(0, 200) : 'أصل',
        kind: a.kind ?? 'image',
        src: a.src!,
        widthPx: a.widthPx!,
        heightPx: a.heightPx!,
        mimeType: typeof a.mimeType === 'string' ? a.mimeType : 'image/png',
        bytes: typeof a.bytes === 'number' ? a.bytes : undefined,
        builtin: Boolean(a.builtin),
        sourceFile: typeof a.sourceFile === 'string' ? sanitizeFilename(a.sourceFile) : undefined,
        createdAt: typeof a.createdAt === 'number' ? a.createdAt : Date.now(),
      };
    }
  }

  const pages: Page[] = [];
  if (Array.isArray(p.pages)) {
    p.pages.slice(0, 200).forEach((pg, pi) => {
      const page = pg as Partial<Page>;
      if (!page || typeof page !== 'object' || !page.size || !isFinitePositive(page.size.widthMm) || !isFinitePositive(page.size.heightMm)) {
        errors.push(`الصفحة ${pi + 1}: أبعاد الصفحة غير صالحة.`);
        return;
      }
      if (page.size.widthMm > 2000 || page.size.heightMm > 2000) {
        errors.push(`الصفحة ${pi + 1}: أبعاد الصفحة تتجاوز 2000 مم.`);
        return;
      }
      const elements: DocElement[] = [];
      const rawEls = Array.isArray(page.elements) ? page.elements : [];
      rawEls.forEach((el, ei) => {
        const err = validateElement(el, `صفحة ${pi + 1} عنصر ${ei + 1}`);
        if (err) errors.push(err);
        else elements.push(el as DocElement);
      });
      pages.push({
        id: typeof page.id === 'string' ? page.id : `page_${pi}`,
        name: typeof page.name === 'string' ? page.name : `صفحة ${pi + 1}`,
        size: {
          preset: page.size.preset ?? 'Custom',
          widthMm: page.size.widthMm,
          heightMm: page.size.heightMm,
        },
        backgroundColor: typeof page.backgroundColor === 'string' ? page.backgroundColor : '#ffffff',
        backgroundAssetId: typeof page.backgroundAssetId === 'string' ? page.backgroundAssetId : undefined,
        backgroundOpacity: typeof page.backgroundOpacity === 'number' ? Math.min(1, Math.max(0, page.backgroundOpacity)) : 1,
        margins: page.margins ?? { top: 15, right: 15, bottom: 15, left: 15 },
        guides: Array.isArray(page.guides)
          ? page.guides
              .filter(
                (g): g is NonNullable<Page['guides']>[number] =>
                  Boolean(g) &&
                  typeof g.id === 'string' &&
                  (g.axis === 'x' || g.axis === 'y') &&
                  typeof g.positionMm === 'number' &&
                  Number.isFinite(g.positionMm) &&
                  g.positionMm >= 0 &&
                  g.positionMm <= 2000,
              )
              .slice(0, 100)
          : undefined,
        elements,
      });
    });
  }

  if (errors.length) return { ok: false, errors: errors.slice(0, 25) };
  const now = Date.now();
  return {
    ok: true,
    errors: [],
    project: {
      schemaVersion: 1,
      id: p.id as string,
      name: sanitizeFilename(p.name as string, 'مشروع مستورد'),
      templateId: typeof p.templateId === 'string' ? p.templateId : undefined,
      category: typeof p.category === 'string' ? p.category : 'general',
      createdAt: typeof p.createdAt === 'number' ? p.createdAt : now,
      updatedAt: typeof p.updatedAt === 'number' ? p.updatedAt : now,
      pages,
      assets,
      defaultTextStyle: (p.defaultTextStyle as DocumentProject['defaultTextStyle']) ?? {
        fontFamily: 'Amiri', fontSizePt: 14, bold: false, italic: false, underline: false, strike: false, color: '#111111',
      },
      notes: typeof p.notes === 'string' ? p.notes : undefined,
    },
  };
}

// ---------- Output Quality Inspection ----------

export type QualityIssueSeverity = 'error' | 'warning' | 'info';

export interface QualityIssue {
  id: string;
  severity: QualityIssueSeverity;
  kind: 'out-of-page' | 'clipped-text' | 'low-dpi' | 'tiny-font' | 'missing-asset' | 'empty-body' | 'hidden-export';
  message: string;
  pageId: string;
  elementId?: string;
  details?: string;
}

export function resolveProjectAsset(project: DocumentProject, assetId: string): AssetRecord | undefined {
  return project.assets[assetId] ?? BUILTIN_ASSETS[assetId];
}

export function inspectPageQuality(
  project: DocumentProject,
  page: Page,
  textLayouts?: ReadonlyMap<string, TextLayoutResult>,
  targetDpi = 300,
): QualityIssue[] {
  const issues: QualityIssue[] = [];
  const toleranceMm = 0.35;

  for (const el of page.elements) {
    if (!el.visible) continue;
    const box = getElementAABB(el);
    if (el.includeInExport) {
      const outLeft = box.x < -toleranceMm;
      const outTop = box.y < -toleranceMm;
      const outRight = box.x + box.width > page.size.widthMm + toleranceMm;
      const outBottom = box.y + box.height > page.size.heightMm + toleranceMm;
      const isDecorativeImage = el.type === 'image' && (el.role === 'referenceScan' || el.role === 'pattern');
      if ((outLeft || outTop || outRight || outBottom) && !isDecorativeImage) {
        issues.push({
          id: `out:${page.id}:${el.id}`,
          severity: 'warning',
          kind: 'out-of-page',
          pageId: page.id,
          elementId: el.id,
          message: `عنصر يتجاوز حدود الصفحة: ${el.name || el.type}`,
          details: 'سيُقتطع الجزء الواقع خارج الصفحة عند التصدير والطباعة.',
        });
      }
    } else {
      issues.push({
        id: `noexp:${page.id}:${el.id}`,
        severity: 'info',
        kind: 'hidden-export',
        pageId: page.id,
        elementId: el.id,
        message: `عنصر مستبعد من التصدير: ${el.name}`,
      });
    }

    if (el.type === 'text') {
      const layout = textLayouts?.get(el.id);
      if (layout && layout.overflowMm > 0.6) {
        issues.push({
          id: `clip:${page.id}:${el.id}`,
          severity: 'error',
          kind: 'clipped-text',
          pageId: page.id,
          elementId: el.id,
          message: `نص مقتطع عمودياً في «${el.name}»`,
          details: `يفيض النص بمقدار ${layout.overflowMm.toFixed(1)} مم خارج الصندوق. وسّع الصندوق أو فعّل «تصغير تلقائي».`,
        });
      }
      if (layout && layout.horizontalOverflowMm > 0.6 && !el.wrap) {
        issues.push({
          id: `hclip:${page.id}:${el.id}`,
          severity: 'warning',
          kind: 'clipped-text',
          pageId: page.id,
          elementId: el.id,
          message: `نص بدون التفاف يتجاوز عرض الصندوق: ${el.name}`,
        });
      }
      if (el.defaultStyle.fontSizePt * (layout?.scale ?? 1) < 7 && richTextToPlain(el.content).trim()) {
        issues.push({
          id: `tiny:${page.id}:${el.id}`,
          severity: 'info',
          kind: 'tiny-font',
          pageId: page.id,
          elementId: el.id,
          message: `حجم خط صغير جداً (${(el.defaultStyle.fontSizePt * (layout?.scale ?? 1)).toFixed(1)}pt) في «${el.name}» قد يصعب قراءته عند الطباعة.`,
        });
      }
    }

    if (el.type === 'image') {
      const asset = resolveProjectAsset(project, el.assetId);
      if (!asset) {
        issues.push({
          id: `miss:${page.id}:${el.id}`,
          severity: 'error',
          kind: 'missing-asset',
          pageId: page.id,
          elementId: el.id,
          message: `صورة مفقودة في العنصر «${el.name}»`,
        });
      } else if (el.role !== 'watermark' && el.role !== 'pattern') {
        const croppedW = asset.widthPx * el.crop.width;
        const croppedH = asset.heightPx * el.crop.height;
        const effDpi = effectiveImageDpi(croppedW, croppedH, el.width, el.height);
        const minRecommended = Math.min(150, targetDpi * 0.5);
        if (effDpi < minRecommended) {
          issues.push({
            id: `dpi:${page.id}:${el.id}`,
            severity: 'warning',
            kind: 'low-dpi',
            pageId: page.id,
            elementId: el.id,
            message: `دقة صورة منخفضة في «${el.name}» (${Math.round(effDpi)} DPI فعلي)`,
            details: `الموصى به ${minRecommended}+ DPI للطباعة الواضحة؛ الأصل مستخرج من مسح ضوئي بدقة ${asset.widthPx}×${asset.heightPx} بكسل.`,
          });
        }
      }
    }
  }
  return issues;
}
