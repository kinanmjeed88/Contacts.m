import { defineConfig } from "tsup";

const shared = {
  outDir: "dist-electron",
  target: "node22",
  platform: "node" as const,
  external: ["electron"],
  sourcemap: true,
  minify: false,
  splitting: false,
  // Cleaning is performed once before tsup starts (see desktop:compile) to avoid parallel clean races.
  clean: false,
};

export default defineConfig([
  {
    ...shared,
    entry: { main: "desktop/main.ts" },
    format: ["esm"],
    outExtension: () => ({ js: ".mjs" }),
  },
  {
    ...shared,
    // Sandboxed Electron preload scripts must be self-contained CommonJS bundles.
    entry: { preload: "desktop/preload.ts" },
    format: ["cjs"],
    outExtension: () => ({ js: ".cjs" }),
  },
]);
