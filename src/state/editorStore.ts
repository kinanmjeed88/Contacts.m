import { create } from 'zustand';
import {
  addElements,
  addPage,
  alignElements,
  deleteElements,
  deletePage,
  distributeElements,
  duplicateElements,
  duplicatePage,
  groupElements,
  movePage,
  patchElements,
  reorderZ,
  setElementsFlag,
  transformElements,
  ungroupElements,
  updateElement,
  updatePageProps,
  type ZOrderAction,
} from '../core/commands';
import { createImageElement, createShapeElement, createTableElement, createTextElement } from '../core/factory';
import { createId } from '../core/id';
import type { TextSelectionRange } from '../core/richTextOps';
import { applyTextToBoundElements } from '../core/fields';
import type { AlignmentMode, DistributionMode, Rect } from '../engine/geometry';
import type { DistanceBadge, SnapGuide } from '../engine/snapping';
import type { TextLayoutResult } from '../engine/textLayout';
import { centerPagePan, fitPageZoom, fitWidthZoom, type ViewportSize, type ViewportState } from '../engine/viewport';
import { AutosaveController, type SaveState } from '../storage/persistence';
import { DEFAULT_APP_SETTINGS, saveSettings } from '../storage/db';
import type {
  AppSettings,
  AssetRecord,
  DocElement,
  DocumentProject,
  ImageRole,
  Margins,
  Page,
  PageSize,
  ShapeKind,
  TextElement,
} from '../core/types';

const MAX_HISTORY = 80;

export type EditorTool = 'select' | 'pan' | 'text' | 'rect' | 'ellipse' | 'line' | 'table';
export type LeftPanelTab = 'fields' | 'layers' | 'pages' | 'assets';

interface PanelsState {
  leftOpen: boolean;
  rightOpen: boolean;
  leftTab: LeftPanelTab;
}

export interface EditorState {
  project: DocumentProject | null;
  currentPageId: string | null;
  selectedIds: string[];
  editingTextId: string | null;
  textRange: TextSelectionRange | null;
  activeTool: EditorTool;
  viewport: ViewportState;
  viewportSize: ViewportSize;
  wheelMode: 'scroll' | 'zoom';
  clipboard: DocElement[];
  past: DocumentProject[];
  future: DocumentProject[];
  saveState: SaveState;
  lastSavedAt?: number;
  saveError?: string;
  settings: AppSettings;
  panels: PanelsState;
  guides: SnapGuide[];
  distances: DistanceBadge[];
  textLayouts: Map<string, TextLayoutResult>;
  userAssets: AssetRecord[];
  toast: { message: string; kind: 'info' | 'success' | 'error'; id: number } | null;
}

interface EditorActions {
  loadProject: (project: DocumentProject, pageId?: string) => void;
  closeProject: () => void;
  renameProject: (name: string) => void;
  setCurrentPage: (pageId: string) => void;
  setSelection: (ids: string[], additive?: boolean) => void;
  selectAll: () => void;
  clearSelection: () => void;
  setEditingText: (id: string | null) => void;
  setTextRange: (range: TextSelectionRange | null) => void;
  setTool: (tool: EditorTool) => void;
  setViewport: (vp: Partial<ViewportState>) => void;
  setViewportSize: (size: ViewportSize) => void;
  setWheelMode: (mode: 'scroll' | 'zoom') => void;
  fitViewport: (mode: 'page' | 'width' | '100') => void;
  setGuides: (guides: SnapGuide[], distances?: DistanceBadge[]) => void;
  setTextLayouts: (layouts: Map<string, TextLayoutResult>) => void;
  setPanels: (patch: Partial<PanelsState>) => void;
  updateSettings: (patch: Partial<AppSettings>) => void;
  showToast: (message: string, kind?: 'info' | 'success' | 'error') => void;

  applyChange: (updater: (p: DocumentProject) => DocumentProject, coalesceKey?: string) => void;
  beginTransaction: () => void;
  updateTransient: (updater: (p: DocumentProject) => DocumentProject) => void;
  endTransaction: (commit?: boolean) => void;
  undo: () => void;
  redo: () => void;

