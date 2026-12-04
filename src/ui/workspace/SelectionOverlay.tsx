import type { PointerEvent as ReactPointerEvent } from 'react';
import type { DocElement, ManualGuide, Page } from '../../core/types';
import { getElementAABB, getElementCorners, ALL_HANDLES, type Rect, type ResizeHandle } from '../../engine/geometry';
import type { DistanceBadge, SnapGuide } from '../../engine/snapping';

export type HandleTarget =
  | { kind: 'resize'; handle: ResizeHandle }
  | { kind: 'rotate' };

interface Props {
  page: Page;
  pxPerMm: number;
  zoom: number;
  selected: DocElement[];
  selectionBounds: Rect | null;
  showGrid: boolean;
  gridSizeMm: number;
  showMargins: boolean;
  guides: SnapGuide[];
  distances: DistanceBadge[];
  marquee: Rect | null;
  editingTextId: string | null;
  onHandleDown: (target: HandleTarget, e: ReactPointerEvent) => void;
  onGuideDown: (guide: ManualGuide, e: ReactPointerEvent) => void;
  onGuideRemove: (id: string) => void;
}

const HANDLE_CURSOR: Record<ResizeHandle, string> = {
  nw: 'nwse-resize', se: 'nwse-resize', ne: 'nesw-resize', sw: 'nesw-resize',
  n: 'ns-resize', s: 'ns-resize', e: 'ew-resize', w: 'ew-resize',
};

