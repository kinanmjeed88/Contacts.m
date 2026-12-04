import { createId } from './id';
import type {
  AssetKind,
  AssetRecord,
  DocElement,
  DocumentProject,
  ImageElement,
  ImageRole,
  ListType,
  Page,
  Paragraph,
  RichTextContent,
  ShapeElement,
  ShapeKind,
  TableCell,
  TableElement,
  TextAlign,
  TextDirection,
  TextElement,
  TextRun,
  TextStyle,
} from './types';
import { createPageSize } from './units';

export const ZERO_PADDING = { top: 0, right: 0, bottom: 0, left: 0 };

export function createTextStyle(partial: Partial<TextStyle> = {}): TextStyle {
  return {
    fontFamily: 'Amiri',
    fontSizePt: 14,
    bold: false,
    italic: false,
    underline: false,
    strike: false,
    color: '#111111',
    ...partial,
  };
}

export function plainParagraph(text: string, extra: Partial<Paragraph> = {}): Paragraph {
  return { runs: [{ text }], ...extra };
}

export function plainText(text: string): RichTextContent {
  const lines = text.split('\n');
  return { paragraphs: lines.map((line) => plainParagraph(line)) };
}

export function runsToPlainText(runs: TextRun[]): string {
  return runs.map((r) => r.text).join('');
}

export function richTextToPlain(content: RichTextContent): string {
  return content.paragraphs.map((p) => runsToPlainText(p.runs)).join('\n');
}

/**
 * Convert plain text to RichTextContent while preserving inline style at newline boundaries.
 * Used by the live in-place editor so formatting of surrounding text is retained on edit.
 */
export function plainToRichPreservingStyle(text: string, previous: RichTextContent): RichTextContent {
  const flatRuns: { ch: string; style?: Partial<TextStyle> }[] = [];
  previous.paragraphs.forEach((p, pi) => {
    if (pi > 0) flatRuns.push({ ch: '\n', style: undefined });
    for (const r of p.runs) {
      for (const ch of r.text) flatRuns.push({ ch, style: r.style });
    }
  });

  const paragraphs: Paragraph[] = [];
  let cursor = 0;
  let paraIdx = 0;
  const lines = text.split('\n');
  for (let li = 0; li < lines.length; li++) {
    const line = lines[li];
    const prevPara = previous.paragraphs[Math.min(paraIdx, previous.paragraphs.length - 1)] ?? { runs: [] };
    const runs: TextRun[] = [];
    for (const ch of line) {
      // Find matching character near cursor for best style retention
      const entry = flatRuns[cursor] && flatRuns[cursor].ch !== '\n' ? flatRuns[cursor] : flatRuns[Math.max(0, cursor - 1)];
      const style = entry?.style;
      const last = runs[runs.length - 1];
      if (last && JSON.stringify(last.style ?? {}) === JSON.stringify(style ?? {})) {
        last.text += ch;
      } else {
        runs.push(style ? { text: ch, style } : { text: ch });
      }
      cursor++;
    }
    const { runs: _ignored, ...paraProps } = prevPara;
    void _ignored;
    paragraphs.push({ ...paraProps, runs: runs.length ? runs : [{ text: '' }] });
    // advance cursor past next newline in old flat text
    while (cursor < flatRuns.length && flatRuns[cursor].ch !== '\n') cursor++;
    if (cursor < flatRuns.length && flatRuns[cursor].ch === '\n') {
      cursor++;
      paraIdx++;
    }
  }
  return { paragraphs: paragraphs.length ? paragraphs : [{ runs: [{ text: '' }] }] };
}

export function normalizeContent(content: RichTextContent): RichTextContent {
  return {
    paragraphs: (content.paragraphs.length ? content.paragraphs : [{ runs: [{ text: '' }] }]).map((p) => ({
      ...p,
      runs: p.runs.length ? p.runs : [{ text: '' }],
    })),
  };
}

export function createBase<T extends DocElement['type']>(
  type: T,
  box: { x: number; y: number; width: number; height: number },
  options: Partial<DocElement> = {},
) {
  return {
    id: createId(type),
    name: options.name ?? '',
    type,
    x: box.x,
    y: box.y,
    width: box.width,
    height: box.height,
    rotation: 0,
    zIndex: 1,
    visible: true,
    locked: false,
    opacity: 1,
    includeInExport: true,
    ...options,
  };
}

export function createTextElement(
  box: { x: number; y: number; width: number; height: number },
  text: string | RichTextContent = '',
  options: Partial<Omit<TextElement, 'type' | 'content'>> = {},
): TextElement {
  return {
    ...createBase('text', box, options as Partial<DocElement>),
    name: options.name || 'نص',
    content: typeof text === 'string' ? plainText(text) : text,
    defaultStyle: options.defaultStyle ?? createTextStyle(),
    align: options.align ?? 'right',
    direction: options.direction ?? 'rtl',
    verticalAlign: options.verticalAlign ?? 'top',
    lineHeight: options.lineHeight ?? 1.35,
    letterSpacingPt: options.letterSpacingPt ?? 0,
    paragraphSpacingPt: options.paragraphSpacingPt ?? 0,
    wrap: options.wrap ?? true,
    autoFit: options.autoFit ?? 'none',
    paddingMm: options.paddingMm ?? { ...ZERO_PADDING },
    type: 'text',
  } as TextElement;
}

