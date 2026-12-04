import type { TemplateDefinition } from '../core/types';
import { createEmptyCell } from '../core/factory';
import {
  addBilingualHeader,
  addBody,
  addCcBlock,
  addNumberDate,
  addSignatureBlock,
  TemplateBuilder,
} from './builders';

function addTeacherTrainingLeftHeader(b: TemplateBuilder) {
  b.textN({ x: 0.09, y: 0.055, w: 0.36, h: 0.095 }, 'المديريــة العامة لإعداد المعلمين\nوالتدريب والتطوير التربوي\nقسم الاعـداد\nشعبة شؤون الطلبة', {
    name: 'المديرية والقسم (يسار)',
    bindKey: 'header.department',
    align: 'center',
    lineHeight: 1.25,
    defaultStyle: b.style({ fontSizePt: 11, bold: true }),
  });
}

function addMoeArabicRightHeader(b: TemplateBuilder) {
  b.textN({ x: 0.64, y: 0.06, w: 0.27, h: 0.05 }, 'جمهورية العراق\nوزارة التربية', {
    name: 'اسم الوزارة (يمين)',
    bindKey: 'header.right',
    align: 'center',
    lineHeight: 1.35,
    defaultStyle: b.style({ fontSizePt: 14, bold: true }),
  });
}

export const moeGeneralTransport: TemplateDefinition = {
  id: 'moe-general-transport',
  name: 'وزارة التربية — التعليم العام (إطار زخرفي)',
  entity: 'وزارة التربية / المديرية العامة للتعليم العام',
  category: 'education',
  description: 'قالب رسمي بإطار هندسي مزدوج، بسملة، علامة مائية، وقائمة توزيع سفلية (مطابق لكتاب ضوابط النقل ٢٠٢١).',
  tags: ['وزارة التربية', 'تعليم عام', 'إعمام', 'ضوابط'],
  originalFile: 'IMG_20261204_141835_912.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب وزارة التربية — التعليم العام', this.category, this.originalFile, options);
    b.watermark('iraq-eagle-bw', 0.54, 0.07, true);
    b.frame('frame-ornate', 0.055, 0.038, '#1f2937', 0.35);
    b.textN({ x: 0.32, y: 0.052, w: 0.36, h: 0.022 }, 'بسم الله الرحمن الرحيم', {
      name: 'البسملة', bindKey: 'header.bismillah', align: 'center', defaultStyle: b.style({ fontSizePt: 11, bold: true }),
    });
    b.imageN('iraq-eagle-bw', { x: 0.415, y: 0.092, w: 0.17, h: 0.105 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار الجمهورية' });
    b.textN({ x: 0.21, y: 0.092, w: 0.22, h: 0.055 }, 'المديرية العامة للتعليم العام\nوالأهلي والأجنبي', {
      name: 'المديرية العامة', bindKey: 'header.department', align: 'center', defaultStyle: b.style({ fontSizePt: 10.5, bold: true }),
    });
    addMoeArabicRightHeader(b);
    b.imageN('moe-round-seal', { x: 0.77, y: 0.125, w: 0.1, h: 0.065 }, { role: 'stamp', bindKey: 'logo.secondary', name: 'شعار الوزارة الدائري', opacity: 0.75 });
    addNumberDate(b, { number: '٨٩٦', date: '٢٠٢١/٥/٢٠', side: 'left', x: 0.09, y: 0.155, w: 0.24, fontSizePt: 11.5 });
    b.hLine(0.241, 0.068, 0.932, 0.35, '#1f2937', true);

    b.textN({ x: 0.12, y: 0.278, w: 0.76, h: 0.032 }, 'الى / المديريات العامة للتربية في المحافظات كافة / عدا إقليم كردستان', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', autoFit: 'shrink',
      defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    b.textN({ x: 0.3, y: 0.312, w: 0.4, h: 0.03 }, 'م / ضوابط النقل', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 14, bold: true }),
    });
    b.textN({ x: 0.1, y: 0.356, w: 0.8, h: 0.024 }, 'تحية طيبة...', {
      name: 'التحية', bindKey: 'doc.salutation', align: 'right', defaultStyle: b.style({ fontSizePt: 12.5 }),
    });
    addBody(b, {
      paragraphs: [
        { text: 'نرفق بطيه ضوابط النقل بين المحافظات للعام الدراسي (٢٠٢١-٢٠٢٢)', align: 'center' },
        { text: 'راجين العمل بموجبها واعتماد نماذج الاستمارة المرفقة طياً', align: 'center' },
      ],
      y: 0.385, h: 0.075, fontSizePt: 13, lineHeight: 1.5, align: 'center',
    });
    b.textN({ x: 0.35, y: 0.465, w: 0.3, h: 0.024 }, '.. مع التقدير', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5 }),
    });

    addSignatureBlock(b, {
      name: 'محمود حسين القيسي', title: 'المدير العام وكالة', date: '٢٠٢١/٥/٢٣',
      x: 0.09, y: 0.53, w: 0.34,
      signatureStroke: { x: 0.1, y: 0.515, w: 0.28, color: '#334155', rotation: -12 },
    });

    addCcBlock(b, 'نسخة منه الى :-', [
      'مكتب الوزير / قسم المتابعة والتنسيق / للتفضل بالعلم ... مع التقدير.',
      'مكتب الوكيل الإداري / للتفضل بالعلم مع التقدير.',
      'مكتب المفتش العام / دائرة التدقيق ... للتفضل بالعلم مع التقدير.',
      'المديرية العامة للتعليم المهني / للتفضل بالعلم مع التقدير.',
      'المديرية العامة للتقويم والامتحانات / للتفضل بالعلم مع التقدير.',
      'المديرية العامة للمناهج / للتفضل بالعلم مع التقدير.',
      'المديرية العامة للعلاقات الثقافية / قسم العلاقات العامة والاعلام / للتفضل بالعلم مع التقدير.',
      'دائرة / قسم الموارد البشرية / مكتب التدقيق ... مع التقدير.',
      'المديرية العامة لتربية الكرخ / للتفضل بالعلم مع التقدير.',
      'المديرية العامة لتربية الرصافة / للتفضل بالعلم مع التقدير.',
      'مديرية الارشاد التربوي / مع التقدير.',
      'مديرية الرياضة / مع التقدير.',
    ], { x: 0.47, y: 0.64, w: 0.45, h: 0.29 }, 8);
    return b.build();
  },
};

