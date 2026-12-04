import { BUILTIN_ASSETS, builtinAssetId, getOriginalScan } from '../assets/builtinAssets';
import {
  createImageElement,
  createPage,
  createProject,
  createShapeElement,
  createTableElement,
  createTextElement,
  createTextStyle,
  plainText,
} from '../core/factory';
import type {
  AssetRecord,
  DocElement,
  DocumentProject,
  ImageRole,
  ListType,
  RichTextContent,
  SemanticFieldKey,
  ShapeKind,
  TableElement,
  TemplateBuildOptions,
  TextAlign,
  TextElement,
  TextStyle,
} from '../core/types';
import { createPageSize, pageSizeFromPixels } from '../core/units';

export class TemplateBuilder {
  readonly pageW: number;
  readonly pageH: number;
  readonly editable: boolean;
  readonly elements: DocElement[] = [];
  readonly assets: Record<string, AssetRecord> = {};
  private z = 1;
  readonly primaryFont: string;

  constructor(
    readonly definitionId: string,
    readonly name: string,
    readonly category: DocumentProject['category'],
    readonly originalFile: string | undefined,
    readonly options: TemplateBuildOptions,
    primaryFont = 'Amiri',
  ) {
    this.primaryFont = primaryFont;
    this.editable = options.mode === 'editable';
    const scan = originalFile ? getOriginalScan(originalFile) : undefined;
    const size =
      options.matchOriginalSize && scan
        ? pageSizeFromPixels(scan.width, scan.height, true)
        : createPageSize('A4');
    this.pageW = size.widthMm;
    this.pageH = size.heightMm;
    this.pageSize = size;

    if (originalFile && (options.mode === 'original' || options.includeReferenceScan !== false)) {
      this.addReferenceScan(originalFile);
    }
  }

  readonly pageSize;

  nx(f: number): number {
    return f * this.pageW;
  }

  ny(f: number): number {
    return f * this.pageH;
  }

  style(partial: Partial<TextStyle> = {}): TextStyle {
    return createTextStyle({ fontFamily: this.primaryFont, fontSizePt: 13, color: '#111111', ...partial });
  }

  private nextZ(): number {
    return this.z++;
  }

  private registerAsset(assetId: string) {
    if (!this.assets[assetId] && BUILTIN_ASSETS[assetId]) {
      this.assets[assetId] = BUILTIN_ASSETS[assetId];
    }
  }

  addReferenceScan(file: string) {
    const id = builtinAssetId(file);
    this.registerAsset(id);
    const el = createImageElement(
      { x: 0, y: 0, width: this.pageW, height: this.pageH },
      id,
      {
        name: `المسح الأصلي المرجعي (${file})`,
        role: 'referenceScan',
        bindKey: 'reference.scan',
        fit: 'fill',
        locked: true,
        visible: !this.editable,
        opacity: this.editable ? 0.35 : 1,
        includeInExport: !this.editable,
        zIndex: 0,
      },
    );
    this.elements.push(el);
    return el;
  }

  text(
    box: { x: number; y: number; width: number; height: number },
    content: string | RichTextContent,
    opts: Partial<Omit<TextElement, 'type' | 'content'>> & { forceVisible?: boolean } = {},
  ): TextElement {
    const { forceVisible, ...rest } = opts;
    const el = createTextElement(box, content, {
      defaultStyle: this.style(),
      visible: forceVisible ?? this.editable,
      zIndex: this.nextZ(),
      ...rest,
    });
    this.elements.push(el);
    return el;
  }

  textN(
    box: { x: number; y: number; w: number; h: number },
    content: string | RichTextContent,
    opts: Partial<Omit<TextElement, 'type' | 'content'>> & { forceVisible?: boolean } = {},
  ): TextElement {
    return this.text(
      { x: this.nx(box.x), y: this.ny(box.y), width: this.nx(box.w), height: this.ny(box.h) },
      content,
      opts,
    );
  }

