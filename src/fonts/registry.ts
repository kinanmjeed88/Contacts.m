export interface FontDefinition {
  family: string;
  arabicLabel: string;
  category: 'naskh' | 'kufi' | 'sans' | 'serif-latin';
  weights: number[];
  ttfFiles: string[];
}

/**
 * Single font registry shared by browser UI, canvas renderer and Node golden tests.
 * nodeFiles are relative to node_modules so Node tests register identical font binaries
 * (both Arabic and Latin subsets) under the exact same family names.
 */
export const FONT_REGISTRY: FontDefinition[] = [
  {
    family: 'Amiri',
    arabicLabel: 'الأميري (نسخ رسمي كلاسيكي)',
    category: 'naskh',
    weights: [400, 700],
    ttfFiles: ["Amiri-Regular.ttf", "Amiri-Bold.ttf", "Amiri-Italic.ttf"],
  },
  {
    family: 'Noto Naskh Arabic',
    arabicLabel: 'نوتو نسخ (نسخ حديث واضح)',
    category: 'naskh',
    weights: [400, 500, 600, 700],
    ttfFiles: ["NotoNaskhArabic-400.ttf", "NotoNaskhArabic-700.ttf"],
  },
  {
    family: 'Cairo',
    arabicLabel: 'القاهرة (عناوين حديثة)',
    category: 'sans',
    weights: [400, 600, 700, 800],
    ttfFiles: ["Cairo-400.ttf", "Cairo-700.ttf"],
  },
  {
    family: 'Tajawal',
    arabicLabel: 'تجوّل (هندسي نظيف)',
    category: 'sans',
    weights: [400, 500, 700, 800],
    ttfFiles: ["Tajawal-Regular.ttf", "Tajawal-Medium.ttf", "Tajawal-Bold.ttf", "Tajawal-ExtraBold.ttf"],
  },
  {
    family: 'Noto Kufi Arabic',
    arabicLabel: 'نوتو كوفي (كوفي رسمي)',
    category: 'kufi',
    weights: [400, 600, 700],
    ttfFiles: ["NotoKufiArabic-400.ttf", "NotoKufiArabic-700.ttf"],
  },
  {
    family: 'Lateef',
    arabicLabel: 'لطيف (نسخ انسيابي)',
    category: 'naskh',
    weights: [400, 700],
    ttfFiles: ["Lateef-Regular.ttf", "Lateef-Bold.ttf"],
  },
  {
    family: 'Noto Serif',
    arabicLabel: 'نوتو سيريف (لاتيني رسمي)',
    category: 'serif-latin',
    weights: [400, 700],
    ttfFiles: ["NotoSerif-400.ttf", "NotoSerif-700.ttf"],
  },
];

export const DEFAULT_FONT_FAMILY = 'Amiri';

export function buildCanvasFont(style: { fontFamily: string; fontSizePt: number; bold: boolean; italic: boolean }, fontSizePx: number): string {
  const weight = style.bold ? 700 : 400;
  const italic = style.italic ? 'italic ' : '';
  const family = style.fontFamily === 'Times New Roman' ? 'Noto Serif' : style.fontFamily;
  return `${italic}${weight} ${fontSizePx.toFixed(3)}px "${family}", "Noto Serif", serif`;
}

export const CANVAS_FONT_STACK = '"Amiri", "Noto Serif", serif';
export const LATIN_SERIF_STACK = '"Times New Roman", "Noto Serif", Georgia, serif';

let fontsReadyPromise: Promise<void> | null = null;

export function ensureFontsLoaded(): Promise<void> {
  if (typeof document === 'undefined' || !('fonts' in document)) return Promise.resolve();
  if (!fontsReadyPromise) {
    const loads: Promise<unknown>[] = [];
    for (const f of FONT_REGISTRY) {
      for (const w of f.weights) {
        loads.push(document.fonts.load(`${w} 16px "${f.family}"`, 'جمهورية العراق 2025'));
      }
    }
    fontsReadyPromise = Promise.allSettled(loads).then(() => undefined);
  }
  return fontsReadyPromise;
}
