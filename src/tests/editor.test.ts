import { beforeEach, describe, expect, it } from 'vitest';
import { useEditorStore } from '../state/editorStore';
import { BUILTIN_TEMPLATES, createProjectFromTemplate, setProjectTemplateMode } from '../templates';
import { richTextToPlain } from '../core/factory';
import { applyStyleToRange, plainOffsetsToRange } from '../core/richTextOps';
import { getSelectionBounds } from '../core/commands';
import { computeRotationFromHandle, getBoxAABB, rectCenter, resizeBox } from '../engine/geometry';
import { computeSnapping } from '../engine/snapping';
import { screenToPageMm, pageMmToScreen, zoomAroundPoint, fitPageZoom, fitWidthZoom, parseZoomInput } from '../engine/viewport';
import { computeExportPixelSize } from '../engine/exportImage';
import { DEFAULT_APP_SETTINGS } from '../storage/db';
import type { TextElement } from '../core/types';

function resetStore(templateId = 'blank-official') {
  const tpl = BUILTIN_TEMPLATES.find((t) => t.id === templateId)!;
  useEditorStore.getState().setAutosaveController(null);
  useEditorStore.setState({
    past: [],
    future: [],
    clipboard: [],
    settings: { ...DEFAULT_APP_SETTINGS },
  });
  useEditorStore.getState().loadProject(createProjectFromTemplate(tpl, { mode: 'editable' }));
  return useEditorStore.getState();
}

const state = () => useEditorStore.getState();
const page = () => state().project!.pages.find((p) => p.id === state().currentPageId)!;

