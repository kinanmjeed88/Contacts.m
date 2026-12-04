import type { DocElement } from '../core/types';

export interface Point {
  x: number;
  y: number;
}

export interface Rect {
  x: number;
  y: number;
  width: number;
  height: number;
}

export type ResizeHandle = 'nw' | 'n' | 'ne' | 'e' | 'se' | 's' | 'sw' | 'w';

export const ALL_HANDLES: ResizeHandle[] = ['nw', 'n', 'ne', 'e', 'se', 's', 'sw', 'w'];

export function degToRad(deg: number): number {
  return (deg * Math.PI) / 180;
}

export function radToDeg(rad: number): number {
  return (rad * 180) / Math.PI;
}

export function rotateVec(v: Point, deg: number): Point {
  if (!deg) return { x: v.x, y: v.y };
  const r = degToRad(deg);
  const c = Math.cos(r);
  const s = Math.sin(r);
  return { x: v.x * c - v.y * s, y: v.x * s + v.y * c };
}

export function rectCenter(r: Rect): Point {
  return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
}

export function getElementCorners(box: Rect, rotation = 0): [Point, Point, Point, Point] {
  const c = rectCenter(box);
  const hw = box.width / 2;
  const hh = box.height / 2;
  const local: Point[] = [
    { x: -hw, y: -hh },
    { x: hw, y: -hh },
    { x: hw, y: hh },
    { x: -hw, y: hh },
  ];
  return local.map((p) => {
    const rp = rotateVec(p, rotation);
    return { x: c.x + rp.x, y: c.y + rp.y };
  }) as [Point, Point, Point, Point];
}

export function getBoxAABB(box: Rect, rotation = 0): Rect {
  if (!rotation) return { ...box };
  const pts = getElementCorners(box, rotation);
  const xs = pts.map((p) => p.x);
  const ys = pts.map((p) => p.y);
  const minX = Math.min(...xs);
  const minY = Math.min(...ys);
  return { x: minX, y: minY, width: Math.max(...xs) - minX, height: Math.max(...ys) - minY };
}

export function getElementAABB(el: Pick<DocElement, 'x' | 'y' | 'width' | 'height' | 'rotation'>): Rect {
  return getBoxAABB(el, el.rotation);
}

export function getUnionAABB(boxes: Rect[]): Rect | null {
  if (!boxes.length) return null;
  const minX = Math.min(...boxes.map((b) => b.x));
  const minY = Math.min(...boxes.map((b) => b.y));
  const maxX = Math.max(...boxes.map((b) => b.x + b.width));
  const maxY = Math.max(...boxes.map((b) => b.y + b.height));
  return { x: minX, y: minY, width: maxX - minX, height: maxY - minY };
}

export function hitTestBox(box: Rect, rotation: number, pt: Point): boolean {
  const c = rectCenter(box);
  const local = rotateVec({ x: pt.x - c.x, y: pt.y - c.y }, -rotation);
  return Math.abs(local.x) <= box.width / 2 + 1e-6 && Math.abs(local.y) <= box.height / 2 + 1e-6;
}

export function rectsIntersect(a: Rect, b: Rect): boolean {
  return a.x < b.x + b.width && a.x + a.width > b.x && a.y < b.y + b.height && a.y + a.height > b.y;
}

export function boxContains(outer: Rect, inner: Rect): boolean {
  return (
    inner.x >= outer.x - 1e-6 &&
    inner.y >= outer.y - 1e-6 &&
    inner.x + inner.width <= outer.x + outer.width + 1e-6 &&
    inner.y + inner.height <= outer.y + outer.height + 1e-6
  );
}

export interface ResizeOptions {
  keepAspect?: boolean;
  fromCenter?: boolean;
  minWidth?: number;
  minHeight?: number;
}

/**
 * Resize a (possibly rotated) box keeping the opposite handle fixed in page coordinates.
 * `delta` is the pointer displacement in page mm.
 */
