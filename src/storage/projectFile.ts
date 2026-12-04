import { createId } from '../core/id';
import { MAX_PROJECT_FILE_BYTES, sanitizeFilename, validateProjectData } from '../core/validation';
import type { DocumentProject } from '../core/types';
import { getDesktopBridge } from '../platform/host';

export const PROJECT_FILE_EXTENSION = '.iqdoc';
export const PROJECT_MIME_TYPE = 'application/json';

export interface ProjectFileEnvelope {
  format: 'iq-official-letter';
  formatVersion: 1;
  exportedAt: string;
  appVersion: string;
  project: DocumentProject;
}

export function serializeProject(project: DocumentProject): string {
  const envelope: ProjectFileEnvelope = {
    format: 'iq-official-letter',
    formatVersion: 1,
    exportedAt: new Date().toISOString(),
    appVersion: '1.0.0',
    project,
  };
  return JSON.stringify(envelope, null, 2);
}

export function parseProjectFile(text: string): { ok: true; project: DocumentProject } | { ok: false; errors: string[] } {
  if (text.length > MAX_PROJECT_FILE_BYTES) {
    return { ok: false, errors: ['ملف المشروع يتجاوز الحد الأقصى المسموح (80 ميغابايت).'] };
  }
  let raw: unknown;
  try {
    raw = JSON.parse(text);
  } catch {
    return { ok: false, errors: ['تعذر قراءة ملف المشروع: صيغة JSON غير صالحة.'] };
  }
  const candidate = raw && typeof raw === 'object' && 'project' in (raw as Record<string, unknown>)
    ? (raw as ProjectFileEnvelope).project
    : raw;
  const result = validateProjectData(candidate);
  if (!result.ok || !result.project) return { ok: false, errors: result.errors };
  return { ok: true, project: result.project };
}

export function cloneProjectAsCopy(source: DocumentProject, newName?: string): DocumentProject {
  const now = Date.now();
  return {
    ...structuredClone(source),
    id: createId('proj'),
    name: newName ?? `${source.name} - نسخة`,
    createdAt: now,
    updatedAt: now,
  };
}

export function downloadBlob(blob: Blob, filename: string): void {
  const safe = sanitizeFilename(filename);
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = safe;
  a.rel = 'noopener';
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 30_000);
}

interface SaveFilePickerHandle {
  createWritable(): Promise<{ write(data: Blob): Promise<void>; close(): Promise<void> }>;
}

interface SaveFilePickerOptions {
  suggestedName?: string;
  types?: { description: string; accept: Record<string, string[]> }[];
}

/** Uses File System Access API when available (lets user choose folder/file), falls back to download. */
export async function saveBlobWithPicker(
  blob: Blob,
  suggestedName: string,
  mimeType: string,
  extension: string,
): Promise<'saved' | 'cancelled'> {
  const safeName = sanitizeFilename(suggestedName);
  const finalName = safeName.endsWith(extension) ? safeName : `${safeName}${extension}`;

  // 1) Native desktop (Electron): validated IPC -> OS Save dialog
  const desktop = getDesktopBridge();
  if (desktop) {
    const bytes = new Uint8Array(await blob.arrayBuffer());
    return desktop.saveFile({ bytes, suggestedName: finalName, mimeType, extension });
  }

  // 2) Web browsers with File System Access API (Chrome / Edge)
  const picker = (window as unknown as { showSaveFilePicker?: (opts: SaveFilePickerOptions) => Promise<SaveFilePickerHandle> }).showSaveFilePicker;
  if (typeof picker === 'function') {
    try {
      const handle = await picker({
        suggestedName: finalName,
        types: [{ description: 'ملف الإخراج', accept: { [mimeType]: [extension] } }],
      });
      const writable = await handle.createWritable();
      await writable.write(blob);
      await writable.close();
      return 'saved';
    } catch (err) {
      if (err instanceof DOMException && err.name === 'AbortError') return 'cancelled';
      // Fallback to classic download when picker is blocked (e.g., sandboxed iframe)
      downloadBlob(blob, finalName);
      return 'saved';
    }
  }
  // 3) Universal fallback (Firefox / Safari / Android WebView)
  downloadBlob(blob, finalName);
  return 'saved';
}
