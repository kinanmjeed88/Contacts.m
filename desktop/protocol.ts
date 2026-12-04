/**
 * Single source of truth for the Electron main <-> preload <-> renderer IPC contract.
 * MUST NOT import `electron` or touch DOM globals so all three processes and unit tests can share it.
 */

export const IPC_CHANNELS = {
  ready: 'rasmi:ready',
  saveFile: 'rasmi:save-file',
  closeReady: 'rasmi:close-ready',
  beforeClose: 'rasmi:before-close',
  menu: 'rasmi:menu',
  openProjectText: 'rasmi:open-project-text',
} as const;

export interface DesktopSaveRequest {
  bytes: Uint8Array;
  suggestedName: string;
  mimeType: string;
  extension: string;
}

export type DesktopMenuCommand = 'print' | 'export-project' | 'reload-request';

export interface OpenedProjectPayload {
  name: string;
  text: string;
}

export type SaveFileResult = 'saved' | 'cancelled';

const MENU_COMMANDS: ReadonlySet<string> = new Set<DesktopMenuCommand>([
  'print',
  'export-project',
  'reload-request',
]);

export function isDesktopMenuCommand(v: unknown): v is DesktopMenuCommand {
  return typeof v === 'string' && MENU_COMMANDS.has(v);
}

export function isOpenedProjectPayload(v: unknown): v is OpenedProjectPayload {
  if (!v || typeof v !== 'object') return false;
  const r = v as Record<string, unknown>;
  return typeof r.name === 'string' && typeof r.text === 'string';
}

/** Narrow, auditable surface exposed by the sandboxed preload via contextBridge. */
export interface RasmiDesktopBridge {
  readonly kind: 'electron';
  readonly platform: string;
  saveFile(request: DesktopSaveRequest): Promise<SaveFileResult>;
  ready(): Promise<OpenedProjectPayload[]>;
  notifyCloseReady(): void;
  onMenuCommand(callback: (cmd: DesktopMenuCommand) => void): () => void;
  onOpenProjectText(callback: (doc: OpenedProjectPayload) => void): () => void;
  onBeforeClose(callback: () => void): () => void;
}