  image(
    assetId: string,
    box: { x: number; y: number; width: number; height: number },
    opts: { role?: ImageRole; bindKey?: SemanticFieldKey; name?: string; opacity?: number; locked?: boolean; visible?: boolean; includeInExport?: boolean; fit?: 'contain' | 'cover' | 'fill'; flipH?: boolean; grayscale?: number; brightness?: number } = {},
  ) {
    this.registerAsset(assetId);
    const el = createImageElement(box, assetId, {
      role: opts.role ?? 'logo',
      name: opts.name,
      bindKey: opts.bindKey,
      opacity: opts.opacity ?? 1,
      locked: opts.locked ?? false,
      visible: opts.visible ?? this.editable,
      includeInExport: opts.includeInExport ?? true,
      fit: opts.fit ?? 'contain',
      flipH: opts.flipH ?? false,
      grayscale: opts.grayscale ?? 0,
      brightness: opts.brightness ?? 1,
      zIndex: opts.role === 'watermark' ? 0.5 : this.nextZ(),
    });
    this.elements.push(el);
    return el;
  }

  imageN(
    assetId: string,
    box: { x: number; y: number; w: number; h: number },
    opts: Parameters<TemplateBuilder['image']>[2] = {},
  ) {
    return this.image(assetId, { x: this.nx(box.x), y: this.ny(box.y), width: this.nx(box.w), height: this.ny(box.h) }, opts);
  }

  shape(
    kind: ShapeKind,
    box: { x: number; y: number; width: number; height: number },
    opts: Parameters<typeof createShapeElement>[2] = {},
  ) {
    const el = createShapeElement(box, kind, {
      visible: this.editable,
      zIndex: this.nextZ(),
      ...opts,
    });
    this.elements.push(el);
    return el;
  }

  shapeN(kind: ShapeKind, box: { x: number; y: number; w: number; h: number }, opts: Parameters<typeof createShapeElement>[2] = {}) {
    return this.shape(kind, { x: this.nx(box.x), y: this.ny(box.y), width: this.nx(box.w), height: this.ny(box.h) }, opts);
  }

  table(
    box: { x: number; y: number; w: number; h: number },
    rows: number,
    cols: number,
    opts: Partial<Omit<TableElement, 'type' | 'rows' | 'cols'>> = {},
  ) {
    const el = createTableElement(
      { x: this.nx(box.x), y: this.ny(box.y), width: this.nx(box.w), height: this.ny(box.h) },
      rows,
      cols,
      {
        defaultStyle: this.style({ fontSizePt: 11 }),
        visible: this.editable,
        zIndex: this.nextZ(),
        ...opts,
      },
    );
    this.elements.push(el);
    return el;
  }

  frame(kind: 'frame-ornate' | 'frame-double', insetX: number, insetY: number, color = '#111111', strokeMm = 0.35) {
    return this.shapeN(
      kind,
      { x: insetX, y: insetY, w: 1 - insetX * 2, h: 1 - insetY * 2 },
      { name: 'إطار الصفحة الرسمي', stroke: color, strokeWidthMm: strokeMm, gapMm: 0.9, cornerSizeMm: 3.4 },
    );
  }

  hLine(yFrac: number, x0 = 0.05, x1 = 0.95, thicknessMm = 0.35, color = '#111111', doubleLine = false) {
    if (doubleLine) {
      const gap = 0.0018;
      this.shapeN('line', { x: x0, y: yFrac - gap, w: x1 - x0, h: 0.0005 }, { name: 'فاصل الترويسة العلوي', stroke: color, strokeWidthMm: thicknessMm * 0.7 });
      return this.shapeN('line', { x: x0, y: yFrac + gap, w: x1 - x0, h: 0.0005 }, { name: 'فاصل الترويسة السفلي', stroke: color, strokeWidthMm: thicknessMm });
    }
    return this.shapeN('line', { x: x0, y: yFrac, w: x1 - x0, h: 0.0005 }, { name: 'خط فاصل أفقي', stroke: color, strokeWidthMm: thicknessMm });
  }

  watermark(assetId: string, sizeFrac = 0.52, opacity = 0.075, withRings = true) {
    const w = sizeFrac;
    const h = (sizeFrac * this.pageW) / this.pageH;
    const cx = 0.5 - w / 2;
    const cy = 0.48 - h / 2;
    if (withRings) {
      this.shapeN('ellipse', { x: cx - 0.025, y: cy - 0.018, w: w + 0.05, h: h + 0.032 }, {
        name: 'حلقة العلامة المائية الخارجية',
        stroke: '#64748b',
        strokeWidthMm: 0.5,
        opacity: opacity * 0.8,
        zIndex: 0.4,
      });
      this.shapeN('ellipse', { x: cx + w * 0.1, y: cy + h * 0.1, w: w * 0.8, h: h * 0.8 }, {
        name: 'حلقة العلامة المائية الداخلية',
        stroke: '#64748b',
        strokeWidthMm: 0.35,
        opacity: opacity * 0.7,
        zIndex: 0.45,
      });
    }
    return this.imageN(assetId, { x: cx, y: cy, w, h }, {
      role: 'watermark',
      name: 'علامة مائية رسمية',
      opacity,
      locked: true,
    });
  }