export const moeTeacherAdmission: TemplateDefinition = {
  id: 'moe-teacher-admission',
  name: 'إعداد المعلمين — إعمام نتائج القبول',
  entity: 'وزارة التربية / إعداد المعلمين والتدريب',
  category: 'education',
  description: 'ترويسة المديرية العامة لإعداد المعلمين مع خط مزدوج سميك وعلامة مائية دائرية (نموذج طه عيسى الناجي ٢٠٢٥).',
  tags: ['وزارة التربية', 'إعداد المعلمين', 'إعمام', 'قبول'],
  originalFile: 'IMG_20261204_141836_414.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'إعمام إعداد المعلمين — نتائج القبول', this.category, this.originalFile, options);
    b.watermark('iraq-eagle-bw', 0.58, 0.08, true);
    b.frame('frame-double', 0.045, 0.028, '#111827', 0.35);
    addTeacherTrainingLeftHeader(b);
    addMoeArabicRightHeader(b);
    b.imageN('iraq-eagle-bw', { x: 0.435, y: 0.075, w: 0.13, h: 0.105 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار الجمهورية' });
    b.imageN('moe-round-seal', { x: 0.77, y: 0.125, w: 0.11, h: 0.07 }, { role: 'logo', bindKey: 'logo.secondary', name: 'ختم الترويسة', opacity: 0.7 });
    addNumberDate(b, { number: '٢٥٦١/ط/١١٨', date: '٢٠٢٥/١٠/٢٢', side: 'left', x: 0.07, y: 0.16, w: 0.3, fontSizePt: 12, bold: true });
    b.hLine(0.2237, 0.05, 0.94, 0.65, '#111827', true);

    b.textN({ x: 0.08, y: 0.26, w: 0.84, h: 0.085 }, 'الى /المديريات العامة للتربية في بغداد / الكرخ (١،٢،٣) الرصافة (١،٢،٣) واسط\n/ديالى /كربلاء المقدسة /النجف الاشرف /ميسان / المثنى /الديوانية /ذي قار/ صلاح الدين\n/الانبار/كركوك/ نينوى / البصرة /اقسام الاعداد والتدريب / شعب المعاهد', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'right', lineHeight: 1.35, autoFit: 'shrink',
      defaultStyle: b.style({ fontSizePt: 12, bold: true }),
    });
    b.textN({ x: 0.3, y: 0.355, w: 0.4, h: 0.03 }, 'م/ إعمام', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 14, bold: true }),
    });
    b.textN({ x: 0.08, y: 0.405, w: 0.84, h: 0.025 }, 'تحية طيبة....', {
      name: 'التحية', bindKey: 'doc.salutation', align: 'right', defaultStyle: b.style({ fontSizePt: 13, bold: true }),
    });
    addBody(b, {
      paragraphs: [
        'استناداً الى اسس وضوابط القبول لمعاهد الفنون الجميلة الصباحية والمسائية للبنين والبنات في بغداد والمحافظات للعام الدراسي ٢٠٢٥-٢٠٢٦',
        'تقرر اعلان نتائج القبول في المعاهد المذكورة آنفاً ، يرجى إرسال مخوليكم لاستلامها اعتباراً من يوم الخميس الموافق ٢٠٢٥/١٠/٢٣ .',
      ],
      y: 0.435, h: 0.14, x: 0.065, w: 0.87, fontSizePt: 13, lineHeight: 1.45, align: 'justify',
    });
    b.textN({ x: 0.25, y: 0.585, w: 0.5, h: 0.03 }, 'لاتخاذ اللازم.... مع التقدير', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    addSignatureBlock(b, {
      name: 'طه عيسى الناجي', title: 'المدير العام /وكالة', date: '٢٠٢٥/١٠/٢٢',
      x: 0.1, y: 0.75, w: 0.35, fontSizePt: 13,
      signatureStroke: { x: 0.14, y: 0.74, w: 0.22, rotation: 18 },
    });
    return b.build();
  },
};

