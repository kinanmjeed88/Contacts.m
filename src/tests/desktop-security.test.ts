import path from 'node:path';
import { describe, expect, it } from 'vitest';
import {
  APP_ORIGIN,
  DEFAULT_WINDOW_BOUNDS,
  MAX_NATIVE_SAVE_BYTES,
  MIN_WINDOW_HEIGHT,
  MIN_WINDOW_WIDTH,
  buildHeaderCsp,
  buildMetaCsp,
  extractIqdocPathFromArgv,
  isTrustedRendererUrl,
  mimeTypeForFile,
  resolveAppResourcePath,
  resolveDevServerUrl,
  sanitizeWindowState,
  validateSavePayload,
  type DisplayRect,
} from '../../desktop/shared';
import { isDesktopMenuCommand, isOpenedProjectPayload } from '../../desktop/protocol';

const DIST = path.resolve('/virtual/app/dist');
const DISPLAYS: DisplayRect[] = [{ x: 0, y: 0, width: 1920, height: 1080 }];

describe('Desktop app:// URL containment & traversal defense', () => {
  it('resolves root, index.html and hashed assets inside dist', () => {
    expect(resolveAppResourcePath(DIST, 'app://rasmi/')).toEqual({
      kind: 'file',
      filePath: path.join(DIST, 'index.html'),
      spaFallback: false,
    });
    expect(resolveAppResourcePath(DIST, 'app://rasmi/assets/index-Ab12.js')).toEqual({
      kind: 'file',
      filePath: path.join(DIST, 'assets', 'index-Ab12.js'),
      spaFallback: false,
    });
  });

  it('routes extensionless paths to SPA index.html', () => {
    const r = resolveAppResourcePath(DIST, 'app://rasmi/editor/123?tab=layers#top');
    expect(r.kind).toBe('file');
    if (r.kind === 'file') {
      expect(r.filePath).toBe(path.join(DIST, 'index.html'));
      expect(r.spaFallback).toBe(true);
    }
  });

  it('rejects foreign origins, wrong schemes and lookalike hosts', () => {
    for (const url of [
      'https://rasmi/index.html',
      'app://evil/index.html',
      'app://rasmi.evil.com/index.html',
      'file:///etc/passwd',
      'not a url',
    ]) {
      expect(resolveAppResourcePath(DIST, url).kind, url).toBe('denied');
    }
  });

  it('rejects encoded traversal, double encoding, backslashes, NUL, drive and tilde paths', () => {
    for (const url of [
      'app://rasmi/%2e%2e/secret.txt',
      'app://rasmi/assets/..%2f..%2fsecret.txt',
      'app://rasmi/%252e%252e/secret.txt',
      'app://rasmi/a%5cb.txt',
      'app://rasmi/%00.png',
      'app://rasmi/C:%5cWindows/win.ini',
      'app://rasmi/C:/Windows/win.ini',
      'app://rasmi/~/.ssh/id_rsa',
      'app://rasmi/%E0%A4%A.png',
    ]) {
      expect(resolveAppResourcePath(DIST, url).kind, url).toBe('denied');
    }
  });

  it('does not treat prefix-sibling directories as inside root', () => {
    const r = resolveAppResourcePath(DIST, 'app://rasmi/dist-evil/x.js');
    expect(r.kind).toBe('file');
    if (r.kind === 'file') expect(r.filePath.startsWith(DIST + path.sep)).toBe(true);
  });
});

describe('Main-process save payload validation (renderer is untrusted)', () => {
  const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47]);

  it('accepts allowlisted exports and normalizes .jpeg -> .jpg', () => {
    const r = validateSavePayload({
      bytes: png,
      suggestedName: 'كتاب رسمي 2026.JPEG',
      mimeType: 'image/jpeg',
      extension: '.JPEG',
    });
    expect(r).toEqual({
      ok: true,
      value: { bytes: png, fileName: 'كتاب رسمي 2026.jpg', mimeType: 'image/jpeg', extension: '.jpg' },
    });
  });

  it('rejects non-Uint8Array bytes, empty files and files above 200 MiB', () => {
    expect(validateSavePayload({ bytes: [1, 2], suggestedName: 'a.png', mimeType: 'image/png', extension: '.png' }).ok).toBe(false);
    expect(validateSavePayload({ bytes: new Uint8Array(0), suggestedName: 'a.png', mimeType: 'image/png', extension: '.png' }).ok).toBe(false);
    const oversized = { byteLength: MAX_NATIVE_SAVE_BYTES + 1 } as Uint8Array;
    expect(
      validateSavePayload({ bytes: oversized, suggestedName: 'a.png', mimeType: 'image/png', extension: '.png' }).ok,
    ).toBe(false);
  });

  it('rejects executable / HTML / mismatched MIME-extension pairs', () => {
    for (const [mimeType, extension] of [
      ['application/x-msdownload', '.exe'],
      ['text/html', '.html'],
      ['image/png', '.svg'],
      ['application/pdf', '.iqdoc'],
      ['application/json', '.pdf'],
    ]) {
      expect(validateSavePayload({ bytes: png, suggestedName: `x${extension}`, mimeType, extension }).ok).toBe(false);
    }
  });

  it('strips path separators, control chars, trailing dots/spaces and prefixes Windows reserved names', () => {
    const r = validateSavePayload({
      bytes: png,
      suggestedName: '..\\..\\CON:<bad>\u0001name.. .pdf',
      mimeType: 'application/pdf',
      extension: '.pdf',
    });
    expect(r.ok).toBe(true);
    if (r.ok) {
      expect(r.value.fileName).not.toContain('\\');
      expect(r.value.fileName).not.toContain('..');
      expect(/^[_]?.*\.pdf$/.test(r.value.fileName)).toBe(true);
    }

    const nul = validateSavePayload({
      bytes: png,
      suggestedName: 'NUL.iqdoc',
      mimeType: 'application/json',
      extension: '.iqdoc',
    });
    expect(nul.ok && nul.value.fileName === '_NUL.iqdoc').toBe(true);
  });

  it('rejects names that become empty after sanitization', () => {
    const r = validateSavePayload({
      bytes: png,
      suggestedName: '...   .png',
      mimeType: 'image/png',
      extension: '.png',
    });
    expect(r.ok).toBe(false);
  });
});

