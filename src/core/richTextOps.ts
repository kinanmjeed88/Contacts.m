import type { ListType, Paragraph, RichTextContent, TextRun, TextStyle } from './types';

export interface TextSelectionRange {
  startPara: number;
  startOffset: number;
  endPara: number;
  endOffset: number;
}

function normalizeRange(sel: TextSelectionRange): TextSelectionRange {
  if (sel.startPara > sel.endPara || (sel.startPara === sel.endPara && sel.startOffset > sel.endOffset)) {
    return { startPara: sel.endPara, startOffset: sel.endOffset, endPara: sel.startPara, endOffset: sel.startOffset };
  }
  return sel;
}

/** Apply an inline style patch to an exact character range across paragraphs/runs. */
export function applyStyleToRange(content: RichTextContent, selection: TextSelectionRange, patch: Partial<TextStyle>): RichTextContent {
  const sel = normalizeRange(selection);
  const paragraphs = content.paragraphs.map((p, pi) => {
    if (pi < sel.startPara || pi > sel.endPara) return p;
    const sliceStart = pi === sel.startPara ? sel.startOffset : 0;
    const paraLen = p.runs.reduce((sum, r) => sum + r.text.length, 0);
    const sliceEnd = pi === sel.endPara ? Math.min(sel.endOffset, paraLen) : paraLen;
    if (sliceStart === sliceEnd) return p;

    const out: TextRun[] = [];
    let pos = 0;
    for (const run of p.runs) {
      const runStart = pos;
      const runEnd = pos + run.text.length;
      pos = runEnd;
      if (runEnd <= sliceStart || runStart >= sliceEnd) {
        out.push(run);
        continue;
      }
      const localStart = Math.max(0, sliceStart - runStart);
      const localEnd = Math.min(run.text.length, sliceEnd - runStart);
      if (localStart > 0) out.push({ ...run, text: run.text.slice(0, localStart) });
      out.push({
        text: run.text.slice(localStart, localEnd),
        style: { ...(run.style ?? {}), ...patch },
      });
      if (localEnd < run.text.length) out.push({ ...run, text: run.text.slice(localEnd) });
    }
    return { ...p, runs: mergeAdjacentRuns(out) };
  });
  return { paragraphs };
}

function mergeAdjacentRuns(runs: TextRun[]): TextRun[] {
  const out: TextRun[] = [];
  for (const r of runs) {
    if (!r.text) continue;
    const last = out[out.length - 1];
    if (last && JSON.stringify(last.style ?? {}) === JSON.stringify(r.style ?? {})) last.text += r.text;
    else out.push({ ...r });
  }
  return out.length ? out : [{ text: '' }];
}

export function setParagraphListType(content: RichTextContent, listType: ListType): RichTextContent {
  return {
    paragraphs: content.paragraphs.map((p) => ({
      ...p,
      listType: p.listType === listType ? 'none' : listType,
    })),
  };
}

export function isStyleActiveAt(content: RichTextContent, paraIdx: number, offset: number, key: keyof TextStyle): unknown {
  const p = content.paragraphs[Math.max(0, Math.min(content.paragraphs.length - 1, paraIdx))];
  if (!p) return undefined;
  let pos = 0;
  for (const r of p.runs) {
    if (offset >= pos && offset <= pos + r.text.length) return r.style?.[key];
    pos += r.text.length;
  }
  return p.runs[p.runs.length - 1]?.style?.[key];
}

/** Convert a browser DOM Selection inside a plain-text contentEditable into paragraph/char offsets. */
export function domSelectionToTextRange(root: HTMLElement, domSel: Selection | null): TextSelectionRange | null {
  if (!domSel || domSel.rangeCount === 0) return null;
  const range = domSel.getRangeAt(0);
  if (!root.contains(range.startContainer) || !root.contains(range.endContainer)) return null;

  const prefixRange = document.createRange();
  prefixRange.selectNodeContents(root);
  prefixRange.setEnd(range.startContainer, range.startOffset);
  const before = prefixRange.toString().replace(/\r/g, '');
  const beforeLines = before.split('\n');
  const endLines = (before + range.toString().replace(/\r/g, '')).split('\n');
  return {
    startPara: beforeLines.length - 1,
    startOffset: beforeLines[beforeLines.length - 1].length,
    endPara: endLines.length - 1,
    endOffset: endLines[endLines.length - 1].length,
  };
}

/** Map flat textarea selectionStart/selectionEnd offsets into paragraph/char coordinates. */
export function plainOffsetsToRange(text: string, start: number, end: number): TextSelectionRange {
  const toPoint = (pos: number) => {
    const clamped = Math.max(0, Math.min(text.length, pos));
    const before = text.slice(0, clamped).split('\n');
    return { para: before.length - 1, offset: before[before.length - 1].length };
  };
  const s = toPoint(start);
  const e = toPoint(end);
  return { startPara: s.para, startOffset: s.offset, endPara: e.para, endOffset: e.offset };
}

/** Apply a style patch to specific paragraphs (e.g., list type / paragraph alignment). */
export function patchParagraphs(
  content: RichTextContent,
  startPara: number,
  endPara: number,
  patch: Partial<Paragraph>,
): RichTextContent {
  return {
    paragraphs: content.paragraphs.map((p, idx) =>
      idx >= startPara && idx <= endPara ? { ...p, ...patch } : p,
    ),
  };
}
