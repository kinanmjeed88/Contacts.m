import { useEffect, useLayoutEffect, useRef } from 'react';
import type { TextElement } from '../../core/types';
import { ptToMm } from '../../core/units';
import { plainToRichPreservingStyle } from '../../core/factory';
import { updateElement } from '../../core/commands';
import { applyStyleToRange, domSelectionToTextRange } from '../../core/richTextOps';
import { resolveDirection, type TextLayoutResult } from '../../engine/textLayout';
import { useEditorStore } from '../../state/editorStore';

interface Props {
  element: TextElement;
  pageId: string;
  pxPerMm: number;
  layout?: TextLayoutResult;
}

/** Read plain text (paragraphs joined by \n) from a contentEditable that may contain divs/brs. */
export function readEditablePlainText(root: HTMLElement): string {
  const blocks: string[] = [];
  const readInline = (node: Node): string => {
    if (node.nodeType === Node.TEXT_NODE) return (node.textContent ?? '').replace(/\r/g, '');
    if (node.nodeName === 'BR') return '\n';
    let out = '';
    node.childNodes.forEach((ch) => {
      out += readInline(ch);
    });
    return out;
  };
  const isBlock = (n: Node) => n.nodeType === Node.ELEMENT_NODE && /^(DIV|P|LI)$/.test(n.nodeName);
  const hasBlocks = Array.from(root.childNodes).some(isBlock);
  if (!hasBlocks) return readInline(root);
  root.childNodes.forEach((ch) => {
    if (isBlock(ch)) blocks.push(readInline(ch));
    else {
      const t = readInline(ch);
      if (t) blocks.push(t);
    }
  });
  return blocks.join('\n');
}

function placeCaretAtEnd(root: HTMLElement) {
  const sel = window.getSelection();
  if (!sel) return;
  const range = document.createRange();
  range.selectNodeContents(root);
  range.collapse(false);
  sel.removeAllRanges();
  sel.addRange(range);
}

/**
 * In-place WYSIWYG text overlay.
 * Glyphs are ALWAYS painted by the shared canvas `renderer.ts`; this overlay provides native
 * Arabic IME, bidi caret movement, selection highlight and plain-text clipboard handling with
 * CSS metrics matched to `textLayout.ts` (half-leading baseline, padding, letter-spacing, scale).
 */
/** Remounts per element id so DOM caret/IME state always starts fresh for the newly edited element. */
export function InlineTextEditor(props: Props) {
  return <InlineTextSurface key={props.element.id} {...props} />;
}

