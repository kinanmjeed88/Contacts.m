import type { DocElement, ManualGuide, Margins, PageSize } from '../core/types';
import { getElementAABB, type Point, type Rect } from './geometry';

export interface SnapGuide {
  axis: 'x' | 'y';
  /** Page coordinate in mm of the guide line */
  positionMm: number;
  startMm: number;
  endMm: number;
  kind: 'element' | 'center' | 'margin' | 'page' | 'grid';
}

export interface DistanceBadge {
  axis: 'x' | 'y';
  fromMm: number;
  toMm: number;
  atMm: number;
  distanceMm: number;
}

export interface SnapOptions {
  enabled: boolean;
  snapToGrid: boolean;
  gridSizeMm: number;
  showMargins: boolean;
  thresholdMm: number;
  extraGuides?: ManualGuide[];
}

export interface SnapResult {
  delta: Point;
  guides: SnapGuide[];
  distances: DistanceBadge[];
  snappedX: boolean;
  snappedY: boolean;
}

interface CandidateLine {
  pos: number;
  start: number;
  end: number;
  kind: SnapGuide['kind'];
  priority: number;
}

function movingLines(box: Rect, axis: 'x' | 'y'): { offset: number; start: number; end: number }[] {
  if (axis === 'x') {
    return [
      { offset: box.x, start: box.y, end: box.y + box.height },
      { offset: box.x + box.width / 2, start: box.y, end: box.y + box.height },
      { offset: box.x + box.width, start: box.y, end: box.y + box.height },
    ];
  }
  return [
    { offset: box.y, start: box.x, end: box.x + box.width },
    { offset: box.y + box.height / 2, start: box.x, end: box.x + box.width },
    { offset: box.y + box.height, start: box.x, end: box.x + box.width },
  ];
}