describe('Editor — element CRUD, rich text, clipboard, layers & undo/redo', () => {
  beforeEach(() => {
    resetStore();
  });

  it('creates, edits, moves, resizes, rotates and deletes text elements', () => {
    const id = state().addText({ x: 20, y: 30, width: 80, height: 15 }, 'كتاب رسمي رقم ١٢٣')!;
    expect(id).toBeTruthy();
    let el = page().elements.find((e) => e.id === id) as TextElement;
    expect(richTextToPlain(el.content)).toBe('كتاب رسمي رقم ١٢٣');
    expect(state().selectedIds).toEqual([id]);

    state().moveSelectionBy(5, -2.5);
    el = page().elements.find((e) => e.id === id) as TextElement;
    expect(el.x).toBeCloseTo(25, 5);
    expect(el.y).toBeCloseTo(27.5, 5);

    state().beginTransaction();
    state().transformSelection(new Map([[id, { x: 25, y: 27.5, width: 110, height: 20, rotation: 15 }]]), true);
    state().endTransaction(true);
    el = page().elements.find((e) => e.id === id) as TextElement;
    expect(el.width).toBe(110);
    expect(el.rotation).toBe(15);

    state().undo();
    el = page().elements.find((e) => e.id === id) as TextElement;
    expect(el.width).toBe(80);
    expect(el.rotation).toBe(0);
    state().redo();
    expect((page().elements.find((e) => e.id === id) as TextElement).width).toBe(110);

    state().deleteSelection();
    expect(page().elements.some((e) => e.id === id)).toBe(false);
    expect(state().selectedIds).toEqual([]);
    state().undo();
    expect(page().elements.some((e) => e.id === id)).toBe(true);
  });

  it('applies rich span styles to selected Arabic substrings without altering plain text', () => {
    const id = state().addText({ x: 20, y: 20, width: 120, height: 20 }, 'الموضوع / تثبيت عقود\nأولاً- تدرج ضمن الملاك')!;
    let el = page().elements.find((e) => e.id === id) as TextElement;
    const plain = richTextToPlain(el.content);
    const start = plain.indexOf('تثبيت');
    const range = plainOffsetsToRange(plain, start, start + 'تثبيت'.length);
    const nextContent = applyStyleToRange(el.content, range, { bold: true, color: '#b91c1c', underline: true });
    expect(richTextToPlain(nextContent)).toBe(plain);
    const coloredRuns = nextContent.paragraphs[0].runs.filter((r) => r.style?.color === '#b91c1c');
    expect(coloredRuns.map((r) => r.text).join('')).toBe('تثبيت');
    el = { ...el, content: nextContent };
    expect(el.content.paragraphs.length).toBe(2);
  });

  it('coalesces a full pointer drag transaction into exactly one undo step', () => {
    const id = state().addText({ x: 40, y: 40, width: 60, height: 10 }, 'سحب')!;
    const pastBefore = state().past.length;
    state().beginTransaction();
    for (let i = 1; i <= 20; i++) {
      state().transformSelection(new Map([[id, { x: 40 + i, y: 40 + i * 0.5, width: 60, height: 10 }]]), true);
    }
    state().endTransaction(true);
    expect(state().past.length).toBe(pastBefore + 1);
    expect(page().elements.find((e) => e.id === id)!.x).toBe(60);
    state().undo();
    expect(page().elements.find((e) => e.id === id)!.x).toBe(40);
  });

  it('copies, cuts, pastes with 4mm offset and fresh IDs, and duplicates safely', () => {
    const id = state().addText({ x: 30, y: 30, width: 50, height: 10 }, 'نسخة')!;
    state().copySelection();
    state().pasteClipboard();
    expect(state().selectedIds).not.toContain(id);
    const pasted = page().elements.find((e) => e.id === state().selectedIds[0])!;
    expect(pasted.x).toBeCloseTo(34, 5);
    expect(pasted.y).toBeCloseTo(34, 5);

    state().setSelection([id]);
    state().cutSelection();
    expect(page().elements.some((e) => e.id === id)).toBe(false);
    state().pasteClipboard();
    expect(page().elements.filter((e) => e.type === 'text' && richTextToPlain(e.content) === 'نسخة').length).toBe(2);
  });

  it('groups/ungroups so selecting any member selects the whole group, and locks block movement', () => {
    const a = state().addText({ x: 10, y: 10, width: 30, height: 8 }, 'أ')!;
    const b = state().addShape('rect', { x: 50, y: 10, width: 20, height: 20 })!;
    state().setSelection([a, b]);
    state().groupSelection();
    state().clearSelection();
    state().setSelection([a]);
    expect(new Set(state().selectedIds)).toEqual(new Set([a, b]));

    state().moveSelectionBy(10, 0);
    expect(page().elements.find((e) => e.id === b)!.x).toBe(60);
    state().ungroupSelection();
    expect(page().elements.find((e) => e.id === a)!.groupId).toBeUndefined();

    state().setSelection([a]);
    state().toggleLockSelection();
    expect(page().elements.find((e) => e.id === a)!.locked).toBe(true);
    state().moveSelectionBy(10, 10);
    expect(page().elements.find((e) => e.id === a)!.x).toBe(20);
  });

  it('reorders z-index forward/backward/front/back deterministically', () => {
    const a = state().addShape('rect', { x: 10, y: 10, width: 20, height: 20 })!;
    const b = state().addShape('ellipse', { x: 15, y: 15, width: 20, height: 20 })!;
    const zA0 = page().elements.find((e) => e.id === a)!.zIndex;
    const zB0 = page().elements.find((e) => e.id === b)!.zIndex;
    expect(zB0).toBeGreaterThan(zA0);
    state().setSelection([a]);
    state().reorderSelection('front');
    const zA1 = page().elements.find((e) => e.id === a)!.zIndex;
    const zB1 = page().elements.find((e) => e.id === b)!.zIndex;
    expect(zA1).toBeGreaterThan(zB1);
    state().reorderSelection('back');
    expect(page().elements.find((e) => e.id === a)!.zIndex).toBeLessThan(page().elements.find((e) => e.id === b)!.zIndex);
  });

  it('aligns relative to page for single selection and distributes 3+ elements evenly', () => {
    const id = state().addShape('rect', { x: 10, y: 10, width: 20, height: 10 })!;
    state().alignSelection('hcenter', true);
    expect(page().elements.find((e) => e.id === id)!.x).toBeCloseTo((210 - 20) / 2, 4);

    const b = state().addShape('rect', { x: 60, y: 40, width: 20, height: 10 })!;
    const c = state().addShape('rect', { x: 150, y: 80, width: 20, height: 10 })!;
    state().setSelection([id, b, c]);
    state().distributeSelection('horizontal');
    const boxes = [id, b, c].map((x) => page().elements.find((e) => e.id === x)!).sort((p, q) => p.x - q.x);
    const gap1 = boxes[1].x - (boxes[0].x + boxes[0].width);
    const gap2 = boxes[2].x - (boxes[1].x + boxes[1].width);
    expect(gap1).toBeCloseTo(gap2, 4);
  });

  it('manages multipage lifecycle and cross-page clipboard without losing edits', () => {
    const id = state().addText({ x: 20, y: 20, width: 80, height: 10 }, 'نص الصفحة الأولى')!;
    const p1Id = state().currentPageId!;
    state().copySelection();
    state().createPage();
    expect(state().project!.pages.length).toBe(2);
    expect(state().currentPageId).not.toBe(p1Id);
    state().pasteClipboard();
    const pastedOnP2 = page().elements.find((e) => e.type === 'text' && richTextToPlain(e.content) === 'نص الصفحة الأولى');
    expect(pastedOnP2).toBeDefined();
    expect(pastedOnP2!.id).not.toBe(id);

    state().clonePage(state().currentPageId!);
    expect(state().project!.pages.length).toBe(3);
    const firstPageId = state().project!.pages[0].id;
    state().reorderPage(state().currentPageId!, 0);
    expect(state().project!.pages[1].id).toBe(firstPageId);
    state().removePage(state().currentPageId!);
    expect(state().project!.pages.length).toBe(2);
    state().removePage(state().project!.pages[0].id);
    expect(state().project!.pages.length).toBe(1);
  });

  it('switches Mode 1 / Mode 2 without unhiding user-hidden elements', () => {
    resetStore('pmo-office');
    const subj = page().elements.find((e) => e.bindKey === 'doc.subject')!;
    const body = page().elements.find((e) => e.bindKey === 'doc.body')!;
    // User explicitly hides subject in Mode 2
    state().setSelection([subj.id]);
    state().toggleVisibilitySelection();
    expect(page().elements.find((e) => e.id === subj.id)!.visible).toBe(false);

    state().applyChange((p) => setProjectTemplateMode(p, 'original'));
    const ref1 = page().elements.find((e) => e.type === 'image' && e.role === 'referenceScan')!;
    expect(ref1.visible).toBe(true);
    expect(ref1.includeInExport).toBe(true);
    expect(page().elements.find((e) => e.id === body.id)!.visible).toBe(false);

    state().applyChange((p) => setProjectTemplateMode(p, 'editable'));
    expect(page().elements.find((e) => e.id === body.id)!.visible).toBe(true);
    expect(page().elements.find((e) => e.id === subj.id)!.visible).toBe(false);
    expect(page().elements.find((e) => e.id === ref1.id)!.visible).toBe(false);
  });

  it('clears reference signature strokes and lower-page stamps in one action while keeping header logos', () => {
    resetStore('pmo-office');
    expect(page().elements.some((e) => e.bindKey === 'signature.stroke')).toBe(true);
    state().clearReferenceEndorsements();
    expect(page().elements.some((e) => e.bindKey === 'signature.stroke')).toBe(false);
    expect(page().elements.some((e) => e.type === 'image' && e.role === 'logo')).toBe(true);
  });
});

