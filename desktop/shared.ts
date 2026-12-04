/**
 * Pure, runtime-independent desktop logic (no `electron` imports).
 * Shared by the Electron main process and Vitest security/unit tests.
 */
import path from 'node:path';

export const APP_SCHEME = 'app';
export const APP_HOST = 'rasmi';
export const APP_ORIGIN = `${APP_SCHEME}://${APP_HOST}`;

export const MAX_NATIVE_SAVE_BYTES = 200 * 1024 * 1024; // 200 MiB hard IPC cap
export const MAX_NATIVE_PROJECT_BYTES = 80 * 1024 * 1024; // Matches MAX_PROJECT_FILE_BYTES

const BASE_CSP_DIRECTIVES: Readonly<Record<string, string>> = {
  'default-src': "'self'",
  'script-src': "'self'",
  'style-src': "'self' 'unsafe-inline'",
  'img-src': "'self' data: blob:",
  'font-src': "'self' data:",
  'connect-src': "'self' blob: data:",
  'worker-src': "'self' blob:",
  'object-src': "'none'",
  'base-uri': "'self'",
  'form-action': "'none'",
};

function serializeCsp(directives: Record<string, string>): string {
  return Object.entries(directives)
    .map(([k, v]) => `${k} ${v}`)
    .join('; ');
}

/** Full CSP for HTTP/protocol response headers (Electron session). */
export function buildHeaderCsp(): string {
  return serializeCsp({ ...BASE_CSP_DIRECTIVES, 'frame-ancestors': "'none'" });
}

/** CSP for <meta http-equiv> (PWA / Android WebView). Omits frame-ancestors which browsers ignore in meta. */
export function buildMetaCsp(): string {
  return serializeCsp({ ...BASE_CSP_DIRECTIVES });
}

const MIME_BY_EXT: Readonly<Record<string, string>> = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.webmanifest': 'application/manifest+json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.ttf': 'font/ttf',
  '.txt': 'text/plain; charset=utf-8',
};

export function mimeTypeForFile(filePath: string): string {
  return MIME_BY_EXT[path.extname(filePath).toLowerCase()] ?? 'application/octet-stream';
}

export type AppResourceResolution =
  | { kind: 'file'; filePath: string; spaFallback: boolean }
  | { kind: 'denied'; reason: string };

/**
 * Resolves an `app://rasmi/...` URL strictly inside `distRoot`.
 * Rejects cross-origin requests, malformed encoding, NUL bytes, backslashes, dot-segment traversal,
 * Windows drive/UNC paths and encoded separators. Extensionless paths resolve to the SPA entry.
 */