export function computeSnapping(
  movingBox: Rect,
  proposedDelta: Point,
  pageSize: PageSize,
  margins: Margins,
  otherElements: DocElement[],
  options: SnapOptions,
): SnapResult {
  if (!options.enabled) {
    return { delta: proposedDelta, guides: [], distances: [], snappedX: false, snappedY: false };
  }

  const moved: Rect = { ...movingBox, x: movingBox.x + proposedDelta.x, y: movingBox.y + proposedDelta.y };
  const others = otherElements.map(getElementAABB);
  const guides: SnapGuide[] = [];
  const distances: DistanceBadge[] = [];
  let dx = proposedDelta.x;
  let dy = proposedDelta.y;

  const resolveAxis = (axis: 'x' | 'y'): number => {
    const candidates: CandidateLine[] = [];
    const pageLen = axis === 'x' ? pageSize.widthMm : pageSize.heightMm;
    const marginStart = axis === 'x' ? margins.left : margins.top;
    const marginEnd = axis === 'x' ? pageSize.widthMm - margins.right : pageSize.heightMm - margins.bottom;

    candidates.push({ pos: 0, start: 0, end: pageLen, kind: 'page', priority: 1 });
    candidates.push({ pos: pageLen / 2, start: 0, end: pageLen, kind: 'center', priority: 2 });
    candidates.push({ pos: pageLen, start: 0, end: pageLen, kind: 'page', priority: 1 });
    if (options.showMargins) {
      candidates.push({ pos: marginStart, start: 0, end: pageLen, kind: 'margin', priority: 3 });
      candidates.push({ pos: marginEnd, start: 0, end: pageLen, kind: 'margin', priority: 3 });
    }
    for (const g of options.extraGuides ?? []) {
      if (g.axis === axis && g.positionMm >= 0 && g.positionMm <= pageLen) {
        candidates.push({ pos: g.positionMm, start: 0, end: pageLen, kind: 'margin', priority: 4 });
      }
    }
    for (const b of others) {
      const posStart = axis === 'x' ? b.x : b.y;
      const size = axis === 'x' ? b.width : b.height;
      const spanStart = axis === 'x' ? b.y : b.x;
      const spanEnd = axis === 'x' ? b.y + b.height : b.x + b.width;
      candidates.push({ pos: posStart, start: spanStart, end: spanEnd, kind: 'element', priority: 4 });
      candidates.push({ pos: posStart + size / 2, start: spanStart, end: spanEnd, kind: 'center', priority: 4 });
      candidates.push({ pos: posStart + size, start: spanStart, end: spanEnd, kind: 'element', priority: 4 });
    }

    const mLines = movingLines(moved, axis);
    let best: { adj: number; diff: number; m: (typeof mLines)[0]; c: CandidateLine } | null = null;

    for (const m of mLines) {
      for (const c of candidates) {
        const diff = c.pos - m.offset;
        if (Math.abs(diff) <= options.thresholdMm) {
          if (!best || Math.abs(diff) < Math.abs(best.diff) || (Math.abs(diff) === Math.abs(best.diff) && c.priority > best.c.priority)) {
            best = { adj: diff, diff, m, c };
          }
        }
      }
    }

    let adjustment = 0;
    if (best) {
      adjustment = best.adj;
      guides.push({
        axis,
        positionMm: best.c.pos,
        startMm: Math.min(best.c.start, best.m.start),
        endMm: Math.max(best.c.end, best.m.end),
        kind: best.c.kind,
      });
    } else if (options.snapToGrid && options.gridSizeMm > 0) {
      const g = options.gridSizeMm;
      const targetX = axis === 'x' ? moved.x : moved.y;
      const snapped = Math.round(targetX / g) * g;
      const diff = snapped - targetX;
      if (Math.abs(diff) <= options.thresholdMm * 1.5) {
        adjustment = diff;
        guides.push({ axis, positionMm: snapped, startMm: 0, endMm: pageLen, kind: 'grid' });
      }
    }

    // Equal-spacing distance badges between nearest neighbor on each side
    const mStart = (axis === 'x' ? moved.x : moved.y) + adjustment;
    const mSize = axis === 'x' ? moved.width : moved.height;
    const mEnd = mStart + mSize;
    const mCenter = mStart + mSize / 2;
    const mCross = axis === 'x' ? moved.y + moved.height / 2 : moved.x + moved.width / 2;

    let before: Rect | null = null;
    let after: Rect | null = null;
    let beforeGap = Infinity;
    let afterGap = Infinity;
    for (const b of others) {
      const bStart = axis === 'x' ? b.x : b.y;
      const bEnd = axis === 'x' ? b.x + b.width : b.y + b.height;
      const bCenter = (bStart + bEnd) / 2;
      if (bEnd <= mStart + 0.05 && mStart - bEnd < beforeGap) {
        beforeGap = mStart - bEnd;
        before = b;
      } else if (bStart >= mEnd - 0.05 && bStart - mEnd < afterGap) {
        afterGap = bStart - mEnd;
        after = b;
      } else if (Math.abs(bCenter - mCenter) < 0.3 && Math.abs(bStart - mStart) > 1) {
        // overlap horizontally; vertical neighbor handled in other axis
      }
    }
    if (before && beforeGap < 60) {
      const bEnd = axis === 'x' ? before.x + before.width : before.y + before.height;
      distances.push({ axis, fromMm: bEnd, toMm: mStart, atMm: mCross, distanceMm: Math.round(beforeGap * 10) / 10 });
    }
    if (after && afterGap < 60) {
      const aStart = axis === 'x' ? after.x : after.y;
      distances.push({ axis, fromMm: mEnd, toMm: aStart, atMm: mCross, distanceMm: Math.round(afterGap * 10) / 10 });
    }
    return adjustment;
  };

  const adjX = resolveAxis('x');
  const adjY = resolveAxis('y');
  dx += adjX;
  dy += adjY;

  return {
    delta: { x: dx, y: dy },
    guides,
    distances,
    snappedX: adjX !== 0,
    snappedY: adjY !== 0,
  };
}