  addText: (box?: Partial<Rect>, text?: string, extra?: Partial<TextElement>) => string | null;
  addImageAsset: (asset: AssetRecord, role?: ImageRole, center?: { x: number; y: number }) => string | null;
  addShape: (kind: ShapeKind, box?: Partial<Rect>) => string | null;
  addTable: (rows?: number, cols?: number) => string | null;
  replaceElementImage: (elementId: string, asset: AssetRecord) => void;
  updateBoundField: (key: string, value: string) => void;

  moveSelectionBy: (dxMm: number, dyMm: number) => void;
  transformSelection: (boxes: Map<string, Rect & { rotation?: number }>, transient?: boolean) => void;
  deleteSelection: () => void;
  duplicateSelection: () => void;
  copySelection: () => void;
  cutSelection: () => void;
  pasteClipboard: (targetPageId?: string) => void;
  alignSelection: (mode: AlignmentMode, relativeToPage?: boolean) => void;
  distributeSelection: (mode: DistributionMode) => void;
  reorderSelection: (action: ZOrderAction) => void;
  groupSelection: () => void;
  ungroupSelection: () => void;
  toggleLockSelection: () => void;
  toggleVisibilitySelection: () => void;
  clearReferenceEndorsements: () => void;

  createPage: (size?: PageSize) => void;
  clonePage: (pageId: string) => void;
  removePage: (pageId: string) => void;
  reorderPage: (pageId: string, targetIndex: number) => void;
  setPageSize: (pageId: string, size: PageSize, scaleContent?: boolean) => void;
  setPageMargins: (pageId: string, margins: Margins) => void;
  setPageBackground: (pageId: string, color: string) => void;

  setUserAssets: (assets: AssetRecord[]) => void;
  registerAssetInProject: (asset: AssetRecord) => void;
  setAutosaveController: (ctrl: AutosaveController | null) => void;
  markSaved: (state: SaveState, savedAt?: number, error?: string) => void;
}

let autosave: AutosaveController | null = null;
let txnSnapshot: DocumentProject | null = null;
let lastCoalesceKey: string | undefined;
let lastCoalesceAt = 0;
let toastSeq = 0;

function currentPage(project: DocumentProject | null, pageId: string | null): Page | undefined {
  if (!project) return undefined;
  return project.pages.find((p) => p.id === pageId) ?? project.pages[0];
}

function scheduleSave(project: DocumentProject, get: () => EditorState) {
  if (!autosave) return;
  autosave.setDelay(get().settings.autosaveMs);
  autosave.schedule(project);
}

function sanitizeSelection(project: DocumentProject | null, pageId: string | null, ids: string[]): string[] {
  const page = currentPage(project, pageId);
  if (!page) return [];
  const valid = new Set(page.elements.map((e) => e.id));
  return ids.filter((id) => valid.has(id));
}

