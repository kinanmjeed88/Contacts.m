import { createTextStyle, ZERO_PADDING } from '../core/factory';
import type { Padding, RichTextContent, TextAlign, TextDirection, TextElement, TextStyle } from '../core/types';
import { ptToMm } from '../core/units';
import { buildCanvasFont } from '../fonts/registry';

export interface MeasureContext {
  font: string;
  direction: CanvasDirection;
  letterSpacing?: string;
  measureText(text: string): { width: number; actualBoundingBoxAscent?: number; actualBoundingBoxDescent?: number };
}

export interface StyledSegment {
  text: string;
  style: TextStyle;
  widthMm: number;
  isSpace: boolean;
}

export interface PositionedRun {
  text: string;
  style: TextStyle;
  /** Anchor X relative to element's content-box left edge (mm) */
  xMm: number;
  anchor: 'left' | 'center' | 'right';
  /** Baseline Y relative to element's content-box top edge (mm) */
  baselineMm: number;
  widthMm: number;
  ascentMm: number;
  descentMm: number;
}

export function runLeftMm(run: PositionedRun): number {
  if (run.anchor === 'left') return run.xMm;
  if (run.anchor === 'center') return run.xMm - run.widthMm / 2;
  return run.xMm - run.widthMm;
}

export interface PositionedLine {
  paragraphIndex: number;
  lineIndexInPara: number;
  isLastInParagraph: boolean;
  text: string;
  runs: PositionedRun[];
  direction: TextDirection;
  align: TextAlign;
  widthMm: number;
  lineHeightMm: number;
  ascentMm: number;
  descentMm: number;
  marker?: string;
  markerXmm?: number;
  markerWidthMm?: number;
  markerStyle?: TextStyle;
}

export interface TextLayoutResult {
  lines: PositionedLine[];
  contentWidthMm: number;
  contentHeightMm: number;
  totalHeightMm: number;
  availableWidthMm: number;
  availableHeightMm: number;
  overflowMm: number;
  horizontalOverflowMm: number;
  scale: number;
  offsetYmm: number;
}

export interface TextLayoutInput {
  content: RichTextContent;
  defaultStyle: TextStyle;
  widthMm: number;
  heightMm: number;
  align: TextAlign;
  direction: TextDirection;
  verticalAlign: 'top' | 'middle' | 'bottom';
  lineHeight: number;
  letterSpacingPt: number;
  paragraphSpacingPt: number;
  wrap: boolean;
  autoFit: 'none' | 'shrink';
  paddingMm: Padding;
}

export function inputFromTextElement(el: TextElement): TextLayoutInput {
  return {
    content: el.content,
    defaultStyle: el.defaultStyle ?? createTextStyle(),
    widthMm: el.width,
    heightMm: el.height,
    align: el.align,
    direction: el.direction,
    verticalAlign: el.verticalAlign,
    lineHeight: el.lineHeight,
    letterSpacingPt: el.letterSpacingPt,
    paragraphSpacingPt: el.paragraphSpacingPt,
    wrap: el.wrap,
    autoFit: el.autoFit,
    paddingMm: el.paddingMm ?? ZERO_PADDING,
  };
}

const ARABIC_INDIC_DIGITS = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

export function toArabicIndicDigits(n: number | string): string {
  return String(n).replace(/\d/g, (d) => ARABIC_INDIC_DIGITS[Number(d)]);
}

export function resolveDirection(explicit: TextDirection, sampleText: string): 'rtl' | 'ltr' {
  if (explicit === 'rtl' || explicit === 'ltr') return explicit;
  const match = sampleText.match(/[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]|[A-Za-z]/);
  if (!match) return 'rtl';
  return /[A-Za-z]/.test(match[0]) ? 'ltr' : 'rtl';
}

function resolveRunStyle(base: TextStyle, runStyle?: Partial<TextStyle>): TextStyle {
  if (!runStyle) return base;
  return {
    fontFamily: runStyle.fontFamily ?? base.fontFamily,
    fontSizePt: runStyle.fontSizePt ?? base.fontSizePt,
    bold: runStyle.bold ?? base.bold,
    italic: runStyle.italic ?? base.italic,
    underline: runStyle.underline ?? base.underline,
    strike: runStyle.strike ?? base.strike,
    color: runStyle.color ?? base.color,
    highlightColor: runStyle.highlightColor ?? base.highlightColor,
  };
}

