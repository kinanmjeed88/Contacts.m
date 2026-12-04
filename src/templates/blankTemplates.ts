import type { TemplateDefinition } from '../core/types';
import { addBilingualHeader, addBody, addNumberDate, addSignatureBlock, TemplateBuilder } from './builders';

export const blankOfficial: TemplateDefinition = {
  id: 'blank-official',
  name: 'كتاب رسمي جديد — قياسي A4',
  entity: 'قالب عام قابل للتخصيص',
  category: 'general',
  description: 'صفحة A4 جاهزة بجميع أقسام الكتاب الرسمي العراقي: ترويسة، صقر الجمهورية، عدد وتاريخ، مخاطبة، موضوع، متن، توقيع، ختم، ونسخ.',
  tags: ['جديد', 'قياسي', 'A4', 'عام'],
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب رسمي جديد', this.category, undefined, options);
    b.textN({ x: 0.62, y: 0.045, w: 0.32, h: 0.055 }, 'جمهورية العراق\nاسم الوزارة / الجهة', {
      name: 'الترويسة اليمنى', bindKey: 'header.right', align: 'center', lineHeight: 1.35,
      defaultStyle: b.style({ fontSizePt: 14, bold: true }),
    });
    b.textN({ x: 0.06, y: 0.045, w: 0.32, h: 0.075 }, 'اسم المديرية / الدائرة\nاسم القسم / الشعبة', {
      name: 'الترويسة اليسرى', bindKey: 'header.left', align: 'center', lineHeight: 1.35,
      defaultStyle: b.style({ fontSizePt: 12, bold: true }),
    });
    b.imageN('iraq-eagle-color', { x: 0.425, y: 0.042, w: 0.15, h: 0.092 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار جمهورية العراق' });
    addNumberDate(b, { number: '................', date: '٢٠٢٦ /    /    ', side: 'right', x: 0.64, y: 0.135, w: 0.30, fontSizePt: 12 });
    b.hLine(0.195, 0.06, 0.94, 0.35, '#1f2937', true);

    b.textN({ x: 0.12, y: 0.23, w: 0.76, h: 0.035 }, 'إلى / ........................................................', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', defaultStyle: b.style({ fontSizePt: 14, bold: true }),
    });
    b.textN({ x: 0.2, y: 0.275, w: 0.6, h: 0.032 }, 'م/ عنوان الموضوع', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 14, bold: true, underline: true }),
    });
    b.textN({ x: 0.08, y: 0.33, w: 0.84, h: 0.026 }, 'تحية طيبة...', {
      name: 'التحية', bindKey: 'doc.salutation', align: 'right', defaultStyle: b.style({ fontSizePt: 13 }),
    });
    addBody(b, {
      paragraphs: ['اكتب متن الكتاب الرسمي هنا...'],
      y: 0.365, h: 0.30, x: 0.08, w: 0.84, fontSizePt: 13.5, lineHeight: 1.5, align: 'justify',
    });
    b.textN({ x: 0.25, y: 0.68, w: 0.5, h: 0.03 }, 'للتفضل بالاطلاع... مع التقدير.', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 13, bold: true }),
    });
    addSignatureBlock(b, {
      name: 'اسم المسؤول', title: 'المنصب الوظيفي', date: '٢٠٢٦ /    /    ',
      x: 0.09, y: 0.77, w: 0.36, fontSizePt: 13,
    });
    b.textN({ x: 0.52, y: 0.845, w: 0.40, h: 0.09 }, 'نسخة منه إلى:\n- ', {
      name: 'قائمة النسخ', bindKey: 'doc.cc', align: 'right', lineHeight: 1.35, defaultStyle: b.style({ fontSizePt: 10 }),
    });
    return b.build();
  },
};