export function resolveAppResourcePath(distRoot: string, requestUrl: string): AppResourceResolution {
  // Inspect and decode the raw path BEFORE WHATWG URL parsing: `new URL()` silently normalizes
  // encoded dot-segments (e.g. `%2e%2e`), which would otherwise hide traversal attempts from checks.
  const schemeSep = requestUrl.indexOf('://');
  if (schemeSep < 0) return { kind: 'denied', reason: 'invalid-url' };
  const afterScheme = requestUrl.slice(schemeSep + 3);
  const pathStart = afterScheme.search(/[/?#]/);
  const fromPath = pathStart === -1 ? '/' : afterScheme.slice(pathStart);
  const rawPath = fromPath.startsWith('/') ? (fromPath.split(/[?#]/, 1)[0] || '/') : '/';

  let decoded: string;
  try {
    decoded = decodeURIComponent(rawPath);
  } catch {
    return { kind: 'denied', reason: 'malformed-encoding' };
  }

  if (decoded.includes('\0') || decoded.includes('\\') || decoded.includes('%')) {
    return { kind: 'denied', reason: 'illegal-character' };
  }

  const rawSegments = decoded.split('/');
  if (rawSegments.some((seg) => seg === '..' || seg === '.')) {
    return { kind: 'denied', reason: 'dot-segment' };
  }

  let url: URL;
  try {
    url = new URL(requestUrl);
  } catch {
    return { kind: 'denied', reason: 'invalid-url' };
  }
  if (url.protocol !== `${APP_SCHEME}:` || url.hostname !== APP_HOST) {
    return { kind: 'denied', reason: 'foreign-origin' };
  }

  const relative = decoded.replace(/^\/+/, '');
  if (/^[a-zA-Z]:/.test(relative) || relative.startsWith('~')) {
    return { kind: 'denied', reason: 'absolute-path' };
  }

  const root = path.resolve(distRoot);
  const target = relative === '' ? 'index.html' : relative;
  const candidate = path.resolve(root, target);
  if (candidate !== root && !candidate.startsWith(root + path.sep)) {
    return { kind: 'denied', reason: 'outside-root' };
  }

  // Only extensionless routes fall back to index.html when no on-disk file exists.
  const spaFallback = path.extname(candidate) === '';
  return { kind: 'file', filePath: spaFallback ? path.join(root, 'index.html') : candidate, spaFallback };
}

export interface DisplayRect {
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface WindowBounds {
  x?: number;
  y?: number;
  width: number;
  height: number;
  maximized: boolean;
}

export const MIN_WINDOW_WIDTH = 980;
export const MIN_WINDOW_HEIGHT = 640;
export const DEFAULT_WINDOW_BOUNDS: WindowBounds = { width: 1440, height: 920, maximized: false };

function finiteNumber(v: unknown): v is number {
  return typeof v === 'number' && Number.isFinite(v);
}

/** Validates persisted window bounds against corrupt JSON and disconnected monitors. */
export function sanitizeWindowState(raw: unknown, displays: DisplayRect[]): WindowBounds {
  if (!raw || typeof raw !== 'object' || displays.length === 0) return { ...DEFAULT_WINDOW_BOUNDS };
  const r = raw as Record<string, unknown>;
  const primary = displays[0];
  const width = finiteNumber(r.width)
    ? Math.round(Math.min(Math.max(r.width, MIN_WINDOW_WIDTH), primary.width))
    : DEFAULT_WINDOW_BOUNDS.width;
  const height = finiteNumber(r.height)
    ? Math.round(Math.min(Math.max(r.height, MIN_WINDOW_HEIGHT), primary.height))
    : DEFAULT_WINDOW_BOUNDS.height;
  const maximized = r.maximized === true;

  if (!finiteNumber(r.x) || !finiteNumber(r.y)) return { width, height, maximized };
  const x = Math.round(r.x);
  const y = Math.round(r.y);
  // Require at least a 120×72px title-bar intersection with some connected display
  const visible = displays.some(
    (d) => x + width >= d.x + 120 && x <= d.x + d.width - 120 && y >= d.y && y <= d.y + d.height - 72,
  );
  if (!visible) return { width, height, maximized };
  return { x, y, width, height, maximized };
}

const ALLOWED_SAVE_TYPES: Readonly<Record<string, readonly string[]>> = {
  'image/png': ['.png'],
  'image/jpeg': ['.jpg', '.jpeg'],
  'application/pdf': ['.pdf'],
  'application/json': ['.iqdoc', '.json'],
};

export interface ValidatedSaveRequest {
  bytes: Uint8Array;
  fileName: string;
  mimeType: string;
  extension: string;
}

export type SaveValidation =
  | { ok: true; value: ValidatedSaveRequest }
  | { ok: false; error: string };

const WINDOWS_RESERVED = /^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)/i;

function cleanBaseName(name: string): string {
  let out = '';
  for (const ch of name) {
    const code = ch.charCodeAt(0);
    if (code <= 31 || code === 127 || '\\/:*?"<>|'.includes(ch)) continue;
    out += ch;
  }
  out = out.replace(/\.{2,}/g, '.').replace(/^[.\s]+/, '').replace(/[.\s]+$/, '').slice(0, 120);
  if (WINDOWS_RESERVED.test(out)) out = `_${out}`;
  return out;
}

/** Defense-in-depth validation of renderer-originated save requests inside the main process. */
export function validateSavePayload(raw: unknown): SaveValidation {
  if (!raw || typeof raw !== 'object') return { ok: false, error: 'طلب حفظ غير صالح.' };
  const r = raw as Record<string, unknown>;
  if (!(r.bytes instanceof Uint8Array)) return { ok: false, error: 'بيانات الملف غير صالحة.' };
  if (r.bytes.byteLength === 0 || r.bytes.byteLength > MAX_NATIVE_SAVE_BYTES) {
    return { ok: false, error: 'حجم الملف يتجاوز الحد المسموح (200 ميغابايت).' };
  }
  if (typeof r.mimeType !== 'string' || typeof r.extension !== 'string') {
    return { ok: false, error: 'نوع الملف غير محدد.' };
  }
  const allowedExts = ALLOWED_SAVE_TYPES[r.mimeType];
  const ext = r.extension.toLowerCase();
  if (!allowedExts || !allowedExts.includes(ext)) {
    return { ok: false, error: 'صيغة الملف غير مسموحة.' };
  }
  if (typeof r.suggestedName !== 'string' || !r.suggestedName.trim()) {
    return { ok: false, error: 'اسم الملف غير صالح.' };
  }
  const withoutExt = r.suggestedName.toLowerCase().endsWith(ext)
    ? r.suggestedName.slice(0, -ext.length)
    : r.suggestedName;
  const base = cleanBaseName(withoutExt);
  if (!base) return { ok: false, error: 'اسم الملف غير صالح.' };

  return {
    ok: true,
    value: {
      bytes: r.bytes,
      fileName: `${base}${ext === '.jpeg' ? '.jpg' : ext}`,
      mimeType: r.mimeType,
      extension: ext === '.jpeg' ? '.jpg' : ext,
    },
  };
}

/** Dev server URL is honored ONLY when unpackaged and pointing to loopback HTTP. */
export function resolveDevServerUrl(raw: string | undefined, isPackaged: boolean): string | null {
  if (isPackaged || !raw) return null;
  try {
    const url = new URL(raw);
    if (url.protocol !== 'http:') return null;
    if (url.hostname !== 'localhost' && url.hostname !== '127.0.0.1') return null;
    return url.origin + '/';
  } catch {
    return null;
  }
}

/** Extracts an associated `.iqdoc` file path from Windows/Linux CLI arguments. */
export function extractIqdocPathFromArgv(argv: readonly string[]): string | null {
  for (let i = argv.length - 1; i >= 1; i--) {
    const arg = argv[i];
    if (!arg || arg.startsWith('-')) continue;
    if (arg.toLowerCase().endsWith('.iqdoc')) return arg;
  }
  return null;
}

export function isTrustedRendererUrl(frameUrl: string, devServerUrl: string | null): boolean {
  if (frameUrl.startsWith(`${APP_ORIGIN}/`) || frameUrl === APP_ORIGIN) return true;
  if (devServerUrl && frameUrl.startsWith(devServerUrl)) return true;
  return false;
}
