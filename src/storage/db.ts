import type { AppSettings, AssetRecord, DocumentProject, TemplateDefinition } from '../core/types';

const DB_NAME = 'rasmi_official_letters_db';
const DB_VERSION = 1;

export interface RevisionEntry {
  id: string;
  projectId: string;
  createdAt: number;
  reason: 'autosave' | 'manual' | 'checkpoint';
  project: DocumentProject;
}

export interface AutosaveEntry {
  slot: 'current';
  projectId: string;
  savedAt: number;
  project: DocumentProject;
}

interface MemoryBackend {
  projects: Map<string, DocumentProject>;
  revisions: Map<string, RevisionEntry>;
  templates: Map<string, TemplateDefinition>;
  assets: Map<string, AssetRecord>;
  kv: Map<string, unknown>;
}

export interface StorageBackend {
  isPersistent: boolean;
  lastError: string | null;
  putProject(project: DocumentProject): Promise<void>;
  getProject(id: string): Promise<DocumentProject | undefined>;
  listProjects(): Promise<DocumentProject[]>;
  deleteProject(id: string): Promise<void>;
  addRevision(entry: RevisionEntry, keepLast?: number): Promise<void>;
  listRevisions(projectId: string): Promise<RevisionEntry[]>;
  getRevision(id: string): Promise<RevisionEntry | undefined>;
  putAutosave(project: DocumentProject): Promise<void>;
  getAutosave(): Promise<AutosaveEntry | undefined>;
  putTemplate(tpl: TemplateDefinition): Promise<void>;
  listTemplates(): Promise<TemplateDefinition[]>;
  deleteTemplate(id: string): Promise<void>;
  putAsset(asset: AssetRecord): Promise<void>;
  listAssets(): Promise<AssetRecord[]>;
  deleteAsset(id: string): Promise<void>;
  getSetting<T>(key: string): Promise<T | undefined>;
  setSetting<T>(key: string, value: T): Promise<void>;
}

function createMemoryBackend(reason: string): StorageBackend {
  const m: MemoryBackend = {
    projects: new Map(),
    revisions: new Map(),
    templates: new Map(),
    assets: new Map(),
    kv: new Map(),
  };
  return {
    isPersistent: false,
    lastError: reason,
    async putProject(p) { m.projects.set(p.id, structuredClone(p)); },
    async getProject(id) { const p = m.projects.get(id); return p ? structuredClone(p) : undefined; },
    async listProjects() { return [...m.projects.values()].sort((a, b) => b.updatedAt - a.updatedAt).map((p) => structuredClone(p)); },
    async deleteProject(id) {
      m.projects.delete(id);
      for (const [rid, r] of m.revisions) if (r.projectId === id) m.revisions.delete(rid);
    },
    async addRevision(entry, keepLast = 15) {
      m.revisions.set(entry.id, structuredClone(entry));
      const all = [...m.revisions.values()].filter((r) => r.projectId === entry.projectId).sort((a, b) => b.createdAt - a.createdAt);
      for (const old of all.slice(keepLast)) m.revisions.delete(old.id);
    },
    async listRevisions(pid) {
      return [...m.revisions.values()].filter((r) => r.projectId === pid).sort((a, b) => b.createdAt - a.createdAt).map((r) => structuredClone(r));
    },
    async getRevision(id) { const r = m.revisions.get(id); return r ? structuredClone(r) : undefined; },
    async putAutosave(p) { m.kv.set('autosave', { slot: 'current', projectId: p.id, savedAt: Date.now(), project: structuredClone(p) }); },
    async getAutosave() { return m.kv.get('autosave') as AutosaveEntry | undefined; },
    async putTemplate(t) { m.templates.set(t.id, structuredClone(t)); },
    async listTemplates() { return [...m.templates.values()].map((t) => structuredClone(t)); },
    async deleteTemplate(id) { m.templates.delete(id); },
    async putAsset(a) { m.assets.set(a.id, structuredClone(a)); },
    async listAssets() { return [...m.assets.values()].map((a) => structuredClone(a)); },
    async deleteAsset(id) { m.assets.delete(id); },
    async getSetting<T>(key: string) { return m.kv.get(`setting:${key}`) as T | undefined; },
    async setSetting<T>(key: string, value: T) { m.kv.set(`setting:${key}`, structuredClone(value)); },
  };
}