function applyMeasureFont(ctx: MeasureContext, style: TextStyle, pxPerMm: number, scale: number, letterSpacingPt: number, dir: 'rtl' | 'ltr') {
  const fontSizePx = ptToMm(style.fontSizePt) * pxPerMm * scale;
  ctx.font = buildCanvasFont(style, fontSizePx);
  ctx.direction = dir;
  const lsMm = ptToMm(letterSpacingPt) * scale;
  if ('letterSpacing' in ctx) {
    ctx.letterSpacing = `${(lsMm * pxPerMm).toFixed(3)}px`;
  }
}

function measureMm(ctx: MeasureContext, text: string, pxPerMm: number): number {
  if (!text) return 0;
  return ctx.measureText(text).width / pxPerMm;
}

function fontMetricsMm(style: TextStyle, scale: number): { ascentMm: number; descentMm: number } {
  // Stable CSS-compatible line metrics (normal baseline positioning inside line-height box)
  const emMm = ptToMm(style.fontSizePt) * scale;
  return { ascentMm: emMm * 0.86, descentMm: emMm * 0.24 };
}

interface Token {
  text: string;
  style: TextStyle;
  isSpace: boolean;
}

function tokenizeParagraph(content: RichTextContent, paraIndex: number, base: TextStyle): Token[] {
  const para = content.paragraphs[paraIndex];
  const tokens: Token[] = [];
  for (const run of para.runs) {
    const style = resolveRunStyle(base, run.style);
    const parts = run.text.split(/(\s+)/).filter((s) => s.length > 0);
    for (const part of parts) {
      const isSpace = /^\s+$/.test(part);
      tokens.push({ text: isSpace ? ' ' : part, style, isSpace });
    }
  }
  if (!tokens.length) tokens.push({ text: '', style: base, isSpace: false });
  return tokens;
}

function formatListMarker(listType: string | undefined, index: number, dir: 'rtl' | 'ltr'): string | undefined {
  switch (listType) {
    case 'bullet':
      return '•';
    case 'dash':
      return '-';
    case 'decimal':
      return `${index}.`;
    case 'arabic-indic':
      return dir === 'rtl' ? `${toArabicIndicDigits(index)}.` : `${index}.`;
    default:
      return undefined;
  }
}

