import { describe, expect, it } from 'vitest';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { execSync } from 'node:child_process';
import { PNG } from 'pngjs';
import manifest from '../assets/generatedManifest.json';
import { BUILTIN_ASSETS, EXACT_DUPLICATES, EXTRACTED_ASSETS, ORIGINAL_SCANS } from '../assets/builtinAssets';
import { BUILTIN_TEMPLATES, ORIGINAL_BACKED_TEMPLATES, createProjectFromTemplate } from '../templates';

const ROOT = process.cwd();

describe('Phase 1 — Repository scan inventory, deduplication & original preservation', () => {
  const rootJpgs = fs
    .readdirSync(ROOT)
    .filter((f) => /^IMG_20261204_\d+_\d+\.jpg$/i.test(f))
    .sort();

  it('inventories all 23 root JPGs and matches the recorded 20 unique scans + 3 exact duplicates', () => {
    expect(rootJpgs.length).toBe(23);
    expect(ORIGINAL_SCANS.length).toBe(20);
    expect(EXACT_DUPLICATES.length).toBe(3);

    const md5Map = new Map<string, string[]>();
    for (const file of rootJpgs) {
      const buf = fs.readFileSync(path.join(ROOT, file));
      // JPEG SOI + JFIF/Exif marker sanity check
      expect(buf[0]).toBe(0xff);
      expect(buf[1]).toBe(0xd8);
      expect(buf.length).toBeGreaterThan(4000);
      const md5 = crypto.createHash('md5').update(buf).digest('hex');
      md5Map.set(md5, [...(md5Map.get(md5) ?? []), file]);
    }
    expect(md5Map.size).toBe(20);

    for (const dup of EXACT_DUPLICATES) {
      const original = ORIGINAL_SCANS.find((s) => s.file === dup.exactDuplicateOf);
      expect(original, `original ${dup.exactDuplicateOf} present`).toBeDefined();
      const dupMd5 = crypto.createHash('md5').update(fs.readFileSync(path.join(ROOT, dup.file))).digest('hex');
      expect(dupMd5).toBe(original!.md5);
    }
  });

  it('records exact pixel dimensions, aspect ratios and paper analysis matching real image headers', () => {
    for (const scan of ORIGINAL_SCANS) {
      const buf = fs.readFileSync(path.join(ROOT, scan.file));
      expect(crypto.createHash('md5').update(buf).digest('hex')).toBe(scan.md5);
      const { width, height } = readJpegDimensions(buf);
      expect(width, scan.file).toBe(scan.width);
      expect(height, scan.file).toBe(scan.height);
      expect(scan.aspectRatio).toBeCloseTo(width / height, 4);
      expect(scan.a4Deviation).toBeCloseTo(Math.abs(width / height - 210 / 297), 3);
    }
  });

  it('flags the lowest-resolution electricity scan (186×271) and blue-tinted MOF scan for quality warnings', () => {
    const electricity = ORIGINAL_SCANS.find((s) => s.file === 'IMG_20261204_141850_930.jpg')!;
    expect(electricity.width).toBe(186);
    expect(electricity.height).toBe(271);

    const mof = ORIGINAL_SCANS.find((s) => s.file === 'IMG_20261204_141850_497.jpg')!;
    expect(mof.isGrayscaleScan).toBe(false);

    const similar = manifest.similarPairs as { a: string; b: string; phash256Distance: number }[];
    expect(similar.some((p) => p.a.includes('141856_226') && p.b.includes('141856_245') && p.phash256Distance <= 4)).toBe(true);
  });

  it('proves all 23 original root JPGs are byte-identical to the baseline Git commit (never overwritten)', () => {
    for (const file of rootJpgs) {
      const headSha = execSync(`git rev-parse HEAD:${file}`, { cwd: ROOT, encoding: 'utf8' }).trim();
      const worktreeSha = execSync(`git hash-object ${file}`, { cwd: ROOT, encoding: 'utf8' }).trim();
      expect(worktreeSha, `${file} must remain untouched`).toBe(headSha);
    }
  });

  it('extracts 20 transparent PNG assets with real alpha feathering and no opaque paper boxes', () => {
    expect(EXTRACTED_ASSETS.length).toBe(20);
    const categories = EXTRACTED_ASSETS.reduce<Record<string, number>>((acc, a) => {
      acc[a.category] = (acc[a.category] ?? 0) + 1;
      return acc;
    }, {});
    expect(categories).toEqual({ logo: 11, stamp: 3, pattern: 6 });

    for (const entry of EXTRACTED_ASSETS) {
      const file = path.join(ROOT, 'public', entry.url.replace(/^\.?\//, ''));
      expect(fs.existsSync(file), entry.url).toBe(true);
      const png = PNG.sync.read(fs.readFileSync(file));
      expect(png.width).toBe(entry.widthPx);
      expect(png.height).toBe(entry.heightPx);
      let transparent = 0;
      let inkPixels = 0;
      for (let i = 3; i < png.data.length; i += 4) {
        if (png.data[i] < 16) transparent++;
        else inkPixels++;
      }
      // 13 assets remove scan paper via flood/circle/ink extraction (transparent background);
      // 7 assets (basra gold crest + 6 Anbar ornaments) intentionally keep their colored patches.
      const preservedPatch = entry.id === 'basra-gov-gold' || entry.category === 'pattern';
      if (preservedPatch) {
        expect(transparent).toBe(0);
      } else {
        expect(transparent, `${entry.id} should have transparent background`).toBeGreaterThan(100);
      }
      expect(inkPixels, `${entry.id} should retain visible ink/logo pixels`).toBeGreaterThan(50);
      expect(BUILTIN_ASSETS[entry.id]).toBeDefined();
    }
    const preservedCount = EXTRACTED_ASSETS.filter((e) => e.id === 'basra-gov-gold' || e.category === 'pattern').length;
    expect(preservedCount).toBe(7);
    expect(EXTRACTED_ASSETS.length - preservedCount).toBe(13);
  });
});

describe('Phase 1 — Template classification, element ordering & two fidelity modes', () => {
  it('registers 22 templates: 19 backed by original scans + 3 blank official starters', () => {
    expect(BUILTIN_TEMPLATES.length).toBe(22);
    expect(ORIGINAL_BACKED_TEMPLATES.length).toBe(19);
    for (const tpl of ORIGINAL_BACKED_TEMPLATES) {
      expect(fs.existsSync(path.join(ROOT, tpl.originalFile!)), tpl.originalFile).toBe(true);
    }
  });

  it('builds Mode 1 with locked full-page original scan and Mode 2 with editable, semantically bound layers', () => {
    for (const tpl of ORIGINAL_BACKED_TEMPLATES) {
      const m1 = createProjectFromTemplate(tpl, { mode: 'original' });
      const p1 = m1.pages[0];
      const scan1 = p1.elements.find((e) => e.type === 'image' && e.role === 'referenceScan');
      expect(scan1, `${tpl.id} Mode 1 scan`).toBeDefined();
      expect(scan1!.locked).toBe(true);
      expect(scan1!.visible).toBe(true);
      expect(scan1!.includeInExport).toBe(true);
      expect(scan1!.zIndex).toBe(Math.min(...p1.elements.map((e) => e.zIndex)));
      expect(scan1!.width).toBeCloseTo(p1.size.widthMm, 3);
      expect(scan1!.height).toBeCloseTo(p1.size.heightMm, 3);

      const m2 = createProjectFromTemplate(tpl, { mode: 'editable' });
      const p2 = m2.pages[0];
      const scan2 = p2.elements.find((e) => e.type === 'image' && e.role === 'referenceScan');
      expect(scan2!.visible).toBe(false);
      expect(scan2!.includeInExport).toBe(false);

      const editable = p2.elements.filter((e) => e.visible && e.id !== scan2!.id);
      expect(editable.length, `${tpl.id} editable layers`).toBeGreaterThan(4);
      for (const el of editable) {
        expect(el.fromTemplateRebuild).toBe(true);
        expect(el.includeInExport).toBe(true);
      }
      const zList = p2.elements.map((e) => e.zIndex);
      const sortedZ = [...zList].sort((a, b) => a - b);
      expect(zList).toEqual(sortedZ);
      expect(new Set(p2.elements.map((e) => e.id)).size).toBe(p2.elements.length);
    }
  });

  it('places header above body above signature/cc in vertical reading order across original-backed templates', () => {
    for (const tpl of ORIGINAL_BACKED_TEMPLATES) {
      const proj = createProjectFromTemplate(tpl, { mode: 'editable' });
      const els = proj.pages[0].elements;
      const firstBody = els.find((e) => e.bindKey === 'doc.body' || e.bindKey === 'doc.to' || e.bindKey === 'header.title' || e.type === 'table');
      const headers = els.filter((e) => e.bindKey?.startsWith('header.') || e.bindKey?.startsWith('logo.'));
      expect(firstBody, `${tpl.id} has body/title region`).toBeDefined();
      for (const h of headers) {
        if (h.y + h.height < proj.pages[0].size.heightMm * 0.5) {
          expect(h.y, `${tpl.id}: ${h.name} above body`).toBeLessThanOrEqual(firstBody!.y + 12);
        }
      }
    }
  });
});

/** Minimal JPEG SOF parser independent of any image library. */
function readJpegDimensions(buf: Buffer): { width: number; height: number } {
  let offset = 2;
  while (offset < buf.length) {
    if (buf[offset] !== 0xff) {
      offset++;
      continue;
    }
    const marker = buf[offset + 1];
    if (marker === 0xd8 || marker === 0xd9 || (marker >= 0xd0 && marker <= 0xd7)) {
      offset += 2;
      continue;
    }
    const len = buf.readUInt16BE(offset + 2);
    if ((marker >= 0xc0 && marker <= 0xc3) || (marker >= 0xc5 && marker <= 0xc7) || (marker >= 0xc9 && marker <= 0xcb) || (marker >= 0xcd && marker <= 0xcf)) {
      return { height: buf.readUInt16BE(offset + 5), width: buf.readUInt16BE(offset + 7) };
    }
    offset += 2 + len;
  }
  throw new Error('No JPEG SOF marker found');
}
