import { defineConfig, type Plugin } from 'vitest/config';
import react from '@vitejs/plugin-react';
import { VitePWA } from 'vite-plugin-pwa';
import { buildMetaCsp } from './desktop/shared';

/**
 * Injects a strict Content-Security-Policy into built index.html only.
 * Dev server keeps HMR working without weakening any shipped artifact (Web/PWA, Electron, Android).
 */
function strictBuildCspPlugin(): Plugin {
  return {
    name: 'rasmi-strict-build-csp',
    apply: 'build',
    transformIndexHtml: {
      order: 'post',
      handler() {
        return [
          {
            tag: 'meta',
            attrs: { 'http-equiv': 'Content-Security-Policy', content: buildMetaCsp() },
            injectTo: 'head-prepend',
          },
          {
            tag: 'meta',
            attrs: { name: 'referrer', content: 'no-referrer' },
            injectTo: 'head-prepend',
          },
        ];
      },
    },
  };
}

export default defineConfig(({ mode }) => ({
  plugins: [
    react(),
    strictBuildCspPlugin(),
    VitePWA({
      // Native Android bundles serve every asset locally; official `disable` skips SW/manifest emission
      // while keeping `virtual:pwa-register` resolvable as a no-op so no build-time shims are needed.
      disable: mode === 'capacitor',
      strategies: 'generateSW',
      registerType: 'prompt',
      injectRegister: false,
      includeAssets: ['icons/favicon-32x32.png', 'icons/apple-touch-icon.png'],
      manifest: {
        id: './',
        name: 'رَسمي — محرّر الكتب الرسمية العراقية',
        short_name: 'رَسمي',
        description: 'إنشاء وتحرير وطباعة الكتب الرسمية العراقية بدقة المليمتر — يعمل محلياً دون اتصال بالإنترنت',
        lang: 'ar',
        dir: 'rtl',
        start_url: './',
        scope: './',
        display: 'standalone',
        orientation: 'any',
        background_color: '#0b1220',
        theme_color: '#0b1220',
        categories: ['productivity', 'business', 'utilities'],
        icons: [
          { src: 'icons/pwa-192x192.png', sizes: '192x192', type: 'image/png', purpose: 'any' },
          { src: 'icons/pwa-512x512.png', sizes: '512x512', type: 'image/png', purpose: 'any' },
          { src: 'icons/pwa-maskable-512x512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' },
        ],
      },
      workbox: {
        globPatterns: ['**/*.{js,css,html,png,jpg,jpeg,svg,ico,woff,woff2,webmanifest}'],
        maximumFileSizeToCacheInBytes: 6 * 1024 * 1024,
        navigateFallback: 'index.html',
        cleanupOutdatedCaches: true,
        // Editors must never skipWaiting mid-session; updates are applied explicitly after flushing autosave.
        skipWaiting: false,
        clientsClaim: false,
      },
    }),
  ],
  base: './',
  server: {
    host: '0.0.0.0',
    port: 5173,
    allowedHosts: true,
  },
  preview: {
    host: '0.0.0.0',
    port: 4173,
    allowedHosts: true,
  },
  build: {
    target: 'es2022',
    chunkSizeWarningLimit: 1200,
  },
  test: {
    environment: 'node',
    include: ['src/tests/**/*.test.ts'],
    testTimeout: 30000,
  },
}));
