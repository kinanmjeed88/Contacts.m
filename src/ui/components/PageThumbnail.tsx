import { useEffect, useRef, useState } from 'react';
import type { AssetRecord, Page } from '../../core/types';
import { browserImageCache } from '../../engine/imageCache';
import { renderPage } from '../../engine/renderer';

interface Props {
  page: Page;
  assets: Record<string, AssetRecord>;
  maxWidthPx?: number;
  forExport?: boolean;
  className?: string;
}

/** Lightweight live thumbnail rendered by the exact same shared renderer. */
export function PageThumbnail({ page, assets, maxWidthPx = 160, forExport = true, className }: Props) {
  const ref = useRef<HTMLCanvasElement>(null);
  const [tick, setTick] = useState(0);

  useEffect(() => browserImageCache.onInvalidate(() => setTick((t) => t + 1)), []);

  const pxPerMm = Math.min(maxWidthPx / Math.max(1, page.size.widthMm), (maxWidthPx * 1.42) / Math.max(1, page.size.heightMm));

  useEffect(() => {
    const canvas = ref.current;
    if (!canvas) return;
    const W = Math.max(1, Math.round(page.size.widthMm * pxPerMm));
    const H = Math.max(1, Math.round(page.size.heightMm * pxPerMm));
    canvas.width = W;
    canvas.height = H;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    renderPage(ctx, page, { pxPerMm, images: browserImageCache, forExport, imageSmoothingQuality: 'medium' }, assets);
  }, [page, assets, pxPerMm, forExport, tick]);

  return <canvas ref={ref} className={className} aria-label={`معاينة ${page.name}`} />;
}
