import { createEmptyCell, createPage, normalizeZIndexes } from './factory';
import { alignBoxes, distributeBoxes, getElementAABB, getUnionAABB, type AlignmentMode, type DistributionMode, type Rect } from '../engine/geometry';
import { createId } from './id';
import type { DocElement, DocumentProject, Page, PageSize, TableElement, TextElement } from './types';
import { createPageSize } from './units';

function touch(project: DocumentProject): DocumentProject {
  return { ...project, updatedAt: Date.now() };
}

function updatePage(project: DocumentProject, pageId: string, updater: (page: Page) => Page): DocumentProject {
  let changed = false;
  const pages = project.pages.map((p) => {
    if (p.id !== pageId) return p;
    const next = updater(p);
    if (next !== p) changed = true;
    return next;
  });
  return changed ? touch({ ...project, pages }) : project;
}

function replaceElements(project: DocumentProject, pageId: string, elements: DocElement[]): DocumentProject {
  return updatePage(project, pageId, (p) => ({ ...p, elements }));
}

export function addElements(project: DocumentProject, pageId: string, incoming: DocElement[]): DocumentProject {
  if (!incoming.length) return project;
  return updatePage(project, pageId, (p) => {
    const maxZ = p.elements.reduce((m, e) => Math.max(m, e.zIndex), 0);
    const placed = incoming.map((el, i) => ({ ...el, zIndex: el.zIndex > maxZ ? el.zIndex : maxZ + i + 1 }));
    return { ...p, elements: [...p.elements, ...placed] };
  });
}

export function updateElement(
  project: DocumentProject,
  pageId: string,
  elementId: string,
  updater: (el: DocElement) => DocElement,
): DocumentProject {
  return updatePage(project, pageId, (p) => {
    let changed = false;
    const elements = p.elements.map((el) => {
      if (el.id !== elementId) return el;
      const next = updater(el);
      if (next !== el) changed = true;
      return next;
    });
    return changed ? { ...p, elements } : p;
  });
}

export function patchElement(project: DocumentProject, pageId: string, elementId: string, patch: Partial<DocElement>): DocumentProject {
  return updateElement(project, pageId, elementId, (el) => ({ ...el, ...patch }) as DocElement);
}

export function patchElements(project: DocumentProject, pageId: string, patches: Map<string, Partial<DocElement>>): DocumentProject {
  if (!patches.size) return project;
  return updatePage(project, pageId, (p) => ({
    ...p,
    elements: p.elements.map((el) => {
      const patch = patches.get(el.id);
      return patch ? ({ ...el, ...patch } as DocElement) : el;
    }),
  }));
}

function scaleTableIfNeeded(el: DocElement, prevW: number, prevH: number): DocElement {
  if (el.type !== 'table' || (prevW === el.width && prevH === el.height)) return el;
  const sx = prevW > 0 ? el.width / prevW : 1;
  const sy = prevH > 0 ? el.height / prevH : 1;
  return {
    ...el,
    colWidthsMm: el.colWidthsMm.map((w) => w * sx),
    rowHeightsMm: el.rowHeightsMm.map((h) => h * sy),
  };
}

export function transformElements(
  project: DocumentProject,
  pageId: string,
  boxes: Map<string, Rect & { rotation?: number }>,
): DocumentProject {
  return updatePage(project, pageId, (p) => ({
    ...p,
    elements: p.elements.map((el) => {
      const b = boxes.get(el.id);
      if (!b) return el;
      let next: DocElement = {
        ...el,
        x: b.x,
        y: b.y,
        width: Math.max(1, b.width),
        height: Math.max(1, b.height),
        rotation: b.rotation ?? el.rotation,
      };
      next = scaleTableIfNeeded(next, el.width, el.height);
      return next;
    }),
  }));
}

export function deleteElements(project: DocumentProject, pageId: string, ids: string[]): DocumentProject {
  if (!ids.length) return project;
  const set = new Set(ids);
  return updatePage(project, pageId, (p) => {
    const remaining = p.elements.filter((el) => !set.has(el.id) || el.locked);
    return remaining.length === p.elements.length ? p : { ...p, elements: normalizeZIndexes(remaining) };
  });
}

export function cloneElementsWithOffset(elements: DocElement[], offsetMm = 5, groupRemap = true): DocElement[] {
  const groupMap = new Map<string, string>();
  return elements.map((el) => {
    let groupId = el.groupId;
    if (groupId && groupRemap) {
      if (!groupMap.has(groupId)) groupMap.set(groupId, createId('grp'));
      groupId = groupMap.get(groupId);
    }
    return {
      ...structuredClone(el),
      id: createId(el.type),
      locked: false,
      x: el.x + offsetMm,
      y: el.y + offsetMm,
      groupId,
    };
  });
}