export function resizeBox(start: Rect, rotation: number, handle: ResizeHandle, delta: Point, opts: ResizeOptions = {}): Rect {
  const minW = opts.minWidth ?? 2;
  const minH = opts.minHeight ?? 2;
  const localDelta = rotateVec(delta, -rotation);
  const west = handle.includes('w');
  const east = handle.includes('e');
  const north = handle.includes('n');
  const south = handle.includes('s');
  const factor = opts.fromCenter ? 2 : 1;

  let dw = east ? localDelta.x * factor : west ? -localDelta.x * factor : 0;
  let dh = south ? localDelta.y * factor : north ? -localDelta.y * factor : 0;

  let newW = Math.max(minW, start.width + dw);
  let newH = Math.max(minH, start.height + dh);

  if (opts.keepAspect && start.width > 0 && start.height > 0) {
    const ratio = start.width / start.height;
    const corner = (west || east) && (north || south);
    if (corner) {
      const scaleW = newW / start.width;
      const scaleH = newH / start.height;
      if (Math.abs(scaleW - 1) >= Math.abs(scaleH - 1)) {
        newH = Math.max(minH, newW / ratio);
        newW = newH * ratio;
      } else {
        newW = Math.max(minW, newH * ratio);
        newH = newW / ratio;
      }
    } else if (east || west) {
      newH = Math.max(minH, newW / ratio);
      newW = newH * ratio;
    } else if (north || south) {
      newW = Math.max(minW, newH * ratio);
      newH = newW / ratio;
    }
  }

  dw = newW - start.width;
  dh = newH - start.height;

  // Local shift of the center so the anchor edge/corner stays fixed
  let sx = 0;
  let sy = 0;
  if (!opts.fromCenter) {
    if (east) sx = dw / 2;
    else if (west) sx = -dw / 2;
    if (south) sy = dh / 2;
    else if (north) sy = -dh / 2;
  }

  const worldShift = rotateVec({ x: sx, y: sy }, rotation);
  const c0 = rectCenter(start);
  const c1 = { x: c0.x + worldShift.x, y: c0.y + worldShift.y };
  return { x: c1.x - newW / 2, y: c1.y - newH / 2, width: newW, height: newH };
}

export function computeRotationFromHandle(center: Point, pointer: Point, snap = false): number {
  let deg = radToDeg(Math.atan2(pointer.y - center.y, pointer.x - center.x)) + 90;
  if (snap) deg = Math.round(deg / 15) * 15;
  deg = ((deg + 180) % 360 + 360) % 360 - 180;
  return Math.abs(deg) < 0.5 ? 0 : Math.round(deg * 10) / 10;
}

export type AlignmentMode = 'left' | 'hcenter' | 'right' | 'top' | 'vcenter' | 'bottom';
export type DistributionMode = 'horizontal' | 'vertical';

export function alignBoxes(boxes: Rect[], mode: AlignmentMode, reference?: Rect): Rect[] {
  if (boxes.length === 0) return [];
  const ref = reference ?? getUnionAABB(boxes)!;
  return boxes.map((b) => {
    switch (mode) {
      case 'left':
        return { ...b, x: ref.x };
      case 'hcenter':
        return { ...b, x: ref.x + (ref.width - b.width) / 2 };
      case 'right':
        return { ...b, x: ref.x + ref.width - b.width };
      case 'top':
        return { ...b, y: ref.y };
      case 'vcenter':
        return { ...b, y: ref.y + (ref.height - b.height) / 2 };
      case 'bottom':
        return { ...b, y: ref.y + ref.height - b.height };
    }
  });
}

export function distributeBoxes(boxes: Rect[], mode: DistributionMode): Rect[] {
  if (boxes.length < 3) return boxes.map((b) => ({ ...b }));
  const horizontal = mode === 'horizontal';
  const sorted = boxes
    .map((b, idx) => ({ b, idx }))
    .sort((a, z) => (horizontal ? a.b.x - z.b.x : a.b.y - z.b.y));
  const first = sorted[0].b;
  const last = sorted[sorted.length - 1].b;
  const start = horizontal ? first.x : first.y;
  const end = horizontal ? last.x + last.width : last.y + last.height;
  const totalSize = sorted.reduce((sum, item) => sum + (horizontal ? item.b.width : item.b.height), 0);
  const gap = (end - start - totalSize) / (sorted.length - 1);
  let cursor = start;
  const out = boxes.map((b) => ({ ...b }));
  for (const { b, idx } of sorted) {
    out[idx] = horizontal ? { ...b, x: cursor } : { ...b, y: cursor };
    cursor += (horizontal ? b.width : b.height) + gap;
  }
  return out;
}
