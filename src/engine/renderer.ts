import { ZERO_PADDING } from '../core/factory';
import { buildCanvasFont } from '../fonts/registry';
import type { AssetRecord, DocElement, ImageElement, Page, ShapeElement, TableElement, TextElement } from '../core/types';
import { degToRad } from './geometry';
import type { DrawableImage, ImageResolver } from './imageCache';
import { inputFromTextElement, layoutTextBlock, runLeftMm, type PositionedRun, type TextLayoutResult } from './textLayout';

export interface RenderOptions {
  pxPerMm: number;
  images: ImageResolver;
  forExport?: boolean;
  skipElementIds?: ReadonlySet<string>;
  imageSmoothingQuality?: 'low' | 'medium' | 'high';
}

export interface RenderResult {
  textLayouts: Map<string, TextLayoutResult>;
  missingAssets: AssetRecord[];
}

type Ctx2D = CanvasRenderingContext2D;

export function renderPage(
  ctx: Ctx2D,
  page: Page,
  options: RenderOptions,
  assets: Record<string, AssetRecord>,
): RenderResult {
  const { pxPerMm } = options;
  const textLayouts = new Map<string, TextLayoutResult>();
  const missingAssets: AssetRecord[] = [];
  const W = page.size.widthMm * pxPerMm;
  const H = page.size.heightMm * pxPerMm;

  ctx.save();
  ctx.imageSmoothingEnabled = true;
  ctx.imageSmoothingQuality = options.imageSmoothingQuality ?? 'high';

  // Clip strictly to the physical page boundary for export/print fidelity
  ctx.beginPath();
  ctx.rect(0, 0, W, H);
  ctx.clip();

  ctx.fillStyle = page.backgroundColor || '#ffffff';
  ctx.fillRect(0, 0, W, H);

  if (page.backgroundAssetId) {
    const bgAsset = assets[page.backgroundAssetId];
    const img = bgAsset ? options.images.get(bgAsset) : undefined;
    if (img && bgAsset) {
      ctx.save();
      ctx.globalAlpha = page.backgroundOpacity;
      drawImageFitted(ctx, img, { width: page.size.widthMm, height: page.size.heightMm }, {
        crop: { x: 0, y: 0, width: 1, height: 1 },
        fit: 'contain', brightness: 1, contrast: 1, grayscale: 0, flipH: false, flipV: false, borderRadiusMm: 0,
      }, pxPerMm);
      ctx.restore();
    } else if (bgAsset && !missingAssets.some((a) => a.id === bgAsset.id)) {
      missingAssets.push(bgAsset);
    }
  }

  const sorted = [...page.elements].sort((a, b) => a.zIndex - b.zIndex);
  for (const el of sorted) {
    if (!el.visible) continue;
    if (options.forExport && !el.includeInExport) continue;
    if (options.skipElementIds?.has(el.id)) continue;
    if (el.opacity <= 0) continue;

    ctx.save();
    applyElementTransform(ctx, el, pxPerMm);
    ctx.globalAlpha = Math.max(0, Math.min(1, el.opacity));

    switch (el.type) {
      case 'text': {
        const layout = renderTextElement(ctx, el, pxPerMm);
        textLayouts.set(el.id, layout);
        break;
      }
      case 'image': {
        const asset = assets[el.assetId];
        const img = asset ? options.images.get(asset) : undefined;
        if (img) {
          renderImageElement(ctx, el, img, pxPerMm);
        } else {
          if (asset && !missingAssets.some((a) => a.id === asset.id)) missingAssets.push(asset);
          drawMissingImagePlaceholder(ctx, el, pxPerMm);
        }
        break;
      }
      case 'shape':
        renderShapeElement(ctx, el, pxPerMm);
        break;
      case 'table': {
        const layout = renderTableElement(ctx, el, pxPerMm);
        textLayouts.set(el.id, layout);
        break;
      }
    }
    ctx.restore();
  }

  ctx.restore();
  return { textLayouts, missingAssets };
}