export const moeTeacherYearStart: TemplateDefinition = {
  id: 'moe-teacher-year-start',
  name: 'إعداد المعلمين — إعمام بفقرات مرقمة',
  entity: 'وزارة التربية / إعداد المعلمين والتدريب',
  category: 'education',
  description: 'إطار زخرفي وبسملة وتعداد رقمي عربي (نموذج انطلاق العام الدراسي وتعليق عطلة السبت ٢٠٢١).',
  tags: ['وزارة التربية', 'إعمام', 'قرارات', 'عام دراسي'],
  originalFile: 'IMG_20261204_141850_471.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'إعمام إعداد المعلمين — العام الدراسي', this.category, this.originalFile, options);
    b.watermark('iraq-eagle-bw', 0.55, 0.07, true);
    b.frame('frame-ornate', 0.022, 0.025, '#334155', 0.32);
    b.textN({ x: 0.33, y: 0.032, w: 0.34, h: 0.02 }, 'بسم الله الرحمن الرحيم', {
      name: 'البسملة', bindKey: 'header.bismillah', align: 'center', defaultStyle: b.style({ fontSizePt: 10.5, bold: true }),
    });
    b.imageN('iraq-eagle-bw', { x: 0.43, y: 0.075, w: 0.14, h: 0.095 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار الجمهورية' });
    addTeacherTrainingLeftHeader(b);
    addMoeArabicRightHeader(b);
    b.imageN('moe-round-seal', { x: 0.80, y: 0.125, w: 0.09, h: 0.06 }, { role: 'stamp', bindKey: 'stamp.image', name: 'ختم الترويسة ١', opacity: 0.8 });
    addNumberDate(b, { number: '٢٦٥٩/ط/١١٨٤', date: '٢٠٢١/١٠/٢٠', side: 'left', x: 0.06, y: 0.165, w: 0.3, fontSizePt: 11.5 });
    b.hLine(0.207, 0.04, 0.96, 0.35, '#111827');

    b.textN({ x: 0.06, y: 0.235, w: 0.88, h: 0.085 }, 'الى / المديريات العامة للتربية في المحافظات بغداد(الرصافة ١/ الكرخ١/الكرخ٣)/نينوى/البصرة\n/الانبار/صلاح الدين /كركوك/ديالى/واسط/النجف الاشرف/كربلاء المقدسة /القادسية /ذي قار/\nاقسام الاعداد والتدريب/ شعبة المعاهد', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'right', lineHeight: 1.35, autoFit: 'shrink',
      defaultStyle: b.style({ fontSizePt: 11.5, bold: true }),
    });
    b.textN({ x: 0.32, y: 0.325, w: 0.36, h: 0.028 }, 'م/ إعمام', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    addBody(b, {
      paragraphs: [
        'تحية طيبة....',
        'استناداً لقرارات هيئة الرأي في جلستها المنعقدة يوم الاحد المصادف ٢٠٢١/١٠/١٧ تقرر الاتي:-',
        { text: 'انطلاق العام الدراسي الجديد في الاول من شهر تشرين الثاني للعام الدراسي ٢٠٢١-٢٠٢٢ .', listType: 'arabic-indic' },
        { text: 'تعليق عطلة يوم السبت ليكون الدوام بواقع (اربعة ايام) حضورياً و (يومان) الكترونياً.', listType: 'arabic-indic' },
        { text: 'شمول الطلبة المصابين بمرض السرطان بالتقديم على الانتساب بعد تقديمهم التقرير الطبية الخاصة بهذه الاصابة والسماح لهم بأداء الامتحانات في نهاية السنة من (١٠٠).', listType: 'arabic-indic' },
      ],
      y: 0.36, h: 0.27, x: 0.06, w: 0.88, fontSizePt: 12, lineHeight: 1.4,
    });
    b.textN({ x: 0.15, y: 0.645, w: 0.72, h: 0.05 }, 'لاتخاذ اللازم والعمل بموجبه فيما يخص معاهد الفنون الجميلة للبنين والبنات وللدراستين الصباحية والمسائية .... مع التقدير', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', lineHeight: 1.35, defaultStyle: b.style({ fontSizePt: 12, bold: true }),
    });
    addSignatureBlock(b, {
      name: 'اسيل ياسين العبادي', title: 'المدير العام', date: '٢٠٢١/١٠/١٩',
      x: 0.07, y: 0.79, w: 0.32, fontSizePt: 12.5,
      signatureStroke: { x: 0.1, y: 0.785, w: 0.18, color: '#0f766e', rotation: 12 },
    });
    addCcBlock(b, 'نسخة منه الى:-', ['قسم الاعداد / شعبة شؤون الطلبة', 'النوازل'], { x: 0.5, y: 0.88, w: 0.45, h: 0.06 }, 8.5);
    b.textN({ x: 0.04, y: 0.925, w: 0.44, h: 0.025 }, 'moe.teacher.training@gmail.com', {
      name: 'البريد الإلكتروني', bindKey: 'doc.footer', align: 'left', direction: 'ltr',
      defaultStyle: b.style({ fontSizePt: 9.5, underline: true }),
    });
    return b.build();
  },
};