  build(): DocumentProject {
    return createProject({
      name: this.name,
      templateId: this.definitionId,
      category: this.category,
      defaultTextStyle: this.style(),
      assets: this.assets,
      pages: [
        createPage({
          name: 'صفحة 1',
          size: this.pageSize,
          backgroundColor: '#ffffff',
          margins: { top: 14, right: 14, bottom: 12, left: 14 },
          elements: this.elements,
        }),
      ],
    });
  }
}

export interface NumberDateSpec {
  number: string;
  date: string;
  side: 'right' | 'left';
  x: number;
  y: number;
  w: number;
  fontSizePt?: number;
  bold?: boolean;
  numberLabel?: string;
  dateLabel?: string;
  direction?: 'rtl' | 'ltr';
  forceVisible?: boolean;
}

export function addNumberDate(b: TemplateBuilder, spec: NumberDateSpec) {
  const align: TextAlign = spec.side === 'right' ? 'right' : 'left';
  const fs = spec.fontSizePt ?? 12;
  b.textN({ x: spec.x, y: spec.y, w: spec.w, h: 0.022 }, `${spec.numberLabel ?? 'العدد: '}${spec.number}`, {
    name: 'رقم الكتاب (العدد)',
    bindKey: 'doc.number',
    align,
    direction: spec.direction ?? 'rtl',
    defaultStyle: b.style({ fontSizePt: fs, bold: spec.bold ?? false }),
    wrap: false,
    forceVisible: spec.forceVisible,
  });
  b.textN({ x: spec.x, y: spec.y + 0.021, w: spec.w, h: 0.022 }, `${spec.dateLabel ?? 'التاريخ: '}${spec.date}`, {
    name: 'تاريخ الكتاب',
    bindKey: 'doc.date',
    align,
    direction: spec.direction ?? 'rtl',
    defaultStyle: b.style({ fontSizePt: fs, bold: spec.bold ?? false }),
    wrap: false,
    forceVisible: spec.forceVisible,
  });
}

export interface BodySpec {
  paragraphs: (string | { text: string; listType?: ListType; bold?: boolean; align?: TextAlign })[];
  y: number;
  h: number;
  x?: number;
  w?: number;
  fontSizePt?: number;
  lineHeight?: number;
  align?: TextAlign;
}

export function addBody(b: TemplateBuilder, spec: BodySpec): TextElement {
  const content: RichTextContent = {
    paragraphs: spec.paragraphs.map((p) => {
      if (typeof p === 'string') return { runs: [{ text: p }] };
      return {
        runs: [{ text: p.text, ...(p.bold ? { style: { bold: true } } : {}) }],
        listType: p.listType ?? 'none',
        align: p.align,
      };
    }),
  };
  return b.textN({ x: spec.x ?? 0.085, y: spec.y, w: spec.w ?? 0.83, h: spec.h }, content, {
    name: 'متن الكتاب',
    bindKey: 'doc.body',
    align: spec.align ?? 'right',
    lineHeight: spec.lineHeight ?? 1.45,
    paragraphSpacingPt: 4,
    autoFit: 'shrink',
    defaultStyle: b.style({ fontSizePt: spec.fontSizePt ?? 13 }),
  });
}

export interface SignatureSpec {
  name: string;
  title: string;
  date: string;
  x?: number;
  y: number;
  w?: number;
  align?: TextAlign;
  fontSizePt?: number;
  stampAssetId?: string;
  stampBox?: { x: number; y: number; w: number; h: number };
  signatureStroke?: { x: number; y: number; w: number; color?: string; rotation?: number };
}