export function SelectionOverlay({
  page,
  pxPerMm,
  zoom,
  selected,
  selectionBounds,
  showGrid,
  gridSizeMm,
  showMargins,
  guides,
  distances,
  marquee,
  editingTextId,
  onHandleDown,
  onGuideDown,
  onGuideRemove,
}: Props) {
  const W = page.size.widthMm * pxPerMm;
  const H = page.size.heightMm * pxPerMm;
  const inv = 1 / Math.max(0.05, zoom);
  const stroke = 1.4 * inv;
  const hs = 4.2 * inv; // handle half-size in screen px converted to stage px

  const single = selected.length === 1 ? selected[0] : null;
  const useRotation = Boolean(single && single.rotation);
  const box: Rect | null = single ? { x: single.x, y: single.y, width: single.width, height: single.height } : selectionBounds;
  const rot = single ? single.rotation : 0;
  const allLocked = selected.length > 0 && selected.every((el) => el.locked);
  const selColor = allLocked ? '#f59e0b' : '#0ea5e9';

  const gridLines: React.ReactNode[] = [];
  if (showGrid && gridSizeMm > 0) {
    const stepPx = gridSizeMm * pxPerMm;
    if (stepPx >= 5) {
      for (let x = gridSizeMm; x < page.size.widthMm - 1e-6; x += gridSizeMm) {
        gridLines.push(<line key={`gx${x}`} x1={x * pxPerMm} y1={0} x2={x * pxPerMm} y2={H} stroke="rgba(100,116,139,0.28)" strokeWidth={0.8 * inv} />);
      }
      for (let y = gridSizeMm; y < page.size.heightMm - 1e-6; y += gridSizeMm) {
        gridLines.push(<line key={`gy${y}`} x1={0} y1={y * pxPerMm} x2={W} y2={y * pxPerMm} stroke="rgba(100,116,139,0.28)" strokeWidth={0.8 * inv} />);
      }
    }
  }

  const m = page.margins;
  const handlePoints: { handle: ResizeHandle; x: number; y: number }[] = [];
  let center = { x: 0, y: 0 };
  let rotatePt = { x: 0, y: 0 };
  let topMid = { x: 0, y: 0 };

  if (box && !editingTextId) {
    center = { x: (box.x + box.width / 2) * pxPerMm, y: (box.y + box.height / 2) * pxPerMm };
    if (useRotation) {
      const corners = getElementCorners(box, rot).map((c) => ({ x: c.x * pxPerMm, y: c.y * pxPerMm }));
      // getElementCorners order: nw, ne, se, sw
      const mid = (a: { x: number; y: number }, b: { x: number; y: number }) => ({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 });
      const map: Record<ResizeHandle, { x: number; y: number }> = {
        nw: corners[0], ne: corners[1], se: corners[2], sw: corners[3],
        n: mid(corners[0], corners[1]), e: mid(corners[1], corners[2]),
        s: mid(corners[2], corners[3]), w: mid(corners[3], corners[0]),
      };
      for (const h of ALL_HANDLES) handlePoints.push({ handle: h, ...map[h] });
      topMid = map.n;
    } else {
      const x0 = box.x * pxPerMm;
      const y0 = box.y * pxPerMm;
      const x1 = (box.x + box.width) * pxPerMm;
      const y1 = (box.y + box.height) * pxPerMm;
      const xm = (x0 + x1) / 2;
      const ym = (y0 + y1) / 2;
      const map: Record<ResizeHandle, { x: number; y: number }> = {
        nw: { x: x0, y: y0 }, n: { x: xm, y: y0 }, ne: { x: x1, y: y0 },
        w: { x: x0, y: ym }, e: { x: x1, y: ym },
        sw: { x: x0, y: y1 }, s: { x: xm, y: y1 }, se: { x: x1, y: y1 },
      };
      for (const h of ALL_HANDLES) handlePoints.push({ handle: h, ...map[h] });
      topMid = map.n;
    }
    const rad = ((rot - 90) * Math.PI) / 180;
    const stemLen = 22 * inv;
    rotatePt = { x: topMid.x + Math.cos(rad) * stemLen, y: topMid.y + Math.sin(rad) * stemLen };
  }

  return (
    <svg className="page-overlay-svg" width={W} height={H} viewBox={`0 0 ${W} ${H}`}>
      <defs>
        <clipPath id="page-bounds-clip">
          <rect x={0} y={0} width={W} height={H} />
        </clipPath>
      </defs>

      <g clipPath="url(#page-bounds-clip)">
        {gridLines}
        {showMargins && (
          <rect
            x={m.left * pxPerMm}
            y={m.top * pxPerMm}
            width={Math.max(0, (page.size.widthMm - m.left - m.right) * pxPerMm)}
            height={Math.max(0, (page.size.heightMm - m.top - m.bottom) * pxPerMm)}
            fill="none"
            stroke="rgba(244, 114, 182, 0.45)"
            strokeWidth={1 * inv}
            strokeDasharray={`${5 * inv} ${4 * inv}`}
          />
        )}
      </g>

      {/* Persistent manual guides */}
      {(page.guides ?? []).map((g) => {
        const isX = g.axis === 'x';
        const pos = g.positionMm * pxPerMm;
        return (
          <g
            key={g.id}
            style={{ pointerEvents: 'auto', cursor: isX ? 'col-resize' : 'row-resize' }}
            onPointerDown={(e) => {
              e.stopPropagation();
              onGuideDown(g, e);
            }}
            onDoubleClick={(e) => {
              e.stopPropagation();
              onGuideRemove(g.id);
            }}
          >
            {isX ? (
              <>
                <line x1={pos} y1={-2000} x2={pos} y2={H + 2000} stroke="#06b6d4" strokeWidth={1.2 * inv} strokeDasharray={`${6 * inv} ${4 * inv}`} />
                <line x1={pos} y1={-40} x2={pos} y2={H + 40} stroke="transparent" strokeWidth={8 * inv} />
              </>
            ) : (
              <>
                <line x1={-2000} y1={pos} x2={W + 2000} y2={pos} stroke="#06b6d4" strokeWidth={1.2 * inv} strokeDasharray={`${6 * inv} ${4 * inv}`} />
                <line x1={-40} y1={pos} x2={W + 40} y2={pos} stroke="transparent" strokeWidth={8 * inv} />
              </>
            )}
          </g>
        );
      })}

      {/* Live smart snap guides */}
      {guides.map((g, i) =>
        g.axis === 'x' ? (
          <line
            key={`sg${i}`}
            x1={g.positionMm * pxPerMm}
            y1={Math.min(-8, g.startMm * pxPerMm - 8 * inv)}
            x2={g.positionMm * pxPerMm}
            y2={Math.max(H + 8, g.endMm * pxPerMm + 8 * inv)}
            stroke={g.kind === 'center' ? '#e11d48' : '#d946ef'}
            strokeWidth={1.2 * inv}
          />
        ) : (
          <line
            key={`sg${i}`}
            x1={Math.min(-8, g.startMm * pxPerMm - 8 * inv)}
            y1={g.positionMm * pxPerMm}
            x2={Math.max(W + 8, g.endMm * pxPerMm + 8 * inv)}
            y2={g.positionMm * pxPerMm}
            stroke={g.kind === 'center' ? '#e11d48' : '#d946ef'}
            strokeWidth={1.2 * inv}
          />
        ),
      )}

      {/* Multi-selection individual outlines */}
      {selected.length > 1 &&
        selected.map((el) => {
          const a = getElementAABB(el);
          return (
            <rect
              key={el.id}
              x={a.x * pxPerMm}
              y={a.y * pxPerMm}
              width={a.width * pxPerMm}
              height={a.height * pxPerMm}
              fill="none"
              stroke="rgba(14,165,233,0.55)"
              strokeWidth={1 * inv}
              strokeDasharray={`${3 * inv} ${3 * inv}`}
            />
          );
        })}

      {/* Selection frame, handles and rotation */}
      {box && !editingTextId && (
        <g transform={rot ? `rotate(${rot} ${center.x} ${center.y})` : undefined}>
          <rect
            x={box.x * pxPerMm}
            y={box.y * pxPerMm}
            width={Math.max(0.5, box.width * pxPerMm)}
            height={Math.max(0.5, box.height * pxPerMm)}
            fill={allLocked ? 'rgba(245,158,11,0.06)' : 'none'}
            stroke={selColor}
            strokeWidth={stroke}
          />
          {!allLocked && (
            <>
              <line x1={topMid.x} y1={topMid.y} x2={rotatePt.x} y2={rotatePt.y} stroke={selColor} strokeWidth={stroke} />
              <circle
                cx={rotatePt.x}
                cy={rotatePt.y}
                r={5 * inv}
                fill="#fff"
                stroke={selColor}
                strokeWidth={1.6 * inv}
                style={{ pointerEvents: 'auto', cursor: 'grab' }}
                onPointerDown={(e) => {
                  e.stopPropagation();
                  onHandleDown({ kind: 'rotate' }, e);
                }}
              />
              {handlePoints.map(({ handle, x, y }) => {
                const corner = handle.length === 2;
                return (
                  <rect
                    key={handle}
                    x={x - hs}
                    y={y - hs}
                    width={hs * 2}
                    height={hs * 2}
                    rx={corner ? 1 * inv : hs}
                    fill="#ffffff"
                    stroke={selColor}
                    strokeWidth={1.4 * inv}
                    style={{ pointerEvents: 'auto', cursor: HANDLE_CURSOR[handle] }}
                    onPointerDown={(e) => {
                      e.stopPropagation();
                      onHandleDown({ kind: 'resize', handle }, e);
                    }}
                  />
                );
              })}
            </>
          )}
          {!allLocked && (
            <PillLabel
              x={(box.x + box.width / 2) * pxPerMm}
              y={(box.y + box.height) * pxPerMm + 22 * inv}
              text={`${box.width.toFixed(1)} × ${box.height.toFixed(1)} مم`}
              inv={inv}
            />
          )}
        </g>
      )}

      {/* Spacing / equal-distance indicators */}
      {distances.map((d, i) => {
        const label = `${d.distanceMm.toFixed(1)} مم`;
        if (d.axis === 'x') {
          const y = d.atMm * pxPerMm;
          const x1 = d.fromMm * pxPerMm;
          const x2 = d.toMm * pxPerMm;
          return (
            <g key={`d${i}`}>
              <line x1={x1} y1={y} x2={x2} y2={y} stroke="#e11d48" strokeWidth={1 * inv} />
              <line x1={x1} y1={y - 4 * inv} x2={x1} y2={y + 4 * inv} stroke="#e11d48" strokeWidth={1 * inv} />
              <line x1={x2} y1={y - 4 * inv} x2={x2} y2={y + 4 * inv} stroke="#e11d48" strokeWidth={1 * inv} />
              <PillLabel x={(x1 + x2) / 2} y={y - 6 * inv} text={label} inv={inv} />
            </g>
          );
        }
        const x = d.atMm * pxPerMm;
        const y1 = d.fromMm * pxPerMm;
        const y2 = d.toMm * pxPerMm;
        return (
          <g key={`d${i}`}>
            <line x1={x} y1={y1} x2={x} y2={y2} stroke="#e11d48" strokeWidth={1 * inv} />
            <line x1={x - 4 * inv} y1={y1} x2={x + 4 * inv} y2={y1} stroke="#e11d48" strokeWidth={1 * inv} />
            <line x1={x - 4 * inv} y1={y2} x2={x + 4 * inv} y2={y2} stroke="#e11d48" strokeWidth={1 * inv} />
            <PillLabel x={x + 8 * inv} y={(y1 + y2) / 2} text={label} inv={inv} anchor="start" />
          </g>
        );
      })}

      {/* Rubber-band marquee selection */}
      {marquee && (
        <rect
          x={marquee.x * pxPerMm}
          y={marquee.y * pxPerMm}
          width={marquee.width * pxPerMm}
          height={marquee.height * pxPerMm}
          fill="rgba(14,165,233,0.12)"
          stroke="#0ea5e9"
          strokeWidth={1 * inv}
          strokeDasharray={`${4 * inv} ${3 * inv}`}
        />
      )}
    </svg>
  );
}

function PillLabel({ x, y, text, inv, anchor = 'middle' }: { x: number; y: number; text: string; inv: number; anchor?: 'middle' | 'start' }) {
  const w = text.length * 6.2 * inv + 10 * inv;
  const h = 16 * inv;
  const left = anchor === 'middle' ? x - w / 2 : x;
  return (
    <g>
      <rect x={left} y={y - h} width={w} height={h} rx={4 * inv} fill="#be123c" />
      <text x={anchor === 'middle' ? x : left + w / 2} y={y - 4.5 * inv} textAnchor="middle" fill="#fff" fontSize={10 * inv} fontFamily="Tajawal, sans-serif">
        {text}
      </text>
    </g>
  );
}
