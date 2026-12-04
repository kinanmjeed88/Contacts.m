import { contextBridge, ipcRenderer } from 'electron';
import type { IpcRendererEvent } from 'electron';
import {
  IPC_CHANNELS,
  isDesktopMenuCommand,
  isOpenedProjectPayload,
  type DesktopMenuCommand,
  type DesktopSaveRequest,
  type OpenedProjectPayload,
  type RasmiDesktopBridge,
  type SaveFileResult,
} from './protocol';

function subscribe<T>(channel: string, guard: (v: unknown) => v is T, callback: (value: T) => void): () => void {
  const listener = (_event: IpcRendererEvent, value: unknown) => {
    if (guard(value)) callback(value);
  };
  ipcRenderer.on(channel, listener);
  return () => {
    ipcRenderer.removeListener(channel, listener);
  };
}

const api: RasmiDesktopBridge = {
  kind: 'electron',
  platform: process.platform,
  saveFile(request: DesktopSaveRequest): Promise<SaveFileResult> {
    return ipcRenderer.invoke(IPC_CHANNELS.saveFile, request) as Promise<SaveFileResult>;
  },
  ready(): Promise<OpenedProjectPayload[]> {
    return ipcRenderer.invoke(IPC_CHANNELS.ready) as Promise<OpenedProjectPayload[]>;
  },
  notifyCloseReady(): void {
    ipcRenderer.send(IPC_CHANNELS.closeReady);
  },
  onMenuCommand(callback: (cmd: DesktopMenuCommand) => void): () => void {
    return subscribe(IPC_CHANNELS.menu, isDesktopMenuCommand, callback);
  },
  onOpenProjectText(callback: (doc: OpenedProjectPayload) => void): () => void {
    return subscribe(IPC_CHANNELS.openProjectText, isOpenedProjectPayload, callback);
  },
  onBeforeClose(callback: () => void): () => void {
    const listener = () => callback();
    ipcRenderer.on(IPC_CHANNELS.beforeClose, listener);
    return () => {
      ipcRenderer.removeListener(IPC_CHANNELS.beforeClose, listener);
    };
  },
};

contextBridge.exposeInMainWorld('rasmiDesktop', api);
