import { createId } from '../core/id';
import type { TextStyle } from '../core/types';
import { getStorage } from './db';

export interface SavedTextStyle {
  id: string;
  name: string;
  style: TextStyle;
  lineHeight: number;
  align: 'right' | 'center' | 'left' | 'justify';
}

const STYLES_KEY = 'savedTextStyles';
const COLORS_KEY = 'customColors';

export const DEFAULT_SAVED_STYLES: SavedTextStyle[] = [
  {
    id: 'preset-subject',
    name: 'عنوان الموضوع (غامق مسطر)',
    style: { fontFamily: 'Amiri', fontSizePt: 15, bold: true, italic: false, underline: true, strike: false, color: '#111111' },
    lineHeight: 1.35,
    align: 'center',
  },
  {
    id: 'preset-body',
    name: 'متن رسمي مضبوط',
    style: { fontFamily: 'Amiri', fontSizePt: 13.5, bold: false, italic: false, underline: false, strike: false, color: '#111111' },
    lineHeight: 1.5,
    align: 'justify',
  },
  {
    id: 'preset-cc',
    name: 'قائمة نسخة منه إلى',
    style: { fontFamily: 'Amiri', fontSizePt: 9, bold: false, italic: false, underline: false, strike: false, color: '#222222' },
    lineHeight: 1.25,
    align: 'right',
  },
];

export const OFFICIAL_COLOR_SWATCHES = [
  '#111111', '#000000', '#334155', '#1e3a8a', '#1d4ed8', '#0f766e',
  '#15803d', '#7f1d1d', '#991b1b', '#b91c1c', '#92400e', '#b45309',
];

export async function loadSavedTextStyles(): Promise<SavedTextStyle[]> {
  try {
    const stored = await getStorage().getSetting<SavedTextStyle[]>(STYLES_KEY);
    return Array.isArray(stored) && stored.length ? stored : DEFAULT_SAVED_STYLES;
  } catch {
    return DEFAULT_SAVED_STYLES;
  }
}

export async function saveSavedTextStyles(styles: SavedTextStyle[]): Promise<void> {
  await getStorage().setSetting(STYLES_KEY, styles);
}

export function makeSavedTextStyle(name: string, style: TextStyle, lineHeight: number, align: SavedTextStyle['align']): SavedTextStyle {
  return { id: createId('style'), name: name.trim().slice(0, 60) || 'نمط مخصص', style: { ...style }, lineHeight, align };
}

export async function loadCustomColors(): Promise<string[]> {
  try {
    const stored = await getStorage().getSetting<string[]>(COLORS_KEY);
    return Array.isArray(stored) ? stored.filter((c) => /^#[0-9a-fA-F]{6}$/.test(c)).slice(0, 24) : [];
  } catch {
    return [];
  }
}

export async function rememberCustomColor(color: string): Promise<string[]> {
  if (!/^#[0-9a-fA-F]{6}$/.test(color)) return loadCustomColors();
  const current = await loadCustomColors();
  const next = [color.toLowerCase(), ...current.filter((c) => c.toLowerCase() !== color.toLowerCase())].slice(0, 24);
  await getStorage().setSetting(COLORS_KEY, next);
  return next;
}