function applyElementTransform(ctx: Ctx2D, el: DocElement, pxPerMm: number) {
  const cx = (el.x + el.width / 2) * pxPerMm;
  const cy = (el.y + el.height / 2) * pxPerMm;
  ctx.translate(cx, cy);
  if (el.rotation) ctx.rotate(degToRad(el.rotation));
  ctx.translate((-el.width / 2) * pxPerMm, (-el.height / 2) * pxPerMm);
}

export function renderTextElement(ctx: Ctx2D, el: TextElement, pxPerMm: number): TextLayoutResult {
  const W = el.width * pxPerMm;
  const H = el.height * pxPerMm;
  if (el.backgroundColor) {
    ctx.fillStyle = el.backgroundColor;
    ctx.fillRect(0, 0, W, H);
  }

  const layout = layoutTextBlock(ctx, inputFromTextElement(el), pxPerMm);
  drawTextLayout(ctx, layout, el.paddingMm ?? ZERO_PADDING, el.letterSpacingPt, pxPerMm);

  if (el.borderBottom && el.borderBottom.widthMm > 0) {
    ctx.save();
    ctx.strokeStyle = el.borderBottom.color;
    ctx.lineWidth = el.borderBottom.widthMm * pxPerMm;
    ctx.beginPath();
    ctx.moveTo(0, H - ctx.lineWidth / 2);
    ctx.lineTo(W, H - ctx.lineWidth / 2);
    ctx.stroke();
    ctx.restore();
  }
  return layout;
}

export function drawTextLayout(
  ctx: Ctx2D,
  layout: TextLayoutResult,
  paddingMm: { left: number; right: number },
  letterSpacingPt: number,
  pxPerMm: number,
) {
  const lsPx = (letterSpacingPt / 72) * 25.4 * layout.scale * pxPerMm;
  if ('letterSpacing' in ctx) ctx.letterSpacing = `${lsPx.toFixed(3)}px`;

  for (const line of layout.lines) {
    // Draw highlight rectangles first
    for (const run of line.runs) {
      if (run.style.highlightColor) {
        const left = (paddingMm.left + runLeftMm(run)) * pxPerMm;
        const top = (layout.offsetYmm + run.baselineMm - line.lineHeightMm * 0.85) * pxPerMm;
        ctx.fillStyle = run.style.highlightColor;
        ctx.fillRect(left, top, run.widthMm * pxPerMm, line.lineHeightMm * pxPerMm);
      }
    }

    for (const run of line.runs) {
      if (!run.text) continue;
      drawRun(ctx, run, line.direction === 'rtl' ? 'rtl' : 'ltr', layout.offsetYmm, paddingMm.left, pxPerMm, layout.scale, lsPx);
    }

    if (line.marker && line.markerStyle && typeof line.markerXmm === 'number') {
      const markerRun: PositionedRun = {
        text: line.marker,
        style: line.markerStyle,
        xMm: line.markerXmm,
        anchor: 'left',
        baselineMm: line.runs[0]?.baselineMm ?? line.ascentMm,
        widthMm: line.markerWidthMm ?? 0,
        ascentMm: line.ascentMm,
        descentMm: line.descentMm,
      };
      drawRun(ctx, markerRun, line.direction === 'rtl' ? 'rtl' : 'ltr', layout.offsetYmm, paddingMm.left, pxPerMm, layout.scale, lsPx);
    }
  }
}

function drawRun(
  ctx: Ctx2D,
  run: PositionedRun,
  dir: 'rtl' | 'ltr',
  offsetYmm: number,
  padLeftMm: number,
  pxPerMm: number,
  scale: number,
  lsPx: number,
) {
  const fontPx = (run.style.fontSizePt / 72) * 25.4 * pxPerMm * scale;
  ctx.font = buildCanvasFont(run.style, fontPx);
  ctx.direction = dir;
  ctx.textAlign = run.anchor;
  ctx.textBaseline = 'alphabetic';
  ctx.fillStyle = run.style.color;
  if ('letterSpacing' in ctx) ctx.letterSpacing = `${lsPx.toFixed(3)}px`;

  const x = (padLeftMm + run.xMm) * pxPerMm;
  const y = (offsetYmm + run.baselineMm) * pxPerMm;
  ctx.fillText(run.text, x, y);

  const left = (padLeftMm + runLeftMm(run)) * pxPerMm;
  const width = run.widthMm * pxPerMm;
  const thickness = Math.max(0.6, fontPx * 0.055);
  if (run.style.underline) {
    ctx.fillRect(left, y + fontPx * 0.1, width, thickness);
  }
  if (run.style.strike) {
    ctx.fillRect(left, y - fontPx * 0.28, width, thickness);
  }
}