function layoutAtScale(ctx: MeasureContext, input: TextLayoutInput, pxPerMm: number, scale: number): Omit<TextLayoutResult, 'scale' | 'offsetYmm' | 'overflowMm' | 'availableWidthMm' | 'availableHeightMm'> {
  const pad = input.paddingMm;
  const availableWidthMm = Math.max(1, input.widthMm - pad.left - pad.right);
  const lines: PositionedLine[] = [];
  let cursorYmm = 0;
  let contentWidthMm = 0;
  const listCounters = new Map<string, number>();

  input.content.paragraphs.forEach((para, pIdx) => {
    const baseStyle = input.defaultStyle;
    const paraText = para.runs.map((r) => r.text).join('');
    const dir = resolveDirection(para.direction ?? input.direction, paraText);
    const align = para.align ?? input.align;
    const listKey = para.listType && para.listType !== 'none' ? para.listType : '';
    if (!listKey) {
      listCounters.clear();
    }
    const nextCount = listKey ? (listCounters.get(listKey) ?? 0) + 1 : 0;
    if (listKey) listCounters.set(listKey, nextCount);
    const marker = formatListMarker(para.listType, nextCount, dir);
    const hangingMm = marker ? (para.indentMm ?? 5) * scale : (para.indentMm ?? 0) * scale;

    const spaceBefore = ptToMm(para.spaceBeforePt ?? (pIdx > 0 ? input.paragraphSpacingPt : 0)) * scale;
    const spaceAfter = ptToMm(para.spaceAfterPt ?? 0) * scale;
    cursorYmm += spaceBefore;

    const tokens = tokenizeParagraph(input.content, pIdx, baseStyle);
    const lineMaxWidth = availableWidthMm - hangingMm;

    // Break tokens into lines (greedy word wrap identical to CSS pre-wrap / break-word)
    const rawLines: { tokens: { token: Token; widthMm: number }[] }[] = [];
    let current: { token: Token; widthMm: number }[] = [];
    let currentWidth = 0;

    const pushLine = () => {
      // Trim trailing spaces for line width like CSS
      const trimmed = [...current];
      while (trimmed.length && trimmed[trimmed.length - 1].token.isSpace) trimmed.pop();
      rawLines.push({ tokens: trimmed });
      current = [];
      currentWidth = 0;
    };

    for (const token of tokens) {
      applyMeasureFont(ctx, token.style, pxPerMm, scale, input.letterSpacingPt, dir);
      if (token.text === '') {
        if (!current.length) current.push({ token, widthMm: 0 });
        continue;
      }
      const w = measureMm(ctx, token.text, pxPerMm);
      if (!input.wrap) {
        current.push({ token, widthMm: w });
        currentWidth += w;
        continue;
      }
      if (currentWidth + w <= lineMaxWidth + 1e-4 || current.every((c) => c.token.isSpace) === false && current.length === 0) {
        current.push({ token, widthMm: w });
        currentWidth += w;
      } else if (w <= lineMaxWidth + 1e-4) {
        if (token.isSpace) {
          // Space at wrap point is consumed
          pushLine();
        } else {
          pushLine();
          current.push({ token, widthMm: w });
          currentWidth = w;
        }
      } else {
        // Long unbreakable word (URL / email): break by character (CSS overflow-wrap: break-word)
        if (current.length) pushLine();
        let chunk = '';
        for (const ch of token.text) {
          const test = chunk + ch;
          const cw = measureMm(ctx, test, pxPerMm);
          if (cw > lineMaxWidth && chunk.length > 0) {
            const chunkW = measureMm(ctx, chunk, pxPerMm);
            rawLines.push({ tokens: [{ token: { ...token, text: chunk }, widthMm: chunkW }] });
            chunk = ch;
          } else {
            chunk = test;
          }
        }
        const remW = measureMm(ctx, chunk, pxPerMm);
        current = [{ token: { ...token, text: chunk }, widthMm: remW }];
        currentWidth = remW;
      }
    }
    if (current.length || rawLines.length === 0) pushLine();

    rawLines.forEach((raw, li) => {
      const isLast = li === rawLines.length - 1;
      let maxAscent = 0;
      let maxDescent = 0;
      let maxLineHeight = 0;
      let rawWidth = 0;
      let hasNonSpace = false;

      const measured = raw.tokens.map((entry) => {
        const fm = fontMetricsMm(entry.token.style, scale);
        const lh = ptToMm(entry.token.style.fontSizePt) * input.lineHeight * scale;
        maxAscent = Math.max(maxAscent, fm.ascentMm);
        maxDescent = Math.max(maxDescent, fm.descentMm);
        maxLineHeight = Math.max(maxLineHeight, lh);
        if (!entry.token.isSpace) hasNonSpace = true;
        rawWidth += entry.widthMm;
        return entry;
      });

      if (maxLineHeight === 0) maxLineHeight = ptToMm(baseStyle.fontSizePt) * input.lineHeight * scale;
      if (maxAscent === 0) {
        const fm = fontMetricsMm(baseStyle, scale);
        maxAscent = fm.ascentMm;
        maxDescent = fm.descentMm;
      }
      const lineHeightMm = Math.max(maxLineHeight, maxAscent + maxDescent);
      // CSS places baseline at top + (lineHeight - (ascent+descent))/2 + ascent (half-leading)
      const baselineLocal = (lineHeightMm - (maxAscent + maxDescent)) / 2 + maxAscent;
      const baselineMm = cursorYmm + baselineLocal;

      const effectiveAlign: TextAlign = dir === 'rtl' && align === 'left' ? 'left' : align;
      const justify = effectiveAlign === 'justify' && !isLast && hasNonSpace && input.wrap && rawWidth < lineMaxWidth - 0.2;
      const spaceCount = measured.filter((m) => m.token.isSpace).length;
      const extraPerSpace = justify && spaceCount > 0 ? (lineMaxWidth - rawWidth) / spaceCount : 0;
      const visualWidth = justify ? lineMaxWidth : rawWidth;

      // Left edge of the visual line box inside the content area
      let startX = hangingMm;
      if (effectiveAlign === 'center') startX = hangingMm + (lineMaxWidth - visualWidth) / 2;
      else if ((dir === 'rtl' && effectiveAlign === 'left') || (dir === 'ltr' && effectiveAlign === 'right')) {
        startX = hangingMm + (lineMaxWidth - visualWidth);
      } else if (dir === 'rtl') {
        startX = availableWidthMm - hangingMm - visualWidth;
      }

      // Build positioned runs: single native bidi run when style is uniform (exact browser shaping),
      // otherwise bidi-ordered contiguous directional chunks.
      const runs: PositionedRun[] = [];
      if (!justify) {
        const fullText = measured.map((m) => m.token.text).join('');
        const uniform = measured.every((m) => sameVisualStyle(m.token.style, measured[0].token.style));
        if (uniform && measured.length > 0) {
          const st = measured[0].token.style;
          const fm = fontMetricsMm(st, scale);
          let anchorX: number;
          let anchor: PositionedRun['anchor'];
          if (effectiveAlign === 'center') {
            anchor = 'center';
            anchorX = dir === 'rtl' ? (availableWidthMm - hangingMm) / 2 : hangingMm + lineMaxWidth / 2;
          } else if (dir === 'rtl') {
            anchor = effectiveAlign === 'left' ? 'left' : 'right';
            anchorX = effectiveAlign === 'left' ? hangingMm : availableWidthMm - hangingMm;
          } else {
            anchor = effectiveAlign === 'right' ? 'right' : 'left';
            anchorX = effectiveAlign === 'right' ? hangingMm + lineMaxWidth : hangingMm;
          }
          runs.push({
            text: fullText,
            style: st,
            xMm: anchorX,
            anchor,
            baselineMm,
            widthMm: rawWidth,
            ascentMm: fm.ascentMm,
            descentMm: fm.descentMm,
          });
        } else {
          const visualChunks = orderTokensVisually(measured, dir);
          let penLeft = startX;
          for (const m of visualChunks) {
            const fm = fontMetricsMm(m.token.style, scale);
            runs.push({
              text: m.token.text,
              style: m.token.style,
              xMm: penLeft,
              anchor: 'left',
              baselineMm,
              widthMm: m.widthMm,
              ascentMm: fm.ascentMm,
              descentMm: fm.descentMm,
            });
            penLeft += m.widthMm;
          }
        }
      } else {
        const visualChunks = orderTokensVisually(measured, dir);
        let penLeft = startX;
        for (const m of visualChunks) {
          const w = m.widthMm + (m.token.isSpace ? extraPerSpace : 0);
          const fm = fontMetricsMm(m.token.style, scale);
          if (!m.token.isSpace) {
            runs.push({
              text: m.token.text,
              style: m.token.style,
              xMm: penLeft,
              anchor: 'left',
              baselineMm,
              widthMm: m.widthMm,
              ascentMm: fm.ascentMm,
              descentMm: fm.descentMm,
            });
          }
          penLeft += w;
        }
      }

      let markerXmm: number | undefined;
      let markerWidthMm = 0;
      if (marker && li === 0) {
        const markerStyle = measured[0]?.token.style ?? baseStyle;
        applyMeasureFont(ctx, markerStyle, pxPerMm, scale, input.letterSpacingPt, dir);
        markerWidthMm = measureMm(ctx, marker, pxPerMm);
        markerXmm = dir === 'rtl' ? availableWidthMm - Math.min(hangingMm * 0.85, markerWidthMm + 0.6) : hangingMm - Math.max(markerWidthMm + 1.2, hangingMm * 0.85);
      }

      const lineLeft = runs.length ? Math.min(...runs.map(runLeftMm)) : startX;
      const lineRight = runs.length ? Math.max(...runs.map((r) => runLeftMm(r) + r.widthMm)) : startX;
      contentWidthMm = Math.max(contentWidthMm, lineRight - Math.min(0, lineLeft));

      lines.push({
        paragraphIndex: pIdx,
        lineIndexInPara: li,
        isLastInParagraph: isLast,
        text: measured.map((m) => m.token.text).join(''),
        runs,
        direction: dir,
        align: effectiveAlign,
        widthMm: visualWidth,
        lineHeightMm,
        ascentMm: maxAscent,
        descentMm: maxDescent,
        marker: li === 0 ? marker : undefined,
        markerXmm,
        markerWidthMm,
        markerStyle: li === 0 && marker ? measured[0]?.token.style ?? baseStyle : undefined,
      });
      cursorYmm += lineHeightMm;
    });

    cursorYmm += spaceAfter;
  });

  return {
    lines,
    contentWidthMm,
    contentHeightMm: cursorYmm,
    totalHeightMm: cursorYmm,
    horizontalOverflowMm: Math.max(0, contentWidthMm - availableWidthMm),
  };
}