function reqToPromise<T>(req: IDBRequest<T>): Promise<T> {
  return new Promise((resolve, reject) => {
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error ?? new Error('IndexedDB request failed'));
  });
}

function txDone(tx: IDBTransaction): Promise<void> {
  return new Promise((resolve, reject) => {
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error ?? new Error('IndexedDB transaction failed'));
    tx.onabort = () => reject(tx.error ?? new Error('IndexedDB transaction aborted'));
  });
}

function openDatabase(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('IndexedDB غير متاح في هذا المتصفح.'));
      return;
    }
    const req = indexedDB.open(DB_NAME, DB_VERSION);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains('projects')) {
        const s = db.createObjectStore('projects', { keyPath: 'id' });
        s.createIndex('updatedAt', 'updatedAt');
      }
      if (!db.objectStoreNames.contains('revisions')) {
        const s = db.createObjectStore('revisions', { keyPath: 'id' });
        s.createIndex('projectId', 'projectId');
      }
      if (!db.objectStoreNames.contains('templates')) db.createObjectStore('templates', { keyPath: 'id' });
      if (!db.objectStoreNames.contains('assets')) db.createObjectStore('assets', { keyPath: 'id' });
      if (!db.objectStoreNames.contains('kv')) db.createObjectStore('kv', { keyPath: 'key' });
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error ?? new Error('تعذر فتح قاعدة البيانات المحلية.'));
    req.onblocked = () => reject(new Error('قاعدة البيانات مستخدمة في نافذة أخرى.'));
  });
}

class IndexedDbBackend implements StorageBackend {
  isPersistent = true;
  lastError: string | null = null;

  constructor(private dbPromise: Promise<IDBDatabase>) {}

  private async withStore<T>(storeName: string, mode: IDBTransactionMode, fn: (store: IDBObjectStore, tx: IDBTransaction) => Promise<T>): Promise<T> {
    try {
      const db = await this.dbPromise;
      const tx = db.transaction(storeName, mode);
      const result = await fn(tx.objectStore(storeName), tx);
      await txDone(tx);
      this.lastError = null;
      return result;
    } catch (err) {
      this.lastError = err instanceof Error ? err.message : String(err);
      throw err;
    }
  }

  async putProject(project: DocumentProject): Promise<void> {
    await this.withStore('projects', 'readwrite', async (store) => {
      await reqToPromise(store.put(structuredClone(project)));
    });
  }

  async getProject(id: string): Promise<DocumentProject | undefined> {
    return this.withStore('projects', 'readonly', (store) => reqToPromise(store.get(id)));
  }

  async listProjects(): Promise<DocumentProject[]> {
    const list = await this.withStore('projects', 'readonly', (store) => reqToPromise(store.getAll() as IDBRequest<DocumentProject[]>));
    return list.sort((a, b) => b.updatedAt - a.updatedAt);
  }

  async deleteProject(id: string): Promise<void> {
    const db = await this.dbPromise;
    const tx = db.transaction(['projects', 'revisions'], 'readwrite');
    tx.objectStore('projects').delete(id);
    const revStore = tx.objectStore('revisions');
    const idx = revStore.index('projectId');
    await new Promise<void>((resolve) => {
      const cur = idx.openKeyCursor(IDBKeyRange.only(id));
      cur.onsuccess = () => {
        const c = cur.result;
        if (!c) { resolve(); return; }
        revStore.delete(c.primaryKey);
        c.continue();
      };
      cur.onerror = () => resolve();
    });
    await txDone(tx);
  }

  async addRevision(entry: RevisionEntry, keepLast = 15): Promise<void> {
    await this.withStore('revisions', 'readwrite', async (store) => {
      await reqToPromise(store.put(structuredClone(entry)));
      const all = (await reqToPromise(store.index('projectId').getAll(entry.projectId))) as RevisionEntry[];
      all.sort((a, b) => b.createdAt - a.createdAt);
      for (const old of all.slice(keepLast)) store.delete(old.id);
    });
  }

