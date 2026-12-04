import { app, BrowserWindow, Menu, dialog, ipcMain, net, protocol, screen, session, shell } from 'electron';
import type { MenuItemConstructorOptions, OpenDialogOptions } from 'electron';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import {
  APP_ORIGIN,
  DEFAULT_WINDOW_BOUNDS,
  MAX_NATIVE_PROJECT_BYTES,
  buildHeaderCsp,
  extractIqdocPathFromArgv,
  isTrustedRendererUrl,
  mimeTypeForFile,
  resolveAppResourcePath,
  resolveDevServerUrl,
  sanitizeWindowState,
  validateSavePayload,
  type WindowBounds,
} from './shared';
import { IPC_CHANNELS } from './protocol';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const DIST_ROOT = path.resolve(__dirname, '..', 'dist');
const PRELOAD_PATH = path.join(__dirname, 'preload.cjs');
// Packaged inside app.asar via dist/** (buildResources is intentionally NOT bundled by electron-builder)
const ICON_PATH = path.join(DIST_ROOT, 'icons', 'pwa-512x512.png');
const STATE_FILE = () => path.join(app.getPath('userData'), 'window-state.json');

// Privileged standard/secure scheme must be registered before app 'ready'.
protocol.registerSchemesAsPrivileged([
  {
    scheme: 'app',
    privileges: {
      standard: true,
      secure: true,
      supportFetchAPI: true,
      stream: true,
      corsEnabled: true,
      bypassCSP: false,
    },
  },
]);

const devServerUrl = resolveDevServerUrl(process.env.VITE_DEV_SERVER_URL, app.isPackaged);
let mainWindow: BrowserWindow | null = null;
let allowClose = false;
let rendererReady = false;
const pendingProjectTexts: { name: string; text: string }[] = [];

function loadWindowBounds(): WindowBounds {
  try {
    const raw: unknown = JSON.parse(fs.readFileSync(STATE_FILE(), 'utf8'));
    return sanitizeWindowState(raw, screen.getAllDisplays().map((d) => d.workArea));
  } catch {
    return sanitizeWindowState(null, screen.getAllDisplays().map((d) => d.workArea));
  }
}