export function createImageElement(
  box: { x: number; y: number; width: number; height: number },
  assetId: string,
  options: Partial<Omit<ImageElement, 'type' | 'assetId'>> = {},
): ImageElement {
  const role: ImageRole = options.role ?? 'generic';
  return {
    ...createBase('image', box, options as Partial<DocElement>),
    type: 'image',
    name: options.name || (role === 'logo' ? 'شعار' : role === 'stamp' ? 'ختم' : role === 'signature' ? 'توقيع' : 'صورة'),
    assetId,
    role,
    crop: options.crop ?? { x: 0, y: 0, width: 1, height: 1 },
    fit: options.fit ?? 'contain',
    lockAspect: options.lockAspect ?? true,
    brightness: options.brightness ?? 1,
    contrast: options.contrast ?? 1,
    grayscale: options.grayscale ?? 0,
    flipH: options.flipH ?? false,
    flipV: options.flipV ?? false,
    borderRadiusMm: options.borderRadiusMm ?? 0,
  } as ImageElement;
}

export function createShapeElement(
  box: { x: number; y: number; width: number; height: number },
  shape: ShapeKind = 'rect',
  options: Partial<Omit<ShapeElement, 'type' | 'shape'>> = {},
): ShapeElement {
  return {
    ...createBase('shape', box, options as Partial<DocElement>),
    type: 'shape',
    name: options.name || (shape === 'line' ? 'خط فاصل' : shape.startsWith('frame') ? 'إطار صفحة' : 'شكل'),
    shape,
    fill: options.fill,
    stroke: options.stroke ?? '#111111',
    strokeWidthMm: options.strokeWidthMm ?? 0.3,
    strokeDashMm: options.strokeDashMm,
    cornerRadiusMm: options.cornerRadiusMm ?? 0,
    gapMm: options.gapMm ?? 0.8,
    cornerSizeMm: options.cornerSizeMm ?? 3.5,
  } as ShapeElement;
}

export function createEmptyCell(text = ''): TableCell {
  return { content: plainText(text), colSpan: 1, rowSpan: 1 };
}

export function createTableElement(
  box: { x: number; y: number; width: number; height: number },
  rows = 3,
  cols = 3,
  options: Partial<Omit<TableElement, 'type' | 'rows' | 'cols'>> = {},
): TableElement {
  const colWidthsMm = options.colWidthsMm ?? Array.from({ length: cols }, () => box.width / cols);
  const rowHeightsMm = options.rowHeightsMm ?? Array.from({ length: rows }, () => box.height / rows);
  return {
    ...createBase('table', box, options as Partial<DocElement>),
    type: 'table',
    name: options.name || 'جدول',
    rows,
    cols,
    colWidthsMm,
    rowHeightsMm,
    cells: options.cells ?? Array.from({ length: rows }, () => Array.from({ length: cols }, () => createEmptyCell())),
    defaultStyle: options.defaultStyle ?? createTextStyle({ fontSizePt: 12 }),
    direction: options.direction ?? 'rtl',
    lineHeight: options.lineHeight ?? 1.25,
    borderColor: options.borderColor ?? '#111111',
    borderWidthMm: options.borderWidthMm ?? 0.25,
    cellPaddingMm: options.cellPaddingMm ?? 1.2,
    headerRowFill: options.headerRowFill,
  } as TableElement;
}

export function createPage(options: Partial<Page> = {}): Page {
  return {
    id: createId('page'),
    name: options.name ?? 'صفحة 1',
    size: options.size ?? createPageSize('A4'),
    backgroundColor: options.backgroundColor ?? '#ffffff',
    backgroundAssetId: options.backgroundAssetId,
    backgroundOpacity: options.backgroundOpacity ?? 1,
    margins: options.margins ?? { top: 15, right: 15, bottom: 15, left: 15 },
    elements: options.elements ?? [],
  };
}

export function normalizeZIndexes(elements: DocElement[]): DocElement[] {
  return [...elements]
    .sort((a, b) => a.zIndex - b.zIndex)
    .map((el, idx) => ({ ...el, zIndex: idx + 1 }));
}

export function createProject(options: Partial<DocumentProject> = {}): DocumentProject {
  const now = Date.now();
  const page = options.pages?.[0] ?? createPage();
  const normalizedPages = (options.pages ?? [page]).map((p) => ({
    ...p,
    elements: normalizeZIndexes(p.elements),
  }));
  return {
    schemaVersion: 1,
    id: createId('proj'),
    name: options.name ?? 'كتاب رسمي جديد',
    templateId: options.templateId,
    category: options.category ?? 'general',
    createdAt: options.createdAt ?? now,
    updatedAt: options.updatedAt ?? now,
    pages: normalizedPages,
    assets: options.assets ?? {},
    defaultTextStyle: options.defaultTextStyle ?? createTextStyle(),
    notes: options.notes,
  };
}

export function createAssetRecord(
  input: {
    name: string;
    kind: AssetKind;
    src: string;
    widthPx: number;
    heightPx: number;
    mimeType: string;
    bytes?: number;
    builtin?: boolean;
    sourceFile?: string;
  },
  id = createId('asset'),
): AssetRecord {
  return { id, createdAt: Date.now(), ...input };
}

export function elementSummary(el: DocElement): string {
  if (el.type === 'text') {
    const t = richTextToPlain(el.content).replace(/\n/g, ' ').trim();
    return t.length > 32 ? `${t.slice(0, 32)}…` : t || el.name;
  }
  if (el.type === 'table') return `${el.name} (${el.rows}×${el.cols})`;
  return el.name;
}

export type { ListType, TextAlign, TextDirection };
