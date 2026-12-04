/**
 * Deterministic vector-drawn brand icons for Web/PWA, Windows (.ico) and Android adaptive icons.
 * Rendered locally via @napi-rs/canvas + bundled OFL Amiri Bold — no network or external artwork.
 *
 * Usage: node tools/generate_icons.mjs
 */
import fs from 'node:fs';
import path from 'node:path';
import { createCanvas, GlobalFonts } from '@napi-rs/canvas';
import pngToIco from 'png-to-ico';

const ROOT = process.cwd();
const PUBLIC_ICONS = path.join(ROOT, 'public', 'icons');
const BUILD_DIR = path.join(ROOT, 'desktop', 'resources');
const ANDROID_RES = path.join(ROOT, 'android', 'app', 'src', 'main', 'res');

GlobalFonts.registerFromPath(path.join(ROOT, 'tools', 'fonts', 'Amiri-Bold.ttf'));

function roundRect(ctx, x, y, w, h, r) {
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}

/** Draws brand mark inside a `size × size` canvas. `safeInset` reserves the maskable safe zone. */
function drawBrand(ctx, size, { maskable = false, transparentBg = false } = {}) {
  const s = size / 1024;
  ctx.save();
  ctx.scale(s, s);

  if (!transparentBg) {
    const bg = ctx.createLinearGradient(0, 0, 1024, 1024);
    bg.addColorStop(0, '#0f1d36');
    bg.addColorStop(1, '#080f1d');
    ctx.fillStyle = bg;
    if (maskable) ctx.fillRect(0, 0, 1024, 1024);
    else {
      roundRect(ctx, 0, 0, 1024, 1024, 220);
      ctx.fill();
    }
  }

  // Scale content down for Android maskable safe zone (inner 80% diameter)
  const inset = maskable ? 0.84 : 1;
  ctx.translate(512, 512);
  ctx.scale(inset, inset);
  ctx.translate(-512, -512);

  if (!transparentBg) {
    ctx.strokeStyle = '#c8a24a';
    ctx.lineWidth = 14;
    roundRect(ctx, 46, 46, 932, 932, 182);
    ctx.stroke();
  }

  // Official A4 sheet with folded corner
  const sx = 242, sy = 150, sw = 540, sh = 724, fold = 96;
  ctx.save();
  ctx.shadowColor = 'rgba(0,0,0,0.38)';
  ctx.shadowBlur = 36;
  ctx.shadowOffsetY = 18;
  ctx.beginPath();
  ctx.moveTo(sx + 18, sy);
  ctx.lineTo(sx + sw - fold, sy);
  ctx.lineTo(sx + sw, sy + fold);
  ctx.lineTo(sx + sw, sy + sh - 18);
  ctx.quadraticCurveTo(sx + sw, sy + sh, sx + sw - 18, sy + sh);
  ctx.lineTo(sx + 18, sy + sh);
  ctx.quadraticCurveTo(sx, sy + sh, sx, sy + sh - 18);
  ctx.lineTo(sx, sy + 18);
  ctx.quadraticCurveTo(sx, sy, sx + 18, sy);
  ctx.closePath();
  ctx.fillStyle = '#f8fafc';
  ctx.fill();
  ctx.restore();

  // Folded corner triangle
  ctx.beginPath();
  ctx.moveTo(sx + sw - fold, sy);
  ctx.lineTo(sx + sw - fold, sy + fold);
  ctx.lineTo(sx + sw, sy + fold);
  ctx.closePath();
  ctx.fillStyle = '#dbe4f0';
  ctx.fill();

  // Official header band + gold rule
  ctx.fillStyle = '#1d4ed8';
  roundRect(ctx, sx + 64, sy + 168, sw - 128, 22, 8);
  ctx.fill();
  ctx.fillStyle = '#c8a24a';
  ctx.fillRect(sx + 64, sy + 206, sw - 128, 8);

  // Abstract official text lines (right-aligned RTL)
  ctx.fillStyle = '#334155';
  const lines = [
    [sy + 276, sw - 128, 18],
    [sy + 328, sw - 180, 16],
    [sy + 376, sw - 150, 16],
    [sy + 424, sw - 210, 14],
  ];
  for (const [ly, lw, lh] of lines) {
    roundRect(ctx, sx + sw - 64 - lw, ly, lw, lh, 6);
    ctx.fill();
  }

  // Gold official seal centered at the bottom of the sheet with Amiri "ر"
  const cx = 512, cy = 716, r = 118;
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.fillStyle = '#0f1d36';
  ctx.fill();
  ctx.lineWidth = 12;
  ctx.strokeStyle = '#c8a24a';
  ctx.stroke();
  ctx.beginPath();
  ctx.arc(cx, cy, r - 22, 0, Math.PI * 2);
  ctx.lineWidth = 4;
  ctx.stroke();

  // Measure exact ink bounding box of isolated "ر" on a scratch canvas (font-wide ascent is unreliable)
  const scratch = createCanvas(256, 256);
  const sctx = scratch.getContext('2d');
  sctx.font = '700 168px "Amiri"';
  sctx.textAlign = 'center';
  sctx.textBaseline = 'alphabetic';
  sctx.direction = 'rtl';
  sctx.fillStyle = '#f3d489';
  sctx.fillText('ر', 128, 180);
  const pixels = sctx.getImageData(0, 0, 256, 256).data;
  let minY = 256, maxY = 0, minX = 256, maxX = 0;
  for (let y = 0; y < 256; y++) {
    for (let x = 0; x < 256; x++) {
      if (pixels[(y * 256 + x) * 4 + 3] > 8) {
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
      }
    }
  }
  const inkCenterY = (minY + maxY) / 2;
  const inkCenterX = (minX + maxX) / 2;
  ctx.drawImage(scratch, cx - inkCenterX, cy - inkCenterY);

  ctx.restore();
}