function persistWindowBounds(win: BrowserWindow): void {
  try {
    const isMax = win.isMaximized();
    const prev = loadWindowBounds();
    const b = isMax && prev.x !== undefined ? prev : { ...win.getNormalBounds(), maximized: isMax };
    const payload: WindowBounds = { x: b.x, y: b.y, width: b.width, height: b.height, maximized: isMax };
    fs.mkdirSync(path.dirname(STATE_FILE()), { recursive: true });
    const tmp = `${STATE_FILE()}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(payload), 'utf8');
    fs.renameSync(tmp, STATE_FILE());
  } catch {
    // Non-fatal: window geometry persistence must never crash the app
  }
}

async function readProjectFileSafely(filePath: string): Promise<{ name: string; text: string } | null> {
  try {
    if (!filePath.toLowerCase().endsWith('.iqdoc')) return null;
    const stat = await fs.promises.stat(filePath);
    if (!stat.isFile() || stat.size <= 0 || stat.size > MAX_NATIVE_PROJECT_BYTES) {
      await dialog.showMessageBox({
        type: 'warning',
        title: 'رَسمي',
        message: 'حجم ملف المشروع غير صالح أو يتجاوز 80 ميغابايت.',
      });
      return null;
    }
    const text = await fs.promises.readFile(filePath, 'utf8');
    return { name: path.basename(filePath), text };
  } catch {
    return null;
  }
}

function deliverProject(doc: { name: string; text: string }): void {
  if (rendererReady && mainWindow && !mainWindow.isDestroyed()) {
    mainWindow.webContents.send(IPC_CHANNELS.openProjectText, doc);
  } else {
    pendingProjectTexts.push(doc);
  }
}

async function promptOpenProject(): Promise<void> {
  if (!mainWindow) return;
  const opts: OpenDialogOptions = {
    title: 'فتح مشروع رَسمي',
    properties: ['openFile'],
    filters: [
      { name: 'مشروع رَسمي (.iqdoc)', extensions: ['iqdoc'] },
      { name: 'JSON', extensions: ['json'] },
    ],
  };
  const { canceled, filePaths } = await dialog.showOpenDialog(mainWindow, opts);
  if (canceled || !filePaths[0]) return;
  const doc = await readProjectFileSafely(filePaths[0]);
  if (doc) deliverProject(doc);
}

function buildAppMenu(win: BrowserWindow): void {
  const send = (cmd: 'print' | 'export-project') => () => win.webContents.send(IPC_CHANNELS.menu, cmd);
  const template: MenuItemConstructorOptions[] = [
    {
      label: 'ملف',
      submenu: [
        { label: 'فتح مشروع (.iqdoc)…', accelerator: 'CmdOrCtrl+O', click: () => void promptOpenProject() },
        { label: 'حفظ نسخة مشروع (.iqdoc)…', accelerator: 'CmdOrCtrl+Shift+S', click: send('export-project') },
        { type: 'separator' },
        { label: 'طباعة بالحجم الفعلي…', accelerator: 'CmdOrCtrl+P', click: send('print') },
        { type: 'separator' },
        { label: 'خروج', role: 'quit' },
      ],
    },
    {
      label: 'عرض',
      submenu: [
        { label: 'ملء الشاشة', role: 'togglefullscreen' },
        { label: 'إعادة تحميل الواجهة', accelerator: 'F5', click: () => win.webContents.send(IPC_CHANNELS.menu, 'reload-request') },
        ...(app.isPackaged ? [] : [{ label: 'أدوات المطور', role: 'toggleDevTools' as const }]),
      ],
    },
    {
      label: 'مساعدة',
      submenu: [
        {
          label: 'حول رَسمي',
          click: () => {
            void dialog.showMessageBox(win, {
              type: 'info',
              title: 'حول رَسمي',
              message: `رَسمي — محرّر الكتب الرسمية العراقية\nالإصدار ${app.getVersion()}`,
              detail: 'يعمل محلياً بالكامل دون اتصال بالإنترنت.\nمطابقة أصلية وطبقات قابلة للتحرير بدقة المليمتر.',
            });
          },
        },
      ],
    },
  ];
  // macOS requires standard edit roles for native clipboard shortcuts; Windows/Linux use in-editor shortcuts
  if (process.platform === 'darwin') {
    template.splice(1, 0, {
      label: 'تحرير',
      submenu: [
        { role: 'undo' }, { role: 'redo' }, { type: 'separator' },
        { role: 'cut' }, { role: 'copy' }, { role: 'paste' }, { role: 'selectAll' },
      ],
    });
  }
  Menu.setApplicationMenu(Menu.buildFromTemplate(template));
}

let boundsPersistTimer: NodeJS.Timeout | null = null;

function schedulePersistWindowBounds(win: BrowserWindow): void {
  if (boundsPersistTimer) clearTimeout(boundsPersistTimer);
  boundsPersistTimer = setTimeout(() => {
    boundsPersistTimer = null;
    if (!win.isDestroyed()) persistWindowBounds(win);
  }, 250);
}

function createMainWindow(): BrowserWindow {
  const bounds = loadWindowBounds();
  const win = new BrowserWindow({
    ...DEFAULT_WINDOW_BOUNDS,
    ...bounds,
    show: false,
    backgroundColor: '#0b1220',
    icon: ICON_PATH,
    autoHideMenuBar: process.platform !== 'darwin',
    title: 'رَسمي — محرّر الكتب الرسمية العراقية',
    webPreferences: {
      preload: PRELOAD_PATH,
      contextIsolation: true,
      nodeIntegration: false,
      nodeIntegrationInWorker: false,
      nodeIntegrationInSubFrames: false,
      sandbox: true,
      webSecurity: true,
      allowRunningInsecureContent: false,
      spellcheck: false,
      devTools: !app.isPackaged,
    },
  });

  win.once('ready-to-show', () => {
    if (bounds.maximized) win.maximize();
    win.show();
  });

  win.on('maximize', () => schedulePersistWindowBounds(win));
  win.on('unmaximize', () => schedulePersistWindowBounds(win));
  win.on('resized', () => schedulePersistWindowBounds(win));
  win.on('moved', () => schedulePersistWindowBounds(win));

  // Autosave durability is handled by explicit close/reload flush handshakes below;
  // bypass DOM beforeunload cancellation once flushed so native close/reload never hangs.
  win.webContents.on('will-prevent-unload', (event) => event.preventDefault());

  win.webContents.setWindowOpenHandler(({ url }) => {
    if (/^https:\/\//i.test(url)) void shell.openExternal(url);
    return { action: 'deny' };
  });
  win.webContents.on('will-navigate', (event, url) => {
    if (!isTrustedRendererUrl(url, devServerUrl)) event.preventDefault();
  });

  win.on('close', (event) => {
    if (allowClose) return;
    event.preventDefault();
    let finished = false;
    const onReady = () => finish();
    // Bounded wait: never trap the user if the renderer is unresponsive
    const timer = setTimeout(finish, 900);
    function finish() {
      if (finished) return;
      finished = true;
      clearTimeout(timer);
      ipcMain.removeListener(IPC_CHANNELS.closeReady, onReady);
      if (boundsPersistTimer) {
        clearTimeout(boundsPersistTimer);
        boundsPersistTimer = null;
      }
      allowClose = true;
      persistWindowBounds(win);
      win.close();
    }
    ipcMain.once(IPC_CHANNELS.closeReady, onReady);
    win.webContents.send(IPC_CHANNELS.beforeClose);
  });

  win.on('closed', () => {
    if (mainWindow === win) mainWindow = null;
  });

  buildAppMenu(win);
  if (devServerUrl) void win.loadURL(devServerUrl);
  else void win.loadURL(`${APP_ORIGIN}/index.html`);
  return win;
}

const gotLock = app.requestSingleInstanceLock();
if (!gotLock) {
  app.quit();
} else {
  app.on('second-instance', (_event, argv) => {
    if (mainWindow) {
      if (mainWindow.isMinimized()) mainWindow.restore();
      mainWindow.focus();
    }
    const filePath = extractIqdocPathFromArgv(argv);
    if (filePath) void readProjectFileSafely(filePath).then((doc) => doc && deliverProject(doc));
  });

  void app.whenReady().then(() => {
    const defaultSession = session.defaultSession;
    defaultSession.setPermissionRequestHandler((_wc, _permission, callback) => callback(false));
    defaultSession.setPermissionCheckHandler(() => false);
    defaultSession.webRequest.onHeadersReceived((details, callback) => {
      const isAppOrigin = details.url.startsWith(`${APP_ORIGIN}/`);
      callback({
        responseHeaders: {
          ...details.responseHeaders,
          ...(isAppOrigin
            ? {
                'Content-Security-Policy': [buildHeaderCsp()],
                'X-Content-Type-Options': ['nosniff'],
                'Referrer-Policy': ['no-referrer'],
              }
            : {}),
        },
      });
    });

    protocol.handle('app', async (request) => {
      const resolved = resolveAppResourcePath(DIST_ROOT, request.url);
      if (resolved.kind === 'denied') {
        return new Response('Forbidden', { status: 403, headers: { 'Content-Type': 'text/plain; charset=utf-8' } });
      }
      let filePath = resolved.filePath;
      try {
        const st = await fs.promises.stat(filePath);
        if (!st.isFile()) throw new Error('not-file');
      } catch {
        if (resolved.spaFallback) filePath = path.join(DIST_ROOT, 'index.html');
        else return new Response('Not Found', { status: 404, headers: { 'Content-Type': 'text/plain; charset=utf-8' } });
      }
      const upstream = await net.fetch(pathToFileURL(filePath).toString());
      const headers = new Headers(upstream.headers);
      headers.set('Content-Type', mimeTypeForFile(filePath));
      headers.set('X-Content-Type-Options', 'nosniff');
      // Local disk reads are already instant; no-cache prevents stale assets after app upgrades.
      headers.set('Cache-Control', 'no-cache');
      return new Response(upstream.body, { status: 200, headers });
    });

    ipcMain.handle(IPC_CHANNELS.ready, (event) => {
      if (!isTrustedRendererUrl(event.senderFrame?.url ?? '', devServerUrl)) return [];
      rendererReady = true;
      return pendingProjectTexts.splice(0);
    });

    ipcMain.handle(IPC_CHANNELS.saveFile, async (event, payload: unknown): Promise<'saved' | 'cancelled'> => {
      if (!isTrustedRendererUrl(event.senderFrame?.url ?? '', devServerUrl)) return 'cancelled';
      const validated = validateSavePayload(payload);
      if (!validated.ok) {
        await dialog.showMessageBox({ type: 'error', title: 'تعذر الحفظ', message: validated.error });
        return 'cancelled';
      }
      const { fileName, bytes, mimeType, extension } = validated.value;
      const owner = BrowserWindow.fromWebContents(event.sender) ?? mainWindow;
      const dialogOptions = {
        title: 'حفظ الملف',
        defaultPath: path.join(app.getPath('documents'), fileName),
        filters: [{ name: fileName.endsWith('.iqdoc') ? 'مشروع رَسمي' : mimeType, extensions: [extension.slice(1)] }],
      };
      const result = owner
        ? await dialog.showSaveDialog(owner, dialogOptions)
        : await dialog.showSaveDialog(dialogOptions);
      if (result.canceled || !result.filePath) return 'cancelled';
      const finalPath = result.filePath.toLowerCase().endsWith(extension)
        ? result.filePath
        : `${result.filePath}${extension}`;
      await fs.promises.writeFile(finalPath, bytes);
      return 'saved';
    });

    mainWindow = createMainWindow();

    const startupFile = extractIqdocPathFromArgv(process.argv);
    if (startupFile) {
      void readProjectFileSafely(startupFile).then((doc) => doc && deliverProject(doc));
    }

    app.on('activate', () => {
      if (BrowserWindow.getAllWindows().length === 0) mainWindow = createMainWindow();
    });
  });

  app.on('open-file', (event, filePath) => {
    event.preventDefault();
    void readProjectFileSafely(filePath).then((doc) => doc && deliverProject(doc));
  });

  app.on('window-all-closed', () => {
    if (process.platform !== 'darwin') app.quit();
  });
}