export const useEditorStore = create<EditorState & EditorActions>((set, get) => ({
  project: null,
  currentPageId: null,
  selectedIds: [],
  editingTextId: null,
  textRange: null,
  activeTool: 'select',
  viewport: { zoom: 1, panX: 0, panY: 0 },
  viewportSize: { width: 900, height: 700 },
  wheelMode: 'scroll',
  clipboard: [],
  past: [],
  future: [],
  saveState: 'idle',
  settings: { ...DEFAULT_APP_SETTINGS },
  panels: { leftOpen: true, rightOpen: true, leftTab: 'fields' },
  guides: [],
  distances: [],
  textLayouts: new Map(),
  userAssets: [],
  toast: null,

  loadProject(project, pageId) {
    txnSnapshot = null;
    lastCoalesceKey = undefined;
    const pid = pageId && project.pages.some((p) => p.id === pageId) ? pageId : project.pages[0]?.id ?? null;
    autosave?.dispose();
    if (typeof window !== 'undefined') {
      autosave = new AutosaveController(undefined, get().settings.autosaveMs, {
        onStateChange: (state, savedAt, error) => get().markSaved(state, savedAt, error),
      });
    }
    set({
      project,
      currentPageId: pid,
      selectedIds: [],
      editingTextId: null,
      past: [],
      future: [],
      guides: [],
      distances: [],
      saveState: 'saved',
      activeTool: 'select',
    });
  },

  closeProject() {
    const { project } = get();
    if (project && autosave) void autosave.saveNow(project, 'checkpoint');
    set({ project: null, currentPageId: null, selectedIds: [], editingTextId: null, past: [], future: [] });
  },

  renameProject(name) {
    const clean = name.trim().slice(0, 120);
    if (!clean) return;
    get().applyChange((p) => ({ ...p, name: clean, updatedAt: Date.now() }), 'project-name');
  },

  setCurrentPage(pageId) {
    const { project, currentPageId } = get();
    if (!project || currentPageId === pageId || !project.pages.some((p) => p.id === pageId)) return;
    set({ currentPageId: pageId, selectedIds: [], editingTextId: null, guides: [], distances: [] });
    requestAnimationFrame(() => get().fitViewport('page'));
  },

  setSelection(ids, additive = false) {
    const { project, currentPageId, selectedIds } = get();
    let next = sanitizeSelection(project, currentPageId, ids);
    if (additive) {
      const setIds = new Set(selectedIds);
      for (const id of next) {
        if (setIds.has(id)) setIds.delete(id);
        else setIds.add(id);
      }
      next = [...setIds];
    }
    // Expand grouped selection so a group always moves as one unit
    const page = currentPage(project, currentPageId);
    if (page) {
      const groups = new Set(page.elements.filter((e) => next.includes(e.id) && e.groupId).map((e) => e.groupId!));
      if (groups.size) {
        for (const el of page.elements) {
          if (el.groupId && groups.has(el.groupId) && !next.includes(el.id)) next.push(el.id);
        }
      }
    }
    set({ selectedIds: next });
  },

  selectAll() {
    const page = currentPage(get().project, get().currentPageId);
    if (!page) return;
    set({ selectedIds: page.elements.filter((e) => e.visible && !e.locked).map((e) => e.id) });
  },

  clearSelection() {
    set({ selectedIds: [], guides: [], distances: [] });
  },

  setEditingText(id) {
    set({ editingTextId: id, textRange: null, selectedIds: id ? [id] : get().selectedIds });
  },

  setTextRange(range) {
    set({ textRange: range });
  },

  setTool(tool) {
    set({ activeTool: tool, editingTextId: null });
  },

  setViewport(vp) {
    set((s) => ({ viewport: { ...s.viewport, ...vp } }));
  },

  setViewportSize(size) {
    set({ viewportSize: size });
  },

  setWheelMode(mode) {
    set({ wheelMode: mode });
  },

  fitViewport(mode) {
    const { project, currentPageId, viewportSize } = get();
    const page = currentPage(project, currentPageId);
    if (!page) return;
    const rulerPad = get().settings.showRulers ? 22 : 0;
    // Reserve 48px at the bottom so the floating ZoomHud never covers the page's lower edge
    const avail = { width: Math.max(80, viewportSize.width - rulerPad), height: Math.max(80, viewportSize.height - rulerPad - (mode === 'page' ? 44 : 0)) };
    if (mode === '100') {
      const pan = centerPagePan(page.size, avail, 1, 24);
      set({ viewport: { zoom: 1, panX: pan.panX + rulerPad, panY: pan.panY + rulerPad } });
      return;
    }
    const zoom = mode === 'page' ? fitPageZoom(page.size, avail, 24) : fitWidthZoom(page.size, avail, 36);
    const base = centerPagePan(page.size, avail, zoom, 20);
    const pagePxHeight = page.size.heightMm * 3.78 * zoom;
    set({
      viewport: {
        zoom,
        panX: base.panX + rulerPad,
        panY: mode === 'width' && pagePxHeight > avail.height - 40 ? rulerPad + 20 : base.panY + rulerPad,
      },
    });
  },

  setGuides(guides, distances = []) {
    set({ guides, distances });
  },

  setTextLayouts(layouts) {
    set({ textLayouts: layouts });
  },

  setPanels(patch) {
    set((s) => ({ panels: { ...s.panels, ...patch } }));
  },

  updateSettings(patch) {
    const next = { ...get().settings, ...patch };
    set({ settings: next });
    if (typeof window !== 'undefined') void saveSettings(next).catch(() => undefined);
  },

  showToast(message, kind = 'info') {
    const id = ++toastSeq;
    set({ toast: { message, kind, id } });
    setTimeout(() => {
      if (get().toast?.id === id) set({ toast: null });
    }, 4200);
  },

  applyChange(updater, coalesceKey) {
    const { project, past } = get();
    if (!project) return;
    const next = updater(project);
    if (next === project) return;
    const now = Date.now();
    const coalesce = coalesceKey && coalesceKey === lastCoalesceKey && now - lastCoalesceAt < 700;
    const newPast = coalesce ? past : [...past.slice(-(MAX_HISTORY - 1)), project];
    lastCoalesceKey = coalesceKey;
    lastCoalesceAt = now;
    set((s) => ({
      project: next,
      past: newPast,
      future: [],
      selectedIds: sanitizeSelection(next, s.currentPageId, s.selectedIds),
      saveState: 'saving',
    }));
    scheduleSave(next, get);
  },

  beginTransaction() {
    txnSnapshot = get().project;
    lastCoalesceKey = undefined;
  },

  updateTransient(updater) {
    const { project } = get();
    if (!project) return;
    const next = updater(project);
    if (next !== project) set({ project: next });
  },

  endTransaction(commit = true) {
    const start = txnSnapshot;
    txnSnapshot = null;
    const { project, past } = get();
    if (!start || !project) return;
    if (!commit) {
      set({ project: start });
      return;
    }
    if (JSON.stringify(start) === JSON.stringify(project)) return;
    set((s) => ({
      past: [...past.slice(-(MAX_HISTORY - 1)), start],
      future: [],
      selectedIds: sanitizeSelection(project, s.currentPageId, s.selectedIds),
      saveState: 'saving',
    }));
    scheduleSave(project, get);
  },

  undo() {
    const { past, future, project } = get();
    if (!project || !past.length) return;
    const prev = past[past.length - 1];
    const pid = prev.pages.some((p) => p.id === get().currentPageId) ? get().currentPageId : prev.pages[0]?.id ?? null;
    set((s) => ({
      project: prev,
      past: past.slice(0, -1),
      future: [project, ...future].slice(0, MAX_HISTORY),
      currentPageId: pid,
      selectedIds: sanitizeSelection(prev, pid, s.selectedIds),
      editingTextId: null,
      saveState: 'saving',
    }));
    scheduleSave(prev, get);
  },

  redo() {
    const { past, future, project } = get();
    if (!project || !future.length) return;
    const next = future[0];
    const pid = next.pages.some((p) => p.id === get().currentPageId) ? get().currentPageId : next.pages[0]?.id ?? null;
    set((s) => ({
      project: next,
      past: [...past, project].slice(-MAX_HISTORY),
      future: future.slice(1),
      currentPageId: pid,
      selectedIds: sanitizeSelection(next, pid, s.selectedIds),
      editingTextId: null,
      saveState: 'saving',
    }));
    scheduleSave(next, get);
  },

  addText(box, text = 'نص جديد', extra) {
    const { project, currentPageId, settings } = get();
    const page = currentPage(project, currentPageId);
    if (!project || !page) return null;
    const el = createTextElement(
      {
        x: box?.x ?? page.size.widthMm * 0.25,
        y: box?.y ?? page.size.heightMm * 0.45,
        width: box?.width ?? page.size.widthMm * 0.5,
        height: box?.height ?? 14,
      },
      text,
      {
        defaultStyle: { ...project.defaultTextStyle, fontFamily: settings.defaultFontFamily, fontSizePt: settings.defaultFontSizePt },
        lineHeight: 1.4,
        ...extra,
      },
    );
    get().applyChange((p) => addElements(p, page.id, [el]));
    set({ selectedIds: [el.id], activeTool: 'select' });
    return el.id;
  },

  addImageAsset(asset, role, center) {
    const { project, currentPageId } = get();
    const page = currentPage(project, currentPageId);
    if (!project || !page) return null;
    get().registerAssetInProject(asset);
    const maxW = role === 'logo' ? 34 : role === 'stamp' ? 42 : role === 'signature' ? 48 : 70;
    const ratio = asset.heightPx > 0 ? asset.widthPx / asset.heightPx : 1;
    let w = Math.min(maxW, page.size.widthMm * 0.6);
    let h = w / Math.max(0.1, ratio);
    if (h > page.size.heightMm * 0.4) {
      h = page.size.heightMm * 0.4;
      w = h * Math.max(0.1, ratio);
    }
    const cx = center?.x ?? page.size.widthMm / 2;
    const cy = center?.y ?? page.size.heightMm / 2;
    const el = createImageElement({ x: cx - w / 2, y: cy - h / 2, width: w, height: h }, asset.id, {
      role: role ?? (asset.kind === 'scan' ? 'generic' : (asset.kind as ImageRole)),
      name: asset.name,
      opacity: role === 'stamp' || asset.kind === 'stamp' ? 0.9 : 1,
    });
    get().applyChange((p) => addElements(p, page.id, [el]));
    set({ selectedIds: [el.id] });
    return el.id;
  },

  addShape(kind, box) {
    const { project, currentPageId } = get();
    const page = currentPage(project, currentPageId);
    if (!project || !page) return null;
    const defaultBox = kind === 'line'
      ? { x: page.size.widthMm * 0.2, y: page.size.heightMm * 0.5, width: page.size.widthMm * 0.6, height: 0.5 }
      : { x: page.size.widthMm * 0.3, y: page.size.heightMm * 0.4, width: 50, height: 35 };
    const el = createShapeElement(
      { x: box?.x ?? defaultBox.x, y: box?.y ?? defaultBox.y, width: Math.max(1, box?.width ?? defaultBox.width), height: Math.max(0.5, box?.height ?? defaultBox.height) },
      kind,
      { fill: kind === 'line' || kind.startsWith('frame') ? undefined : 'transparent' },
    );
    get().applyChange((p) => addElements(p, page.id, [el]));
    set({ selectedIds: [el.id], activeTool: 'select' });
    return el.id;
  },

  addTable(rows = 3, cols = 3) {
    const { project, currentPageId } = get();
    const page = currentPage(project, currentPageId);
    if (!project || !page) return null;
    const el = createTableElement({ x: page.size.widthMm * 0.15, y: page.size.heightMm * 0.4, width: page.size.widthMm * 0.7, height: 45 }, rows, cols);
    get().applyChange((p) => addElements(p, page.id, [el]));
    set({ selectedIds: [el.id], activeTool: 'select' });
    return el.id;
  },

  replaceElementImage(elementId, asset) {
    const { project, currentPageId } = get();
    if (!project || !currentPageId) return;
    get().registerAssetInProject(asset);
    get().applyChange((p) =>
      updateElement(p, currentPageId, elementId, (el) =>
        el.type === 'image' ? { ...el, assetId: asset.id, name: asset.name || el.name } : el,
      ),
    );
  },

  updateBoundField(key, value) {
    const { project, currentPageId } = get();
    if (!project) return;
    const idx = project.pages.findIndex((p) => p.id === currentPageId);
    if (idx < 0) return;
    get().applyChange((p) => applyTextToBoundElements(p, idx, key, value), `field:${currentPageId}:${key}`);
  },

  moveSelectionBy(dxMm, dyMm) {
    const { project, currentPageId, selectedIds } = get();
    const page = currentPage(project, currentPageId);
    if (!project || !page || !selectedIds.length) return;
    const setIds = new Set(selectedIds);
    const boxes = new Map<string, Rect>();
    for (const el of page.elements) {
      if (setIds.has(el.id) && !el.locked) boxes.set(el.id, { x: el.x + dxMm, y: el.y + dyMm, width: el.width, height: el.height });
    }
    if (!boxes.size) return;
    get().applyChange((p) => transformElements(p, page.id, boxes), `nudge:${selectedIds.join(',')}`);
  },

  transformSelection(boxes, transient = false) {
    const { currentPageId } = get();
    if (!currentPageId) return;
    const fn = (p: DocumentProject) => transformElements(p, currentPageId, boxes);
    if (transient) get().updateTransient(fn);
    else get().applyChange(fn);
  },

  deleteSelection() {
    const { project, currentPageId, selectedIds } = get();
    if (!project || !currentPageId || !selectedIds.length) return;
    get().applyChange((p) => deleteElements(p, currentPageId, selectedIds));
    set({ selectedIds: [], editingTextId: null });
  },

  duplicateSelection() {
    const { project, currentPageId, selectedIds } = get();
    if (!project || !currentPageId || !selectedIds.length) return;
    let newIds: string[] = [];
    get().applyChange((p) => {
      const res = duplicateElements(p, currentPageId, selectedIds);
      newIds = res.newIds;
      return res.project;
    });
    set({ selectedIds: newIds });
  },

  copySelection() {
    const { project, currentPageId, selectedIds } = get();
    const page = currentPage(project, currentPageId);
    if (!page || !selectedIds.length) return;
    const setIds = new Set(selectedIds);
    const els = page.elements.filter((e) => setIds.has(e.id));
    set({ clipboard: structuredClone(els) });
    get().showToast(`تم نسخ ${els.length} عنصر إلى الحافظة`, 'success');
  },

  cutSelection() {
    get().copySelection();
    get().deleteSelection();
  },

  pasteClipboard(targetPageId) {
    const { project, currentPageId, clipboard } = get();
    const pid = targetPageId ?? currentPageId;
    if (!project || !pid || !clipboard.length) return;
    const target = project.pages.find((p) => p.id === pid);
    if (!target) return;
    const groupMap = new Map<string, string>();
    const clones = structuredClone(clipboard).map((el) => {
      if (el.groupId) {
        if (!groupMap.has(el.groupId)) groupMap.set(el.groupId, createId('grp'));
        el.groupId = groupMap.get(el.groupId);
      }
      return {
        ...el,
        id: createId(el.type),
        x: Math.min(target.size.widthMm - 5, el.x + 4),
        y: Math.min(target.size.heightMm - 5, el.y + 4),
        locked: false,
      };
    });
    get().applyChange((p) => addElements(p, pid, clones));
    if (pid === currentPageId) set({ selectedIds: clones.map((c) => c.id) });
    get().showToast(`تم لصق ${clones.length} عنصر`, 'success');
  },

  alignSelection(mode, relativeToPage = false) {
    const { currentPageId, selectedIds } = get();
    if (!currentPageId || !selectedIds.length) return;
    get().applyChange((p) => alignElements(p, currentPageId, selectedIds, mode, relativeToPage));
  },

  distributeSelection(mode) {
    const { currentPageId, selectedIds } = get();
    if (!currentPageId || selectedIds.length < 3) return;
    get().applyChange((p) => distributeElements(p, currentPageId, selectedIds, mode));
  },

  reorderSelection(action) {
    const { currentPageId, selectedIds } = get();
    if (!currentPageId || !selectedIds.length) return;
    get().applyChange((p) => reorderZ(p, currentPageId, selectedIds, action));
  },

  groupSelection() {
    const { currentPageId, selectedIds } = get();
    if (!currentPageId || selectedIds.length < 2) return;
    get().applyChange((p) => groupElements(p, currentPageId, selectedIds).project);
    get().showToast('تم تجميع العناصر المحددة', 'success');
  },

  ungroupSelection() {
    const { currentPageId, selectedIds } = get();
    if (!currentPageId || !selectedIds.length) return;
    get().applyChange((p) => ungroupElements(p, currentPageId, selectedIds));
  },

  toggleLockSelection() {
    const { project, currentPageId, selectedIds } = get();
    const page = currentPage(project, currentPageId);
    if (!page || !selectedIds.length) return;
    const anyUnlocked = page.elements.some((e) => selectedIds.includes(e.id) && !e.locked);
    get().applyChange((p) => setElementsFlag(p, currentPageId!, selectedIds, 'locked', anyUnlocked));
  },

  toggleVisibilitySelection() {
    const { project, currentPageId, selectedIds } = get();
    const page = currentPage(project, currentPageId);
    if (!page || !selectedIds.length) return;
    const anyVisible = page.elements.some((e) => selectedIds.includes(e.id) && e.visible);
    get().applyChange((p) => setElementsFlag(p, currentPageId!, selectedIds, 'visible', !anyVisible));
  },

  clearReferenceEndorsements() {
    const { project, currentPageId } = get();
    const page = currentPage(project, currentPageId);
    if (!project || !page) return;
    const ids = page.elements
      .filter(
        (el) =>
          el.bindKey === 'signature.stroke' ||
          (el.type === 'image' && el.role === 'stamp' && el.bindKey === 'stamp.image' && el.y > page.size.heightMm * 0.2),
      )
      .map((el) => el.id);
    if (!ids.length) {
      get().showToast('لا توجد تواقيع أو أختام مرجعية في هذه الصفحة.', 'info');
      return;
    }
    get().applyChange((p) => deleteElements(p, page.id, ids));
    set((s) => ({ selectedIds: s.selectedIds.filter((id) => !ids.includes(id)) }));
    get().showToast(`تمت إزالة ${ids.length} من التواقيع/الأختام المرجعية ليصبح الكتاب جاهزاً للتوقيع الفعلي`, 'success');
  },

  createPage(size) {
    const { currentPageId } = get();
    let newId = '';
    get().applyChange((p) => {
      const res = addPage(p, currentPageId ?? undefined, size);
      newId = res.pageId;
      return res.project;
    });
    if (newId) set({ currentPageId: newId, selectedIds: [] });
  },

  clonePage(pageId) {
    let newId: string | undefined;
    get().applyChange((p) => {
      const res = duplicatePage(p, pageId);
      newId = res.pageId;
      return res.project;
    });
    if (newId) set({ currentPageId: newId, selectedIds: [] });
  },

  removePage(pageId) {
    const { project } = get();
    if (!project || project.pages.length <= 1) {
      get().showToast('لا يمكن حذف الصفحة الوحيدة في المستند.', 'error');
      return;
    }
    get().applyChange((p) => deletePage(p, pageId));
    const next = get().project;
    if (next && !next.pages.some((p) => p.id === get().currentPageId)) {
      set({ currentPageId: next.pages[0].id, selectedIds: [] });
    }
  },

  reorderPage(pageId, targetIndex) {
    get().applyChange((p) => movePage(p, pageId, targetIndex));
  },

  setPageSize(pageId, size, scaleContent = false) {
    get().applyChange((p) => {
      const page = p.pages.find((pg) => pg.id === pageId);
      if (!page) return p;
      let next = updatePageProps(p, pageId, { size });
      if (scaleContent) {
        const sx = size.widthMm / page.size.widthMm;
        const sy = size.heightMm / page.size.heightMm;
        const boxes = new Map<string, Rect>();
        for (const el of page.elements) {
          if (el.locked) continue;
          boxes.set(el.id, { x: el.x * sx, y: el.y * sy, width: el.width * sx, height: el.height * sy });
        }
        next = transformElements(next, pageId, boxes);
      }
      return next;
    });
  },

  setPageMargins(pageId, margins) {
    get().applyChange((p) => updatePageProps(p, pageId, { margins }));
  },

  setPageBackground(pageId, color) {
    get().applyChange((p) => updatePageProps(p, pageId, { backgroundColor: color }));
  },

  setUserAssets(assets) {
    set({ userAssets: assets });
  },

  registerAssetInProject(asset) {
    const { project } = get();
    if (!project || project.assets[asset.id]) return;
    set({ project: { ...project, assets: { ...project.assets, [asset.id]: asset } } });
  },

  setAutosaveController(ctrl) {
    autosave = ctrl;
  },

  markSaved(state, savedAt, error) {
    set({ saveState: state, lastSavedAt: savedAt, saveError: error });
  },
}));

export function saveProjectImmediately(reason: 'manual' | 'checkpoint' = 'manual'): Promise<void> {
  const p = useEditorStore.getState().project;
  if (!p || !autosave) return Promise.resolve();
  return autosave.saveNow(p, reason);
}

export function patchSelectedElements(patch: Partial<DocElement>, coalesceKey?: string) {
  const { currentPageId, selectedIds, applyChange } = useEditorStore.getState();
  if (!currentPageId || !selectedIds.length) return;
  const patches = new Map<string, Partial<DocElement>>(selectedIds.map((id) => [id, patch]));
  applyChange((p) => patchElements(p, currentPageId, patches), coalesceKey);
}

export type { AlignmentMode, DistributionMode };