  async listRevisions(projectId: string): Promise<RevisionEntry[]> {
    const all = (await this.withStore('revisions', 'readonly', (store) =>
      reqToPromise(store.index('projectId').getAll(projectId)),
    )) as RevisionEntry[];
    return all.sort((a, b) => b.createdAt - a.createdAt);
  }

  async getRevision(id: string): Promise<RevisionEntry | undefined> {
    return this.withStore('revisions', 'readonly', (store) => reqToPromise(store.get(id)));
  }

  async putAutosave(project: DocumentProject): Promise<void> {
    const entry: AutosaveEntry = { slot: 'current', projectId: project.id, savedAt: Date.now(), project: structuredClone(project) };
    await this.withStore('kv', 'readwrite', async (store) => {
      await reqToPromise(store.put({ key: 'autosave', value: entry }));
    });
  }

  async getAutosave(): Promise<AutosaveEntry | undefined> {
    const row = await this.withStore('kv', 'readonly', (store) => reqToPromise(store.get('autosave')));
    return (row as { value: AutosaveEntry } | undefined)?.value;
  }

  async putTemplate(tpl: TemplateDefinition): Promise<void> {
    await this.withStore('templates', 'readwrite', async (store) => {
      await reqToPromise(store.put(structuredClone(tpl)));
    });
  }

  async listTemplates(): Promise<TemplateDefinition[]> {
    return this.withStore('templates', 'readonly', (store) => reqToPromise(store.getAll()));
  }

  async deleteTemplate(id: string): Promise<void> {
    await this.withStore('templates', 'readwrite', async (store) => {
      await reqToPromise(store.delete(id));
    });
  }

  async putAsset(asset: AssetRecord): Promise<void> {
    await this.withStore('assets', 'readwrite', async (store) => {
      await reqToPromise(store.put(structuredClone(asset)));
    });
  }

  async listAssets(): Promise<AssetRecord[]> {
    return this.withStore('assets', 'readonly', (store) => reqToPromise(store.getAll()));
  }

  async deleteAsset(id: string): Promise<void> {
    await this.withStore('assets', 'readwrite', async (store) => {
      await reqToPromise(store.delete(id));
    });
  }

  async getSetting<T>(key: string): Promise<T | undefined> {
    const row = await this.withStore('kv', 'readonly', (store) => reqToPromise(store.get(`setting:${key}`)));
    return (row as { value: T } | undefined)?.value;
  }

  async setSetting<T>(key: string, value: T): Promise<void> {
    await this.withStore('kv', 'readwrite', async (store) => {
      await reqToPromise(store.put({ key: `setting:${key}`, value: structuredClone(value) }));
    });
  }
}

let backendSingleton: StorageBackend | null = null;

export function getStorage(): StorageBackend {
  if (!backendSingleton) {
    try {
      if (typeof indexedDB === 'undefined') {
        backendSingleton = createMemoryBackend('IndexedDB غير مدعوم في هذه البيئة.');
      } else {
        backendSingleton = new IndexedDbBackend(openDatabase());
      }
    } catch (e) {
      backendSingleton = createMemoryBackend(e instanceof Error ? e.message : 'تعذر تهيئة التخزين.');
    }
  }
  return backendSingleton;
}

export const DEFAULT_APP_SETTINGS: AppSettings = {
  defaultTemplateId: 'blank-official',
  defaultDpi: 300,
  defaultPagePreset: 'A4',
  defaultFontFamily: 'Amiri',
  defaultFontSizePt: 14,
  gridSizeMm: 5,
  snapToGrid: false,
  snapToGuides: true,
  showGrid: false,
  showRulers: true,
  showMargins: true,
  allowOutOfPage: false,
  autosaveMs: 1200,
  theme: 'dark',
};

export async function loadSettings(): Promise<AppSettings> {
  try {
    const saved = await getStorage().getSetting<Partial<AppSettings>>('appSettings');
    return { ...DEFAULT_APP_SETTINGS, ...(saved ?? {}) };
  } catch {
    return { ...DEFAULT_APP_SETTINGS };
  }
}

export async function saveSettings(settings: AppSettings): Promise<void> {
  await getStorage().setSetting('appSettings', settings);
}
