import { createRequire } from 'node:module';
import path from 'node:path';
import fs from 'node:fs';
import type { AssetRecord, DocumentProject, Page } from '../core/types';
import { FONT_REGISTRY } from '../fonts/registry';
import type { DrawableImage, ImageResolver } from '../engine/imageCache';
import { renderPage, type RenderResult } from '../engine/renderer';
import { computeExportPixelSize } from '../engine/exportImage';
import { resolveProjectAsset } from '../core/validation';

const require = createRequire(import.meta.url);
 
const napiCanvas = require('@napi-rs/canvas') as typeof import('@napi-rs/canvas');

let fontsRegistered = false;

export function registerNodeFonts(): { registered: number; missing: string[] } {
  if (fontsRegistered) return { registered: 0, missing: [] };
  let registered = 0;
  const missing: string[] = [];
  const fontsDir = path.resolve(process.cwd(), 'tools', 'fonts');
  for (const font of FONT_REGISTRY) {
    for (const file of font.ttfFiles) {
      const full = path.join(fontsDir, file);
      if (fs.existsSync(full)) {
        // Full upstream OFL TTFs whose internal name tables already match font.family.
        // Register WITHOUT an alias so skia groups Regular/Bold/Italic weights under one family
        // (passing an alias overrides weight matching in @napi-rs/canvas).
        napiCanvas.GlobalFonts.registerFromPath(full);
        registered++;
      } else {
        missing.push(file);
      }
    }
  }
  fontsRegistered = true;
  return { registered, missing };
}

export class NodeImageResolver implements ImageResolver {
  private map = new Map<string, DrawableImage>();

  async load(asset: AssetRecord): Promise<DrawableImage | undefined> {
    if (this.map.has(asset.id)) return this.map.get(asset.id);
    try {
      let img: import('@napi-rs/canvas').Image;
      if (asset.src.startsWith('data:')) {
        const base64 = asset.src.slice(asset.src.indexOf(',') + 1);
        img = await napiCanvas.loadImage(Buffer.from(base64, 'base64'));
      } else {
        const clean = asset.src.replace(/^\.?\//, '');
        const full = path.resolve(process.cwd(), 'public', clean);
        img = await napiCanvas.loadImage(full);
      }
      this.map.set(asset.id, img as unknown as DrawableImage);
      return img as unknown as DrawableImage;
    } catch {
      return undefined;
    }
  }

  get(asset: AssetRecord): DrawableImage | undefined {
    return this.map.get(asset.id);
  }

  async preloadAssets(assets: Record<string, AssetRecord>): Promise<void> {
    await Promise.all(Object.values(assets).map((a) => this.load(a)));
  }
}

export interface NodeRenderOutput {
  png: Buffer;
  widthPx: number;
  heightPx: number;
  renderResult: RenderResult;
}

export async function renderProjectPageInNode(
  project: DocumentProject,
  pageIndex = 0,
  dpi = 96,
  resolver?: NodeImageResolver,
): Promise<NodeRenderOutput> {
  registerNodeFonts();
  const page: Page = project.pages[pageIndex];
  if (!page) throw new Error(`Page index ${pageIndex} out of range`);
  const { widthPx, heightPx } = computeExportPixelSize(page, dpi);
  const canvas = napiCanvas.createCanvas(widthPx, heightPx);
  const ctx = canvas.getContext('2d');
  const images = resolver ?? new NodeImageResolver();

  const assets: Record<string, AssetRecord> = {};
  for (const el of page.elements) {
    if (el.type === 'image') {
      const a = resolveProjectAsset(project, el.assetId);
      if (a) {
        assets[a.id] = a;
        await images.load(a);
      }
    }
  }
  if (page.backgroundAssetId) {
    const a = resolveProjectAsset(project, page.backgroundAssetId);
    if (a) {
      assets[a.id] = a;
      await images.load(a);
    }
  }

  const renderResult = renderPage(
    ctx as unknown as CanvasRenderingContext2D,
    page,
    { pxPerMm: dpi / 25.4, images, forExport: true, imageSmoothingQuality: 'high' },
    assets,
  );
  return { png: canvas.toBuffer('image/png'), widthPx, heightPx, renderResult };
}
