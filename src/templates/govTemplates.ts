import type { TemplateDefinition } from '../core/types';
import { addBilingualHeader, addBody, addCcBlock, addNumberDate, addSignatureBlock, TemplateBuilder } from './builders';

export const parliamentMp: TemplateDefinition = {
  id: 'parliament-mp',
  name: 'مجلس النواب — مكتب النائب',
  entity: 'مجلس النواب العراقي',
  category: 'parliament',
  description: 'ترويسة برلمانية بشعار مجلس النواب الملون، مخاطبة بلون أزرق عريض، صندوق مرفقات، وشريط بريد سفلي.',
  tags: ['مجلس النواب', 'نائب', 'عدم ممانعة', 'معالي الوزير'],
  originalFile: 'IMG_20261204_141836_194.jpg',
  relatedFiles: ['IMG_20261204_141836_484.jpg'],
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب مجلس النواب — مكتب النائب', this.category, this.originalFile, options);
    b.frame('frame-double', 0.043, 0.033, '#1f2937', 0.28);
    b.textN({ x: 0.62, y: 0.058, w: 0.3, h: 0.1 }, 'جمهورية العراق\nمجلس النواب\nمكتب النائب\nد. سعاد جبار الوائلي', {
      name: 'الترويسة البرلمانية', bindKey: 'header.right', align: 'center', lineHeight: 1.3,
      defaultStyle: b.style({ fontSizePt: 12.5, bold: true }),
    });
    b.imageN('parliament-logo', { x: 0.395, y: 0.042, w: 0.21, h: 0.13 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار مجلس النواب' });
    b.textN({ x: 0.07, y: 0.06, w: 0.28, h: 0.07 }, 'كۆماری عێراق\nئەنجومەنی نوێنەران', {
      name: 'الترويسة الكردية', bindKey: 'header.left', align: 'center', defaultStyle: b.style({ fontSizePt: 11, bold: true }),
    });
    addNumberDate(b, { number: '٢٠٨', date: '٢٠١٧/٨/٢٤', side: 'left', x: 0.08, y: 0.145, w: 0.24, fontSizePt: 11 });
    b.hLine(0.2185, 0.043, 0.952, 0.35, '#1f2937');

    b.textN({ x: 0.12, y: 0.245, w: 0.76, h: 0.04 }, 'السيد معالي وزير التربية المحترم', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center',
      defaultStyle: b.style({ fontFamily: 'Noto Kufi Arabic', fontSizePt: 15, bold: true, color: '#1d4ed8' }),
    });
    b.textN({ x: 0.28, y: 0.302, w: 0.44, h: 0.03 }, 'م/ عدم ممانعة', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 14, bold: true, underline: true }),
    });
    addBody(b, {
      paragraphs: [
        'تحية طيبة...',
        'نرجو تفضل سيادتكم بالموافقة على طلب السادة والمدرجة اسمائهم في القوائم المرفقة ربطا من منتسبي وزارة الداخلية / قيادة شرطة محافظة النجف الاشرف من حملة شهادة الباكلوريوس والتي تبدأ بالتسلسل (١) السيد (حسين كريم مدلول) وتنتهي بالتسلسل (٢٠٨) السيدة (إله حمزة موسى جاسم) والذين يرومون فيه على حصول موافقتكم على عدم الممانعة على نقل خدماتهم من الدرجة الوظيفية والتخصيص المالي الى ملاك وزارتكم الموقرة / مديرية تربية محافظة النجف الاشرف ، راجين شمولهم بعطفكم ورعايتكم الابوية شاكرين تعاونكم معنا...',
      ],
      y: 0.35, h: 0.21, x: 0.075, w: 0.85, fontSizePt: 12, lineHeight: 1.4, align: 'justify',
    });
    b.textN({ x: 0.35, y: 0.565, w: 0.3, h: 0.025 }, 'مع التقدير.....', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5 }),
    });
    b.shapeN('rect', { x: 0.11, y: 0.60, w: 0.2, h: 0.04 }, { name: 'ختم القيد المستطيل', stroke: '#38bdf8', strokeWidthMm: 0.3, fill: '#e0f2fe', opacity: 0.6 });
    b.textN({ x: 0.68, y: 0.645, w: 0.24, h: 0.085 }, 'المرفقات\n١- طلب\n٢- قوائم بالاسماء', {
      name: 'المرفقات', bindKey: 'doc.attachments', align: 'right', lineHeight: 1.35,
      defaultStyle: b.style({ fontSizePt: 11.5, bold: true }),
      borderBottom: { color: '#1f2937', widthMm: 0.3 },
    });
    addSignatureBlock(b, {
      name: 'د.سعاد جبار الوائلي', title: 'النائب', date: '٢٠١٧/٨/٢٠',
      x: 0.08, y: 0.80, w: 0.34, fontSizePt: 13, align: 'center',
      signatureStroke: { x: 0.06, y: 0.79, w: 0.3, color: '#b91c1c', rotation: -16 },
    });
    b.hLine(0.947, 0.043, 0.952, 0.3, '#1f2937');
    b.textN({ x: 0.06, y: 0.955, w: 0.6, h: 0.018 }, 'E.mail: Suad.alnaqafu@yahoo.com', {
      name: 'بريد التذييل', bindKey: 'doc.footer', align: 'left', direction: 'ltr', defaultStyle: b.style({ fontSizePt: 9 }),
    });
    return b.build();
  },
};