function renderImageElement(ctx: Ctx2D, el: ImageElement, img: DrawableImage, pxPerMm: number) {
  drawImageFitted(ctx, img, el, el, pxPerMm);
}

function drawImageFitted(
  ctx: Ctx2D,
  img: DrawableImage,
  box: { width: number; height: number },
  opts: Pick<ImageElement, 'crop' | 'fit' | 'brightness' | 'contrast' | 'grayscale' | 'flipH' | 'flipV' | 'borderRadiusMm'>,
  pxPerMm: number,
) {
  const W = box.width * pxPerMm;
  const H = box.height * pxPerMm;
  if (W <= 0 || H <= 0 || img.width <= 0 || img.height <= 0) return;

  const crop = opts.crop ?? { x: 0, y: 0, width: 1, height: 1 };
  const sx = Math.max(0, Math.min(img.width - 1, crop.x * img.width));
  const sy = Math.max(0, Math.min(img.height - 1, crop.y * img.height));
  const sw = Math.max(1, Math.min(img.width - sx, crop.width * img.width));
  const sh = Math.max(1, Math.min(img.height - sy, crop.height * img.height));

  let dw = W;
  let dh = H;
  let dx = 0;
  let dy = 0;
  if (opts.fit === 'contain' || opts.fit === 'cover') {
    const scale = opts.fit === 'contain' ? Math.min(W / sw, H / sh) : Math.max(W / sw, H / sh);
    dw = sw * scale;
    dh = sh * scale;
    dx = (W - dw) / 2;
    dy = (H - dh) / 2;
  }

  ctx.save();
  // Clip to element frame (and optional rounded corners)
  ctx.beginPath();
  const rPx = Math.max(0, Math.min(W / 2, H / 2, (opts.borderRadiusMm || 0) * pxPerMm));
  if (rPx > 0 && typeof ctx.roundRect === 'function') ctx.roundRect(0, 0, W, H, rPx);
  else ctx.rect(0, 0, W, H);
  ctx.clip();

  const filters: string[] = [];
  if (opts.brightness !== 1) filters.push(`brightness(${Math.max(0, opts.brightness * 100).toFixed(1)}%)`);
  if (opts.contrast !== 1) filters.push(`contrast(${Math.max(0, opts.contrast * 100).toFixed(1)}%)`);
  if (opts.grayscale > 0) filters.push(`grayscale(${Math.max(0, Math.min(1, opts.grayscale)) * 100}%)`);
  if (filters.length) ctx.filter = filters.join(' ');

  ctx.translate(dx + dw / 2, dy + dh / 2);
  ctx.scale(opts.flipH ? -1 : 1, opts.flipV ? -1 : 1);
   
  ctx.drawImage(img as any, sx, sy, sw, sh, -dw / 2, -dh / 2, dw, dh);
  ctx.restore();
}

function drawMissingImagePlaceholder(ctx: Ctx2D, el: ImageElement, pxPerMm: number) {
  const W = el.width * pxPerMm;
  const H = el.height * pxPerMm;
  ctx.save();
  ctx.strokeStyle = '#cbd5e1';
  ctx.fillStyle = '#f8fafc';
  ctx.setLineDash([2 * pxPerMm, 1.5 * pxPerMm]);
  ctx.lineWidth = Math.max(1, 0.25 * pxPerMm);
  ctx.fillRect(0, 0, W, H);
  ctx.strokeRect(0, 0, W, H);
  ctx.restore();
}

function strokeRectMm(ctx: Ctx2D, x: number, y: number, w: number, h: number, pxPerMm: number) {
  ctx.strokeRect(x * pxPerMm, y * pxPerMm, w * pxPerMm, h * pxPerMm);
}