function renderPng(size, opts) {
  const canvas = createCanvas(size, size);
  drawBrand(canvas.getContext('2d'), size, opts);
  return canvas.toBuffer('image/png');
}

fs.mkdirSync(PUBLIC_ICONS, { recursive: true });
fs.mkdirSync(BUILD_DIR, { recursive: true });

const master512 = renderPng(512);
fs.writeFileSync(path.join(PUBLIC_ICONS, 'pwa-512x512.png'), master512);
fs.writeFileSync(path.join(PUBLIC_ICONS, 'pwa-192x192.png'), renderPng(192));
fs.writeFileSync(path.join(PUBLIC_ICONS, 'pwa-maskable-512x512.png'), renderPng(512, { maskable: true }));
fs.writeFileSync(path.join(PUBLIC_ICONS, 'apple-touch-icon.png'), renderPng(180, { maskable: true }));
fs.writeFileSync(path.join(PUBLIC_ICONS, 'favicon-32x32.png'), renderPng(32));
fs.writeFileSync(path.join(BUILD_DIR, 'icon.png'), master512);
fs.writeFileSync(path.join(BUILD_DIR, 'icon-foreground.png'), renderPng(1024, { maskable: true, transparentBg: true }));

// Multi-resolution Windows ICO (16..256)
const icoSizes = [16, 24, 32, 48, 64, 128, 256];
const ico = await pngToIco(icoSizes.map((sz) => renderPng(sz)));
fs.writeFileSync(path.join(BUILD_DIR, 'icon.ico'), ico);

// Android legacy + adaptive icons when android/ platform exists
if (fs.existsSync(ANDROID_RES)) {
  const densities = { mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 };
  for (const [density, launcherPx] of Object.entries(densities)) {
    const dir = path.join(ANDROID_RES, `mipmap-${density}`);
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, 'ic_launcher.png'), renderPng(launcherPx, { maskable: true }));
    fs.writeFileSync(path.join(dir, 'ic_launcher_round.png'), renderPng(launcherPx, { maskable: true }));
    fs.writeFileSync(path.join(dir, 'ic_launcher_foreground.png'), renderPng(Math.round(launcherPx * (108 / 48)), { maskable: true, transparentBg: true }));
  }
  const anydpi = path.join(ANDROID_RES, 'mipmap-anydpi-v26');
  fs.mkdirSync(anydpi, { recursive: true });
  const adaptiveXml = `<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
`;
  fs.writeFileSync(path.join(anydpi, 'ic_launcher.xml'), adaptiveXml);
  fs.writeFileSync(path.join(anydpi, 'ic_launcher_round.xml'), adaptiveXml);
  const valuesDir = path.join(ANDROID_RES, 'values');
  fs.mkdirSync(valuesDir, { recursive: true });
  fs.writeFileSync(
    path.join(valuesDir, 'ic_launcher_background.xml'),
    `<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">#0F1D36</color>\n</resources>\n`,
  );

  // Replace Capacitor's default splash screens with Rasmi brand launch screens at the exact template dimensions.
  const splashSizes = {
    drawable: [480, 320],
    'drawable-land-mdpi': [480, 320],
    'drawable-land-hdpi': [800, 480],
    'drawable-land-xhdpi': [1280, 720],
    'drawable-land-xxhdpi': [1600, 960],
    'drawable-land-xxxhdpi': [1920, 1280],
    'drawable-port-mdpi': [320, 480],
    'drawable-port-hdpi': [480, 800],
    'drawable-port-xhdpi': [720, 1280],
    'drawable-port-xxhdpi': [960, 1600],
    'drawable-port-xxxhdpi': [1280, 1920],
  };
  for (const [folder, [w, h]] of Object.entries(splashSizes)) {
    const dir = path.join(ANDROID_RES, folder);
    if (!fs.existsSync(dir)) continue;
    const canvas = createCanvas(w, h);
    const ctx = canvas.getContext('2d');
    const bg = ctx.createLinearGradient(0, 0, w, h);
    bg.addColorStop(0, '#0f1d36');
    bg.addColorStop(1, '#080f1d');
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, w, h);
    const markSize = Math.round(Math.min(w, h) * 0.34);
    ctx.save();
    ctx.translate((w - markSize) / 2, (h - markSize) / 2);
    drawBrand(ctx, markSize);
    ctx.restore();
    fs.writeFileSync(path.join(dir, 'splash.png'), canvas.toBuffer('image/png'));
  }

  // Remove unused Capacitor template vector placeholders so generate_icons.mjs is the single icon source.
  for (const stale of [
    path.join(ANDROID_RES, 'drawable', 'ic_launcher_background.xml'),
    path.join(ANDROID_RES, 'drawable-v24', 'ic_launcher_foreground.xml'),
  ]) {
    fs.rmSync(stale, { force: true });
  }
}

console.log('Generated PWA icons, desktop/resources/icon.ico, icon.png' + (fs.existsSync(ANDROID_RES) ? ' and Android mipmaps' : ''));