export const siicOffice: TemplateDefinition = {
  id: 'siic-office',
  name: 'المجلس الإسلامي العراقي الأعلى — مكتب الشهيد المحراب',
  entity: 'المجلس الإسلامي العراقي الأعلى',
  category: 'parliament',
  description: 'ترويسة بشعار خريطة العراق، عنوان استراتيجي بين أقواس، متن بتباعد واسع، ختم وتوقيع أحمر وشريط اتصال سفلي.',
  tags: ['أمر إداري', 'إلغاء', 'تأجيل', 'مكتب الشهيد المحراب'],
  originalFile: 'IMG_20261204_141836_299.jpg',
  relatedFiles: ['IMG_20261204_141836_656.jpg'],
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب المجلس الإسلامي العراقي الأعلى', this.category, this.originalFile, options);
    b.textN({ x: 0.58, y: 0.045, w: 0.36, h: 0.12 }, 'المجلس الإسلامي العراقي الأعلى\nمكتب الشهيد المحراب', {
      name: 'الترويسة اليمنى', bindKey: 'header.right', align: 'center', lineHeight: 1.35,
      defaultStyle: b.style({ fontSizePt: 14, bold: true, color: '#365314' }),
    });
    b.imageN('siic-logo', { x: 0.395, y: 0.048, w: 0.16, h: 0.12 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار خريطة العراق' });
    b.textN({ x: 0.06, y: 0.05, w: 0.3, h: 0.1 }, 'کۆماری عێراق\nئەنجومەنی باڵای ئیسلامی', {
      name: 'الترويسة اليسرى', bindKey: 'header.left', align: 'center', defaultStyle: b.style({ fontSizePt: 11, color: '#3f6212' }),
    });
    b.textN({ x: 0.1, y: 0.198, w: 0.8, h: 0.03 }, '((نحو تنمية شاملة و أعمار مستدام (٢٠٢٥)))', {
      name: 'الشعار الاستراتيجي', bindKey: 'header.title', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    b.hLine(0.242, 0.06, 0.94, 0.25, '#78716c');
    addNumberDate(b, { number: '١٠٠٠٠', date: '٢٠٢٥/٨/١٨', side: 'right', x: 0.54, y: 0.245, w: 0.4, fontSizePt: 10.5, numberLabel: 'العدد: ', dateLabel: 'التاريخ: ' });
    b.textN({ x: 0.08, y: 0.285, w: 0.84, h: 0.028 }, 'الى / السيد سكرتير القائد العام للقوات المسلحة المحترم', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5, bold: true }),
    });
    b.textN({ x: 0.12, y: 0.318, w: 0.76, h: 0.028 }, 'الموضوع/ طلب إلغاء أو تأجيل أمر إداري', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 13, bold: true, underline: true }),
    });
    addBody(b, {
      paragraphs: [
        { text: 'نهديكم أطيب تحياتنا ونثمن جهودكم الكبيرة في خدمة عراقنا العزيز', align: 'center' },
        'نود إعلام سيادتكم بأن وزارة الداخلية – وكالة الوزارة للشؤون الادارية – قد اصدرت الأمر الاداري ذي الرقم ١٤٢٥٣١٩ في ٢٠٢٥/٨/١٦ المتعلق بـ( تدوير وظيفي بنقل مراتب ١٢٠ منتسب )',
        'ونظــراً لمــا قــد يتـرتــب على تنفيـذ هـذا الأمـر فـي الوقـت الحـالي مـن إربـاك على استقرار الوضع الامني الداخلي وبالنظر لما تتطلبه المرحلة من ثبات اداري وتنظيم امني رصين',
        'يرجـى مـن سيادتكم التفضل بالموافقة على إلغـاء هـذا الأمـر أو تأجيـل تنفيـذه حفاظاً على استقرار الامن الداخلي وضمان سير العمل المؤسسي دون أي إرباك',
      ],
      y: 0.36, h: 0.28, x: 0.07, w: 0.86, fontSizePt: 12, lineHeight: 1.42, align: 'justify',
    });
    b.textN({ x: 0.15, y: 0.645, w: 0.7, h: 0.03 }, 'للتفضل بالاطلاع وأمركم ... مع فائق الاحترام و التقدير', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5, bold: true }),
    });
    addSignatureBlock(b, {
      name: 'سيف الدين عبد الكريم الجابري', title: 'النائب / عضو لجنة الخدمات والاعمار النيابية', date: '٢٠٢٥/٨/١٨',
      x: 0.1, y: 0.755, w: 0.48, fontSizePt: 12,
      stampAssetId: 'siic-red-stamp',
      stampBox: { x: 0.085, y: 0.565, w: 0.195, h: 0.125 },
      signatureStroke: { x: 0.05, y: 0.745, w: 0.32, color: '#b91c1c', rotation: -10 },
    });
    addCcBlock(b, 'صورة عنه الى:', [
      'الادارة ... للحفظ',
      'قسم المتابعة ... للمتابعة لطفا',
    ], { x: 0.64, y: 0.865, w: 0.3, h: 0.06 }, 8.5);
    b.hLine(0.935, 0.06, 0.94, 0.25, '#57534e', true);
    b.textN({ x: 0.08, y: 0.95, w: 0.5, h: 0.025 }, 'E-mail: sua20222022@gmail.com', {
      name: 'البريد الإلكتروني', bindKey: 'doc.footer', align: 'left', direction: 'ltr', defaultStyle: b.style({ fontSizePt: 10, bold: true }),
    });
    b.textN({ x: 0.58, y: 0.95, w: 0.34, h: 0.025 }, 'Mob : 07710020428', {
      name: 'رقم الهاتف', align: 'right', direction: 'ltr', defaultStyle: b.style({ fontSizePt: 10, bold: true }),
    });
    return b.build();
  },
};