export const moeExamsDecision2025: TemplateDefinition = {
  id: 'moe-exams-decision-2025',
  name: 'التقويم والامتحانات — قرار إداري (٢٠٢٥)',
  entity: 'وزارة التربية / التقويم والامتحانات',
  category: 'education',
  description: 'ترويسة ثنائية اللغة بشعار ملون وإطار مزدوج رفيع وفقرات (أولاً/ثانياً/ثالثاً) وتذييل تواصل.',
  tags: ['وزارة التربية', 'امتحانات', 'قرار', 'درجات'],
  originalFile: 'IMG_20261204_141856_186.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'قرار التقويم والامتحانات', this.category, this.originalFile, options);
    b.frame('frame-double', 0.022, 0.025, '#475569', 0.3);
    addBilingualHeader(b, {
      arabicLines: ['جمهورية العراق', 'وزارة التربية', 'المديرية العامة للتقويم والامتحانات'],
      englishLines: ['Republic of Iraq', 'Ministry of Education', 'القسم: امتحانات'],
      logoId: 'iraq-eagle-color',
      logoBox: { x: 0.43, y: 0.048, w: 0.14, h: 0.09 },
      arabicBind: 'header.right', englishBind: 'header.left', fontSizeAr: 12.5, fontSizeEn: 11.5, y: 0.045,
    });
    addNumberDate(b, { number: '٣٩٩٤', date: '٢٠٢٥/٦/٢٢', side: 'left', x: 0.05, y: 0.118, w: 0.28, fontSizePt: 11.5 });
    b.hLine(0.181, 0.021, 0.962, 0.35, '#334155');

    b.textN({ x: 0.1, y: 0.22, w: 0.8, h: 0.03 }, 'الى / المديريات العامة للتربية في المحافظات كافة/ عدا اقليم كردستان', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    b.textN({ x: 0.32, y: 0.26, w: 0.36, h: 0.05 }, 'م / قرار\n***************', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', lineHeight: 1.2, defaultStyle: b.style({ fontSizePt: 14, bold: true }),
    });
    addBody(b, {
      paragraphs: [
        'تحية طيبة ..',
        'استنادا لقرار هيئة الرأي بجلستها رقم (١٠) المنعقدة بتاريخ ٢٠٢٥/٦/٢٢ والمبلغ إلينا بموجب كتاب مكتب الوزير/ هيئة الرأي ذي العدد (٣١١٠) في ٢٠٢٥/٦/٢٢ تقرر ما يلي :',
        { text: 'اولاً/ يكون الطالب مكملا في الامتحانات العامة اذا رسب في الدور الأول في خمس واحد او خمسين او ثلاثة فروض في الدراستين الابتدائية والمتوسطة .', bold: true },
        { text: 'ثانياً/ إضافة خمس درجات قرار جديدة (اضافة الى الخمس درجات السابقة) لتصبح درجة القرار (١٠) عشر درجات على تلاميح الدور الاول للعام الدراسي ٢٠٢٤/٢٠٢٥ لتلاميذ الصف السادس الابتدائي ولطلبة الصفحين المتوسطة والاعدادية بفروعها كافة (الاكاديمية والمهنية) للصفوف غير المنتهية ومعاهد الفنون الجميلة .' },
        { text: 'ثالثاً/ السماح لتلاميذ الصفوف الاربعة الاولى في الدراسة الابتدائية المنتظمين بالدوام (حصرا) والذين رسموا في امتحانات الدور الاول للعام الدراسي الحالي ٢٠٢٤/٢٠٢٥ بأداء الامتحانات في الدور الثاني، بغض النظر عن عدد المواد التي رسموا فيها .' },
      ],
      y: 0.335, h: 0.3, x: 0.08, w: 0.84, fontSizePt: 12, lineHeight: 1.38,
    });
    b.textN({ x: 0.15, y: 0.65, w: 0.7, h: 0.03 }, 'لاتخاذ ما يلزم والعمل بموجبه .. مع وافر التقدير', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5, bold: true }),
    });
    addSignatureBlock(b, {
      name: 'نعمة حربي لفته', title: 'المدير العام/ وكالة', date: '٢٠٢٥/٦/٢٤',
      x: 0.08, y: 0.705, w: 0.34, fontSizePt: 12.5,
      signatureStroke: { x: 0.05, y: 0.7, w: 0.38, color: '#15803d', rotation: -6 },
    });
    addCcBlock(b, 'نسخة منه الى //', [
      'مكتب الوزير/ قسم متابعته /للتفضل بالاطلاع .. مع وافر التقدير.',
      'مكتب الوزير/ هيئة الرأي / مكتب اعداد التنسيق/ للعلم .. مع وافر التقدير.',
      'مكتب وكيل الوزارة للشؤون الادارية /للتفضل بالاطلاع .. مع وافر التقدير.',
      'مكتب وكيل الوزارة الفنية /للتفضل بالاطلاع .. مع وافر التقدير.',
      'مديرية العامة لتعليم العام والاهلي والاجنبي .. مع وافر التقدير.',
      'المديرية العامة لإعداد المعلمين والتدريب والتطوير التربوي .. مع وافر التقدير.',
      'مديرية الامتحانات ٢٠٢٥.',
    ], { x: 0.45, y: 0.75, w: 0.5, h: 0.165 }, 8);
    b.hLine(0.931, 0.022, 0.962, 0.3, '#475569');
    b.textN({ x: 0.04, y: 0.945, w: 0.45, h: 0.02 }, 'E-mail:gdeval_exam@yahoo.com', {
      name: 'البريد الإلكتروني', align: 'left', direction: 'ltr', defaultStyle: b.style({ fontSizePt: 9, underline: true }),
    });
    b.textN({ x: 0.5, y: 0.945, w: 0.46, h: 0.02 }, 'للاستئناس الاتصال بنا على : مديرية الامتحانات ٢٠٢٥', {
      name: 'ملاحظة التواصل', bindKey: 'doc.footer', align: 'right', defaultStyle: b.style({ fontSizePt: 9, bold: true }),
    });
    return b.build();
  },
};