export function renderShapeElement(ctx: Ctx2D, el: ShapeElement, pxPerMm: number) {
  const W = el.width * pxPerMm;
  const H = el.height * pxPerMm;
  const lw = Math.max(0.05, el.strokeWidthMm) * pxPerMm;

  ctx.save();
  if (el.strokeDashMm?.length) ctx.setLineDash(el.strokeDashMm.map((d) => d * pxPerMm));
  if (el.stroke) {
    ctx.strokeStyle = el.stroke;
    ctx.lineWidth = lw;
  }
  if (el.fill) ctx.fillStyle = el.fill;

  if (el.shape === 'line') {
    if (el.stroke) {
      ctx.beginPath();
      ctx.moveTo(0, H / 2);
      ctx.lineTo(W, H / 2);
      ctx.stroke();
    }
  } else if (el.shape === 'ellipse') {
    ctx.beginPath();
    ctx.ellipse(W / 2, H / 2, Math.max(0.1, W / 2 - lw / 2), Math.max(0.1, H / 2 - lw / 2), 0, 0, Math.PI * 2);
    if (el.fill) ctx.fill();
    if (el.stroke) ctx.stroke();
  } else if (el.shape === 'rect') {
    const r = Math.min(W / 2, H / 2, (el.cornerRadiusMm || 0) * pxPerMm);
    ctx.beginPath();
    if (r > 0 && typeof ctx.roundRect === 'function') ctx.roundRect(lw / 2, lw / 2, Math.max(0, W - lw), Math.max(0, H - lw), r);
    else ctx.rect(lw / 2, lw / 2, Math.max(0, W - lw), Math.max(0, H - lw));
    if (el.fill) ctx.fill();
    if (el.stroke) ctx.stroke();
  } else if (el.shape === 'frame-double' || el.shape === 'frame-ornate') {
    if (el.fill) ctx.fillRect(0, 0, W, H);
    if (el.stroke) {
      const half = el.strokeWidthMm / 2;
      strokeRectMm(ctx, half, half, el.width - el.strokeWidthMm, el.height - el.strokeWidthMm, pxPerMm);
      const gap = el.gapMm ?? 0.8;
      const inset = gap + half;
      ctx.save();
      ctx.lineWidth = Math.max(0.15 * pxPerMm, lw * 0.55);
      strokeRectMm(ctx, inset, inset, el.width - inset * 2, el.height - inset * 2, pxPerMm);
      ctx.restore();

      if (el.shape === 'frame-ornate') {
        // Geometric rosette corners matching Iraqi MoE framed letters (912 / 471 / 128)
        const cs = el.cornerSizeMm ?? 3.2;
        const corners = [
          { x: inset, y: inset },
          { x: el.width - inset, y: inset },
          { x: el.width - inset, y: el.height - inset },
          { x: inset, y: el.height - inset },
        ];
        for (const c of corners) {
          ctx.save();
          ctx.translate(c.x * pxPerMm, c.y * pxPerMm);
          const s = (cs / 2) * pxPerMm;
          ctx.lineWidth = Math.max(0.18 * pxPerMm, lw * 0.6);
          ctx.strokeRect(-s, -s, s * 2, s * 2);
          ctx.rotate(Math.PI / 4);
          const s2 = s * 0.82;
          ctx.strokeRect(-s2, -s2, s2 * 2, s2 * 2);
          ctx.rotate(-Math.PI / 4);
          ctx.beginPath();
          ctx.moveTo(-s, 0);
          ctx.lineTo(s, 0);
          ctx.moveTo(0, -s);
          ctx.lineTo(0, s);
          ctx.stroke();
          if (el.fill && el.fill !== 'transparent') {
            // keep paper color intact
          }
          ctx.restore();
        }
      }
    }
  }
  ctx.restore();
}

