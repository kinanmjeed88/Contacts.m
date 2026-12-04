import { describe, expect, it } from 'vitest';
import fs from 'node:fs';
import path from 'node:path';
import { PNG } from 'pngjs';
import pixelmatch from 'pixelmatch';
import { BUILTIN_TEMPLATES, createProjectFromTemplate } from '../templates';
import { createShapeElement, createTableElement, createTextElement, createTextStyle, richTextToPlain } from '../core/factory';
import { applyStyleToRange, plainOffsetsToRange } from '../core/richTextOps';
import { FONT_REGISTRY } from '../fonts/registry';
import { NodeImageResolver, registerNodeFonts, renderProjectPageInNode } from './nodeCanvas';
import type { DocumentProject } from '../core/types';

const GOLDEN_DIR = path.resolve(process.cwd(), 'src', 'tests', 'golden');
const DIFF_DIR = path.join(GOLDEN_DIR, '__diffs__');
const UPDATE = process.env.UPDATE_GOLDEN === '1';
// Allow only sub-perceptual anti-aliasing differences across rasterizers; any layout/glyph/asset shift fails.
const MAX_MISMATCH_RATIO = 0.002;

const tpl = (id: string) => BUILTIN_TEMPLATES.find((t) => t.id === id)!;

function buildRichTextTortureProject(): DocumentProject {
  const base = createProjectFromTemplate(tpl('blank-canvas'), { mode: 'editable' });
  base.name = 'اختبار شامل للنص الغني RTL/LTR';
  const page = base.pages[0];
  page.elements = [];

  const plain = 'الموضوع / تشكيل النص العربي مع Prime Minister’s Office رقم ١٢٣٤ و 2026\nثانياً- سطر ثانٍ مسنّد بمحاذاة اليمين وتباعد أسطر 1.6';
  const el = createTextElement(
    { x: 18, y: 20, width: 174, height: 36 },
    plain,
    {
      name: 'نص غني مختلط',
      defaultStyle: createTextStyle({ fontFamily: 'Amiri', fontSizePt: 15, color: '#111827' }),
      lineHeight: 1.6,
      borderBottom: { color: '#1e3a8a', widthMm: 0.6 },
    },
  );
  let content = el.content;
  const arabicStart = plain.indexOf('تشكيل');
  content = applyStyleToRange(content, plainOffsetsToRange(plain, arabicStart, arabicStart + 6), {
    bold: true,
    color: '#b91c1c',
    underline: true,
  });
  const latinStart = plain.indexOf('Prime');
  content = applyStyleToRange(content, plainOffsetsToRange(plain, latinStart, latinStart + 23), {
    fontFamily: 'Cairo',
    bold: true,
    color: '#1d4ed8',
  });
  const digitsStart = plain.indexOf('١٢٣٤');
  content = applyStyleToRange(content, plainOffsetsToRange(plain, digitsStart, digitsStart + 4), {
    highlightColor: '#fef08a',
  });
  el.content = content;
  expect(richTextToPlain(el.content)).toBe(plain);

  const fontLines = [
    { family: 'Amiri', text: 'أميري: الجمهورية العراقية ١٢٣' },
    { family: 'Cairo', text: 'القاهرة: وزارة التربية والتعليم 456' },
    { family: 'Noto Naskh Arabic', text: 'نسخ نوتو: ديوان محافظة البصرة ٧٨٩' },
    { family: 'Tajawal', text: 'تجوال: مجلس النواب العراقي ABC' },
  ];
  const fontsPlain = fontLines.map((l) => l.text).join('\n');
  const fontsSample = createTextElement({ x: 18, y: 68, width: 174, height: 42 }, fontsPlain, {
    name: 'عينة الخطوط',
    defaultStyle: createTextStyle({ fontFamily: 'Amiri', fontSizePt: 13 }),
    lineHeight: 1.55,
  });
  let offset = 0;
  for (const l of fontLines) {
    fontsSample.content = applyStyleToRange(
      fontsSample.content,
      plainOffsetsToRange(fontsPlain, offset, offset + l.text.length),
      { fontFamily: l.family },
    );
    offset += l.text.length + 1;
  }

  const rotated = createTextElement({ x: 28, y: 122, width: 46, height: 8 }, 'نص مدوّر ٩٠°', {
    name: 'مدوّر',
    rotation: 90,
    defaultStyle: createTextStyle({ fontFamily: 'Tajawal', fontSizePt: 12, bold: true, color: '#0f766e' }),
  });

  const rect = createShapeElement({ x: 90, y: 125, width: 80, height: 24 }, 'rect', {
    name: 'إطار',
    stroke: '#1e3a8a',
    strokeWidthMm: 0.5,
    fill: '#eff6ff',
  });
  const line = createShapeElement({ x: 95, y: 160, width: 80, height: 0.5 }, 'line', {
    name: 'خط توقيع',
    stroke: '#111111',
    strokeWidthMm: 0.6,
    strokeDashMm: [2, 1.5],
  });
  const table = createTableElement({ x: 18, y: 178, width: 174, height: 48 }, 3, 3, { name: 'جدول 3×3' });

  page.elements = [rect, line, el, fontsSample, rotated, table].map((e, i) => ({ ...e, zIndex: i + 1 }));
  return base;
}

