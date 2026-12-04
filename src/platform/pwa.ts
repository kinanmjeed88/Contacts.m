import { registerSW } from 'virtual:pwa-register';
import { Capacitor } from '@capacitor/core';
import { getDesktopBridge } from './host';

export interface PwaHooks {
  onOfflineReady: () => void;
  onNeedRefresh: (applyUpdate: () => Promise<void>) => void;
}

/**
 * Registers the Workbox service worker ONLY for real web/PWA deployments over secure HTTP(S).
 * VitePWA `disable: true` in `--mode capacitor` turns `registerSW` into an official no-op, and the
 * runtime guards below additionally prevent any registration inside Electron or native WebViews.
 */
export function initPwa(hooks: PwaHooks): void {
  if (!import.meta.env.PROD || import.meta.env.MODE === 'capacitor') return;
  if (getDesktopBridge() || Capacitor.isNativePlatform()) return;
  if (location.protocol !== 'https:' && location.hostname !== 'localhost' && location.hostname !== '127.0.0.1') {
    return;
  }
  const update = registerSW({
    immediate: true,
    onOfflineReady: hooks.onOfflineReady,
    onNeedRefresh: () => hooks.onNeedRefresh(() => update(true)),
  });
}