export const pmoOffice: TemplateDefinition = {
  id: 'pmo-office',
  name: 'مكتب رئيس مجلس الوزراء',
  entity: 'رئاسة مجلس الوزراء',
  category: 'presidency',
  description: 'ترويسة ديوان رئاسة الوزراء ثنائية اللغة بلا إطار، تحية إسلامية رسمية، ختم بيضاوي أزرق، وصورة ضوئية عليه.',
  tags: ['مجلس الوزراء', 'تثبيت عقود', 'وزارة المالية', 'ديوان'],
  originalFile: 'IMG_20261204_141850_428.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب مكتب رئيس مجلس الوزراء', this.category, this.originalFile, options);
    addBilingualHeader(b, {
      arabicLines: ['جـمـهـوريــة الــعــراق', 'مكتب رئيس مجلس الوزراء'],
      englishLines: ["Republic of Iraq", "Prime Minister's Office"],
      logoId: 'iraq-eagle-bw',
      logoBox: { x: 0.44, y: 0.055, w: 0.12, h: 0.09 },
      fontSizeAr: 14, fontSizeEn: 13, y: 0.065, rightX: 0.6, leftX: 0.07,
    });
    addNumberDate(b, { number: '3005 / 2542186', date: '2025/09/09', side: 'right', x: 0.63, y: 0.125, w: 0.31, fontSizePt: 11.5 });

    b.textN({ x: 0.15, y: 0.215, w: 0.7, h: 0.03 }, 'إلى / وزارة المالية – مكتب الوزير', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    b.textN({ x: 0.25, y: 0.255, w: 0.5, h: 0.03 }, 'الموضوع / تثبيت عقود', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true, underline: true }),
    });
    b.textN({ x: 0.2, y: 0.302, w: 0.6, h: 0.03 }, 'السلام عليكم ورحمة الله وبركاته', {
      name: 'التحية', bindKey: 'doc.salutation', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    addBody(b, {
      paragraphs: [
        'وحده السيد رئيس مجلس الوزراء (وزارة المالية – تدرج في موازنة 2026) بشأن',
        'ما ورد في كتاب مجلس النواب العراقي بالعدد (914) في 2025/8/21.',
      ],
      y: 0.355, h: 0.075, fontSizePt: 12.5, lineHeight: 1.55, align: 'center',
    });
    b.textN({ x: 0.12, y: 0.445, w: 0.76, h: 0.03 }, 'لأخذ ما يلزم وفق توجيه سيادته واعلام مجلس النواب العراقي .. مع التقدير.', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 12, bold: true }),
    });
    b.textN({ x: 0.48, y: 0.485, w: 0.43, h: 0.06 }, 'المرفقات /\n- صورة ضوئية عن الطلب لغا وعن مرافقه.', {
      name: 'المرفقات', bindKey: 'doc.attachments', align: 'right', lineHeight: 1.4,
      defaultStyle: b.style({ fontSizePt: 11.5, bold: true, underline: false }),
    });
    addSignatureBlock(b, {
      name: 'علي رزوقي الإلامي', title: 'ع./ مدير مكتب رئيس مجلس الوزراء', date: '2025/9/9',
      x: 0.13, y: 0.615, w: 0.4, fontSizePt: 12.5,
      stampAssetId: 'pmo-oval-stamp',
      stampBox: { x: 0.165, y: 0.46, w: 0.29, h: 0.09 },
      signatureStroke: { x: 0.14, y: 0.605, w: 0.33, rotation: -3 },
    });
    addCcBlock(b, 'صورة ضوئية عليه إلى /', [
      'مجلس النواب العراقي- مكتب النائب الأول لرئيس مجلس النواب / مع صورة عن المرفقات / للتفضل بالعلم ... مع التقدير.',
      'الأمانة العامة لمجلس النواب - مكتب الأمين العام / مع صورة عن المرفقات / للاطلاع وإجراء ما يلزم .. مع التقدير.',
      'مكتب نائب مدير مكتب رئيس مجلس الوزراء / مع صورة عن الأوليات / للعلم .. مع التقدير.',
      'مديرية سكرتارية مدير مكتب رئيس مجلس الوزراء / مع صورة عن الأوليات / للعلم .. مع التقدير.',
      'قسم المتابعة.',
    ], { x: 0.32, y: 0.755, w: 0.63, h: 0.17 }, 8.5, false);
    b.textN({ x: 0.78, y: 0.965, w: 0.18, h: 0.018 }, '١ - 2025/9/9', {
      name: 'ترقيم الصفحة', align: 'right', defaultStyle: b.style({ fontSizePt: 8 }),
    });
    return b.build();
  },
};

