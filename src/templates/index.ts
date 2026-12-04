import { createId } from '../core/id';
import { createImageElement, createPage, createProject, createTextElement, createTextStyle } from '../core/factory';
import type { AssetRecord, DocumentProject, TemplateBuildOptions, TemplateCategory, TemplateDefinition, TemplateMode } from '../core/types';
import { pageSizeFromPixels } from '../core/units';
import { BLANK_TEMPLATES } from './blankTemplates';
import { GOV_TEMPLATES } from './govTemplates';
import { LOCAL_TEMPLATES } from './localTemplates';
import { MOE_TEMPLATES } from './moeTemplates';

export const BUILTIN_TEMPLATES: TemplateDefinition[] = [
  ...BLANK_TEMPLATES,
  ...MOE_TEMPLATES,
  ...GOV_TEMPLATES,
  ...LOCAL_TEMPLATES,
];

export const ORIGINAL_BACKED_TEMPLATES = BUILTIN_TEMPLATES.filter((t) => Boolean(t.originalFile));

export const CATEGORY_LABELS: Record<TemplateCategory, string> = {
  general: 'قوالب عامة وجديدة',
  education: 'وزارة التربية والمدارس',
  ministries: 'الوزارات والدوائر',
  presidency: 'الرئاسات والدواوين',
  parliament: 'مجلس النواب والكتل',
  governorates: 'المحافظات والدواوين المحلية',
  councils: 'المجالس وجداول الأعمال',
  forms: 'استمارات ووثائق قابلة للتعبئة',
};

export function getTemplateById(id: string, userTemplates: TemplateDefinition[] = []): TemplateDefinition | undefined {
  return userTemplates.find((t) => t.id === id) ?? BUILTIN_TEMPLATES.find((t) => t.id === id);
}

export function createProjectFromTemplate(
  template: TemplateDefinition,
  options: Partial<TemplateBuildOptions> = {},
): DocumentProject {
  const opts: TemplateBuildOptions = {
    mode: options.mode ?? 'editable',
    matchOriginalSize: options.matchOriginalSize ?? false,
    includeReferenceScan: options.includeReferenceScan ?? true,
    referenceScanOpacity: options.referenceScanOpacity ?? 0.35,
  };
  if (template.userProject) {
    const copy = structuredClone(template.userProject);
    const now = Date.now();
    return {
      ...copy,
      id: createId('proj'),
      templateId: template.id,
      name: `${template.name} — كتاب جديد`,
      createdAt: now,
      updatedAt: now,
    };
  }
  if (!template.build) throw new Error(`القالب ${template.id} لا يملك بانياً صالحاً.`);
  const raw = template.build(opts);
  const project: DocumentProject = {
    ...raw,
    pages: raw.pages.map((p) => ({
      ...p,
      elements: p.elements.map((el) =>
        el.type === 'image' && el.role === 'referenceScan' ? el : { ...el, fromTemplateRebuild: true },
      ),
    })),
  };
  if (options.mode === 'editable' && options.referenceScanOpacity !== undefined) {
    for (const p of project.pages) {
      for (const el of p.elements) {
        if (el.type === 'image' && el.role === 'referenceScan') el.opacity = options.referenceScanOpacity;
      }
    }
  }
  return project;
}

/** Switch an open project between original-scan mode and rebuilt editable mode non-destructively. */
export function setProjectTemplateMode(project: DocumentProject, mode: TemplateMode): DocumentProject {
  return {
    ...project,
    updatedAt: Date.now(),
    pages: project.pages.map((p) => ({
      ...p,
      elements: p.elements.map((el) => {
        if (el.type === 'image' && el.role === 'referenceScan') {
          return mode === 'original'
            ? { ...el, visible: true, includeInExport: true, opacity: 1, locked: true }
            : { ...el, visible: false, includeInExport: false, opacity: 0.35, locked: true };
        }
        if (mode === 'original' && el.fromTemplateRebuild && !el.locked && el.visible) {
          return { ...el, visible: false, hiddenByOriginalMode: true };
        }
        if (mode === 'editable' && el.hiddenByOriginalMode) {
          const { hiddenByOriginalMode: _ignored, ...rest } = el;
          void _ignored;
          return { ...rest, visible: true };
        }
        return el;
      }),
    })),
  };
}