export function duplicateElements(project: DocumentProject, pageId: string, ids: string[]): { project: DocumentProject; newIds: string[] } {
  const page = project.pages.find((p) => p.id === pageId);
  if (!page) return { project, newIds: [] };
  const set = new Set(ids);
  const selected = page.elements.filter((el) => set.has(el.id));
  if (!selected.length) return { project, newIds: [] };
  const clones = cloneElementsWithOffset(selected, 4);
  const next = addElements(project, pageId, clones);
  return { project: next, newIds: clones.map((c) => c.id) };
}

export function copyElementsToPage(
  project: DocumentProject,
  sourcePageId: string,
  targetPageId: string,
  ids: string[],
): { project: DocumentProject; newIds: string[] } {
  const src = project.pages.find((p) => p.id === sourcePageId);
  if (!src) return { project, newIds: [] };
  const set = new Set(ids);
  const selected = src.elements.filter((el) => set.has(el.id));
  const clones = cloneElementsWithOffset(selected, 0);
  return { project: addElements(project, targetPageId, clones), newIds: clones.map((c) => c.id) };
}

export type ZOrderAction = 'front' | 'back' | 'forward' | 'backward';

export function reorderZ(project: DocumentProject, pageId: string, ids: string[], action: ZOrderAction): DocumentProject {
  const page = project.pages.find((p) => p.id === pageId);
  if (!page) return project;
  const set = new Set(ids);
  const sorted = normalizeZIndexes(page.elements);
  const selected = sorted.filter((el) => set.has(el.id));
  const others = sorted.filter((el) => !set.has(el.id));
  let next: DocElement[];
  if (action === 'front') next = [...others, ...selected];
  else if (action === 'back') next = [...selected, ...others];
  else {
    next = [...sorted];
    const indices = next.map((el, i) => (set.has(el.id) ? i : -1)).filter((i) => i >= 0);
    if (action === 'forward') {
      for (let k = indices.length - 1; k >= 0; k--) {
        const i = indices[k];
        if (i + 1 < next.length && !set.has(next[i + 1].id)) {
          [next[i], next[i + 1]] = [next[i + 1], next[i]];
        }
      }
    } else {
      for (let k = 0; k < indices.length; k++) {
        const i = indices[k];
        if (i - 1 >= 0 && !set.has(next[i - 1].id)) {
          [next[i], next[i - 1]] = [next[i - 1], next[i]];
        }
      }
    }
  }
  // Assign z-index strictly from the new array order (do NOT re-sort by old zIndex).
  const reindexed = next.map((el, idx) => ({ ...el, zIndex: idx + 1 }));
  return replaceElements(project, pageId, reindexed);
}

export function moveLayerToIndex(project: DocumentProject, pageId: string, elementId: string, targetIndexTopFirst: number): DocumentProject {
  const page = project.pages.find((p) => p.id === pageId);
  if (!page) return project;
  const topFirst = normalizeZIndexes(page.elements).reverse();
  const idx = topFirst.findIndex((el) => el.id === elementId);
  if (idx < 0) return project;
  const [moved] = topFirst.splice(idx, 1);
  const clamped = Math.max(0, Math.min(topFirst.length, targetIndexTopFirst));
  topFirst.splice(clamped, 0, moved);
  const bottomFirst = topFirst.reverse().map((el, i) => ({ ...el, zIndex: i + 1 }));
  return replaceElements(project, pageId, bottomFirst);
}

export function alignElements(
  project: DocumentProject,
  pageId: string,
  ids: string[],
  mode: AlignmentMode,
  relativeToPage = false,
): DocumentProject {
  const page = project.pages.find((p) => p.id === pageId);
  if (!page) return project;
  const set = new Set(ids);
  const targets = page.elements.filter((el) => set.has(el.id) && !el.locked);
  if (!targets.length) return project;
  if (targets.length < 2 && !relativeToPage) relativeToPage = true;
  const aabbs = targets.map(getElementAABB);
  const pageRect: Rect = { x: 0, y: 0, width: page.size.widthMm, height: page.size.heightMm };
  const aligned = alignBoxes(aabbs, mode, relativeToPage ? pageRect : undefined);
  const boxes = new Map<string, Rect>();
  targets.forEach((el, i) => {
    const before = aabbs[i];
    const after = aligned[i];
    boxes.set(el.id, { x: el.x + (after.x - before.x), y: el.y + (after.y - before.y), width: el.width, height: el.height });
  });
  return transformElements(project, pageId, boxes);
}