export const presidencyProtocol: TemplateDefinition = {
  id: 'presidency-protocol',
  name: 'رئاسة الجمهورية — ديوان الرئاسة (شكر وتقدير)',
  entity: 'رئاسة الجمهورية',
  category: 'presidency',
  description: 'ترويسة ذهبية رسمية لديوان رئاسة الجمهورية (دائرة المراسم) مع علامة مائية للصقر وصيغة شكر وتقدير.',
  tags: ['رئاسة الجمهورية', 'شكر وتقدير', 'مراسم', 'ديوان'],
  originalFile: 'IMG_20261204_141850_739.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب رئاسة الجمهورية — شكر وتقدير', this.category, this.originalFile, options);
    b.watermark('iraq-eagle-color', 0.42, 0.08, false);
    b.textN({ x: 0.58, y: 0.055, w: 0.36, h: 0.105 }, 'جمهورية العراق\nرئاسة الجمهورية\nمكتب رئيس الجمهورية\nدائرة المراسم', {
      name: 'الترويسة الذهبية', bindKey: 'header.right', align: 'center', lineHeight: 1.3,
      defaultStyle: b.style({ fontSizePt: 12.5, bold: true, color: '#a16207' }),
    });
    b.imageN('iraq-eagle-color', { x: 0.425, y: 0.065, w: 0.15, h: 0.095 }, { role: 'logo', bindKey: 'logo.center', name: 'صقر الجمهورية الذهبي' });
    b.textN({ x: 0.06, y: 0.06, w: 0.3, h: 0.07 }, 'Republic of Iraq\nPresidency of the Republic\nOffice of the President', {
      name: 'الترويسة الإنجليزية', bindKey: 'header.left', align: 'center', direction: 'ltr',
      defaultStyle: b.style({ fontFamily: 'Times New Roman', fontSizePt: 10, color: '#a16207' }),
    });
    addNumberDate(b, { number: 'م ر /٣٠/٤٣٣', date: '٢٠٢٦/٥/٢٥', side: 'left', x: 0.07, y: 0.17, w: 0.3, fontSizePt: 11 });
    b.imageN('maysan-round-stamp', { x: 0.55, y: 0.115, w: 0.17, h: 0.1 }, { role: 'stamp', name: 'ختم البروتوكول', opacity: 0.7 });

    b.textN({ x: 0.45, y: 0.245, w: 0.47, h: 0.03 }, 'الى/ محافظة ميسان - مكتب المحافظ', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'right', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    b.textN({ x: 0.3, y: 0.29, w: 0.4, h: 0.03 }, 'م/ شكر وتقدير', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 14, bold: true }),
    });
    addBody(b, {
      paragraphs: [
        'يهديكم ديوان رئاسة الجمهورية اطيب التحيات...',
        'يسرّنا انباءً من جهودكم المباركة في (ميسان عبودة البروح) المبادرة عن محافظتكم الموقرة، والتي أضافت الكثير من سمو الخيمات والتضافر المجتمعي، والسير قدماً نحو ترسيخ قيم المحبة والوئام...',
        'ونحن اذ نشكر لكم هذا التواصل البنّاء، فإننا نثمن جهودكم المبددة على مختلف الصعد، والتي تنم عن حس عالٍ وتخطيط وطني متزن.',
        'لا يسعنا امام هذه الانجازات المشرقة والإبداعات العراقية المنميزة إلا توجيه الشكر والثناء لكم، متمنين لكم دوام التوفيق والعطاء.',
      ],
      y: 0.345, h: 0.26, x: 0.09, w: 0.82, fontSizePt: 12, lineHeight: 1.4, align: 'justify',
    });
    b.textN({ x: 0.15, y: 0.615, w: 0.7, h: 0.03 }, 'للتفضل بالاطلاع، مع فائق التقدير.', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5, bold: true }),
    });
    addSignatureBlock(b, {
      name: 'يحيى غازي المحمدي', title: 'الدكتور / رئيس ديوان رئاسة الجمهورية', date: '٢٠٢٦ أيار ٢٥',
      x: 0.12, y: 0.76, w: 0.42, fontSizePt: 12.5,
      signatureStroke: { x: 0.1, y: 0.75, w: 0.26, color: '#be123c', rotation: -22 },
    });
    return b.build();
  },
};

