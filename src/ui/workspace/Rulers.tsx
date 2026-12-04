import { useEffect, useRef } from 'react';
import type { Page } from '../../core/types';
import { pxPerMmAtZoom } from '../../core/units';
import type { ViewportState } from '../../engine/viewport';

interface RulerProps {
  page: Page;
  viewport: ViewportState;
  width: number;
  height: number;
  cursorMm: { x: number; y: number } | null;
  onStartGuide: (axis: 'x' | 'y', clientX: number, clientY: number) => void;
}

const STEPS = [1, 2, 5, 10, 20, 25, 50, 100];

export function Rulers({ page, viewport, width, height, cursorMm, onStartGuide }: RulerProps) {
  const hRef = useRef<HTMLCanvasElement>(null);
  const vRef = useRef<HTMLCanvasElement>(null);
  const ppm = pxPerMmAtZoom(viewport.zoom);
  const dpr = typeof window !== 'undefined' ? Math.min(2, window.devicePixelRatio || 1) : 1;

  const minorMm = STEPS.find((s) => s * ppm >= 7) ?? 100;
  const majorMm = minorMm * (minorMm === 25 ? 2 : minorMm === 2 || minorMm === 20 ? 5 : 5);
  const labelStepMm = STEPS.find((s) => s * ppm >= 46) ?? 100;

  useEffect(() => {
    const style = getComputedStyle(document.documentElement);
    const line = style.getPropertyValue('--border-strong').trim() || '#334869';
    const text = style.getPropertyValue('--text-muted').trim() || '#94a3b8';
    const accent = style.getPropertyValue('--accent').trim() || '#0ea5e9';

    const draw = (
      canvas: HTMLCanvasElement | null,
      axis: 'x' | 'y',
      cssLen: number,
      pan: number,
      pageLenMm: number,
      marginStart: number,
      marginEnd: number,
      cursor: number | null,
    ) => {
      if (!canvas) return;
      const thick = 22;
      canvas.width = Math.max(1, Math.round(cssLen * dpr));
      canvas.height = Math.round(thick * dpr);
      canvas.style.width = `${cssLen}px`;
      canvas.style.height = `${thick}px`;
      const ctx = canvas.getContext('2d');
      if (!ctx) return;
      ctx.scale(dpr, dpr);
      ctx.clearRect(0, 0, cssLen, thick);
      ctx.font = '9px Tajawal, sans-serif';
      ctx.textBaseline = 'alphabetic';
      ctx.direction = 'ltr';

      // Margin shading inside page span
      ctx.fillStyle = 'rgba(148, 163, 184, 0.10)';
      const p0 = pan;
      const p1 = pan + pageLenMm * ppm;
      const m0 = pan + marginStart * ppm;
      const m1 = pan + marginEnd * ppm;
      const fillSpan = (a: number, b: number) => {
        const s = Math.max(0, a);
        const e = Math.min(cssLen, b);
        if (e <= s) return;
        if (axis === 'x') ctx.fillRect(s, 0, e - s, thick);
        else ctx.fillRect(0, s, thick, e - s);
      };
      fillSpan(p0, m0);
      fillSpan(m1, p1);

      const startMm = Math.floor(-pan / ppm / minorMm) * minorMm;
      const endMm = (cssLen - pan) / ppm;
      ctx.strokeStyle = line;
      ctx.fillStyle = text;
      ctx.lineWidth = 1;
      ctx.beginPath();
      for (let mm = startMm; mm <= endMm; mm += minorMm) {
        const rounded = Math.round(mm * 1000) / 1000;
        if (rounded < -1e-6 || rounded > pageLenMm + 1e-6) continue;
        const px = Math.round(pan + rounded * ppm) + 0.5;
        if (px < 0 || px > cssLen) continue;
        const isMajor = Math.abs(rounded / majorMm - Math.round(rounded / majorMm)) < 1e-6;
        const isLabel = Math.abs(rounded / labelStepMm - Math.round(rounded / labelStepMm)) < 1e-6;
        const tick = isLabel ? 10 : isMajor ? 7 : 4;
        if (axis === 'x') {
          ctx.moveTo(px, thick);
          ctx.lineTo(px, thick - tick);
          if (isLabel) ctx.fillText(String(Math.round(rounded)), px + 2, 10);
        } else {
          ctx.moveTo(thick, px);
          ctx.lineTo(thick - tick, px);
          if (isLabel) {
            ctx.save();
            ctx.translate(10, px - 2);
            ctx.rotate(-Math.PI / 2);
            ctx.fillText(String(Math.round(rounded)), 0, 0);
            ctx.restore();
          }
        }
      }
      ctx.stroke();

      if (cursor !== null && cursor >= 0 && cursor <= pageLenMm) {
        const cpx = pan + cursor * ppm;
        ctx.fillStyle = accent;
        if (axis === 'x' && cpx >= 0 && cpx <= cssLen) {
          ctx.beginPath();
          ctx.moveTo(cpx - 4, 0);
          ctx.lineTo(cpx + 4, 0);
          ctx.lineTo(cpx, 6);
          ctx.closePath();
          ctx.fill();
        } else if (axis === 'y' && cpx >= 0 && cpx <= cssLen) {
          ctx.beginPath();
          ctx.moveTo(0, cpx - 4);
          ctx.lineTo(0, cpx + 4);
          ctx.lineTo(6, cpx);
          ctx.closePath();
          ctx.fill();
        }
      }
    };

    draw(hRef.current, 'x', Math.max(0, width - 22), viewport.panX - 22, page.size.widthMm, page.margins.left, page.size.widthMm - page.margins.right, cursorMm?.x ?? null);
    draw(vRef.current, 'y', Math.max(0, height - 22), viewport.panY - 22, page.size.heightMm, page.margins.top, page.size.heightMm - page.margins.bottom, cursorMm?.y ?? null);
  }, [page, viewport, width, height, cursorMm, ppm, dpr, minorMm, majorMm, labelStepMm]);

  return (
    <>
      <div className="ruler-corner" title="الوحدات: مليمتر (مم) — اسحب من المسطرة لإضافة خط إرشاد" />
      <div
        className="ruler-h"
        onPointerDown={(e) => {
          e.preventDefault();
          onStartGuide('x', e.clientX, e.clientY);
        }}
        style={{ cursor: 'row-resize' }}
        title="اسحب لأسفل لإضافة خط إرشاد أفقي"
      >
        <canvas ref={hRef} />
      </div>
      <div
        className="ruler-v"
        onPointerDown={(e) => {
          e.preventDefault();
          onStartGuide('y', e.clientX, e.clientY);
        }}
        style={{ cursor: 'col-resize' }}
        title="اسحب لليمين لإضافة خط إرشاد عمودي"
      >
        <canvas ref={vRef} />
      </div>
    </>
  );
}