function sameVisualStyle(a: TextStyle, b: TextStyle): boolean {
  return (
    a.fontFamily === b.fontFamily &&
    a.fontSizePt === b.fontSizePt &&
    a.bold === b.bold &&
    a.italic === b.italic &&
    a.color === b.color &&
    a.underline === b.underline &&
    a.strike === b.strike &&
    (a.highlightColor ?? '') === (b.highlightColor ?? '')
  );
}

function tokenStrongDir(text: string): 'rtl' | 'ltr' | 'neutral' {
  for (const ch of text) {
    if (/[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]/.test(ch)) return 'rtl';
    if (/[A-Za-z\u0030-\u0039]/.test(ch)) return 'ltr';
  }
  return 'neutral';
}

/**
 * Lightweight visual ordering for multi-styled tokens.
 * Preserves whole-line native bidi when styles are uniform; only reorders contiguous
 * same-direction runs when inline styles split a line.
 */
function orderTokensVisually(
  items: { token: Token; widthMm: number }[],
  paraDir: 'rtl' | 'ltr',
): { token: Token; widthMm: number }[] {
  // Group adjacent tokens that share exact same style into chunks so we don't break shaping inside a run
  const chunks: { token: Token; widthMm: number; dir: 'rtl' | 'ltr' | 'neutral' }[] = [];
  for (const item of items) {
    const last = chunks[chunks.length - 1];
    if (last && sameVisualStyle(last.token.style, item.token.style)) {
      last.token = { ...last.token, text: last.token.text + item.token.text };
      last.widthMm += item.widthMm;
      if (last.dir === 'neutral') last.dir = tokenStrongDir(item.token.text);
    } else {
      chunks.push({ token: { ...item.token }, widthMm: item.widthMm, dir: tokenStrongDir(item.token.text) });
    }
  }
  // Resolve neutrals to surrounding strong direction, else paragraph direction
  for (let i = 0; i < chunks.length; i++) {
    if (chunks[i].dir !== 'neutral') continue;
    const prev = chunks[i - 1]?.dir;
    const next = chunks.slice(i + 1).find((c) => c.dir !== 'neutral')?.dir;
    chunks[i].dir = prev && prev === next ? prev : paraDir;
  }
  // Merge consecutive same-direction chunks ONLY when visual style matches,
  // otherwise inline color/highlight/bold/font changes inside an Arabic phrase get erased.
  const runs: { token: Token; widthMm: number; dir: 'rtl' | 'ltr' }[] = [];
  for (const c of chunks) {
    const d = c.dir === 'neutral' ? paraDir : c.dir;
    const last = runs[runs.length - 1];
    if (last && last.dir === d && sameVisualStyle(last.token.style, c.token.style)) {
      last.token = { ...last.token, text: last.token.text + c.token.text };
      last.widthMm += c.widthMm;
    } else {
      runs.push({ token: c.token, widthMm: c.widthMm, dir: d });
    }
  }
  if (paraDir === 'rtl') runs.reverse();
  return runs;
}

