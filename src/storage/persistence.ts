import { createId } from '../core/id';
import type { DocumentProject } from '../core/types';
import { getStorage, type StorageBackend } from './db';

export type SaveState = 'idle' | 'saving' | 'saved' | 'error';

export interface AutosaveCallbacks {
  onStateChange?: (state: SaveState, savedAt?: number, error?: string) => void;
}

/**
 * Debounced, failure-isolated autosave manager.
 * Writes to both the project store and a dedicated recovery slot; captures periodic revisions
 * so an interrupted session or corrupted latest write never destroys earlier work.
 */
export class AutosaveController {
  private timer: ReturnType<typeof setTimeout> | null = null;
  private revisionTimer = 0;
  private lastSerialized = '';
  private disposed = false;
  private inFlight: Promise<void> = Promise.resolve();

  constructor(
    private storage: StorageBackend = getStorage(),
    private delayMs = 1200,
    private callbacks: AutosaveCallbacks = {},
    private revisionIntervalMs = 60_000,
  ) {}

  schedule(project: DocumentProject) {
    if (this.disposed) return;
    if (this.timer) clearTimeout(this.timer);
    this.timer = setTimeout(() => {
      this.timer = null;
      void this.saveNow(project, 'autosave');
    }, this.delayMs);
  }

  saveNow(project: DocumentProject, reason: 'autosave' | 'manual' | 'checkpoint' = 'manual'): Promise<void> {
    if (this.timer) {
      clearTimeout(this.timer);
      this.timer = null;
    }
    this.callbacks.onStateChange?.('saving');
    const run = async () => {
      const serialized = JSON.stringify(project);
      try {
        await this.storage.putAutosave(project);
        await this.storage.putProject(project);
        const now = Date.now();
        if (reason === 'manual' || reason === 'checkpoint' || now - this.revisionTimer >= this.revisionIntervalMs) {
          this.revisionTimer = now;
          await this.storage.addRevision({
            id: createId('rev'),
            projectId: project.id,
            createdAt: now,
            reason,
            project,
          });
        }
        this.lastSerialized = serialized;
        if (!this.disposed) this.callbacks.onStateChange?.('saved', now);
      } catch (err) {
        const msg = err instanceof Error ? err.message : 'فشل الحفظ المحلي';
        if (!this.disposed) this.callbacks.onStateChange?.('error', undefined, msg);
      }
    };
    this.inFlight = this.inFlight.then(run, run);
    return this.inFlight;
  }

  hasChanges(project: DocumentProject): boolean {
    return JSON.stringify(project) !== this.lastSerialized;
  }

  setDelay(ms: number) {
    this.delayMs = Math.max(300, ms);
  }

  async flush(project?: DocumentProject) {
    if (project && this.timer) await this.saveNow(project, 'checkpoint');
    await this.inFlight;
  }

  dispose() {
    this.disposed = true;
    if (this.timer) clearTimeout(this.timer);
    this.timer = null;
  }
}