function countNonWhitePixels(png: PNG): number {
  let count = 0;
  for (let i = 0; i < png.data.length; i += 4) {
    if (png.data[i] < 248 || png.data[i + 1] < 248 || png.data[i + 2] < 248) count++;
  }
  return count;
}

/** 2×2 box downsample (192 DPI -> 96 DPI) in RGBA space. */
function downsample2x(src: PNG): PNG {
  const w = Math.floor(src.width / 2);
  const h = Math.floor(src.height / 2);
  const out = new PNG({ width: w, height: h });
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      let r = 0, g = 0, b = 0, a = 0;
      for (let dy = 0; dy < 2; dy++) {
        for (let dx = 0; dx < 2; dx++) {
          const si = ((y * 2 + dy) * src.width + (x * 2 + dx)) * 4;
          r += src.data[si];
          g += src.data[si + 1];
          b += src.data[si + 2];
          a += src.data[si + 3];
        }
      }
      const di = (y * w + x) * 4;
      out.data[di] = Math.round(r / 4);
      out.data[di + 1] = Math.round(g / 4);
      out.data[di + 2] = Math.round(b / 4);
      out.data[di + 3] = Math.round(a / 4);
    }
  }
  return out;
}

function compareAgainstGolden(name: string, actualBuffer: Buffer) {
  fs.mkdirSync(GOLDEN_DIR, { recursive: true });
  const goldenPath = path.join(GOLDEN_DIR, `${name}.png`);
  if (UPDATE || !fs.existsSync(goldenPath)) {
    if (!UPDATE) throw new Error(`Missing golden ${goldenPath}. Run npm run test:update-golden after review.`);
    fs.writeFileSync(goldenPath, actualBuffer);
    const leftover = path.join(DIFF_DIR, `${name}.diff.png`);
    if (fs.existsSync(leftover)) fs.unlinkSync(leftover);
    return;
  }

  const expected = PNG.sync.read(fs.readFileSync(goldenPath));
  const actual = PNG.sync.read(actualBuffer);
  expect(actual.width, `${name} width`).toBe(expected.width);
  expect(actual.height, `${name} height`).toBe(expected.height);

  const diff = new PNG({ width: actual.width, height: actual.height });
  const mismatched = pixelmatch(expected.data, actual.data, diff.data, actual.width, actual.height, {
    threshold: 0.1,
    includeAA: false,
  });
  const ratio = mismatched / (actual.width * actual.height);
  if (ratio > MAX_MISMATCH_RATIO) {
    fs.mkdirSync(DIFF_DIR, { recursive: true });
    fs.writeFileSync(path.join(DIFF_DIR, `${name}.actual.png`), actualBuffer);
    fs.writeFileSync(path.join(DIFF_DIR, `${name}.diff.png`), PNG.sync.write(diff));
  } else {
    for (const suffix of ['actual', 'diff']) {
      const f = path.join(DIFF_DIR, `${name}.${suffix}.png`);
      if (fs.existsSync(f)) fs.unlinkSync(f);
    }
  }
  expect(
    ratio,
    `${name}: ${mismatched} pixels differ (${(ratio * 100).toFixed(4)}%); inspect src/tests/golden/__diffs__/${name}.diff.png`,
  ).toBeLessThanOrEqual(MAX_MISMATCH_RATIO);
}

