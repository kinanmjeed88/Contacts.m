import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { BUILTIN_TEMPLATES, createProjectFromTemplate, projectToUserTemplate } from '../templates';
import { serializeProject, parseProjectFile, cloneProjectAsCopy } from '../storage/projectFile';
import { getStorage, type StorageBackend } from '../storage/db';
import { AutosaveController } from '../storage/persistence';
import { sanitizeFilename, validateProjectData, inspectPageQuality } from '../core/validation';
import { computeExportPixelSize } from '../engine/exportImage';
import { buildPrintStyleText } from '../engine/print';
import { createTextElement, richTextToPlain } from '../core/factory';
import { renderProjectPageInNode } from './nodeCanvas';
import type { AssetRecord, DocumentProject, TextElement } from '../core/types';

const tpl = (id: string) => BUILTIN_TEMPLATES.find((t) => t.id === id)!;
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

describe('Project file (.iqdoc), schema validation & autosave/revisions', () => {
  let storage: StorageBackend;
  const controllers: AutosaveController[] = [];

  beforeEach(() => {
    storage = getStorage();
  });

  afterEach(() => {
    controllers.forEach((c) => c.dispose());
    controllers.length = 0;
  });

  it('round-trips a project with guides, embedded data-URL assets and rich text losslessly via envelope', () => {
    const proj = createProjectFromTemplate(tpl('pmo-office'), { mode: 'editable' });
    proj.name = 'كتاب تثبيت عقود';
    proj.pages[0].guides = [
      { id: 'gx', axis: 'x', positionMm: 105 },
      { id: 'gy', axis: 'y', positionMm: 80 },
    ];
    proj.assets['custom-seal'] = {
      id: 'custom-seal',
      name: 'ختم مضمّن',
      kind: 'stamp',
      src: 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      widthPx: 1,
      heightPx: 1,
      mimeType: 'image/png',
      builtin: false,
      createdAt: 1000,
    };

    const json = serializeProject(proj);
    expect(json).toContain('"format": "iq-official-letter"');
    const parsed = parseProjectFile(json);
    expect(parsed.ok).toBe(true);
    if (!parsed.ok) return;
    const restored = parsed.project;
    expect(restored.name).toBe('كتاب تثبيت عقود');
    expect(restored.pages[0].guides).toHaveLength(2);
    expect(restored.pages[0].guides?.[0]).toMatchObject({ axis: 'x', positionMm: 105 });
    expect(restored.assets['custom-seal'].src.startsWith('data:image/png;base64,')).toBe(true);
    const subj0 = restored.pages[0].elements.find((e) => e.bindKey === 'doc.subject') as TextElement;
    const subj1 = proj.pages[0].elements.find((e) => e.bindKey === 'doc.subject') as TextElement;
    expect(richTextToPlain(subj0.content)).toBe(richTextToPlain(subj1.content));
    expect(restored.pages[0].elements.length).toBe(proj.pages[0].elements.length);

    // Raw project JSON (without envelope) is also accepted
    const rawParsed = parseProjectFile(JSON.stringify(proj));
    expect(rawParsed.ok).toBe(true);

    // Copying a project gives a fresh project ID (storage key) while preserving all pages/elements
    const copy = cloneProjectAsCopy(proj, 'نسخة من الكتاب');
    expect(copy.id).not.toBe(proj.id);
    expect(copy.pages[0].elements.length).toBe(proj.pages[0].elements.length);
    expect(copy.name).toBe('نسخة من الكتاب');
  });

  it('rejects unsafe remote/javascript asset URLs, invalid schemas and oversized dimensions', () => {
    expect(validateProjectData(null).ok).toBe(false);
    expect(validateProjectData({ schemaVersion: 99 }).ok).toBe(false);
    expect(parseProjectFile('{ not valid json').ok).toBe(false);

    const proj = createProjectFromTemplate(tpl('blank-official'));
    const unsafe = {
      ...proj,
      assets: {
        evil: {
          id: 'evil',
          name: 'x',
          kind: 'image',
          src: 'https://attacker.example/tracker.png',
          widthPx: 10,
          heightPx: 10,
        } as AssetRecord,
      },
    };
    const res = validateProjectData(unsafe);
    expect(res.ok).toBe(false);
    expect(res.errors.join(' ')).toContain('غير آمن');

    const huge = structuredClone(proj);
    huge.pages[0].size.widthMm = 5000;
    expect(validateProjectData(huge).ok).toBe(false);

    const empty = structuredClone(proj);
    empty.pages = [];
    expect(validateProjectData(empty).ok).toBe(false);
  });

  it('sanitizes filenames against control chars, reserved Windows names and path separators', () => {
    expect(sanitizeFilename('كتاب/مجلس\\الوزراء: رقم ١٢؟.png')).not.toMatch(/[/\\:*?"<>|]/);
    expect(sanitizeFilename('\u0000\u0007CON')).not.toBe('CON');
    expect(sanitizeFilename('   ', 'مستند')).toBe('مستند');
    expect(sanitizeFilename('كتاب رسمي.png')).toBe('كتاب رسمي.png');
  });

  it('autosaves to storage, records manual revisions, detects crash recovery and stores user templates', async () => {
    const states: string[] = [];
    const ctrl = new AutosaveController(storage, 300, {
      onStateChange: (s) => states.push(s),
    });
    controllers.push(ctrl);
    ctrl.setDelay(300);

    const proj = createProjectFromTemplate(tpl('moe-general-transport'), { mode: 'editable' });
    await ctrl.saveNow(proj, 'manual');
    expect(states).toContain('saving');
    expect(states).toContain('saved');
    expect(ctrl.hasChanges(proj)).toBe(false);

    const projects = await storage.listProjects();
    expect(projects.some((p) => p.id === proj.id)).toBe(true);
    const revs = await storage.listRevisions(proj.id);
    expect(revs.length).toBe(1);
    expect(revs[0].reason).toBe('manual');

    // Later unsaved crash state in autosave slot -> newer than committed project
    const crashed: DocumentProject = { ...proj, name: 'نسخة قبل الانقطاع', updatedAt: Date.now() + 5000 };
    await storage.putAutosave(crashed);
    const auto = await storage.getAutosave();
    const committed = await storage.getProject(proj.id);
    expect(auto!.project.updatedAt).toBeGreaterThan(committed!.updatedAt + 1500);

    const restored = await storage.getRevision(revs[0].id);
    expect(restored!.project.name).toBe(proj.name);

    const userTpl = projectToUserTemplate(proj, 'قالب مخصص للاختبار', 'general');
    await storage.putTemplate(userTpl);
    expect((await storage.listTemplates()).some((t) => t.name === 'قالب مخصص للاختبار')).toBe(true);
  });

  it('debounces rapid schedule() calls so only the final state is written', async () => {
    const ctrl = new AutosaveController(storage, 300);
    controllers.push(ctrl);
    ctrl.setDelay(300);
    const base = createProjectFromTemplate(tpl('blank-official'));
    ctrl.schedule({ ...base, name: 'مسودة 1', updatedAt: Date.now() + 1 });
    ctrl.schedule({ ...base, name: 'مسودة 2', updatedAt: Date.now() + 2 });
    ctrl.schedule({ ...base, name: 'مسودة 3 النهائية', updatedAt: Date.now() + 3 });
    await sleep(450);
    await ctrl.flush();
    const saved = await storage.getProject(base.id);
    expect(saved!.name).toBe('مسودة 3 النهائية');
  });
});

describe('Preflight quality warnings, export sizing & multi-size print CSS', () => {
  it('flags low effective DPI of the 186×271 electricity scan when exported at 300 DPI', async () => {
    const proj = createProjectFromTemplate(tpl('electricity-contracts'), { mode: 'original' });
    const { renderResult } = await renderProjectPageInNode(proj, 0, 96);
    const issues = inspectPageQuality(proj, proj.pages[0], renderResult.textLayouts, 300);
    expect(issues.length).toBeGreaterThan(0);
    expect(issues.some((i) => i.severity === 'warning' || i.severity === 'error')).toBe(true);
  });

  it('detects out-of-page and overflowing clipped text using real font metrics', async () => {
    const proj = createProjectFromTemplate(tpl('blank-official'), { mode: 'editable' });
    proj.pages[0].elements = [];
    const makeText = (id: string, x: number, y: number, width: number, height: number, text: string): TextElement =>
      createTextElement({ x, y, width, height }, text, { id, name: id });
    proj.pages[0].elements.push(
      makeText('oob', 200, 285, 30, 15, 'خارج حدود الصفحة'),
      makeText('clipped', 30, 40, 40, 6, 'نص طويل جداً '.repeat(18)),
    );
    const { renderResult } = await renderProjectPageInNode(proj, 0, 96);
    const issues = inspectPageQuality(proj, proj.pages[0], renderResult.textLayouts, 300);
    expect(issues.some((i) => i.elementId === 'oob')).toBe(true);
    expect(issues.some((i) => i.elementId === 'clipped')).toBe(true);
  });

  it('computes exact export pixel sizes independent of editor zoom and guards memory limits', () => {
    const a4 = { preset: 'A4' as const, widthMm: 210, heightMm: 297 };
    expect(computeExportPixelSize({ size: a4 } as never, 96)).toEqual({ widthPx: 794, heightPx: 1123 });
    expect(computeExportPixelSize({ size: a4 } as never, 300)).toEqual({ widthPx: 2480, heightPx: 3508 });
    expect(computeExportPixelSize({ size: a4 } as never, 600)).toEqual({ widthPx: 4961, heightPx: 7016 });

    const huge = { preset: 'Custom' as const, widthMm: 2000, heightMm: 2000 };
    expect(() => computeExportPixelSize({ size: huge } as never, 600)).toThrow('تتجاوز الحد الآمن');
  });

  it('emits named @page rules per unique page size so mixed A4/A5 documents print at true physical size', () => {
    const proj = createProjectFromTemplate(tpl('blank-official'));
    proj.pages.push({
      ...proj.pages[0],
      id: 'p2',
      size: { preset: 'A5', widthMm: 148, heightMm: 210 },
      elements: [],
    });
    proj.pages.push({
      ...proj.pages[0],
      id: 'p3',
      size: { preset: 'A5', widthMm: 148, heightMm: 210 },
      elements: [],
    });
    const { css, sizeNames } = buildPrintStyleText(proj);
    expect(css).toContain('210mm 297mm');
    expect(css).toContain('148mm 210mm');
    expect(css.match(/@page rasmi_size_/g)!.length).toBe(2);
    expect(sizeNames.size).toBe(2);
    expect(css).toContain('margin: 0');
  });
});