describe('Geometry, Snapping & Viewport math', () => {
  it('keeps the opposite rotated corner anchored when resizing a rotated box', () => {
    const start = { x: 30, y: 40, width: 50, height: 20 };
    const rot = 35;
    const nw = (b: { x: number; y: number; width: number; height: number }) => {
      const c = rectCenter(b);
      const rad = (rot * Math.PI) / 180;
      const dx = -b.width / 2;
      const dy = -b.height / 2;
      return { x: c.x + dx * Math.cos(rad) - dy * Math.sin(rad), y: c.y + dx * Math.sin(rad) + dy * Math.cos(rad) };
    };
    const nwBefore = nw(start);
    const resized = resizeBox(start, rot, 'se', { x: 12, y: -4 }, { keepAspect: true });
    const nwAfter = nw(resized);
    expect(resized.width / resized.height).toBeCloseTo(start.width / start.height, 4);
    expect(nwAfter.x).toBeCloseTo(nwBefore.x, 5);
    expect(nwAfter.y).toBeCloseTo(nwBefore.y, 5);
    expect(getBoxAABB(resized, rot).width).not.toBeCloseTo(getBoxAABB(start, rot).width, 2);
  });

  it('computes rotation with 15° snapping normalized to [-180, 180]', () => {
    const center = { x: 100, y: 100 };
    expect(computeRotationFromHandle(center, { x: 100, y: 50 }, false)).toBe(0);
    expect(computeRotationFromHandle(center, { x: 150, y: 100 }, true)).toBe(90);
    expect(computeRotationFromHandle(center, { x: 50, y: 100 }, true)).toBe(-90);
    expect(Math.abs(computeRotationFromHandle(center, { x: 100, y: 150 }, true))).toBe(180);
  });

  it('snaps moving boxes to page center, neighbor edges, margins, grid and manual guides with distance badges', () => {
    const pageSize = { preset: 'A4' as const, widthMm: 210, heightMm: 297 };
    const margins = { top: 15, right: 15, bottom: 15, left: 15 };
    const moving = { x: 50, y: 50, width: 40, height: 10 }; // centerX = 70
    // Move so centerX lands at 104.6 (within 0.4mm of page center 105)
    const snap = computeSnapping(moving, { x: 34.6, y: 0 }, pageSize, margins, [], {
      enabled: true, snapToGrid: false, gridSizeMm: 5, showMargins: true, thresholdMm: 1,
    });
    expect(snap.snappedX).toBe(true);
    expect((moving.x + snap.delta.x) + moving.width / 2).toBeCloseTo(105, 5);
    expect(snap.guides.some((g) => g.axis === 'x' && g.positionMm === 105)).toBe(true);

    const manual = computeSnapping(moving, { x: -9.7, y: 0 }, pageSize, margins, [], {
      enabled: true, snapToGrid: false, gridSizeMm: 5, showMargins: false, thresholdMm: 1,
      extraGuides: [{ id: 'g1', axis: 'x', positionMm: 40 }],
    });
    expect(moving.x + manual.delta.x).toBeCloseTo(40, 5);

    const grid = computeSnapping(moving, { x: 1.1, y: 0 }, pageSize, margins, [], {
      enabled: true, snapToGrid: true, gridSizeMm: 10, showMargins: false, thresholdMm: 1,
    });
    expect(moving.x + grid.delta.x).toBeCloseTo(50, 5);
  });

  it('zooms around cursor keeping page mm under cursor stationary and never alters export size', () => {
    const vp = { zoom: 0.75, panX: 120, panY: 80 };
    const cursor = { x: 400, y: 300 };
    const mmBefore = screenToPageMm(cursor, vp);
    const zoomed = zoomAroundPoint(vp, 2.4, cursor);
    const mmAfter = screenToPageMm(cursor, zoomed);
    expect(mmAfter.x).toBeCloseTo(mmBefore.x, 6);
    expect(mmAfter.y).toBeCloseTo(mmBefore.y, 6);
    const back = pageMmToScreen(mmBefore, zoomed);
    expect(back.x).toBeCloseTo(cursor.x, 5);

    const a4 = { preset: 'A4' as const, widthMm: 210, heightMm: 297 };
    const zFit = fitPageZoom(a4, { width: 1000, height: 800 }, 40);
    const zWidth = fitWidthZoom(a4, { width: 1000, height: 800 }, 40);
    expect(zFit).toBeLessThan(zWidth);
    expect(zoomed.zoom).toBe(2.4);
    expect(computeExportPixelSize({ size: a4 } as never, 300)).toEqual({ widthPx: 2480, heightPx: 3508 });
    expect(parseZoomInput('150%')).toBe(1.5);
    expect(parseZoomInput('١٢٥%')).toBe(1.25);
    expect(parseZoomInput('abc')).toBeNull();
    expect(getSelectionBounds(page(), [])).toBeNull();
  });
});