export function addSignatureBlock(b: TemplateBuilder, spec: SignatureSpec) {
  const x = spec.x ?? 0.09;
  const w = spec.w ?? 0.36;
  const align = spec.align ?? 'center';
  const fs = spec.fontSizePt ?? 13;
  if (spec.stampAssetId && spec.stampBox) {
    b.imageN(spec.stampAssetId, spec.stampBox, {
      role: 'stamp',
      bindKey: 'stamp.image',
      name: 'ختم مرجعي من الأصل (للاستبدال أو الحذف)',
      opacity: 0.88,
    });
  }
  if (spec.signatureStroke) {
    b.shapeN('line', { x: spec.signatureStroke.x, y: spec.signatureStroke.y, w: spec.signatureStroke.w, h: 0.001 }, {
      name: 'أثر توقيع مرجعي (للاستبدال أو الحذف)',
      bindKey: 'signature.stroke',
      stroke: spec.signatureStroke.color ?? '#1f2937',
      strokeWidthMm: 0.45,
      rotation: spec.signatureStroke.rotation ?? -8,
    });
  }
  b.textN({ x, y: spec.y, w, h: 0.024 }, spec.name, {
    name: 'اسم المسؤول',
    bindKey: 'signer.name',
    align,
    defaultStyle: b.style({ fontSizePt: fs, bold: true }),
  });
  b.textN({ x, y: spec.y + 0.023, w, h: 0.026 }, spec.title, {
    name: 'المنصب الوظيفي',
    bindKey: 'signer.title',
    align,
    defaultStyle: b.style({ fontSizePt: fs - 0.5, bold: true }),
    autoFit: 'shrink',
  });
  b.textN({ x, y: spec.y + 0.049, w, h: 0.022 }, spec.date, {
    name: 'تاريخ التوقيع',
    bindKey: 'signer.date',
    align,
    defaultStyle: b.style({ fontSizePt: fs - 1 }),
  });
}

export function addCcBlock(
  b: TemplateBuilder,
  title: string,
  items: string[],
  box: { x: number; y: number; w: number; h: number },
  fontSizePt = 8.5,
  titleUnderlined = true,
) {
  b.textN({ x: box.x, y: box.y, w: box.w, h: 0.018 }, title, {
    name: 'عنوان قائمة النسخ',
    align: 'right',
    defaultStyle: b.style({ fontSizePt: fontSizePt + 0.5, bold: true, underline: titleUnderlined }),
    wrap: false,
  });
  const content: RichTextContent = {
    paragraphs: items.map((item) => ({ runs: [{ text: item }], listType: 'bullet', indentMm: 3, spaceAfterPt: 0.5 })),
  };
  b.textN({ x: box.x, y: box.y + 0.017, w: box.w, h: box.h - 0.017 }, content, {
    name: 'قائمة نسخة منه إلى',
    bindKey: 'doc.cc',
    align: 'right',
    lineHeight: 1.22,
    autoFit: 'shrink',
    defaultStyle: b.style({ fontSizePt: fontSizePt }),
  });
}

export function addBilingualHeader(
  b: TemplateBuilder,
  spec: {
    arabicLines: string[];
    englishLines: string[];
    logoId: string;
    logoBox: { x: number; y: number; w: number; h: number };
    arabicColor?: string;
    fontSizeAr?: number;
    fontSizeEn?: number;
    rightX?: number;
    leftX?: number;
    y?: number;
    arabicBind?: SemanticFieldKey;
    englishBind?: SemanticFieldKey;
  },
) {
  const y = spec.y ?? 0.045;
  const lineH = 0.023;
  b.textN({ x: spec.rightX ?? 0.62, y, w: 0.33, h: lineH * spec.arabicLines.length + 0.01 }, spec.arabicLines.join('\n'), {
    name: 'الترويسة العربية (يمين)',
    bindKey: spec.arabicBind ?? 'header.right',
    align: 'center',
    lineHeight: 1.35,
    defaultStyle: b.style({ fontSizePt: spec.fontSizeAr ?? 13, bold: true, color: spec.arabicColor ?? '#111111' }),
  });
  b.textN({ x: spec.leftX ?? 0.05, y, w: 0.33, h: lineH * spec.englishLines.length + 0.01 }, spec.englishLines.join('\n'), {
    name: 'الترويسة الإنجليزية (يسار)',
    bindKey: spec.englishBind ?? 'header.left',
    align: 'center',
    direction: 'ltr',
    lineHeight: 1.35,
    defaultStyle: b.style({ fontFamily: 'Times New Roman', fontSizePt: spec.fontSizeEn ?? 12, bold: true }),
  });
  b.imageN(spec.logoId, spec.logoBox, { role: 'logo', bindKey: 'logo.center', name: 'الشعار الرسمي الأوسط' });
}

export function plainContent(text: string): RichTextContent {
  return plainText(text);
}
