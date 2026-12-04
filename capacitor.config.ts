import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'iq.rasmi.letters',
  appName: 'رَسمي',
  webDir: 'dist',
  // Secure-context origin on Android System WebView: reliable IndexedDB & local asset isolation,
  // all served from the on-device bundle via WebViewAssetLoader (zero network traffic).
  server: {
    androidScheme: 'https',
  },
  android: {
    allowMixedContent: false,
    captureInput: true,
  },
};

export default config;