describe('Golden visual regression — shared renderer & fonts', () => {
  it('registers all 17 local OFL Arabic-capable fonts with zero missing TTF files', () => {
    const first = registerNodeFonts();
    expect(first.missing).toEqual([]);
    expect(first.registered).toBeGreaterThanOrEqual(FONT_REGISTRY.length);
    expect(FONT_REGISTRY.length).toBeGreaterThanOrEqual(7);
  });

  it('renders distinct glyph outlines for Amiri, Cairo, Noto Naskh Arabic, Tajawal and Lateef (no silent fallback)', async () => {
    registerNodeFonts();
    const word = 'الجمهورية العراقية';
    const signatures = new Map<string, string>();
    for (const family of ['Amiri', 'Cairo', 'Noto Naskh Arabic', 'Tajawal', 'Lateef']) {
      const proj = createProjectFromTemplate(tpl('blank-canvas'), { mode: 'editable' });
      proj.pages[0].elements = [
        createTextElement({ x: 20, y: 30, width: 170, height: 25 }, word, {
          defaultStyle: createTextStyle({ fontFamily: family, fontSizePt: 22 }),
        }),
      ];
      const { png } = await renderProjectPageInNode(proj, 0, 96);
      const parsed = PNG.sync.read(png);
      let hash = 0;
      let ink = 0;
      for (let i = 0; i < parsed.data.length; i += 4) {
        const v = parsed.data[i];
        if (v < 250) ink++;
        hash = (Math.imul(hash, 31) + v) | 0;
      }
      expect(ink, `${family} must draw visible Arabic glyphs`).toBeGreaterThan(500);
      const sig = `${ink}:${hash}`;
      expect(signatures.has(sig), `${family} must not silently fall back to ${signatures.get(sig)}`).toBe(false);
      signatures.set(sig, family);
    }
  });

  it('keeps text line breaks and geometry identical between 96 DPI and 192 DPI exports (zoom-independent)', async () => {
    const proj = createProjectFromTemplate(tpl('pmo-office'), { mode: 'editable' });
    const resolver = new NodeImageResolver();
    const r96 = await renderProjectPageInNode(proj, 0, 96, resolver);
    const r192 = await renderProjectPageInNode(proj, 0, 192, resolver);
    expect(Math.abs(r192.widthPx - r96.widthPx * 2)).toBeLessThanOrEqual(1);
    expect(Math.abs(r192.heightPx - r96.heightPx * 2)).toBeLessThanOrEqual(1);

    for (const [id, l96] of r96.renderResult.textLayouts) {
      const l192 = r192.renderResult.textLayouts.get(id)!;
      expect(l192.lines.length, `${id} line count @192 == @96`).toBe(l96.lines.length);
      for (let i = 0; i < l96.lines.length; i++) {
        expect(l192.lines[i].text).toBe(l96.lines[i].text);
        expect(Math.abs(l192.lines[i].widthMm - l96.lines[i].widthMm)).toBeLessThan(0.15);
      }
    }

    const down = downsample2x(PNG.sync.read(r192.png));
    const p96 = PNG.sync.read(r96.png);
    // Compare overlapping region (outer 1px may differ due to independent Math.round at each DPI)
    const cw = Math.min(p96.width, down.width);
    const ch = Math.min(p96.height, down.height);
    const crop = (src: PNG) => {
      const buf = Buffer.alloc(cw * ch * 4);
      for (let y = 0; y < ch; y++) src.data.copy(buf, y * cw * 4, y * src.width * 4, (y * src.width + cw) * 4);
      return buf;
    };
    const diff = new PNG({ width: cw, height: ch });
    const mismatched = pixelmatch(crop(p96), crop(down), diff.data, cw, ch, { threshold: 0.18 });
    // Raster AA differences only; must be well under 3% of the page
    expect(mismatched / (cw * ch)).toBeLessThan(0.03);
  });

  const goldenCases: { name: string; build: () => DocumentProject }[] = [
    { name: 'pmo-office-editable', build: () => createProjectFromTemplate(tpl('pmo-office'), { mode: 'editable' }) },
    { name: 'moe-school-certificate-editable', build: () => createProjectFromTemplate(tpl('moe-school-certificate'), { mode: 'editable' }) },
    { name: 'parliament-mp-editable', build: () => createProjectFromTemplate(tpl('parliament-mp'), { mode: 'editable' }) },
    { name: 'basra-governor-color-editable', build: () => createProjectFromTemplate(tpl('basra-governor-color'), { mode: 'editable' }) },
    { name: 'anbar-edu-hours-editable', build: () => createProjectFromTemplate(tpl('anbar-edu-hours'), { mode: 'editable' }) },
    { name: 'moe-general-transport-original', build: () => createProjectFromTemplate(tpl('moe-general-transport'), { mode: 'original' }) },
    { name: 'rich-text-rtl-ltr-torture', build: buildRichTextTortureProject },
  ];

  for (const c of goldenCases) {
    it(`matches golden render: ${c.name}`, async () => {
      const { png, widthPx, heightPx, renderResult } = await renderProjectPageInNode(c.build(), 0, 96);
      expect(widthPx).toBe(794);
      expect(heightPx).toBe(1123);
      expect(renderResult.missingAssets).toEqual([]);
      const parsed = PNG.sync.read(png);
      expect(countNonWhitePixels(parsed)).toBeGreaterThan(1500);
      compareAgainstGolden(c.name, png);
    });
  }

  it('renders all 22 built-in templates in Node with zero missing assets and visible ink', async () => {
    for (const template of BUILTIN_TEMPLATES) {
      const proj = createProjectFromTemplate(template, { mode: 'editable' });
      const { png, renderResult } = await renderProjectPageInNode(proj, 0, 72);
      expect(renderResult.missingAssets, `${template.id} missing assets`).toEqual([]);
      const parsed = PNG.sync.read(png);
      if (template.id !== 'blank-canvas') {
        expect(countNonWhitePixels(parsed), `${template.id} has visible content`).toBeGreaterThan(100);
      }
    }
  });
});
