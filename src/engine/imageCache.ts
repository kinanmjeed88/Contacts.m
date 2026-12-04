import type { AssetRecord, DocumentProject } from '../core/types';

/**
 * Platform-agnostic drawable image accepted by CanvasRenderingContext2D.
 * Browser HTMLImageElement satisfies this directly; non-DOM runtimes (Node tests) adapt at their boundary.
 */
export type DrawableImage = CanvasImageSource & { readonly width: number; readonly height: number };

export interface ImageResolver {
  get(asset: AssetRecord): DrawableImage | undefined;
}

export function resolveAssetUrl(src: string): string {
  if (/^(data:|blob:|https?:)/i.test(src)) return src;
  if (typeof document !== 'undefined') {
    const base = document.querySelector('base')?.href ?? document.baseURI;
    try {
      const clean = src.replace(/^\.?\//, '');
      const baseUrl = new URL(base);
      if (!baseUrl.pathname.endsWith('/')) baseUrl.pathname += '/';
      return new URL(clean, baseUrl).href;
    } catch {
      return src;
    }
  }
  return src.replace(/^\.?\//, '');
}

/**
 * Browser image cache with reference-bounded LRU eviction to avoid unbounded memory growth
 * when working with large scanned documents and imported high-resolution stamps.
 */
export class BrowserImageCache implements ImageResolver {
  private cache = new Map<string, HTMLImageElement>();
  private pending = new Map<string, Promise<HTMLImageElement | null>>();
  private listeners = new Set<() => void>();
  private readonly maxEntries: number;

  constructor(maxEntries = 96) {
    this.maxEntries = maxEntries;
  }

  onInvalidate(listener: () => void): () => void {
    this.listeners.add(listener);
    return () => this.listeners.delete(listener);
  }

  private notify() {
    for (const fn of this.listeners) fn();
  }

  private touch(id: string, img: HTMLImageElement) {
    this.cache.delete(id);
    this.cache.set(id, img);
    while (this.cache.size > this.maxEntries) {
      const oldest = this.cache.keys().next().value as string | undefined;
      if (!oldest) break;
      this.cache.delete(oldest);
    }
  }

  get(asset: AssetRecord): HTMLImageElement | undefined {
    const existing = this.cache.get(asset.id);
    if (existing && existing.complete && existing.naturalWidth > 0) {
      this.touch(asset.id, existing);
      return existing;
    }
    if (!this.pending.has(asset.id)) {
      void this.load(asset);
    }
    return undefined;
  }

  peek(asset: AssetRecord): HTMLImageElement | undefined {
    const img = this.cache.get(asset.id);
    return img && img.complete && img.naturalWidth > 0 ? img : undefined;
  }

  load(asset: AssetRecord): Promise<HTMLImageElement | null> {
    const cached = this.peek(asset);
    if (cached) return Promise.resolve(cached);
    const inflight = this.pending.get(asset.id);
    if (inflight) return inflight;

    const p = new Promise<HTMLImageElement | null>((resolve) => {
      if (typeof Image === 'undefined') {
        resolve(null);
        return;
      }
      const img = new Image();
      img.decoding = 'async';
      if (!asset.src.startsWith('data:') && !asset.src.startsWith('blob:')) {
        img.crossOrigin = 'anonymous';
      }
      img.onload = () => {
        this.touch(asset.id, img);
        this.pending.delete(asset.id);
        this.notify();
        resolve(img);
      };
      img.onerror = () => {
        this.pending.delete(asset.id);
        console.warn(`تعذر تحميل الأصل: ${asset.name}`);
        resolve(null);
      };
      img.src = resolveAssetUrl(asset.src);
    });
    this.pending.set(asset.id, p);
    return p;
  }

  async preload(project: DocumentProject): Promise<void> {
    const needed = new Set<string>();
    for (const page of project.pages) {
      if (page.backgroundAssetId) needed.add(page.backgroundAssetId);
      for (const el of page.elements) {
        if (el.type === 'image' && (el.visible || el.includeInExport)) needed.add(el.assetId);
      }
    }
    await Promise.allSettled(
      [...needed]
        .map((id) => project.assets[id])
        .filter((a): a is AssetRecord => Boolean(a))
        .map((a) => this.load(a)),
    );
  }

  evict(assetId: string) {
    this.cache.delete(assetId);
    this.pending.delete(assetId);
  }

  clear() {
    this.cache.clear();
    this.pending.clear();
  }
}

export const browserImageCache = new BrowserImageCache();