export const moeExamsThirdRound: TemplateDefinition = {
  id: 'moe-exams-third-round',
  name: 'التقويم والامتحانات — الدور الثالث (قائمة توزيع موسعة)',
  entity: 'وزارة التربية / قسم الامتحانات',
  category: 'education',
  description: 'ترويسة ثنائية اللغة بإطار رفيع وتوقيع عريض وقائمة نسخ من ١٥ جهة (نموذج شاكر نعمة عبد عون ٢٠٢١).',
  tags: ['وزارة التربية', 'امتحانات', 'الدور الثالث', 'نسخة منه'],
  originalFile: 'IMG_20261204_141856_245.jpg',
  relatedFiles: ['IMG_20261204_141856_226.jpg', 'IMG_20261204_141856_380.jpg'],
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب التقويم والامتحانات — الدور الثالث', this.category, this.originalFile, options);
    b.shapeN('rect', { x: 0.016, y: 0.014, w: 0.968, h: 0.972 }, { name: 'إطار الصفحة الرفيع', stroke: '#334155', strokeWidthMm: 0.28 });
    addBilingualHeader(b, {
      arabicLines: ['جمهورية العراق', 'وزارة التربية', 'المديرية العامة للتقويم والامتحانات'],
      englishLines: ['Republic of Iraq', 'Ministry of Education', 'القسم ؛ قسم الامتحانات'],
      logoId: 'iraq-eagle-bw',
      logoBox: { x: 0.437, y: 0.072, w: 0.127, h: 0.102 },
      fontSizeAr: 12.5, fontSizeEn: 12, y: 0.042,
    });
    addNumberDate(b, { number: '٤٨٢   /ع/١٩', date: '٢٠٢١ / ١١ / ١١', side: 'left', x: 0.05, y: 0.132, w: 0.3, fontSizePt: 12 });
    b.hLine(0.2018, 0.016, 0.984, 0.4, '#1e293b');

    b.textN({ x: 0.08, y: 0.26, w: 0.84, h: 0.03 }, 'إلى/ المديريات العامة للتربية في المحافظات كافة / عدا إقليم كردستان', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', defaultStyle: b.style({ fontSizePt: 13, bold: true }),
    });
    b.textN({ x: 0.07, y: 0.302, w: 0.86, h: 0.032 }, 'م / درجة القرار لامتحانات الدور الثالث للصفين (السادس الابتدائي) و (الثالث المتوسط)', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', autoFit: 'shrink',
      defaultStyle: b.style({ fontSizePt: 12.5, bold: true, underline: true }),
    });
    addBody(b, {
      paragraphs: [
        'تحية طيبة  ..',
        'بعون الله تعالى وطيبة الصفين (السادس الابتدائي) و(الثالث المتوسط)',
        'في امتحانات الدور الثالث بخصوص إضافة درجات القرار للعام الدراسي',
        '٢٠١٩ / ٢٠٢٠ معاملة الدور الثاني .',
      ],
      y: 0.365, h: 0.15, x: 0.07, w: 0.86, fontSizePt: 13.5, lineHeight: 1.55, align: 'center',
    });
    b.textN({ x: 0.25, y: 0.505, w: 0.5, h: 0.03 }, 'لاتخاذ ما يلزم ... مع التقدير', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    addSignatureBlock(b, {
      name: 'شاكر نعمة عبد عون', title: 'المدير العام', date: '٢٠٢١/١١/١١',
      x: 0.12, y: 0.615, w: 0.36, fontSizePt: 13,
      signatureStroke: { x: 0.02, y: 0.595, w: 0.44, color: '#0f766e', rotation: 4 },
    });
    addCcBlock(b, 'نسخة منه الى:-', [
      'مكتب الوزير / قسم المتابعة / للعلم ... مع التقدير .',
      'مكتب الوزير / مكتب شؤون المواطنين / للتفضل بالاطلاع ... مع التقدير .',
      'مكتب السيد وكيل الوزارة للشؤون الادارية / للتفضل بالاطلاع ... مع التقدير .',
      'مكتب السيد وكيل الوزارة الفنية / للتفضل بالاطلاع ... مع التقدير .',
      'مكتب السيد وكيل الوزارة لشؤون التعليم العام / للتفضل بالاطلاع ... مع التقدير .',
      'مكتب السيد المستشار ( د. علي الزيدي ) / للعلم ... مع التقدير .',
      'اللجنة الدائمة للامتحانات العامة .. مع التقدير .',
      'المديرية العامة للعلاقات الثقافية .. مع التقدير .',
      'المديرية العامة للتعليم العام والاهلي والاجنبي .. مع التقدير .',
      'المديرية العامة للاشراف التربوي .. مع التقدير .',
      'المديرية العامة للتعليم المهني / لاتخاذ ما يلزم .. مع التقدير .',
      'المديرية العامة لإعداد المعلمين والتدريب والتطوير التربوي / لاتخاذ ما يلزم .. مع التقدير .',
      'ممثليات وزارة التربية في اقليم كردستان/ لاتخاذ ما يلزم .. مع التقدير .',
      'مركز فحص الدراسة المتوسطة الخرج / لاجراء ما يلزم .... مع التقدير .',
      'مكتب معاون المدير العام (حائد عبد القادر)/ للعلم .. مع التقدير .',
      'مديرية الامتحانات ٢٠٢١ .',
    ], { x: 0.3, y: 0.69, w: 0.67, h: 0.285 }, 8);
    return b.build();
  },
};