export const mofAllocations: TemplateDefinition = {
  id: 'mof-allocations',
  name: 'وزارة المالية — إطلاق تخصيصات مالية',
  entity: 'وزارة المالية',
  category: 'ministries',
  description: 'ترويسة وزارة المالية ثنائية اللغة، متن قانوني مالي كثيف، وتسلسل توقيعين للوكيل والمدير.',
  tags: ['وزارة المالية', 'تخصيصات', 'موازنة', 'وكيل الوزارة'],
  originalFile: 'IMG_20261204_141850_497.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب وزارة المالية — تخصيصات', this.category, this.originalFile, options);
    b.textN({ x: 0.07, y: 0.06, w: 0.32, h: 0.06 }, 'Republic of Iraq\nMinistry of Finance', {
      name: 'الترويسة الإنجليزية', bindKey: 'header.left', align: 'left', direction: 'ltr',
      defaultStyle: b.style({ fontFamily: 'Times New Roman', fontSizePt: 12, bold: true, color: '#1e3a8a' }),
    });
    b.imageN('iraq-eagle-color', { x: 0.43, y: 0.065, w: 0.14, h: 0.085 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار الجمهورية' });
    b.textN({ x: 0.5, y: 0.07, w: 0.44, h: 0.045 }, 'الدائرة الادارية/وحدة حرية المعلومات (بالمي) شعبة ١٠٠١', {
      name: 'الترويسة العربية', bindKey: 'header.right', align: 'center', defaultStyle: b.style({ fontSizePt: 10.5, bold: true }),
    });
    addNumberDate(b, { number: '٤٢٠٥', date: '٢٠٢٠/٤/١٦', side: 'left', x: 0.06, y: 0.155, w: 0.28, fontSizePt: 10.5, numberLabel: 'No. ', dateLabel: 'Date: ', direction: 'ltr' });
    b.imageN('pmo-oval-stamp', { x: 0.6, y: 0.135, w: 0.25, h: 0.09 }, { role: 'stamp', name: 'ختم الدائرة', opacity: 0.75 });
    b.hLine(0.228, 0.06, 0.94, 0.25, '#1e3a8a');

    b.textN({ x: 0.2, y: 0.25, w: 0.72, h: 0.03 }, 'الى / مجلس النواب العراقي / مكتب النائب عدي ساجت', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', defaultStyle: b.style({ fontSizePt: 12, bold: true }),
    });
    b.textN({ x: 0.25, y: 0.285, w: 0.5, h: 0.028 }, 'م/ اطلاق تخصيصات مالية', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5, bold: true, underline: true }),
    });
    addBody(b, {
      paragraphs: [
        'تهديكم هذه الدائرة اطيب تحياتها،',
        'واشارة الى كتابكم المرقم (١٠٠١) في ٢٠٢٠/٤/١ بان تثير هذه الوزارة الى اعام المادة (٦) من قانون الاقتراض المحلي والخارجي لتمويل العجز المالي لعام ٢٠٢٠ رقم (٤) لسنة ٢٠٢٠ المعلقة ( على مجلس الوزراء معالجة الاختناقات للمستفيدين المتقاعدين والعاطلين في قطاع التربية والكهرباء والكوادر الصحية وجميع العقود والاجور اليومية )',
        'وبعد الطلب في هذا العام مع الاشارة الى احالة لجنة مجلس الوزراء المرقم ١١٠٠٠ في ٢٠٢٠/٤/١٤ و ٢٠٢٠/٤/١٦ ضمن لجنة لتقييم هيكلية المؤسسة الموضوع عما ان قانون الموازنة الاتحادية لسنة ٢٠٢٠ قد لم تصبحه من قبل الامانة العامة لمجلس الوزراء .',
      ],
      y: 0.32, h: 0.26, x: 0.07, w: 0.86, fontSizePt: 10.5, lineHeight: 1.32, align: 'justify',
    });
    b.textN({ x: 0.35, y: 0.585, w: 0.3, h: 0.024 }, '... مع التقدير ..', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 11.5 }),
    });
    b.textN({ x: 0.08, y: 0.63, w: 0.36, h: 0.085 }, 'ع. علي عبد الامير الخلاوي\nوكيل المالية\n٢٠٢٠/٤/١٩', {
      name: 'الموقع الأول', bindKey: 'signer.name', align: 'center', lineHeight: 1.35, defaultStyle: b.style({ fontSizePt: 11.5, bold: true }),
    });
    b.shapeN('line', { x: 0.15, y: 0.735, w: 0.2, h: 0.001 }, { name: 'خط التوقيع', stroke: '#1e3a8a', strokeWidthMm: 0.4, rotation: 8 });
    b.textN({ x: 0.42, y: 0.75, w: 0.36, h: 0.05 }, 'ظيف سلمان محمد\n٢٠٢٠/٤/١٩', {
      name: 'الموقع الثاني', bindKey: 'signer.title', align: 'center', lineHeight: 1.35, defaultStyle: b.style({ fontSizePt: 11.5, bold: true }),
    });
    addCcBlock(b, 'نسخة منه الى /', [
      'مكتب الوزير / السكرتارية / للتفضل بالعلم ... مع التقدير.',
      'مكتب الوكيل / للتفضل بالاطلاع ... مع التقدير.',
      'المكتب / المالية.',
      'قسم الحسابات / التثبيت ... مع التقدير.',
      'دائرة الموازنة / قسم العقود / مع التقدير.',
      'مؤسس / ٢٠٢٠/٤/١٩.',
    ], { x: 0.45, y: 0.825, w: 0.51, h: 0.14 }, 7.8);
    return b.build();
  },
};