export function projectToUserTemplate(project: DocumentProject, name: string, category: TemplateCategory = 'general'): TemplateDefinition {
  const sanitizedProject: DocumentProject = {
    ...structuredClone(project),
    id: createId('tplproj'),
    name,
    category,
    pages: project.pages.map((p) => ({
      ...structuredClone(p),
      elements: p.elements.map((el) =>
        el.type === 'image' && el.role === 'referenceScan'
          ? { ...el, visible: false, includeInExport: false }
          : el,
      ),
    })),
  };
  return {
    id: createId('utpl'),
    name,
    entity: project.name,
    category,
    description: 'قالب مخصص محفوظ من مشروعك، يحتفظ بجميع الطبقات والأصول والخصائص.',
    tags: ['قوالبي', 'مخصص'],
    primaryFont: project.defaultTextStyle.fontFamily,
    isUserTemplate: true,
    createdAt: Date.now(),
    userProject: sanitizedProject,
  };
}

/**
 * Import any scanned official letter/document image as a new editable project.
 * Preserves the original image untouched as a locked reference layer and seeds semantic
 * overlay fields so the user can type/reposition directly on the page.
 */
export function createProjectFromImportedScan(
  asset: AssetRecord,
  projectName: string,
  mode: TemplateMode = 'original',
): DocumentProject {
  const size = pageSizeFromPixels(asset.widthPx, asset.heightPx, true);
  const w = size.widthMm;
  const h = size.heightMm;
  const editable = mode === 'editable';
  const style = createTextStyle({ fontFamily: 'Amiri', fontSizePt: 13 });

  const scanEl = createImageElement({ x: 0, y: 0, width: w, height: h }, asset.id, {
    name: 'المستند المستورد (أصل مقفل)',
    role: 'referenceScan',
    bindKey: 'reference.scan',
    fit: 'fill',
    locked: true,
    visible: true,
    opacity: editable ? 0.35 : 1,
    includeInExport: !editable,
    zIndex: 0,
  });

  const overlays = [
    createTextElement({ x: w * 0.62, y: h * 0.14, width: w * 0.3, height: h * 0.025 }, 'العدد: ', {
      name: 'رقم الكتاب', bindKey: 'doc.number', defaultStyle: createTextStyle({ fontSizePt: 12 }), wrap: false, zIndex: 1,
    }),
    createTextElement({ x: w * 0.62, y: h * 0.162, width: w * 0.3, height: h * 0.025 }, 'التاريخ: ', {
      name: 'التاريخ', bindKey: 'doc.date', defaultStyle: createTextStyle({ fontSizePt: 12 }), wrap: false, zIndex: 2,
    }),
    createTextElement({ x: w * 0.12, y: h * 0.26, width: w * 0.76, height: h * 0.03 }, 'م/ الموضوع', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: createTextStyle({ fontSizePt: 14, bold: true }), zIndex: 3,
    }),
    createTextElement({ x: w * 0.08, y: h * 0.32, width: w * 0.84, height: h * 0.32 }, '', {
      name: 'متن الكتاب', bindKey: 'doc.body', defaultStyle: style, lineHeight: 1.5, autoFit: 'shrink', zIndex: 4,
    }),
    createTextElement({ x: w * 0.10, y: h * 0.76, width: w * 0.36, height: h * 0.08 }, 'اسم المسؤول\nالمنصب الوظيفي', {
      name: 'بيانات الموقع', bindKey: 'signer.name', align: 'center', defaultStyle: createTextStyle({ fontSizePt: 13, bold: true }), zIndex: 5,
    }),
  ];

  return createProject({
    name: projectName,
    category: 'general',
    assets: { [asset.id]: asset },
    defaultTextStyle: style,
    pages: [
      createPage({
        name: 'صفحة 1',
        size,
        margins: { top: 14, right: 14, bottom: 12, left: 14 },
        elements: [scanEl, ...overlays],
      }),
    ],
  });
}

export { MOE_TEMPLATES, GOV_TEMPLATES, LOCAL_TEMPLATES, BLANK_TEMPLATES };