export const moeSchoolCertificate: TemplateDefinition = {
  id: 'moe-school-certificate',
  name: 'وثيقة مدرسية — واقع حال طالب (استمارة + جدول)',
  entity: 'وزارة التربية / المدارس',
  category: 'forms',
  description: 'استمارة واقع حال بإطار أزرق مزخرف، حقول تعبئة بين أقواس، صندوق صورة شخصية، وجدول ٦ مراحل دراسية.',
  tags: ['وثيقة مدرسية', 'واقع حال', 'استمارة', 'جدول', 'طالب'],
  originalFile: 'IMG_20261204_141856_128.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'وثيقة واقع حال طالب', this.category, this.originalFile, options);
    b.watermark('moe-round-seal', 0.62, 0.12, true);
    b.frame('frame-ornate', 0.045, 0.032, '#1e3a8a', 0.45);
    b.textN({ x: 0.32, y: 0.044, w: 0.36, h: 0.02 }, 'بسم الله الرحمن الرحيم', {
      name: 'البسملة', bindKey: 'header.bismillah', align: 'center', defaultStyle: b.style({ fontSizePt: 10.5, bold: true }),
    });
    b.imageN('iraq-eagle-color-school', { x: 0.44, y: 0.10, w: 0.115, h: 0.08 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار الجمهورية الملون' });
    b.imageN('moe-round-seal', { x: 0.778, y: 0.115, w: 0.094, h: 0.057 }, { role: 'logo', bindKey: 'logo.secondary', name: 'شعار وزارة التربية' });
    b.textN({ x: 0.66, y: 0.075, w: 0.26, h: 0.05 }, 'جمهورية العراق\nوزارة التربية', {
      name: 'الترويسة اليمنى', bindKey: 'header.right', align: 'center', defaultStyle: b.style({ fontSizePt: 13, bold: true }),
    });
    b.textN({ x: 0.17, y: 0.085, w: 0.24, h: 0.05 }, 'مديرية تربية\nمدرسة', {
      name: 'المديرية والمدرسة', bindKey: 'header.left', align: 'center', defaultStyle: b.style({ fontSizePt: 12, bold: true }),
    });
    addNumberDate(b, {
      number: '      /      ', date: '٢٠    /      /      ', side: 'left', x: 0.08, y: 0.145, w: 0.3, fontSizePt: 12, bold: true,
      forceVisible: true,
    });
    b.hLine(0.208, 0.046, 0.954, 0.5, '#1e293b');

    // Photo box
    b.shapeN('rect', { x: 0.095, y: 0.238, w: 0.155, h: 0.108 }, {
      name: 'إطار الصورة الشخصية', stroke: '#cbd5e1', strokeWidthMm: 0.25,
    });
    b.textN({ x: 0.095, y: 0.275, w: 0.155, h: 0.03 }, 'الصورة الشخصية', {
      name: 'تسمية الصورة', align: 'center', defaultStyle: b.style({ fontSizePt: 8, color: '#94a3b8' }),
    });
    b.textN({ x: 0.68, y: 0.29, w: 0.24, h: 0.03 }, 'الى /', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'right', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }), forceVisible: true,
    });
    b.textN({ x: 0.28, y: 0.35, w: 0.44, h: 0.03 }, 'م / واقع حال', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 14, bold: true }),
    });

    addBody(b, {
      paragraphs: [
        'قيد الطالب (                                              ) من مواليد (      /      /      ) في الصف',
        '(                     ) في العام الدراسي ٢٠    -  ٢٠    والمصدقة صورت اعلاه في',
        'مدرستنا بموجب الوثيقة الصادرة من (                                                )',
        'والرقمة (                        ) بتاريخ      /      / ٢٠    وكانت نتيجته في المراحل',
        'والاعوام الدراسية كما موضح ادناه :',
      ],
      y: 0.395, h: 0.14, x: 0.07, w: 0.86, fontSizePt: 12, lineHeight: 1.42,
    });

    // Grades table: 7 rows (header + 6 grades) x 6 cols, RTL (col 0 = ت on the right)
    const headers = ['ت', 'المرحلة', 'العام الدراسي', 'النتيجة', 'الدور', 'الملاحظات'];
    const cells = [headers.map((h) => createEmptyCell(h))];
    for (let i = 1; i <= 6; i++) {
      const row = [createEmptyCell(['١', '٢', '٣', '٤', '٥', '٦'][i - 1]), createEmptyCell(''), createEmptyCell(i === 1 ? '٢٠    -  ٢٠' : ''), createEmptyCell(''), createEmptyCell(''), createEmptyCell('')];
      cells.push(row);
    }
    b.table({ x: 0.072, y: 0.545, w: 0.856, h: 0.178 }, 7, 6, {
      name: 'جدول المراحل الدراسية',
      bindKey: 'student.grades',
      colWidthsMm: [0.07, 0.17, 0.2, 0.18, 0.15, 0.23].map((f) => f * b.nx(0.856)),
      rowHeightsMm: Array.from({ length: 7 }, () => b.ny(0.178) / 7),
      cells,
      defaultStyle: b.style({ fontSizePt: 10.5, bold: true }),
      borderColor: '#1e293b',
      borderWidthMm: 0.25,
      cellPaddingMm: 0.6,
    });

    addBody(b, {
      paragraphs: [
        'وتخرج  / ونقل  من مدرستنا بموجب الوثيقة المرقمة (                                      )',
        'في      /      / ٢٠    والعنونة الى (                                                     ) وبناء على',
        'طلب     زود  بهذا الكتاب .',
      ],
      y: 0.735, h: 0.08, x: 0.07, w: 0.86, fontSizePt: 12, lineHeight: 1.38,
    });
    b.textN({ x: 0.25, y: 0.835, w: 0.5, h: 0.028 }, 'للتفضل بالعلم والاطلاع ..... مع التقدير .', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5, bold: true }),
    });
    b.textN({ x: 0.1, y: 0.895, w: 0.3, h: 0.03 }, 'مدير المدرسة', {
      name: 'المنصب الوظيفي', bindKey: 'signer.title', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5, bold: true }),
    });
    return b.build();
  },
};