describe('Window state restoration against corrupt files & unplugged monitors', () => {
  it('falls back to defaults on corrupt input or empty display list', () => {
    expect(sanitizeWindowState(null, DISPLAYS)).toEqual(DEFAULT_WINDOW_BOUNDS);
    expect(sanitizeWindowState({ width: 1400, height: 900 }, [])).toEqual(DEFAULT_WINDOW_BOUNDS);
  });

  it('clamps undersized windows to minimum editor ergonomics and oversized to primary work area', () => {
    const small = sanitizeWindowState({ width: 200, height: 100, maximized: false }, DISPLAYS);
    expect(small.width).toBe(MIN_WINDOW_WIDTH);
    expect(small.height).toBe(MIN_WINDOW_HEIGHT);

    const huge = sanitizeWindowState({ width: 99999, height: 99999, maximized: true }, DISPLAYS);
    expect(huge.width).toBe(1920);
    expect(huge.height).toBe(1080);
    expect(huge.maximized).toBe(true);
  });

  it('drops off-screen coordinates from a disconnected secondary monitor while keeping size', () => {
    const r = sanitizeWindowState({ x: 4000, y: 2000, width: 1200, height: 800, maximized: false }, DISPLAYS);
    expect(r.x).toBeUndefined();
    expect(r.y).toBeUndefined();
    expect(r.width).toBe(1200);
  });

  it('retains coordinates on a connected negative-origin left monitor when title bar stays reachable', () => {
    const dual: DisplayRect[] = [DISPLAYS[0], { x: -1920, y: 0, width: 1920, height: 1080 }];
    const r = sanitizeWindowState({ x: -1800, y: 40, width: 1200, height: 800, maximized: false }, dual);
    expect(r.x).toBe(-1800);
    expect(r.y).toBe(40);
  });
});

describe('Dev server gating, renderer origin trust & .iqdoc argv parsing', () => {
  it('never honors dev server URL in packaged builds or non-loopback hosts', () => {
    expect(resolveDevServerUrl('http://localhost:5173', true)).toBeNull();
    expect(resolveDevServerUrl('http://evil.example:5173', false)).toBeNull();
    expect(resolveDevServerUrl('file:///tmp/x', false)).toBeNull();
    expect(resolveDevServerUrl('http://127.0.0.1:5173/', false)).toBe('http://127.0.0.1:5173/');
  });

  it('trusts only app://rasmi or the explicit loopback dev origin', () => {
    expect(isTrustedRendererUrl(`${APP_ORIGIN}/index.html`, null)).toBe(true);
    expect(isTrustedRendererUrl('app://rasmi.evil/index.html', null)).toBe(false);
    expect(isTrustedRendererUrl('https://example.com/', null)).toBe(false);
    expect(isTrustedRendererUrl('http://localhost:5173/', 'http://localhost:5173/')).toBe(true);
  });

  it('extracts .iqdoc paths case-insensitively while skipping flags and the executable itself', () => {
    expect(extractIqdocPathFromArgv(['C:\\Apps\\Rasmi.exe', 'D:\\Docs\\كتاب.IQDOC'])).toBe('D:\\Docs\\كتاب.IQDOC');
    expect(extractIqdocPathFromArgv(['/usr/bin/rasmi', '--allow-file-access'])).toBeNull();
    expect(extractIqdocPathFromArgv(['/opt/Rasmi.iqdoc'])).toBeNull();
  });
});

describe('CSP, MIME mapping & shared IPC payload guards', () => {
  it('emits strict CSP without unsafe-inline scripts or network egress', () => {
    const header = buildHeaderCsp();
    const meta = buildMetaCsp();
    for (const csp of [header, meta]) {
      expect(csp).toContain("script-src 'self'");
      expect(csp).not.toContain('unsafe-eval');
      expect(csp).toContain("object-src 'none'");
      expect(csp).toContain("connect-src 'self' blob: data:");
    }
    expect(header).toContain("frame-ancestors 'none'");
    expect(meta).not.toContain('frame-ancestors');
  });

  it('maps known extensions with UTF-8 charset and defaults unknowns to octet-stream', () => {
    expect(mimeTypeForFile('/a/index.HTML')).toBe('text/html; charset=utf-8');
    expect(mimeTypeForFile('/a/font.WOFF2')).toBe('font/woff2');
    expect(mimeTypeForFile('/a/unknown.bin')).toBe('application/octet-stream');
  });

  it('guards IPC menu commands and opened project payloads strictly', () => {
    expect(isDesktopMenuCommand('print')).toBe(true);
    expect(isDesktopMenuCommand('shell-exec')).toBe(false);
    expect(isDesktopMenuCommand({ cmd: 'print' })).toBe(false);

    expect(isOpenedProjectPayload({ name: 'x.iqdoc', text: '{}' })).toBe(true);
    expect(isOpenedProjectPayload({ name: 'x.iqdoc', text: 42 })).toBe(false);
    expect(isOpenedProjectPayload(null)).toBe(false);
  });
});