export function distributeElements(project: DocumentProject, pageId: string, ids: string[], mode: DistributionMode): DocumentProject {
  const page = project.pages.find((p) => p.id === pageId);
  if (!page) return project;
  const set = new Set(ids);
  const targets = page.elements.filter((el) => set.has(el.id) && !el.locked);
  if (targets.length < 3) return project;
  const aabbs = targets.map(getElementAABB);
  const distributed = distributeBoxes(aabbs, mode);
  const boxes = new Map<string, Rect>();
  targets.forEach((el, i) => {
    boxes.set(el.id, {
      x: el.x + (distributed[i].x - aabbs[i].x),
      y: el.y + (distributed[i].y - aabbs[i].y),
      width: el.width,
      height: el.height,
    });
  });
  return transformElements(project, pageId, boxes);
}

export function groupElements(project: DocumentProject, pageId: string, ids: string[]): { project: DocumentProject; groupId?: string } {
  if (ids.length < 2) return { project };
  const groupId = createId('grp');
  const patches = new Map<string, Partial<DocElement>>(ids.map((id) => [id, { groupId }]));
  return { project: patchElements(project, pageId, patches), groupId };
}

export function ungroupElements(project: DocumentProject, pageId: string, ids: string[]): DocumentProject {
  const page = project.pages.find((p) => p.id === pageId);
  if (!page) return project;
  const set = new Set(ids);
  const groups = new Set(page.elements.filter((el) => set.has(el.id) && el.groupId).map((el) => el.groupId!));
  if (!groups.size) return project;
  const patches = new Map<string, Partial<DocElement>>();
  for (const el of page.elements) if (el.groupId && groups.has(el.groupId)) patches.set(el.id, { groupId: undefined });
  return patchElements(project, pageId, patches);
}

export function setElementsFlag(
  project: DocumentProject,
  pageId: string,
  ids: string[],
  flag: 'locked' | 'visible',
  value: boolean,
): DocumentProject {
  const patches = new Map<string, Partial<DocElement>>(ids.map((id) => [id, { [flag]: value }]));
  return patchElements(project, pageId, patches);
}

// ---------- Pages ----------

export function addPage(project: DocumentProject, afterPageId?: string, size?: PageSize): { project: DocumentProject; pageId: string } {
  const refPage = project.pages.find((p) => p.id === afterPageId) ?? project.pages[project.pages.length - 1];
  const newPage = createPage({
    name: `صفحة ${project.pages.length + 1}`,
    size: size ?? refPage?.size ?? createPageSize('A4'),
    margins: refPage?.margins,
  });
  const pages = [...project.pages];
  const idx = afterPageId ? pages.findIndex((p) => p.id === afterPageId) : pages.length - 1;
  pages.splice(idx + 1, 0, newPage);
  return { project: touch({ ...project, pages }), pageId: newPage.id };
}

export function duplicatePage(project: DocumentProject, pageId: string): { project: DocumentProject; pageId?: string } {
  const idx = project.pages.findIndex((p) => p.id === pageId);
  if (idx < 0) return { project };
  const src = project.pages[idx];
  const copy: Page = {
    ...structuredClone(src),
    id: createId('page'),
    name: `${src.name} (نسخة)`,
    elements: cloneElementsWithOffset(src.elements, 0),
  };
  const pages = [...project.pages];
  pages.splice(idx + 1, 0, copy);
  return { project: touch({ ...project, pages }), pageId: copy.id };
}

export function deletePage(project: DocumentProject, pageId: string): DocumentProject {
  if (project.pages.length <= 1) return project;
  const pages = project.pages.filter((p) => p.id !== pageId);
  return pages.length === project.pages.length ? project : touch({ ...project, pages });
}

export function movePage(project: DocumentProject, pageId: string, targetIndex: number): DocumentProject {
  const idx = project.pages.findIndex((p) => p.id === pageId);
  if (idx < 0) return project;
  const pages = [...project.pages];
  const [p] = pages.splice(idx, 1);
  pages.splice(Math.max(0, Math.min(pages.length, targetIndex)), 0, p);
  return touch({ ...project, pages });
}

export function updatePageProps(project: DocumentProject, pageId: string, patch: Partial<Page>): DocumentProject {
  return updatePage(project, pageId, (p) => ({ ...p, ...patch }));
}