export const electricityContracts: TemplateDefinition = {
  id: 'electricity-contracts',
  name: 'وزارة الكهرباء — دائرة العقود والتأهيل',
  entity: 'وزارة الكهرباء',
  category: 'ministries',
  description: 'ترويسة ثلاثية بشعار الوزارة وختم أزرق على الفاصل، متن كثيف ومساحة إحالات وتوقيعات متعددة.',
  tags: ['وزارة الكهرباء', 'عقود', 'تجهيز', 'تحليل عطاء'],
  originalFile: 'IMG_20261204_141850_930.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب وزارة الكهرباء — العقود', this.category, this.originalFile, options);
    b.textN({ x: 0.62, y: 0.035, w: 0.34, h: 0.08 }, 'جمهورية العراق\nوزارة الكهرباء\nدائرة العقود والتأهيل', {
      name: 'الترويسة العربية', bindKey: 'header.right', align: 'center', defaultStyle: b.style({ fontSizePt: 11.5, bold: true }),
    });
    b.imageN('iraq-eagle-color', { x: 0.44, y: 0.045, w: 0.12, h: 0.085 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار الجمهورية' });
    b.textN({ x: 0.05, y: 0.035, w: 0.32, h: 0.09 }, 'Ministry Of Electricity\nContracts & Qualification\nDirectorate', {
      name: 'الترويسة الإنجليزية', bindKey: 'header.left', align: 'center', direction: 'ltr',
      defaultStyle: b.style({ fontFamily: 'Times New Roman', fontSizePt: 9.5, bold: true }),
    });
    b.hLine(0.168, 0.06, 0.94, 0.3, '#475569');
    b.shapeN('ellipse', { x: 0.3, y: 0.115, w: 0.16, h: 0.1 }, { name: 'ختم الدائرة على الفاصل', stroke: '#2563eb', strokeWidthMm: 0.5, opacity: 0.55 });
    addNumberDate(b, { number: '٢٤٥٦ /ع ق', date: '٢٠٢٥/٧/٨', side: 'right', x: 0.66, y: 0.175, w: 0.28, fontSizePt: 10 });
    b.textN({ x: 0.58, y: 0.225, w: 0.36, h: 0.025 }, 'الى / دائرة العقود الحكومية', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'right', defaultStyle: b.style({ fontSizePt: 11.5, bold: true }),
    });
    b.textN({ x: 0.15, y: 0.295, w: 0.7, h: 0.028 }, 'م/ تجهيز المادة الكهربائية (تحليل العطاء)', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 12, bold: true }),
    });
    addBody(b, {
      paragraphs: [
        'تحية طيبة ...',
        'اشارة الى كتاب دائرة العقود الحكومية ذي العدد ٣٦١٢ في ٢٠٢٥/٦/٢٥ والمرقم ٢٩١ في ٢٠٢٥/٦/٢٩',
        'بالاشارة الى مذكرة وزارة التخطيط بشأن تخويل وزارة الكهرباء صلاحيات التعاقد للمشاريع ذات الاحتياج الفني والتخصصي لغرض تجهيز وتنفيذ المشاريع الكهربائية ضمن التخصيصات المالية المعتمدة والضوابط النافذة.',
        'نرفق طياً توصيات لجنة تحليل العطاءات بشأن العطاء المرقم ١٢٥٠ لسنة ٢٠٢٥ لتجهيز المواد الكهربائية، يرجى التفضل بالاطلاع واستحصال الموافقات الاصولية لغرض الإحالة على الشركة المؤهلة وفق الضوابط.',
      ],
      y: 0.34, h: 0.32, x: 0.07, w: 0.86, fontSizePt: 10.5, lineHeight: 1.38, align: 'justify',
    });
    b.textN({ x: 0.25, y: 0.675, w: 0.5, h: 0.026 }, 'للتفضل بالاطلاع .... مع التقدير', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 12, bold: true, underline: true }),
    });
    addSignatureBlock(b, {
      name: 'علي سعدون رميح', title: 'المهندس / مدير العقود', date: '2025/7/15',
      x: 0.08, y: 0.78, w: 0.34, fontSizePt: 11.5,
      signatureStroke: { x: 0.08, y: 0.77, w: 0.26, color: '#1d4ed8', rotation: -8 },
    });
    b.textN({ x: 0.5, y: 0.72, w: 0.44, h: 0.18 }, 'إحالة / ملاحظات:\n', {
      name: 'ملاحظات وإحالات', bindKey: 'doc.notes', align: 'right', defaultStyle: b.style({ fontSizePt: 10.5, bold: true }),
    });
    b.hLine(0.928, 0.05, 0.95, 0.3, '#475569');
    b.textN({ x: 0.06, y: 0.94, w: 0.88, h: 0.03 }, 'جمهورية العراق — وزارة الكهرباء — دائرة العقود والتأهيل / بغداد', {
      name: 'التذييل', bindKey: 'doc.footer', align: 'center', defaultStyle: b.style({ fontSizePt: 8.5 }),
    });
    return b.build();
  },
};

export const GOV_TEMPLATES: TemplateDefinition[] = [
  parliamentMp,
  siicOffice,
  pmoOffice,
  presidencyProtocol,
  mofAllocations,
  electricityContracts,
];
