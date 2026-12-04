import { richTextToPlain, plainToRichPreservingStyle } from './factory';
import type { DocElement, DocumentProject, SemanticFieldKey } from './types';

export interface FieldDescriptor {
  key: SemanticFieldKey;
  label: string;
  kind: 'text' | 'textarea' | 'body' | 'image';
  imageRole?: 'signature' | 'stamp' | 'logo' | 'photo';
  placeholder?: string;
}

export const FIELD_DESCRIPTORS: Record<SemanticFieldKey, FieldDescriptor> = {
  'header.bismillah': { key: 'header.bismillah', label: 'البسملة', kind: 'text' },
  'header.country': { key: 'header.country', label: 'اسم الدولة', kind: 'text' },
  'header.entity': { key: 'header.entity', label: 'اسم الجهة / الوزارة', kind: 'text' },
  'header.department': { key: 'header.department', label: 'المديرية / الدائرة', kind: 'textarea' },
  'header.section': { key: 'header.section', label: 'القسم / الشعبة', kind: 'textarea' },
  'header.left': { key: 'header.left', label: 'الترويسة اليسرى (الإنجليزية / القسم)', kind: 'textarea', placeholder: 'Republic of Iraq...' },
  'header.right': { key: 'header.right', label: 'الترويسة اليمنى', kind: 'textarea' },
  'header.title': { key: 'header.title', label: 'عنوان الترويسة / الوثيقة', kind: 'textarea' },
  'doc.number': { key: 'doc.number', label: 'رقم الكتاب (العدد)', kind: 'text', placeholder: 'مثال: ١٢٣٤' },
  'doc.date': { key: 'doc.date', label: 'تاريخ الكتاب', kind: 'text', placeholder: 'مثال: ٢٠٢٦/١٢/٤' },
  'doc.to': { key: 'doc.to', label: 'الجهة المرسل إليها (إلى)', kind: 'textarea', placeholder: 'إلى / ...' },
  'doc.subject': { key: 'doc.subject', label: 'الموضوع (م/)', kind: 'text', placeholder: 'م/ ...' },
  'doc.salutation': { key: 'doc.salutation', label: 'التحية الافتتاحية', kind: 'text', placeholder: 'تحية طيبة...' },
  'doc.body': { key: 'doc.body', label: 'متن الكتاب والفقرات', kind: 'body' },
  'doc.closing': { key: 'doc.closing', label: 'العبارة الختامية', kind: 'textarea', placeholder: 'للتفضل بالاطلاع... مع التقدير.' },
  'signer.name': { key: 'signer.name', label: 'اسم المسؤول / الموقّع', kind: 'text' },
  'signer.title': { key: 'signer.title', label: 'المنصب الوظيفي', kind: 'textarea' },
  'signer.date': { key: 'signer.date', label: 'تاريخ التوقيع', kind: 'text' },
  'doc.attachments': { key: 'doc.attachments', label: 'المرفقات', kind: 'textarea', placeholder: 'المرفقات:\n١- ...' },
  'doc.cc': { key: 'doc.cc', label: 'نسخة / صورة منه إلى', kind: 'textarea' },
  'doc.notes': { key: 'doc.notes', label: 'ملاحظات وإحالات', kind: 'textarea' },
  'doc.footer': { key: 'doc.footer', label: 'التذييل ومعلومات الاتصال', kind: 'textarea' },
  'signature.image': { key: 'signature.image', label: 'صورة التوقيع', kind: 'image', imageRole: 'signature' },
  'stamp.image': { key: 'stamp.image', label: 'صورة الختم الرسمي', kind: 'image', imageRole: 'stamp' },
  'logo.center': { key: 'logo.center', label: 'الشعار الرئيسي', kind: 'image', imageRole: 'logo' },
  'logo.secondary': { key: 'logo.secondary', label: 'الشعار الثانوي', kind: 'image', imageRole: 'logo' },
  'photo.image': { key: 'photo.image', label: 'الصورة الشخصية / المرفق', kind: 'image', imageRole: 'photo' },
  'reference.scan': { key: 'reference.scan', label: 'المسح الضوئي الأصلي المرجعي', kind: 'image', imageRole: 'photo' },
};

const ORDER: SemanticFieldKey[] = [
  'header.title', 'header.bismillah', 'header.country', 'header.entity', 'header.department', 'header.section',
  'header.right', 'header.left', 'doc.number', 'doc.date', 'doc.to', 'doc.subject', 'doc.salutation', 'doc.body',
  'doc.closing', 'signer.name', 'signer.title', 'signer.date', 'doc.attachments', 'doc.cc', 'doc.notes', 'doc.footer',
  'logo.center', 'logo.secondary', 'signature.image', 'stamp.image', 'photo.image', 'reference.scan',
];

export function findBoundElements(project: DocumentProject, pageIndex: number, key: string): DocElement[] {
  const page = project.pages[pageIndex];
  if (!page) return [];
  return page.elements.filter((el) => el.bindKey === key);
}

export function getAvailableFields(project: DocumentProject, pageIndex: number): FieldDescriptor[] {
  const page = project.pages[pageIndex];
  if (!page) return [];
  const present = new Set<string>();
  for (const el of page.elements) if (el.bindKey) present.add(el.bindKey);
  const known = ORDER.filter((k) => present.has(k)).map((k) => FIELD_DESCRIPTORS[k]);
  const custom: FieldDescriptor[] = [];
  for (const k of present) {
    if (!(k in FIELD_DESCRIPTORS)) {
      const els = findBoundElements(project, pageIndex, k);
      const first = els[0];
      custom.push({
        key: k as SemanticFieldKey,
        label: first?.name || k,
        kind: first?.type === 'image' ? 'image' : 'textarea',
      });
    }
  }
  return [...known, ...custom];
}

export function getFieldValue(project: DocumentProject, pageIndex: number, key: string): string {
  const els = findBoundElements(project, pageIndex, key);
  const textEl = els.find((e) => e.type === 'text');
  if (textEl && textEl.type === 'text') return richTextToPlain(textEl.content);
  return '';
}

export function getFieldAssetId(project: DocumentProject, pageIndex: number, key: string): string | undefined {
  const els = findBoundElements(project, pageIndex, key);
  const img = els.find((e) => e.type === 'image');
  return img && img.type === 'image' ? img.assetId : undefined;
}

export function applyTextToBoundElements(project: DocumentProject, pageIndex: number, key: string, value: string): DocumentProject {
  const page = project.pages[pageIndex];
  if (!page) return project;
  let changed = false;
  const elements = page.elements.map((el) => {
    if (el.bindKey !== key || el.type !== 'text') return el;
    if (richTextToPlain(el.content) === value) return el;
    changed = true;
    return { ...el, content: plainToRichPreservingStyle(value, el.content) };
  });
  if (!changed) return project;
  const pages = [...project.pages];
  pages[pageIndex] = { ...page, elements };
  return { ...project, pages, updatedAt: Date.now() };
}