export const blankBilingual: TemplateDefinition = {
  id: 'blank-bilingual',
  name: 'كتاب رسمي ثنائي اللغة (عربي / إنجليزي)',
  entity: 'قالب عام ثنائي اللغة',
  category: 'general',
  description: 'قالب حديث بإطار مزدوج رفيع وترويسة عربية/إنجليزية وحقول No./Date وتذييل اتصال.',
  tags: ['جديد', 'ثنائي اللغة', 'إنجليزي', 'حديث'],
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب رسمي ثنائي اللغة', this.category, undefined, options);
    b.frame('frame-double', 0.03, 0.028, '#334155', 0.3);
    addBilingualHeader(b, {
      arabicLines: ['جمهورية العراق', 'اسم الوزارة / المحافظة', 'اسم الدائرة / المكتب'],
      englishLines: ['Republic of Iraq', 'Ministry / Governorate', 'Department / Office'],
      logoId: 'iraq-eagle-color',
      logoBox: { x: 0.43, y: 0.048, w: 0.14, h: 0.09 },
      fontSizeAr: 13, fontSizeEn: 12, y: 0.05,
    });
    addNumberDate(b, { number: '................', date: '2026 /    /    ', side: 'right', x: 0.65, y: 0.135, w: 0.28, fontSizePt: 11.5 });
    b.textN({ x: 0.06, y: 0.135, w: 0.2, h: 0.045 }, 'No.: ................\nDate: 2026 /    /    ', {
      name: 'حقول إنجليزية', align: 'left', direction: 'ltr', defaultStyle: b.style({ fontFamily: 'Times New Roman', fontSizePt: 10 }),
    });
    b.hLine(0.19, 0.03, 0.97, 0.35, '#334155');

    b.textN({ x: 0.12, y: 0.225, w: 0.76, h: 0.032 }, 'إلى / ........................................................', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    b.textN({ x: 0.2, y: 0.265, w: 0.6, h: 0.03 }, 'الموضوع / ........................................', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true, underline: true }),
    });
    addBody(b, {
      paragraphs: ['السلام عليكم ورحمة الله وبركاته،', 'اكتب نص الكتاب هنا...'],
      y: 0.315, h: 0.34, x: 0.08, w: 0.84, fontSizePt: 13, lineHeight: 1.5, align: 'justify',
    });
    b.textN({ x: 0.25, y: 0.67, w: 0.5, h: 0.03 }, 'للتفضل باتخاذ ما يلزم... مع التقدير.', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5, bold: true }),
    });
    addSignatureBlock(b, {
      name: 'اسم المسؤول', title: 'المنصب الوظيفي', date: '2026 /    /    ',
      x: 0.10, y: 0.76, w: 0.36, fontSizePt: 12.5,
    });
    b.textN({ x: 0.52, y: 0.83, w: 0.40, h: 0.09 }, 'صورة منه إلى:\n- ', {
      name: 'قائمة النسخ', bindKey: 'doc.cc', align: 'right', lineHeight: 1.35, defaultStyle: b.style({ fontSizePt: 10 }),
    });
    b.hLine(0.94, 0.03, 0.97, 0.3, '#334155');
    b.textN({ x: 0.06, y: 0.952, w: 0.88, h: 0.02 }, 'E-mail: info@example.gov.iq          Website: www.example.gov.iq', {
      name: 'التذييل', bindKey: 'doc.footer', align: 'center', direction: 'ltr', defaultStyle: b.style({ fontSizePt: 9 }),
    });
    return b.build();
  },
};

export const blankCanvas: TemplateDefinition = {
  id: 'blank-canvas',
  name: 'صفحة بيضاء فارغة (تصميم حر)',
  entity: 'بدء من الصفر',
  category: 'general',
  description: 'صفحة A4 فارغة تماماً دون أي عناصر مسبقة لبناء تصميم مخصص بالكامل.',
  tags: ['فارغ', 'تصميم حر', 'من الصفر'],
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'مستند جديد فارغ', this.category, undefined, options);
    return b.build();
  },
};

export const BLANK_TEMPLATES: TemplateDefinition[] = [blankOfficial, blankBilingual, blankCanvas];