export function renderTableElement(ctx: Ctx2D, el: TableElement, pxPerMm: number): TextLayoutResult {
  const totalW = el.colWidthsMm.reduce((a, b) => a + b, 0) || el.width;
  const totalH = el.rowHeightsMm.reduce((a, b) => a + b, 0) || el.height;
  const bw = el.borderWidthMm;
  let maxOverflow = 0;
  let contentHeightMm = 0;
  let maxFontScale = 1;

  // Pre-layout cells to measure intrinsic required height
  let y = 0;
  const cellLayouts: { r: number; c: number; x: number; y: number; w: number; h: number; layout: TextLayoutResult }[] = [];

  for (let r = 0; r < el.rows; r++) {
    const rowH = (el.rowHeightsMm[r] ?? totalH / el.rows) * (el.height / totalH);
    let xFromStart = 0;
    for (let c = 0; c < el.cols; c++) {
      const colW = (el.colWidthsMm[c] ?? totalW / el.cols) * (el.width / totalW);
      const x = el.direction === 'rtl' ? el.width - xFromStart - colW : xFromStart;
      xFromStart += colW;

      const cell = el.cells[r]?.[c];
      if (!cell) continue;
      if (cell.fill || (r === 0 && el.headerRowFill)) {
        ctx.fillStyle = cell.fill ?? el.headerRowFill!;
        ctx.fillRect(x * pxPerMm, y * pxPerMm, colW * pxPerMm, rowH * pxPerMm);
      }

      const pad = { top: el.cellPaddingMm * 0.6, bottom: el.cellPaddingMm * 0.6, left: el.cellPaddingMm, right: el.cellPaddingMm };
      const layout = layoutTextBlock(ctx, {
        content: cell.content,
        defaultStyle: el.defaultStyle,
        widthMm: colW,
        heightMm: rowH,
        align: cell.align ?? 'center',
        direction: el.direction,
        verticalAlign: 'middle',
        lineHeight: el.lineHeight,
        letterSpacingPt: 0,
        paragraphSpacingPt: 0,
        wrap: true,
        autoFit: 'shrink',
        paddingMm: pad,
      }, pxPerMm);
      maxOverflow = Math.max(maxOverflow, layout.overflowMm);
      maxFontScale = Math.min(maxFontScale, layout.scale);
      cellLayouts.push({ r, c, x, y, w: colW, h: rowH, layout });
    }
    y += rowH;
  }

  // Draw borders as crisp shared grid lines (draw once to avoid double-dark seams)
  ctx.save();
  ctx.strokeStyle = el.borderColor;
  ctx.lineWidth = Math.max(0.1, bw) * pxPerMm;
  ctx.beginPath();
  ctx.rect(0, 0, el.width * pxPerMm, el.height * pxPerMm);
  let accY = 0;
  for (let r = 0; r < el.rows - 1; r++) {
    accY += (el.rowHeightsMm[r] ?? totalH / el.rows) * (el.height / totalH);
    ctx.moveTo(0, accY * pxPerMm);
    ctx.lineTo(el.width * pxPerMm, accY * pxPerMm);
  }
  let accX = 0;
  for (let c = 0; c < el.cols - 1; c++) {
    accX += (el.colWidthsMm[c] ?? totalW / el.cols) * (el.width / totalW);
    const x = el.direction === 'rtl' ? el.width - accX : accX;
    ctx.moveTo(x * pxPerMm, 0);
    ctx.lineTo(x * pxPerMm, el.height * pxPerMm);
  }
  ctx.stroke();
  ctx.restore();

  for (const cl of cellLayouts) {
    ctx.save();
    ctx.translate(cl.x * pxPerMm, cl.y * pxPerMm);
    ctx.beginPath();
    ctx.rect(bw * 0.5 * pxPerMm, bw * 0.5 * pxPerMm, (cl.w - bw) * pxPerMm, (cl.h - bw) * pxPerMm);
    ctx.clip();
    const pad = { top: el.cellPaddingMm * 0.6, bottom: el.cellPaddingMm * 0.6, left: el.cellPaddingMm, right: el.cellPaddingMm };
    drawTextLayout(ctx, cl.layout, pad, 0, pxPerMm);
    ctx.restore();
  }

  contentHeightMm = el.height + maxOverflow;
  return {
    lines: [],
    contentWidthMm: el.width,
    contentHeightMm,
    totalHeightMm: contentHeightMm,
    availableWidthMm: el.width,
    availableHeightMm: el.height,
    overflowMm: maxOverflow,
    horizontalOverflowMm: 0,
    scale: maxFontScale,
    offsetYmm: 0,
  };
}