export function layoutTextBlock(ctx: MeasureContext, input: TextLayoutInput, pxPerMm: number): TextLayoutResult {
  const pad = input.paddingMm;
  const availableWidthMm = Math.max(1, input.widthMm - pad.left - pad.right);
  const availableHeightMm = Math.max(0.5, input.heightMm - pad.top - pad.bottom);

  let scale = 1;
  let result = layoutAtScale(ctx, input, pxPerMm, scale);
  if (input.autoFit === 'shrink' && result.totalHeightMm > availableHeightMm && result.totalHeightMm > 0) {
    for (let i = 0; i < 5 && result.totalHeightMm > availableHeightMm + 0.05; i++) {
      const ratio = availableHeightMm / result.totalHeightMm;
      scale = Math.max(0.35, scale * ratio * 0.985);
      result = layoutAtScale(ctx, input, pxPerMm, scale);
      if (scale <= 0.35) break;
    }
  }

  const overflowMm = Math.max(0, result.totalHeightMm - availableHeightMm);
  let offsetYmm = pad.top;
  if (result.totalHeightMm < availableHeightMm) {
    if (input.verticalAlign === 'middle') offsetYmm = pad.top + (availableHeightMm - result.totalHeightMm) / 2;
    else if (input.verticalAlign === 'bottom') offsetYmm = pad.top + (availableHeightMm - result.totalHeightMm);
  }

  return {
    ...result,
    availableWidthMm,
    availableHeightMm,
    overflowMm,
    scale,
    offsetYmm,
  };
}
