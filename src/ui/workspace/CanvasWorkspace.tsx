import { useCallback, useEffect, useMemo, useRef, useState, type PointerEvent as ReactPointerEvent } from 'react';
import type { DocElement, ManualGuide, Page, ShapeKind } from '../../core/types';
import { createId } from '../../core/id';
import { updatePageProps } from '../../core/commands';
import { getSelectionBounds } from '../../core/commands';
import { clamp, pxPerMmAtZoom } from '../../core/units';
import { browserImageCache } from '../../engine/imageCache';
import { renderPage } from '../../engine/renderer';
import {
  computeRotationFromHandle,
  getBoxAABB,
  getElementAABB,
  getUnionAABB,
  hitTestBox,
  rectsIntersect,
  resizeBox,
  type Point,
  type Rect,
  type ResizeHandle,
} from '../../engine/geometry';
import { computeSnapping } from '../../engine/snapping';
import { zoomAroundPoint } from '../../engine/viewport';
import { useEditorStore, type EditorTool } from '../../state/editorStore';
import { parseProjectFile } from '../../storage/projectFile';
import { getStorage } from '../../storage/db';
import { BUILTIN_ASSETS } from '../../assets/builtinAssets';
import { importImageFile } from '../../storage/imageImport';
import { SelectionOverlay, type HandleTarget } from './SelectionOverlay';
import { InlineTextEditor } from './InlineTextEditor';
import { Rulers } from './Rulers';
import { ZoomHud } from './ZoomHud';
import { IconWarning } from '../components/Icons';

interface BoxSnapshot {
  rect: Rect;
  rotation: number;
}

type Interaction =
  | { kind: 'none' }
  | { kind: 'pan'; startClient: Point; startPan: Point; moved: boolean }
  | {
      kind: 'move';
      startMm: Point;
      startBoxes: Map<string, BoxSnapshot>;
      unionStart: Rect;
      moved: boolean;
      altDuplicated: boolean;
    }
  | {
      kind: 'resize';
      handle: ResizeHandle;
      startMm: Point;
      single: { id: string; rect: Rect; rotation: number } | null;
      startBoxes: Map<string, BoxSnapshot>;
      unionStart: Rect;
    }
  | { kind: 'rotate'; centerMm: Point; startBoxes: Map<string, BoxSnapshot> }
  | { kind: 'marquee'; startMm: Point; baseSelection: string[] }
  | { kind: 'draw'; startMm: Point; tool: EditorTool }
  | { kind: 'guide'; guideId: string; axis: 'x' | 'y'; isNew: boolean };

interface PinchState {
  startDist: number;
  startCenterClient: Point;
  startZoom: number;
  startPan: Point;
}

