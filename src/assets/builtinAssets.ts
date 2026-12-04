import manifest from './generatedManifest.json';
import type { AssetKind, AssetRecord } from '../core/types';

export interface OriginalManifestEntry {
  file: string;
  width: number;
  height: number;
  aspectRatio: number;
  a4Deviation: number;
  horizontalLinesY: number[];
  verticalLinesX: number[];
  headerSeparatorY: number | null;
  paperColorHex: string;
  isGrayscaleScan: boolean;
  md5: string;
  bytes: number;
}

export interface ExtractedAssetEntry {
  id: string;
  label: string;
  category: 'logo' | 'stamp' | 'pattern';
  url: string;
  widthPx: number;
  heightPx: number;
  sourceFile: string;
  sourceBoxNormalized: number[];
}

export const ORIGINAL_SCANS = manifest.originals as OriginalManifestEntry[];
export const EXACT_DUPLICATES = manifest.duplicates as { file: string; exactDuplicateOf: string }[];
export const SIMILAR_PAIRS = manifest.similarPairs as { a: string; b: string; phash256Distance: number }[];
export const EXTRACTED_ASSETS = manifest.assets as ExtractedAssetEntry[];

function categoryToKind(category: ExtractedAssetEntry['category']): AssetKind {
  if (category === 'logo') return 'logo';
  if (category === 'stamp') return 'stamp';
  return 'pattern';
}

export function getBuiltinAssetRecords(): Record<string, AssetRecord> {
  const out: Record<string, AssetRecord> = {};
  for (const a of EXTRACTED_ASSETS) {
    out[a.id] = {
      id: a.id,
      name: a.label,
      kind: categoryToKind(a.category),
      src: a.url,
      widthPx: a.widthPx,
      heightPx: a.heightPx,
      mimeType: 'image/png',
      builtin: true,
      sourceFile: a.sourceFile,
      createdAt: 0,
    };
  }
  for (const scan of ORIGINAL_SCANS) {
    const id = `scan:${scan.file}`;
    out[id] = {
      id,
      name: `أصل ممسوح: ${scan.file}`,
      kind: 'scan',
      src: `assets/originals/${scan.file}`,
      widthPx: scan.width,
      heightPx: scan.height,
      mimeType: 'image/jpeg',
      bytes: scan.bytes,
      builtin: true,
      sourceFile: scan.file,
      createdAt: 0,
    };
  }
  return out;
}

export const BUILTIN_ASSETS: Record<string, AssetRecord> = getBuiltinAssetRecords();

export function getOriginalScan(file: string): OriginalManifestEntry | undefined {
  return ORIGINAL_SCANS.find((s) => s.file === file);
}

export function builtinAssetId(file: string): string {
  return `scan:${file}`;
}