export const moeHrTransfer: TemplateDefinition = {
  id: 'moe-hr-transfer',
  name: 'التعليم العام — كتاب نقل بدون إطار',
  entity: 'وزارة التربية / الشؤون الإدارية',
  category: 'education',
  description: 'كتاب إداري مدمج بلا إطار ولا فاصل، مع ختم دائري كبير فوق التوقيع (نموذج د. حسن علي عبد الجبور ٢٠٢٤).',
  tags: ['وزارة التربية', 'نقل', 'موارد بشرية', 'شؤون إدارية'],
  originalFile: 'IMG_20261204_141856_355.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب نقل — الشؤون الإدارية', this.category, this.originalFile, options);
    b.textN({ x: 0.33, y: 0.045, w: 0.34, h: 0.02 }, 'بسم الله الرحمن الرحيم', {
      name: 'البسملة', bindKey: 'header.bismillah', align: 'center', defaultStyle: b.style({ fontSizePt: 11, bold: true }),
    });
    b.imageN('iraq-eagle-bw', { x: 0.43, y: 0.085, w: 0.14, h: 0.095 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار الجمهورية' });
    b.textN({ x: 0.16, y: 0.078, w: 0.27, h: 0.05 }, 'المديرية العامة للتعليم العام\nوالاهلي والاجنبي', {
      name: 'المديرية', bindKey: 'header.department', align: 'center', defaultStyle: b.style({ fontSizePt: 11, bold: true }),
    });
    addMoeArabicRightHeader(b);
    b.imageN('moe-round-seal', { x: 0.80, y: 0.13, w: 0.095, h: 0.06 }, { role: 'logo', bindKey: 'logo.secondary', name: 'ختم الترويسة', opacity: 0.7 });
    addNumberDate(b, { number: '٢٤٩٦ /ع', date: '٢٠٢٤/٨/٤', side: 'left', x: 0.08, y: 0.14, w: 0.28, fontSizePt: 11.5 });

    b.textN({ x: 0.08, y: 0.21, w: 0.84, h: 0.028 }, 'الى/ المديرية العامة للشؤون الادارية/قسم الموارد البشرية', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', defaultStyle: b.style({ fontSizePt: 12.5, bold: true }),
    });
    b.textN({ x: 0.3, y: 0.24, w: 0.4, h: 0.026 }, 'م/ نقل', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 13, bold: true }),
    });
    addBody(b, {
      paragraphs: [
        'تحية طيبة ...',
        'استنادا الى موافقة معالي الوزير بهامشه المؤرخ في ٢٠٢٤/٨/١ و',
        '٢٠٢٤/٨/١٠.',
        'نحيل اليكم كتاب المديرية العامة للتربية في محافظة بغداد/الرصافة الثالثة / قسم التعليم العام ذي العدد ١٧٧٩ في ٢٠٢٤/٧/١٨ المتضمن جدول الملاحظ والاسماء المطلوب نقلهم الى الملاك ...',
        'للاتخاذ مايلزم وفق الضوابط والتعليمات النافذة ... مع الدرجة والتخصيص .',
      ],
      y: 0.275, h: 0.3, x: 0.07, w: 0.86, fontSizePt: 11, lineHeight: 1.32,
    });
    // Large official round stamp over signature zone (matches 355 layout)
    b.imageN('moe-round-seal', { x: 0.23, y: 0.49, w: 0.54, h: 0.33 }, {
      role: 'stamp', bindKey: 'stamp.image', name: 'الختم الدائري الكبير', opacity: 0.3, grayscale: 1,
    });
    addSignatureBlock(b, {
      name: 'د. حسن علي عبد الجبور', title: 'المدير العام للشؤون الإدارية', date: '٢٠٢٤/٨/١٢',
      x: 0.12, y: 0.70, w: 0.38, fontSizePt: 11.5,
      signatureStroke: { x: 0.14, y: 0.69, w: 0.26, rotation: -10 },
    });
    addCcBlock(b, 'نسخة منه الى:-', [
      'المديرية العامة لتربية بغداد/الكرخ الاولى / مع التقدير.',
      'مديرية التعليم العام / مع التقدير.',
    ], { x: 0.5, y: 0.865, w: 0.46, h: 0.07 }, 8.5);
    b.textN({ x: 0.04, y: 0.945, w: 0.4, h: 0.02 }, '(نقل ٢٠٢٤/١٢/١٢)', {
      name: 'ملاحظة أرشيفية', bindKey: 'doc.notes', align: 'left', defaultStyle: b.style({ fontSizePt: 8.5 }),
    });
    return b.build();
  },
};

export const MOE_TEMPLATES: TemplateDefinition[] = [
  moeGeneralTransport,
  moeTeacherAdmission,
  moeTeacherYearStart,
  moeExamsDecision2025,
  moeExamsThirdRound,
  moeSchoolCertificate,
  moeHrTransfer,
];