function InlineTextSurface({ element: el, pageId, pxPerMm, layout }: Props) {
  const rootRef = useRef<HTMLDivElement>(null);
  const lastEmittedRef = useRef<string | null>(null);
  const scale = layout?.scale ?? 1;
  const offsetYmm = layout?.offsetYmm ?? (el.paddingMm?.top ?? 0);
  const pad = el.paddingMm ?? { top: 0, right: 0, bottom: 0, left: 0 };
  const st = el.defaultStyle;
  const cssFamily = st.fontFamily === 'Times New Roman' ? 'Noto Serif' : st.fontFamily;
  const fontSizePx = ptToMm(st.fontSizePt) * scale * pxPerMm;
  const lineHeightPx = ptToMm(st.fontSizePt) * el.lineHeight * scale * pxPerMm;
  const plainText = el.content.paragraphs.map((p) => p.runs.map((r) => r.text).join('')).join('\n');
  const paraSpacingPx = ptToMm(el.paragraphSpacingPt) * scale * pxPerMm;
  const dir = resolveDirection(el.direction, plainText);

  const initialPlainTextRef = useRef(plainText);

  // Initialize DOM + focus once per mounted editing surface (remounted via key={element.id})
  useLayoutEffect(() => {
    const root = rootRef.current;
    if (!root) return;
    const initial = initialPlainTextRef.current;
    root.textContent = initial;
    lastEmittedRef.current = initial;
    root.focus({ preventScroll: true });
    placeCaretAtEnd(root);
  }, []);

  // Sync external model changes (undo, inspector list/style ops) without clobbering active typing
  useEffect(() => {
    const root = rootRef.current;
    if (!root) return;
    if (lastEmittedRef.current === plainText) return;
    if (readEditablePlainText(root) === plainText) {
      lastEmittedRef.current = plainText;
      return;
    }
    const prev = domSelectionToTextRange(root, window.getSelection());
    root.textContent = plainText;
    lastEmittedRef.current = plainText;
    if (prev && document.activeElement === root) {
      try {
        const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
        let remaining = el.content.paragraphs
          .slice(0, prev.startPara)
          .reduce((acc, p) => acc + p.runs.reduce((a, r) => a + r.text.length, 0) + 1, 0) + prev.startOffset;
        let node = walker.nextNode();
        while (node && remaining > (node.textContent?.length ?? 0)) {
          remaining -= node.textContent?.length ?? 0;
          node = walker.nextNode();
        }
        const range = document.createRange();
        if (node) range.setStart(node, Math.min(remaining, node.textContent?.length ?? 0));
        else range.selectNodeContents(root);
        range.collapse(true);
        const sel = window.getSelection();
        sel?.removeAllRanges();
        sel?.addRange(range);
      } catch {
        placeCaretAtEnd(root);
      }
    }
  }, [plainText, el.content.paragraphs]);

  const commitText = () => {
    const root = rootRef.current;
    if (!root) return;
    const text = readEditablePlainText(root);
    lastEmittedRef.current = text;
    const content = plainToRichPreservingStyle(text, el.content);
    useEditorStore.getState().applyChange(
      (p) => updateElement(p, pageId, el.id, (cur) => (cur.type === 'text' ? { ...cur, content } : cur)),
      `inline-text:${el.id}`,
    );
  };

  const reportSelection = () => {
    const root = rootRef.current;
    if (!root) return;
    useEditorStore.getState().setTextRange(domSelectionToTextRange(root, window.getSelection()));
  };

  const textAlignLast = el.align === 'justify' ? (dir === 'rtl' ? 'right' : 'left') : el.align;

  return (
    <div
      ref={rootRef}
      className="inline-text-editor"
      contentEditable
      suppressContentEditableWarning
      spellCheck={false}
      dir={dir}
      data-element-id={el.id}
      onInput={commitText}
      onKeyUp={reportSelection}
      onMouseUp={reportSelection}
      onSelect={reportSelection}
      onPointerDown={(e) => e.stopPropagation()}
      onDoubleClick={(e) => e.stopPropagation()}
      onPaste={(e) => {
        e.preventDefault();
        const text = e.clipboardData.getData('text/plain');
        document.execCommand('insertText', false, text);
      }}
      onKeyDown={(e) => {
        e.stopPropagation();
        if (e.key === 'Escape') {
          e.preventDefault();
          rootRef.current?.blur();
          useEditorStore.getState().setEditingText(null);
          return;
        }
        if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'b') {
          e.preventDefault();
          const store = useEditorStore.getState();
          const range = store.textRange;
          const nextBold = !st.bold;
          store.applyChange((p) =>
            updateElement(p, pageId, el.id, (cur) => {
              if (cur.type !== 'text') return cur;
              if (range && (range.startPara !== range.endPara || range.startOffset !== range.endOffset)) {
                return { ...cur, content: applyStyleToRange(cur.content, range, { bold: nextBold }) };
              }
              return { ...cur, defaultStyle: { ...cur.defaultStyle, bold: nextBold } };
            }),
          );
        }
      }}
      onBlur={() => {
        const state = useEditorStore.getState();
        // Delay slightly so clicking an inspector button doesn't cancel its own click
        setTimeout(() => {
          const active = document.activeElement;
          if (active && active.closest('.inline-text-editor')) return;
          if (useEditorStore.getState().editingTextId === el.id) state.setEditingText(null);
        }, 120);
      }}
      style={{
        left: `${el.x * pxPerMm}px`,
        top: `${el.y * pxPerMm}px`,
        width: `${el.width * pxPerMm}px`,
        minHeight: `${el.height * pxPerMm}px`,
        transform: el.rotation ? `rotate(${el.rotation}deg)` : undefined,
        paddingTop: `${offsetYmm * pxPerMm}px`,
        paddingRight: `${pad.right * pxPerMm}px`,
        paddingBottom: `${pad.bottom * pxPerMm}px`,
        paddingLeft: `${pad.left * pxPerMm}px`,
        fontFamily: `"${cssFamily}", "Noto Serif", serif`,
        fontSize: `${fontSizePx}px`,
        fontWeight: st.bold ? 700 : 400,
        fontStyle: st.italic ? 'italic' : 'normal',
        lineHeight: `${lineHeightPx}px`,
        letterSpacing: `${ptToMm(el.letterSpacingPt) * scale * pxPerMm}px`,
        textAlign: el.align === 'justify' ? 'justify' : el.align,
        textAlignLast,
        textUnderlinePosition: 'under',
        whiteSpace: el.wrap ? 'pre-wrap' : 'pre',
        color: 'transparent',
        caretColor: '#0284c7',
        ['--para-spacing' as string]: `${paraSpacingPx}px`,
      }}
    />
  );
}