export function resizePage(project: DocumentProject, pageId: string, size: PageSize, scaleContent = false): DocumentProject {
  return updatePage(project, pageId, (p) => {
    if (!scaleContent) return { ...p, size };
    const sx = size.widthMm / p.size.widthMm;
    const sy = size.heightMm / p.size.heightMm;
    const boxes = new Map<string, Rect>();
    for (const el of p.elements) {
      boxes.set(el.id, { x: el.x * sx, y: el.y * sy, width: el.width * sx, height: el.height * sy });
    }
    const scaled = transformElements({ ...project, pages: [p] }, p.id, boxes).pages[0];
    return { ...scaled, size };
  });
}

// ---------- Table operations ----------

export function updateTableCell(project: DocumentProject, pageId: string, tableId: string, row: number, col: number, content: TableElement['cells'][0][0]['content']): DocumentProject {
  return updateElement(project, pageId, tableId, (el) => {
    if (el.type !== 'table' || !el.cells[row]?.[col]) return el;
    const cells = el.cells.map((r, ri) => (ri === row ? r.map((c, ci) => (ci === col ? { ...c, content } : c)) : r));
    return { ...el, cells };
  });
}

export function insertTableRow(project: DocumentProject, pageId: string, tableId: string, atIndex: number): DocumentProject {
  return updateElement(project, pageId, tableId, (el) => {
    if (el.type !== 'table') return el;
    const h = el.rowHeightsMm[Math.max(0, Math.min(el.rowHeightsMm.length - 1, atIndex))] ?? el.height / el.rows;
    const rowHeightsMm = [...el.rowHeightsMm];
    rowHeightsMm.splice(atIndex, 0, h);
    const cells = [...el.cells];
    cells.splice(atIndex, 0, Array.from({ length: el.cols }, () => createEmptyCell()));
    const totalH = rowHeightsMm.reduce((a, b) => a + b, 0);
    return { ...el, rows: el.rows + 1, rowHeightsMm, cells, height: totalH };
  });
}

export function deleteTableRow(project: DocumentProject, pageId: string, tableId: string, rowIndex: number): DocumentProject {
  return updateElement(project, pageId, tableId, (el) => {
    if (el.type !== 'table' || el.rows <= 1) return el;
    const rowHeightsMm = el.rowHeightsMm.filter((_, i) => i !== rowIndex);
    const cells = el.cells.filter((_, i) => i !== rowIndex);
    const totalH = rowHeightsMm.reduce((a, b) => a + b, 0);
    return { ...el, rows: el.rows - 1, rowHeightsMm, cells, height: totalH };
  });
}

export function insertTableCol(project: DocumentProject, pageId: string, tableId: string, atIndex: number): DocumentProject {
  return updateElement(project, pageId, tableId, (el) => {
    if (el.type !== 'table') return el;
    const w = el.colWidthsMm[Math.max(0, Math.min(el.colWidthsMm.length - 1, atIndex))] ?? el.width / el.cols;
    const colWidthsMm = [...el.colWidthsMm];
    colWidthsMm.splice(atIndex, 0, w);
    const cells = el.cells.map((r) => {
      const nr = [...r];
      nr.splice(atIndex, 0, createEmptyCell());
      return nr;
    });
    const totalW = colWidthsMm.reduce((a, b) => a + b, 0);
    return { ...el, cols: el.cols + 1, colWidthsMm, cells, width: totalW };
  });
}

export function deleteTableCol(project: DocumentProject, pageId: string, tableId: string, colIndex: number): DocumentProject {
  return updateElement(project, pageId, tableId, (el) => {
    if (el.type !== 'table' || el.cols <= 1) return el;
    const colWidthsMm = el.colWidthsMm.filter((_, i) => i !== colIndex);
    const cells = el.cells.map((r) => r.filter((_, i) => i !== colIndex));
    const totalW = colWidthsMm.reduce((a, b) => a + b, 0);
    return { ...el, cols: el.cols - 1, colWidthsMm, cells, width: totalW };
  });
}

export function applyTextStyleToElement(
  el: TextElement,
  stylePatch: Partial<TextElement['defaultStyle']>,
  applyToRuns = true,
): TextElement {
  const defaultStyle = { ...el.defaultStyle, ...stylePatch };
  const content = applyToRuns
    ? {
        paragraphs: el.content.paragraphs.map((p) => ({
          ...p,
          runs: p.runs.map((r) => (r.style ? { ...r, style: { ...r.style, ...stylePatch } } : r)),
        })),
      }
    : el.content;
  return { ...el, defaultStyle, content };
}

export function getSelectionBounds(page: Page | undefined, ids: string[]): Rect | null {
  if (!page || !ids.length) return null;
  const set = new Set(ids);
  const els = page.elements.filter((el) => set.has(el.id));
  return getUnionAABB(els.map(getElementAABB));
}