export function CanvasWorkspace() {
  const project = useEditorStore((s) => s.project);
  const currentPageId = useEditorStore((s) => s.currentPageId);
  const selectedIds = useEditorStore((s) => s.selectedIds);
  const editingTextId = useEditorStore((s) => s.editingTextId);
  const activeTool = useEditorStore((s) => s.activeTool);
  const viewport = useEditorStore((s) => s.viewport);
  const viewportSize = useEditorStore((s) => s.viewportSize);
  const settings = useEditorStore((s) => s.settings);
  const guides = useEditorStore((s) => s.guides);
  const distances = useEditorStore((s) => s.distances);
  const textLayouts = useEditorStore((s) => s.textLayouts);

  const viewportRef = useRef<HTMLDivElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const interactionRef = useRef<Interaction>({ kind: 'none' });
  const pointersRef = useRef(new Map<number, Point>());
  const pinchRef = useRef<PinchState | null>(null);
  const spaceDownRef = useRef(false);
  const panningRef = useRef(false);
  const lastTapRef = useRef<{ time: number; x: number; y: number; id: string | null }>({ time: 0, x: 0, y: 0, id: null });

  const [renderTick, setRenderTick] = useState(0);
  const [marquee, setMarquee] = useState<Rect | null>(null);
  const [drawRect, setDrawRect] = useState<Rect | null>(null);
  const [cursorMm, setCursorMm] = useState<Point | null>(null);
  const [outOfBounds, setOutOfBounds] = useState(false);
  const [dragOver, setDragOver] = useState(false);

  const page: Page | undefined = useMemo(
    () => project?.pages.find((p) => p.id === currentPageId) ?? project?.pages[0],
    [project, currentPageId],
  );
  const ppm = pxPerMmAtZoom(viewport.zoom);
  const dpr = typeof window !== 'undefined' ? Math.min(2.5, window.devicePixelRatio || 1) : 1;

  // Redraw when lazy images finish loading
  useEffect(() => browserImageCache.onInvalidate(() => setRenderTick((t) => t + 1)), []);

  // Measure viewport and auto-fit page on open / resize when still at initial state
  useEffect(() => {
    const el = viewportRef.current;
    if (!el) return;
    const store = useEditorStore.getState();
    const ro = new ResizeObserver(() => {
      const r = el.getBoundingClientRect();
      store.setViewportSize({ width: r.width, height: r.height });
    });
    const r = el.getBoundingClientRect();
    store.setViewportSize({ width: r.width, height: r.height });
    requestAnimationFrame(() => store.fitViewport('page'));
    ro.observe(el);
    return () => ro.disconnect();
  }, [project?.id]);

  // Shared canvas rendering — identical renderer used by export/print
  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas || !page || !project) return;
    const W = page.size.widthMm * ppm;
    const H = page.size.heightMm * ppm;
    canvas.width = Math.max(1, Math.round(W * dpr));
    canvas.height = Math.max(1, Math.round(H * dpr));
    canvas.style.width = `${W}px`;
    canvas.style.height = `${H}px`;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, W, H);
    // Keep painting ALL visible layers (including the text currently being edited) so the
    // transparent-caret InlineTextEditor sits over live, pixel-exact shared-renderer glyphs.
    const { textLayouts } = renderPage(ctx, page, { pxPerMm: ppm, images: browserImageCache }, project.assets);
    useEditorStore.getState().setTextLayouts(textLayouts);
  }, [page, project, ppm, dpr, renderTick, editingTextId]);

  const toPageMm = useCallback(
    (clientX: number, clientY: number): Point => {
      const rect = viewportRef.current?.getBoundingClientRect();
      if (!rect) return { x: 0, y: 0 };
      return {
        x: (clientX - rect.left - viewport.panX) / ppm,
        y: (clientY - rect.top - viewport.panY) / ppm,
      };
    },
    [viewport.panX, viewport.panY, ppm],
  );

  // Wheel zoom around cursor / two-finger trackpad pinch (ctrl+wheel) / scroll pan
  useEffect(() => {
    const el = viewportRef.current;
    if (!el) return;
    const onWheel = (e: WheelEvent) => {
      e.preventDefault();
      const store = useEditorStore.getState();
      if (store.editingTextId && !e.ctrlKey && !e.metaKey && store.wheelMode === 'scroll') {
        store.setEditingText(null);
      }
      const vp = store.viewport;
      const rect = el.getBoundingClientRect();
      if (e.ctrlKey || e.metaKey || store.wheelMode === 'zoom') {
        const factor = Math.exp(-e.deltaY * (e.ctrlKey ? 0.012 : 0.0022));
        const local = { x: e.clientX - rect.left, y: e.clientY - rect.top };
        store.setViewport(zoomAroundPoint(vp, vp.zoom * factor, local));
      } else if (e.shiftKey && Math.abs(e.deltaX) < 1) {
        store.setViewport({ panX: vp.panX - e.deltaY });
      } else {
        store.setViewport({ panX: vp.panX - e.deltaX, panY: vp.panY - e.deltaY });
      }
    };
    el.addEventListener('wheel', onWheel, { passive: false });
    return () => el.removeEventListener('wheel', onWheel);
  }, []);

  // Spacebar temporary pan
  useEffect(() => {
    const down = (e: KeyboardEvent) => {
      if (e.code !== 'Space') return;
      const t = e.target as HTMLElement | null;
      if (t && (t.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName))) return;
      e.preventDefault();
      spaceDownRef.current = true;
      viewportRef.current?.classList.add('cursor-pan');
    };
    const up = (e: KeyboardEvent) => {
      if (e.code !== 'Space') return;
      spaceDownRef.current = false;
      if (!panningRef.current) viewportRef.current?.classList.remove('cursor-pan');
    };
    window.addEventListener('keydown', down);
    window.addEventListener('keyup', up);
    return () => {
      window.removeEventListener('keydown', down);
      window.removeEventListener('keyup', up);
    };
  }, []);

  const hitTest = useCallback(
    (pt: Point): DocElement | null => {
      if (!page) return null;
      const tolMm = 4 / ppm;
      const sorted = [...page.elements].sort((a, b) => b.zIndex - a.zIndex);
      for (const el of sorted) {
        if (!el.visible) continue;
        if (el.locked && el.type === 'image' && el.role === 'referenceScan') continue;
        if (hitTestBox(el, el.rotation, pt)) return el;
        // Generous pick band for thin lines/rules
        const aabb = getElementAABB(el);
        if (
          (el.width < tolMm * 2 || el.height < tolMm * 2) &&
          pt.x >= aabb.x - tolMm &&
          pt.x <= aabb.x + aabb.width + tolMm &&
          pt.y >= aabb.y - tolMm &&
          pt.y <= aabb.y + aabb.height + tolMm
        ) {
          return el;
        }
      }
      return null;
    },
    [page, ppm],
  );

  const snapshotBoxes = (ids: string[]): Map<string, BoxSnapshot> => {
    const map = new Map<string, BoxSnapshot>();
    if (!page) return map;
    const setIds = new Set(ids);
    for (const el of page.elements) {
      if (setIds.has(el.id) && !el.locked) {
        map.set(el.id, { rect: { x: el.x, y: el.y, width: el.width, height: el.height }, rotation: el.rotation });
      }
    }
    return map;
  };

  const clampDeltaToPage = (delta: Point, union: Rect): Point => {
    if (settings.allowOutOfPage || !page) return delta;
    const minX = union.x + delta.x;
    const minY = union.y + delta.y;
    let dx = delta.x;
    let dy = delta.y;
    if (union.width <= page.size.widthMm) {
      if (minX < 0) dx = -union.x;
      if (union.x + dx + union.width > page.size.widthMm) dx = page.size.widthMm - union.x - union.width;
    }
    if (union.height <= page.size.heightMm) {
      if (minY < 0) dy = -union.y;
      if (union.y + dy + union.height > page.size.heightMm) dy = page.size.heightMm - union.y - union.height;
    }
    return { x: dx, y: dy };
  };

  const startPinch = () => {
    const pts = [...pointersRef.current.values()];
    if (pts.length < 2) return;
    const store = useEditorStore.getState();
    if (interactionRef.current.kind !== 'none' && interactionRef.current.kind !== 'pan') {
      store.endTransaction(false);
      store.setGuides([]);
      setMarquee(null);
      setDrawRect(null);
    }
    interactionRef.current = { kind: 'none' };
    const dx = pts[0].x - pts[1].x;
    const dy = pts[0].y - pts[1].y;
    const vp = store.viewport;
    pinchRef.current = {
      startDist: Math.max(10, Math.hypot(dx, dy)),
      startCenterClient: { x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2 },
      startZoom: vp.zoom,
      startPan: { x: vp.panX, y: vp.panY },
    };
  };

  const onPointerDown = (e: ReactPointerEvent<HTMLDivElement>) => {
    if (!page || !project) return;
    const target = e.target as HTMLElement;
    if (target.closest('.zoom-hud')) return;
    const store = useEditorStore.getState();
    viewportRef.current?.focus({ preventScroll: true });
    pointersRef.current.set(e.pointerId, { x: e.clientX, y: e.clientY });

    if (pointersRef.current.size >= 2) {
      startPinch();
      return;
    }

    if (store.editingTextId) {
      store.setEditingText(null);
    }

    const isMiddle = e.button === 1;
    const wantPan = isMiddle || spaceDownRef.current || (activeTool === 'pan' && e.button === 0);
    if (wantPan) {
      e.preventDefault();
      panningRef.current = true;
      viewportRef.current?.classList.add('cursor-panning');
      interactionRef.current = {
        kind: 'pan',
        startClient: { x: e.clientX, y: e.clientY },
        startPan: { x: viewport.panX, y: viewport.panY },
        moved: false,
      };
      viewportRef.current?.setPointerCapture(e.pointerId);
      return;
    }
    if (e.button !== 0) return;

    const pt = toPageMm(e.clientX, e.clientY);
    const additive = e.shiftKey || e.ctrlKey || e.metaKey;

    if (activeTool !== 'select' && activeTool !== 'pan') {
      interactionRef.current = { kind: 'draw', startMm: pt, tool: activeTool };
      setDrawRect({ x: pt.x, y: pt.y, width: 0, height: 0 });
      viewportRef.current?.setPointerCapture(e.pointerId);
      return;
    }

    const hit = hitTest(pt);
    if (hit) {
      // Explicit double-click / double-tap detection: pointer capture resets native dblclick in Chromium,
      // and touchscreens do not emit dblclick reliably.
      const now = performance.now();
      const last = lastTapRef.current;
      const isDoubleTap =
        last.id === hit.id && now - last.time < 380 && Math.hypot(e.clientX - last.x, e.clientY - last.y) < 8;
      lastTapRef.current = { time: isDoubleTap ? 0 : now, x: e.clientX, y: e.clientY, id: hit.id };
      if (isDoubleTap && hit.type === 'text' && !hit.locked && !additive) {
        store.endTransaction(false);
        interactionRef.current = { kind: 'none' };
        store.setSelection([hit.id]);
        store.setEditingText(hit.id);
        return;
      }

      let ids = store.selectedIds;
      if (additive) {
        if (ids.includes(hit.id)) {
          store.setSelection([hit.id], true);
          return;
        }
        ids = [...ids, hit.id];
        store.setSelection(ids);
      } else if (!ids.includes(hit.id)) {
        store.setSelection([hit.id]);
        ids = [hit.id];
      }
      const boxes = snapshotBoxes(ids);
      const union = getSelectionBounds(page, boxes.size ? [...boxes.keys()] : ids);
      if (boxes.size && union) {
        store.beginTransaction();
        interactionRef.current = { kind: 'move', startMm: pt, startBoxes: boxes, unionStart: union, moved: false, altDuplicated: false };
      } else {
        interactionRef.current = { kind: 'none' };
      }
      viewportRef.current?.setPointerCapture(e.pointerId);
      return;
    }

    if (additive) {
      interactionRef.current = { kind: 'marquee', startMm: pt, baseSelection: store.selectedIds };
    } else {
      store.clearSelection();
      interactionRef.current = { kind: 'marquee', startMm: pt, baseSelection: [] };
    }
    setMarquee({ x: pt.x, y: pt.y, width: 0, height: 0 });
    viewportRef.current?.setPointerCapture(e.pointerId);
  };

  const onHandleDown = (target: HandleTarget, e: ReactPointerEvent) => {
    if (!page) return;
    const store = useEditorStore.getState();
    const ids = store.selectedIds.filter((id) => page.elements.some((el) => el.id === id && !el.locked));
    if (!ids.length) return;
    const boxes = snapshotBoxes(ids);
    const union = getSelectionBounds(page, ids);
    if (!union) return;
    store.beginTransaction();
    const pt = toPageMm(e.clientX, e.clientY);
    if (target.kind === 'resize') {
      const singleEl = ids.length === 1 ? page.elements.find((el) => el.id === ids[0]) : null;
      interactionRef.current = {
        kind: 'resize',
        handle: target.handle,
        startMm: pt,
        single: singleEl ? { id: singleEl.id, rect: { x: singleEl.x, y: singleEl.y, width: singleEl.width, height: singleEl.height }, rotation: singleEl.rotation } : null,
        startBoxes: boxes,
        unionStart: union,
      };
    } else {
      interactionRef.current = {
        kind: 'rotate',
        centerMm: { x: union.x + union.width / 2, y: union.y + union.height / 2 },
        startBoxes: boxes,
      };
    }
    viewportRef.current?.setPointerCapture(e.pointerId);
  };

  const applyGuidePosition = (guideId: string, axis: 'x' | 'y', posMm: number) => {
    if (!page) return;
    const maxMm = axis === 'x' ? page.size.widthMm : page.size.heightMm;
    const clamped = Math.round(clamp(posMm, -20, maxMm + 20) * 10) / 10;
    const existing = page.guides ?? [];
    const nextGuides: ManualGuide[] =
      clamped < 0 || clamped > maxMm
        ? existing.filter((g) => g.id !== guideId)
        : existing.some((g) => g.id === guideId)
          ? existing.map((g) => (g.id === guideId ? { ...g, positionMm: clamped } : g))
          : [...existing, { id: guideId, axis, positionMm: clamped }];
    useEditorStore.getState().updateTransient((p) => updatePageProps(p, page.id, { guides: nextGuides }));
  };

  const startNewGuide = (axis: 'x' | 'y', clientX: number, clientY: number) => {
    const store = useEditorStore.getState();
    store.beginTransaction();
    const id = createId('guide');
    interactionRef.current = { kind: 'guide', guideId: id, axis, isNew: true };
    applyGuidePosition(id, axis, toPageMm(clientX, clientY)[axis]);
    const onWinMove = (ev: PointerEvent) => {
      const p = toPageMm(ev.clientX, ev.clientY);
      applyGuidePosition(id, axis, p[axis]);
    };
    const onWinUp = () => {
      window.removeEventListener('pointermove', onWinMove);
      window.removeEventListener('pointerup', onWinUp);
      interactionRef.current = { kind: 'none' };
      store.endTransaction(true);
      const fresh = useEditorStore.getState().project?.pages.find((pg) => pg.id === page?.id);
      const g = fresh?.guides?.find((gd) => gd.id === id);
      if (g) store.showToast(`تم تثبيت خط إرشاد عند ${g.positionMm.toFixed(1)} مم (نقرة مزدوجة عليه للحذف)`, 'info');
    };
    window.addEventListener('pointermove', onWinMove);
    window.addEventListener('pointerup', onWinUp, { once: true });
  };

  const onGuideDown = (guide: ManualGuide, e: ReactPointerEvent) => {
    const store = useEditorStore.getState();
    store.beginTransaction();
    interactionRef.current = { kind: 'guide', guideId: guide.id, axis: guide.axis, isNew: false };
    pointersRef.current.set(e.pointerId, { x: e.clientX, y: e.clientY });
    viewportRef.current?.setPointerCapture(e.pointerId);
  };

  const onPointerMove = (e: ReactPointerEvent<HTMLDivElement>) => {
    if (!page || !project) return;
    const store = useEditorStore.getState();
    if (pointersRef.current.has(e.pointerId)) {
      pointersRef.current.set(e.pointerId, { x: e.clientX, y: e.clientY });
    }

    if (pinchRef.current && pointersRef.current.size >= 2) {
      const pts = [...pointersRef.current.values()];
      const rect = viewportRef.current!.getBoundingClientRect();
      const dist = Math.max(10, Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y));
      const centerClient = { x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2 };
      const pinch = pinchRef.current;
      const startLocal = {
        x: pinch.startCenterClient.x - rect.left,
        y: pinch.startCenterClient.y - rect.top,
      };
      const zoomed = zoomAroundPoint(
        { zoom: pinch.startZoom, panX: pinch.startPan.x, panY: pinch.startPan.y },
        pinch.startZoom * (dist / pinch.startDist),
        startLocal,
      );
      store.setViewport({
        zoom: zoomed.zoom,
        panX: zoomed.panX + (centerClient.x - pinch.startCenterClient.x),
        panY: zoomed.panY + (centerClient.y - pinch.startCenterClient.y),
      });
      return;
    }

    const pt = toPageMm(e.clientX, e.clientY);
    setCursorMm({ x: Math.round(pt.x * 10) / 10, y: Math.round(pt.y * 10) / 10 });
    const it = interactionRef.current;
    if (it.kind === 'none') return;

    if (it.kind === 'pan') {
      const dx = e.clientX - it.startClient.x;
      const dy = e.clientY - it.startClient.y;
      if (Math.abs(dx) + Math.abs(dy) > 2) it.moved = true;
      store.setViewport({ panX: it.startPan.x + dx, panY: it.startPan.y + dy });
      return;
    }

    if (it.kind === 'guide') {
      applyGuidePosition(it.guideId, it.axis, pt[it.axis]);
      return;
    }

    if (it.kind === 'marquee' || it.kind === 'draw') {
      const x = Math.min(it.startMm.x, pt.x);
      const y = Math.min(it.startMm.y, pt.y);
      const width = Math.abs(pt.x - it.startMm.x);
      const height = Math.abs(pt.y - it.startMm.y);
      const rect = e.shiftKey && it.kind === 'draw' && it.tool !== 'line' && it.tool !== 'text'
        ? { x, y, width: Math.max(width, height), height: Math.max(width, height) }
        : { x, y, width, height };
      if (it.kind === 'marquee') {
        setMarquee(rect);
        const hits = page.elements
          .filter((el) => el.visible && !el.locked && !(el.type === 'image' && el.role === 'referenceScan') && rectsIntersect(rect, getElementAABB(el)))
          .map((el) => el.id);
        store.setSelection([...new Set([...it.baseSelection, ...hits])]);
      } else {
        setDrawRect(rect);
      }
      return;
    }

    if (it.kind === 'move') {
      const rawDelta = { x: pt.x - it.startMm.x, y: pt.y - it.startMm.y };
      if (!it.moved && Math.hypot(rawDelta.x * ppm, rawDelta.y * ppm) < 2) return;
      if (!it.moved && e.altKey && !it.altDuplicated) {
        // Alt-drag duplicates selection then moves the copy
        store.endTransaction(true);
        store.duplicateSelection();
        store.beginTransaction();
        const freshPage = store.project!.pages.find((p) => p.id === page.id)!;
        const freshIds = store.selectedIds;
        const freshBoxes = new Map<string, BoxSnapshot>();
        let freshUnion: Rect | null = null;
        for (const el of freshPage.elements) {
          if (freshIds.includes(el.id)) {
            freshBoxes.set(el.id, { rect: { x: el.x, y: el.y, width: el.width, height: el.height }, rotation: el.rotation });
            freshUnion = getUnionAABB([...(freshUnion ? [freshUnion] : []), getElementAABB(el)]);
          }
        }
        if (!freshUnion) return;
        it.startBoxes = freshBoxes;
        it.unionStart = freshUnion;
        it.altDuplicated = true;
      }
      it.moved = true;
      let delta = e.shiftKey
        ? Math.abs(rawDelta.x) >= Math.abs(rawDelta.y) ? { x: rawDelta.x, y: 0 } : { x: 0, y: rawDelta.y }
        : rawDelta;
      if (!e.ctrlKey && !e.metaKey) {
        const others = page.elements.filter(
          (el) => el.visible && !it.startBoxes.has(el.id) && !(el.type === 'image' && el.role === 'referenceScan'),
        );
        const snap = computeSnapping(it.unionStart, delta, page.size, page.margins, others, {
          enabled: store.settings.snapToGuides,
          snapToGrid: store.settings.snapToGrid,
          gridSizeMm: store.settings.gridSizeMm,
          showMargins: store.settings.showMargins,
          thresholdMm: 6 / ppm,
          extraGuides: page.guides,
        });
        delta = snap.delta;
        store.setGuides(snap.guides, snap.distances);
      } else {
        store.setGuides([]);
      }
      delta = clampDeltaToPage(delta, it.unionStart);
      const next = new Map<string, Rect & { rotation?: number }>();
      it.startBoxes.forEach((b, id) => {
        next.set(id, { x: b.rect.x + delta.x, y: b.rect.y + delta.y, width: b.rect.width, height: b.rect.height });
      });
      store.transformSelection(next, true);
      checkOutOfBounds(next);
      return;
    }

    if (it.kind === 'resize') {
      const delta = { x: pt.x - it.startMm.x, y: pt.y - it.startMm.y };
      const next = new Map<string, Rect & { rotation?: number }>();
      if (it.single) {
        const targetEl = page.elements.find((el) => el.id === it.single!.id);
        const isImage = targetEl?.type === 'image';
        const keepAspect = isImage ? !e.shiftKey : e.shiftKey;
        const minH = targetEl?.type === 'shape' ? 0.3 : 2;
        const resized = resizeBox(it.single.rect, it.single.rotation, it.handle, delta, {
          keepAspect,
          fromCenter: e.altKey,
          minWidth: 1.5,
          minHeight: minH,
        });
        if (!store.settings.allowOutOfPage) {
          resized.x = clamp(resized.x, -resized.width + 2, page.size.widthMm - 2);
          resized.y = clamp(resized.y, -resized.height + 2, page.size.heightMm - 2);
        }
        next.set(it.single.id, resized);
      } else {
        const resizedUnion = resizeBox(it.unionStart, 0, it.handle, delta, {
          keepAspect: e.shiftKey,
          fromCenter: e.altKey,
          minWidth: 3,
          minHeight: 3,
        });
        const sx = resizedUnion.width / it.unionStart.width;
        const sy = resizedUnion.height / it.unionStart.height;
        it.startBoxes.forEach((b, id) => {
          next.set(id, {
            x: resizedUnion.x + (b.rect.x - it.unionStart.x) * sx,
            y: resizedUnion.y + (b.rect.y - it.unionStart.y) * sy,
            width: Math.max(1, b.rect.width * sx),
            height: Math.max(0.4, b.rect.height * sy),
          });
        });
      }
      store.transformSelection(next, true);
      checkOutOfBounds(next);
      return;
    }

    if (it.kind === 'rotate') {
      const deg = computeRotationFromHandle(it.centerMm, pt, e.shiftKey);
      const next = new Map<string, Rect & { rotation?: number }>();
      if (it.startBoxes.size === 1) {
        it.startBoxes.forEach((b, id) => next.set(id, { ...b.rect, rotation: deg }));
      } else {
        // Rotate each element's center around the group center and add the group delta angle
        const rad = (deg * Math.PI) / 180;
        const cos = Math.cos(rad);
        const sin = Math.sin(rad);
        it.startBoxes.forEach((b, id) => {
          const cx = b.rect.x + b.rect.width / 2 - it.centerMm.x;
          const cy = b.rect.y + b.rect.height / 2 - it.centerMm.y;
          const nx = it.centerMm.x + cx * cos - cy * sin;
          const ny = it.centerMm.y + cx * sin + cy * cos;
          next.set(id, {
            x: nx - b.rect.width / 2,
            y: ny - b.rect.height / 2,
            width: b.rect.width,
            height: b.rect.height,
            rotation: Math.round((b.rotation + deg) * 10) / 10,
          });
        });
      }
      store.transformSelection(next, true);
      checkOutOfBounds(next);
    }
  };

  const checkOutOfBounds = (boxes: Map<string, Rect & { rotation?: number }>) => {
    if (!page) return;
    const aabbs = [...boxes.values()].map((b) => getBoxAABB(b, b.rotation ?? 0));
    const union = getUnionAABB(aabbs);
    if (!union) return;
    const out = union.x < -0.05 || union.y < -0.05 || union.x + union.width > page.size.widthMm + 0.05 || union.y + union.height > page.size.heightMm + 0.05;
    setOutOfBounds(out);
  };

  const finishInteraction = (e?: ReactPointerEvent<HTMLDivElement>) => {
    const store = useEditorStore.getState();
    if (e) pointersRef.current.delete(e.pointerId);
    if (pinchRef.current) {
      if (pointersRef.current.size < 2) pinchRef.current = null;
      return;
    }
    const it = interactionRef.current;
    interactionRef.current = { kind: 'none' };
    panningRef.current = false;
    viewportRef.current?.classList.remove('cursor-panning');
    if (!spaceDownRef.current) viewportRef.current?.classList.remove('cursor-pan');

    if (it.kind === 'move' || it.kind === 'resize' || it.kind === 'rotate' || it.kind === 'guide') {
      store.endTransaction(true);
      store.setGuides([]);
      if (it.kind === 'guide' && it.isNew) {
        const freshPage = store.project?.pages.find((p) => p.id === page?.id);
        const g = freshPage?.guides?.find((gd) => gd.id === it.guideId);
        if (!g) store.showToast('تم إلغاء خط الإرشاد (أفلته داخل الصفحة لتثبيته)', 'info');
      }
    } else if (it.kind === 'marquee') {
      setMarquee(null);
    } else if (it.kind === 'draw' && drawRect) {
      const rect = drawRect;
      setDrawRect(null);
      if (it.tool === 'text') {
        const box = rect.width < 8 || rect.height < 3
          ? { x: rect.x, y: rect.y, width: Math.min(100, Math.max(30, page!.size.widthMm - rect.x - 10)), height: 12 }
          : rect;
        const id = store.addText(box, '');
        if (id) store.setEditingText(id);
      } else if (it.tool === 'table') {
        store.addTable(3, 3);
      } else {
        const kindMap: Record<string, ShapeKind> = { rect: 'rect', ellipse: 'ellipse', line: 'line' };
        const kind = kindMap[it.tool];
        if (kind) {
          const box = rect.width < 2 && rect.height < 2 ? undefined : rect;
          store.addShape(kind, box);
        }
      }
    }
    setDrawRect(null);
    setOutOfBounds(false);
  };

  const onDoubleClick = (e: ReactPointerEvent<HTMLDivElement> | React.MouseEvent<HTMLDivElement>) => {
    if (!page) return;
    const pt = toPageMm(e.clientX, e.clientY);
    const hit = hitTest(pt);
    if (hit && hit.type === 'text' && !hit.locked) {
      useEditorStore.getState().setEditingText(hit.id);
    }
  };

  const onDropFiles = async (e: React.DragEvent<HTMLDivElement>) => {
    e.preventDefault();
    setDragOver(false);
    if (!page) return;
    const store = useEditorStore.getState();
    const pt = toPageMm(e.clientX, e.clientY);
    const assetId = e.dataTransfer.getData('application/x-rasmi-asset');
    if (assetId) {
      const asset =
        store.project?.assets[assetId] ??
        store.userAssets.find((a) => a.id === assetId) ??
        BUILTIN_ASSETS[assetId];
      if (asset) {
        const role = e.dataTransfer.getData('application/x-rasmi-role') as Parameters<typeof store.addImageAsset>[1];
        store.addImageAsset(asset, role || undefined, pt);
      }
      return;
    }
    const files = Array.from(e.dataTransfer.files);
    for (const file of files) {
      if (file.name.toLowerCase().endsWith('.iqdoc') || file.type === 'application/json') {
        const text = await file.text();
        const parsed = parseProjectFile(text);
        if (parsed.ok) {
          store.loadProject(parsed.project);
          store.showToast(`تم فتح المشروع «${parsed.project.name}»`, 'success');
        } else {
          store.showToast(`ملف مشروع غير صالح: ${parsed.errors[0]}`, 'error');
        }
        return;
      }
      try {
        const asset = await importImageFile(file, 'image');
        await getStorage().putAsset(asset).catch(() => undefined);
        store.setUserAssets([asset, ...store.userAssets.filter((a) => a.id !== asset.id)]);
        store.addImageAsset(asset, 'generic', pt);
        store.showToast(`تمت إضافة الصورة «${file.name}» إلى الصفحة`, 'success');
      } catch (err) {
        store.showToast(err instanceof Error ? err.message : 'تعذر استيراد الصورة', 'error');
      }
    }
  };

  if (!project || !page) return null;

  const selected = page.elements.filter((el) => selectedIds.includes(el.id));
  const selectionBounds = getSelectionBounds(page, selectedIds);
  const editingEl = editingTextId ? page.elements.find((el) => el.id === editingTextId && el.type === 'text') : undefined;
  const W = page.size.widthMm * ppm;
  const H = page.size.heightMm * ppm;

  const cursorClass =
    activeTool === 'pan' ? 'cursor-pan' : activeTool === 'text' ? 'cursor-text' : activeTool !== 'select' ? 'cursor-cross' : '';

  return (
    <div
      ref={viewportRef}
      className={`viewport ${cursorClass}`}
      tabIndex={0}
      onPointerDown={onPointerDown}
      onPointerMove={onPointerMove}
      onPointerUp={finishInteraction}
      onPointerCancel={finishInteraction}
      onPointerLeave={() => {
        if (interactionRef.current.kind === 'none') setCursorMm(null);
      }}
      onDoubleClick={onDoubleClick}
      onDragOver={(e) => {
        e.preventDefault();
        e.dataTransfer.dropEffect = 'copy';
        setDragOver(true);
      }}
      onDragLeave={() => setDragOver(false)}
      onDrop={onDropFiles}
    >
      {settings.showRulers && (
        <Rulers
          page={page}
          viewport={viewport}
          width={viewportSize.width}
          height={viewportSize.height}
          cursorMm={cursorMm}
          onStartGuide={startNewGuide}
        />
      )}

      <div
        className="page-stage"
        style={{ transform: `translate(${viewport.panX}px, ${viewport.panY}px)`, width: W, height: H }}
      >
        <div className="page-canvas-wrap" style={{ width: W, height: H }}>
          <canvas ref={canvasRef} className="page-canvas" />
          {editingEl?.type === 'text' && (
            <InlineTextEditor
              element={editingEl}
              pageId={page.id}
              pxPerMm={ppm}
              layout={textLayouts.get(editingEl.id)}
            />
          )}
          <SelectionOverlay
            page={page}
            pxPerMm={ppm}
            zoom={viewport.zoom}
            selected={selected}
            selectionBounds={selectionBounds}
            showGrid={settings.showGrid}
            gridSizeMm={settings.gridSizeMm}
            showMargins={settings.showMargins}
            guides={guides}
            distances={distances}
            marquee={marquee ?? drawRect}
            editingTextId={editingTextId}
            onHandleDown={onHandleDown}
            onGuideDown={onGuideDown}
            onGuideRemove={(id) => {
              useEditorStore.getState().applyChange((p) =>
                updatePageProps(p, page.id, { guides: (page.guides ?? []).filter((g) => g.id !== id) }),
              );
            }}
          />
        </div>
      </div>

      {outOfBounds && (
        <div className="out-of-page-alert">
          <IconWarning size={16} />
          {settings.allowOutOfPage
            ? 'تنبيه: جزء من التحديد خارج حدود الصفحة ولن يظهر عند التصدير أو الطباعة'
            : 'تم تقييد الحركة داخل حدود الصفحة (يمكن السماح بالخروج من إعدادات العرض)'}
        </div>
      )}

      {dragOver && (
        <div style={{ position: 'absolute', inset: 10, border: '2px dashed var(--accent)', borderRadius: 12, background: 'rgba(14,165,233,0.10)', display: 'grid', placeItems: 'center', pointerEvents: 'none', zIndex: 9, fontWeight: 700, fontSize: 16 }}>
          أفلت الصورة أو ملف المشروع (.iqdoc) هنا لإضافته إلى الصفحة
        </div>
      )}

      <ZoomHud />
    </div>
  );
}
