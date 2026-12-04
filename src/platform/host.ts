import { Capacitor } from '@capacitor/core';
import type { RasmiDesktopBridge } from '../../desktop/protocol';

export type {
  DesktopMenuCommand,
  DesktopSaveRequest,
  OpenedProjectPayload,
  RasmiDesktopBridge,
  SaveFileResult,
} from '../../desktop/protocol';

declare global {
  interface Window {
    rasmiDesktop?: RasmiDesktopBridge;
  }
}

export function getDesktopBridge(): RasmiDesktopBridge | null {
  if (typeof window === 'undefined') return null;
  const bridge = window.rasmiDesktop;
  return bridge && bridge.kind === 'electron' ? bridge : null;
}

export type HostKind = 'electron' | 'capacitor' | 'web';

export function detectHostKind(): HostKind {
  if (getDesktopBridge()) return 'electron';
  if (Capacitor.isNativePlatform()) return 'capacitor';
  return 'web';
}
