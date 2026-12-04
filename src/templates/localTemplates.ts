import type { TemplateDefinition } from '../core/types';
import { createEmptyCell } from '../core/factory';
import { addBilingualHeader, addBody, addCcBlock, addNumberDate, addSignatureBlock, TemplateBuilder } from './builders';

export const basraGovernorColor: TemplateDefinition = {
  id: 'basra-governor-color',
  name: 'محافظة البصرة — مكتب المحافظ (ملون)',
  entity: 'محافظة البصرة',
  category: 'governorates',
  description: 'ترويسة بصرة ثنائية اللغة بشعار ذهبي وعلامة مائية للنخلة، مخاطبة بين أقواس، وختم أحمر دائري كبير.',
  tags: ['البصرة', 'تصريف أعمال', 'مكتب المحافظ', 'وحدات إدارية'],
  originalFile: 'IMG_20261204_141850_311.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب محافظة البصرة — تصريف أعمال', this.category, this.originalFile, options);
    b.watermark('basra-gov-bw', 0.72, 0.06, false);
    addBilingualHeader(b, {
      arabicLines: ['جمهورية العراق', 'محافظـة البصـرة', 'مكتـب المحافــظ'],
      englishLines: ['Republic of Iraq', 'Basra Governorate', "The Governor's Office"],
      logoId: 'basra-gov-gold',
      logoBox: { x: 0.415, y: 0.035, w: 0.14, h: 0.078 },
      fontSizeAr: 14, fontSizeEn: 12, y: 0.045,
    });
    b.hLine(0.14, 0.05, 0.95, 0.25, '#475569', true);
    addNumberDate(b, { number: 'م.م / ٥٩٤٥ / ١١', date: '٢٠٢٤/٨/١', side: 'right', x: 0.62, y: 0.145, w: 0.31, fontSizePt: 11 });
    b.textN({ x: 0.04, y: 0.145, w: 0.2, h: 0.045 }, 'No. :\nDate :', {
      name: 'حقول إنجليزية', align: 'left', direction: 'ltr', defaultStyle: b.style({ fontFamily: 'Times New Roman', fontSizePt: 10 }),
    });

    b.textN({ x: 0.15, y: 0.21, w: 0.7, h: 0.055 }, '( أربعينية الأمام الحسين "ع" ... اليوم العراقي للعمل التطوعي )\nالى / رؤساء الوحدات الادارية في محافظة البصرة كافة', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', lineHeight: 1.5,
      defaultStyle: b.style({ fontSizePt: 12.5, bold: true }),
    });
    b.textN({ x: 0.3, y: 0.28, w: 0.4, h: 0.028 }, 'م/ تصريف اعمال', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    addBody(b, {
      paragraphs: [
        { text: 'تهديكم محافظتنا اطيب التحيات ...', align: 'center' },
        'اشارة الى ما جاء بكتاب مجلس محافظة البصرة ذي العدد ( س أ ) ٤٨٨٦ في ٢٠٢٤/٨/٥ والمرافق ربطا صورة عنه بخصوص التوصيات الصادرة عن المجلس اتفاقاً في جلسته الاعتيادية السادسة عشر المنعقدة بتاريخ ٢٠٢٤/٨/١ .',
        { text: 'للتفضل بالاطلاع والعمل بموجبه حرين قيام المجلس ايضاً بفتح باب الترشيح لشغل المناصب المذكورة .', align: 'center', bold: true },
      ],
      y: 0.325, h: 0.18, x: 0.09, w: 0.82, fontSizePt: 12.5, lineHeight: 1.45, align: 'justify',
    });
    b.textN({ x: 0.28, y: 0.515, w: 0.44, h: 0.028 }, 'واعلامنا .. مع التقدير', {
      name: 'العبارة الختامية', bindKey: 'doc.closing', align: 'center', defaultStyle: b.style({ fontSizePt: 13, bold: true }),
    });
    b.textN({ x: 0.72, y: 0.565, w: 0.22, h: 0.06 }, 'المرافقات /\n- صورة عن الكتاب انفاً.', {
      name: 'المرفقات', bindKey: 'doc.attachments', align: 'right', defaultStyle: b.style({ fontSizePt: 10.5 }),
    });
    // Red round stamp (vector double ring + authentic Maysan/SIIC red style) + black oval signature
    b.shapeN('ellipse', { x: 0.50, y: 0.585, w: 0.24, h: 0.16 }, { name: 'الإطار الخارجي للختم الأحمر', stroke: '#b91c1c', strokeWidthMm: 0.7, opacity: 0.8 });
    b.shapeN('ellipse', { x: 0.515, y: 0.597, w: 0.21, h: 0.136 }, { name: 'الإطار الداخلي للختم الأحمر', stroke: '#b91c1c', strokeWidthMm: 0.35, opacity: 0.8 });
    b.textN({ x: 0.52, y: 0.635, w: 0.2, h: 0.06 }, 'جمهورية العراق\nمحافظة البصرة\nمكتب المحافظ', {
      name: 'نص الختم الرسمي', align: 'center', lineHeight: 1.15, opacity: 0.8,
      defaultStyle: b.style({ fontSizePt: 9, bold: true, color: '#b91c1c' }),
    });
    addSignatureBlock(b, {
      name: 'عماد عبد الخالق العيداني', title: 'مدير مكتب المحافظ', date: '٢٠٢٤/٨/١',
      x: 0.22, y: 0.725, w: 0.4, fontSizePt: 12.5,
      signatureStroke: { x: 0.13, y: 0.69, w: 0.32, color: '#111827', rotation: 14 },
    });
    addCcBlock(b, 'صورة عنه إلى /', [
      'مجلس محافظة البصرة / مكتبكم انفاً / للتفضل بالعلم - مع التقدير.',
      'مكتب المحافظ / للتفضل بالعلم - مع التقدير.',
      'هيئة المستشارين / للتفضل بالعلم - مع التقدير.',
      'الدوائر المرتبطة بديوان المحافظة كافة / للتفضل بالعلم - مع التقدير.',
      'قسم الادارة العامة / للتفضل بالعلم - مع التقدير.',
      'الأرشيف.',
    ], { x: 0.44, y: 0.81, w: 0.52, h: 0.12 }, 8);
    b.textN({ x: 0.05, y: 0.968, w: 0.9, h: 0.02 }, 'basra.gov.iq                                                          gov@basra.gov.iq', {
      name: 'التذييل', bindKey: 'doc.footer', align: 'center', direction: 'ltr', defaultStyle: b.style({ fontSizePt: 8.5, bold: true }),
    });
    return b.build();
  },
};

export const basraGovernorBw: TemplateDefinition = {
  id: 'basra-governor-bw',
  name: 'محافظة البصرة — أمر إداري (أحادي اللون)',
  entity: 'محافظة البصرة',
  category: 'governorates',
  description: 'أمر إداري مباشر دون مخاطبة، ترويسة تتضمن اسم المحافظ، وتذييل ISO وهواتف وبريد رسمي.',
  tags: ['البصرة', 'أمر إداري', 'تثبيت عقود', 'محافظ'],
  originalFile: 'IMG_20261204_141855_628.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'أمر إداري — محافظ البصرة', this.category, this.originalFile, options);
    addBilingualHeader(b, {
      arabicLines: ['جمهورية العراق', 'محافظة البصرة', 'مكتب المحافظ', 'ميرزا كاظم الحلفي'],
      englishLines: ['Republic Of Iraq', 'Basra Governorate', "The Governor's Office"],
      logoId: 'basra-gov-bw',
      logoBox: { x: 0.395, y: 0.032, w: 0.20, h: 0.11 },
      fontSizeAr: 11.5, fontSizeEn: 13, y: 0.035,
    });
    b.hLine(0.171, 0.04, 0.96, 0.4, '#111827');
    addNumberDate(b, { number: '٨٨٦٦', date: '٢٠١٩/١١/٢٨', side: 'right', x: 0.68, y: 0.135, w: 0.27, fontSizePt: 11 });

    b.textN({ x: 0.3, y: 0.205, w: 0.4, h: 0.028 }, 'امر اداري', {
      name: 'نوع الكتاب', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    addBody(b, {
      paragraphs: [
        'لمقتضيات المصلحة العامة واستناداً الى قرار مجلس الوزراء المرقم ٢٨٩ في ٢٠١٩/٨/٢٢ وبناء على ما جاء بكتاب المديرية العامة للتربية في البصرة ذي العدد ٢٠١٩/١٠/١٩ في ٢٠٢٠/١١/٤ واستناداً للصلاحيات المخولة لنا تقرر:-',
        { text: 'تثبيت العقود التربويين والمدرجة اسمائهم بالقوائم المرفقة ربطاً والتي تبدأ بالتسلسل (١) ابتداء حاسب حسون وتنتهي بالتسلسل (١٠٨٩) يوسف حمزة يوسف سويد على الملاك الدائم في المديرية العامة للتربية في البصرة استثناءً من تعليمات تنفيذ الموازنة لسنة ٢٠١٩ وبحسب الدرجات الشوفرة لدى المديرية انفاً والناجمة عن حركة الملاك لسنة ٢٠١٨ وسنة ٢٠١٩ والمصادق عليها من قبل وزارة المالية.', listType: 'dash' },
        { text: 'ينفذ امرنا اعتباراً من تاريخ إصداره انفاً', listType: 'dash' },
      ],
      y: 0.245, h: 0.3, x: 0.08, w: 0.84, fontSizePt: 12, lineHeight: 1.42, align: 'justify',
    });
    addSignatureBlock(b, {
      name: 'اسعد عبدالامير العيداني', title: 'المهندس / محافظ البصرة', date: '٢٠١٩/١٠/١',
      x: 0.16, y: 0.645, w: 0.38, fontSizePt: 12.5,
      signatureStroke: { x: 0.12, y: 0.635, w: 0.32, color: '#7f1d1d', rotation: -12 },
    });
    addCcBlock(b, 'صورة عنه الى /', [
      'المديرية العامة للتربية في البصرة / للتفضل بالعلم والعمل بموجبه بخصوص اصدار اوامر ادارية للموما اليهم والاعلام مع التقدير.',
      'دائرة الشؤون المالية والادارية / للتفضل بالعلم واجراء اللازم وفقا للاوليات حافظ ... مع التقدير.',
      'القسم القانوني / للعلم.',
      'الأرشيف / مع الأوليات.',
    ], { x: 0.42, y: 0.80, w: 0.54, h: 0.13 }, 8.5);
    b.hLine(0.955, 0.03, 0.97, 0.35, '#111827');
    b.textN({ x: 0.03, y: 0.96, w: 0.16, h: 0.03 }, 'ISO\n9001:2015', {
      name: 'شهادة الآيزو', align: 'left', direction: 'ltr', defaultStyle: b.style({ fontFamily: 'Cairo', fontSizePt: 8, bold: true }),
    });
    b.textN({ x: 0.2, y: 0.962, w: 0.56, h: 0.025 }, 'Tel: +9647709020051    E-mail: gov@basra.gov.iq    Website: basra.gov.iq', {
      name: 'معلومات الاتصال', bindKey: 'doc.footer', align: 'center', direction: 'ltr', defaultStyle: b.style({ fontSizePt: 8, bold: true }),
    });
    return b.build();
  },
};

export const maysanGovernor: TemplateDefinition = {
  id: 'maysan-governor',
  name: 'محافظة ميسان — مكتب المحافظ',
  entity: 'محافظة ميسان',
  category: 'governorates',
  description: 'ترويسة ميسان ثنائية اللغة بشعار المحافظة الملون، مخاطبة بين أقواس، ختم وردي وتوقيع أحمر وتذييل رسمي.',
  tags: ['ميسان', 'عطلة رسمية', 'محافظ', 'دوائر الدولة'],
  originalFile: 'IMG_20261204_141851_060.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'كتاب محافظة ميسان — مكتب المحافظ', this.category, this.originalFile, options);
    addBilingualHeader(b, {
      arabicLines: ['جمهورية العراق', 'محافظة ميسان', 'مكتب المحافظ'],
      englishLines: ['Republic of Iraq', 'Province Maysan', "Governor's office"],
      logoId: 'maysan-gov-logo',
      logoBox: { x: 0.425, y: 0.032, w: 0.14, h: 0.135 },
      fontSizeAr: 13.5, fontSizeEn: 12, y: 0.055,
    });
    b.textN({ x: 0.05, y: 0.132, w: 0.2, h: 0.04 }, 'NO:\nDate:', {
      name: 'حقول إنجليزية', align: 'left', direction: 'ltr', defaultStyle: b.style({ fontFamily: 'Times New Roman', fontSizePt: 9.5 }),
    });
    b.hLine(0.1751, 0.05, 0.95, 0.25, '#334155');
    addNumberDate(b, { number: '٣/٧', date: '٢٠٢٢/١/٢٣', side: 'right', x: 0.68, y: 0.18, w: 0.26, fontSizePt: 11.5 });

    b.textN({ x: 0.24, y: 0.255, w: 0.52, h: 0.06 }, '( الى/ الوحدات الإدارية كافة )\n( دوائر الدولة كافة )', {
      name: 'الجهة المرسل إليها', bindKey: 'doc.to', align: 'center', lineHeight: 1.4, defaultStyle: b.style({ fontSizePt: 13, bold: true }),
    });
    b.textN({ x: 0.3, y: 0.325, w: 0.4, h: 0.028 }, 'م/ عطلة رسمية', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 13.5, bold: true, underline: true }),
    });
    addBody(b, {
      paragraphs: [
        'تحية طيبة ...',
        'إذاً تغني ما ورد تقرار مجلس محافظة ميسان رقم (١٢) لسنة ٢٠١٨ المتضمن اعتبار يوم ٢٥ من شهر رجب عطلة رسمية من كل عام في جميع دوائر الدولة في محافظة ميسان لذكرى استشهاد الإمام موسى بن جعفر الكاظم (عليه السلام) ومن اجل فسح المجال امام ابناء المحافظة لأداء مراسم الزيارة...',
        'تقرر ان يكون يوم الاحد ٢٠٢٢/١/٢٧ ميلادي والموافق ٢٥ شهر رجب للسنة الهجرية ١٤٤٣ عطلة رسمية في كافة الدوائر والمؤسسات ........................ في ................... محافظة ................... ان.',
        'ترجو الاطلاع واتخاذ مايلزم بصدد معاره اصولياً... مع التقدير.',
      ],
      y: 0.365, h: 0.24, x: 0.09, w: 0.82, fontSizePt: 11.5, lineHeight: 1.38, align: 'justify',
    });
    b.textN({ x: 0.72, y: 0.625, w: 0.22, h: 0.06 }, 'المرافقات:\n- صورة قرار عام.', {
      name: 'المرفقات', bindKey: 'doc.attachments', align: 'right', defaultStyle: b.style({ fontSizePt: 10.5, underline: true }),
    });
    addSignatureBlock(b, {
      name: 'علي دواي لازم', title: 'محافظ ميسان', date: '٢٠٢٢/١/٢٣',
      x: 0.12, y: 0.71, w: 0.34, fontSizePt: 12.5,
      stampAssetId: 'maysan-round-stamp',
      stampBox: { x: 0.465, y: 0.655, w: 0.165, h: 0.10 },
      signatureStroke: { x: 0.07, y: 0.695, w: 0.32, color: '#be123c', rotation: -15 },
    });
    addCcBlock(b, 'صورة عنه إلى /', [
      'مكتب السيد محافظ ميسان / للتفضل بالاطلاع مع التقدير.',
      'مكتب المساعدين الإداري و الفني / للتفضل بالاطلاع مع التقدير.',
      'الأرشيف / لطفاً.',
    ], { x: 0.5, y: 0.835, w: 0.45, h: 0.08 }, 8.2);
    b.imageN('maysan-gov-logo', { x: 0.025, y: 0.92, w: 0.07, h: 0.06 }, { role: 'logo', name: 'شعار التذييل' });
    b.textN({ x: 0.10, y: 0.945, w: 0.72, h: 0.04 }, 'Web site:www.maysan.gov.iq\nEmail:governor_office2006@yahoo.com', {
      name: 'التذييل', bindKey: 'doc.footer', align: 'left', direction: 'ltr', defaultStyle: b.style({ fontSizePt: 8.5, bold: true }),
    });
    return b.build();
  },
};

export const maysanHrAnnouncement: TemplateDefinition = {
  id: 'maysan-hr-announcement',
  name: 'ديوان محافظة ميسان — إعلان تعاقد محاضرين',
  entity: 'ديوان محافظة ميسان / الموارد البشرية',
  category: 'governorates',
  description: 'إعلان رسمي بشروط مرقمة (١–١٠) ونسب مئوية واحتياجات ومرفقات ورمز بريدي.',
  tags: ['ميسان', 'إعلان', 'تعاقد', 'محاضرين', 'موارد بشرية'],
  originalFile: 'IMG_20261204_141850_271.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'إعلان تعاقد — ديوان محافظة ميسان', this.category, this.originalFile, options);
    b.textN({ x: 0.55, y: 0.045, w: 0.39, h: 0.11 }, 'جمهورية العراق\nديوان محافظة ميسان\nقسم إدارة الموارد البشرية\nشعبة ذوي المؤهلات', {
      name: 'الترويسة العربية', bindKey: 'header.right', align: 'center', lineHeight: 1.3, defaultStyle: b.style({ fontSizePt: 11, bold: true }),
    });
    b.imageN('maysan-hr-logo', { x: 0.395, y: 0.092, w: 0.103, h: 0.094 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار المحافظة' });
    b.textN({ x: 0.06, y: 0.06, w: 0.3, h: 0.09 }, 'the republic of iraq\noffice of maysan province\ndepartment\nof human resource management', {
      name: 'الترويسة الإنجليزية', bindKey: 'header.left', align: 'center', direction: 'ltr', lineHeight: 1.2,
      defaultStyle: b.style({ fontFamily: 'Times New Roman', fontSizePt: 8, italic: true }),
    });
    addNumberDate(b, { number: '١٠٨٨٤', date: '٢٠٢٤/١/٢٥', side: 'left', x: 0.12, y: 0.165, w: 0.28, fontSizePt: 11 });

    b.textN({ x: 0.36, y: 0.225, w: 0.28, h: 0.03 }, 'إعلان', {
      name: 'عنوان الإعلان', bindKey: 'header.title', align: 'center', defaultStyle: b.style({ fontSizePt: 15, bold: true, underline: true }),
    });
    addBody(b, {
      paragraphs: [
        'استناداً الى احكام البند ثانياً من المادة ١٦ من قانون وزارة المالية / الاحتياطي رقم (٢) لسنة ٢٠١٩ للموازنة المالية ٢٠٢٣-٢٠٢٤-٢٠٢٥ رقم (١٣) لسنة ٢٠٢٣ وإعداد/أعداد (٢٤) للسنة المالية ٢٠٢٤ وبموجب كتاب وزارة المالية / دائرة الموازنة ذي العدد ٢٠٢٤/١/١٧.',
        { text: 'ان يكون من سكنة محافظة ميسان وحسب بطاقة السكن الصادرة من محافظة ميسان مع تأييد سكنه السكني ضمن الوحدة الادارية.', listType: 'arabic-indic' },
        { text: 'ان يكون حاصلاً على شهادة البكالوريوس او الدبلوم ضمن خطة للوحدة الادارية ٧٥% و ١٠٠% للشهادة للاختصاص التربوي.', listType: 'arabic-indic' },
        { text: 'ان يتعهد بفسخ العقد التي يقوم بوظيفتها.', listType: 'arabic-indic' },
        { text: 'ان لا يكون محكوم عليه بحكمة او جناية مخلة بالشرف.', listType: 'arabic-indic' },
        { text: 'ان لا يكون مشمول بقانون رفحا والاجراءات الوظيفية.', listType: 'arabic-indic' },
        { text: 'ان يتعهد بفسح الوثائق التي يقوم بوظيفتها.', listType: 'arabic-indic' },
        { text: 'على المتقدم للوظيفة اثبات من المعلومات غير انتهاء فترة التقديم بنسبة ٥٠% للمواليد الذين تولد وري الشهداء الخدمة التخصصي.', listType: 'arabic-indic' },
        { text: 'نسبة لا تقل عن ٣٠% للتعاقد مع ذوي الاعاقة والاحتياجات الخاصة المصرفية.', listType: 'arabic-indic' },
        { text: 'نسبة لا تقل عن ١٥% للتعاقد مع الاقليات من المكون المسيحي والصابئة والايزيدي والشبك والكرد الفيلية.', listType: 'arabic-indic' },
        { text: 'تعتمد المعايير الثلاثة والمفاضلة بين المرشحين للتعاقد بالنسبة للحاصلين على شهادة البكالوريوس والدبلوم.', listType: 'arabic-indic' },
        { text: 'الاحتياجات: ٢٥ خمسة وعشرون درجة — الاختيار (١- جدول التخرج، ٢- ماجستير ودكتوراه، ٣- بيان هذا).', bold: true },
      ],
      y: 0.265, h: 0.64, x: 0.06, w: 0.88, fontSizePt: 9.5, lineHeight: 1.24, align: 'justify',
    });
    b.textN({ x: 0.15, y: 0.95, w: 0.7, h: 0.03 }, 'Email: info@maysan.gov.iq                         الرمز الالكتروني : ٦٢٠٠١', {
      name: 'التذييل', bindKey: 'doc.footer', align: 'center', defaultStyle: b.style({ fontSizePt: 8.5, underline: true }),
    });
    return b.build();
  },
};

export const maysanCouncilAgenda: TemplateDefinition = {
  id: 'maysan-council-agenda',
  name: 'مجلس محافظة ميسان — جدول أعمال اجتماع',
  entity: 'مجلس محافظة ميسان',
  category: 'councils',
  description: 'جدول أعمال رسمي ثنائي اللغة مع بيانات الدورة الانتخابية وجدول من عمودين وسبعة بنود موقوتة.',
  tags: ['مجلس محافظة', 'جدول أعمال', 'اجتماع', 'جلسة'],
  originalFile: 'IMG_20261204_141850_150.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'جدول أعمال مجلس محافظة ميسان', this.category, this.originalFile, options);
    b.shapeN('rect', { x: 0.072, y: 0.03, w: 0.862, h: 0.935 }, { name: 'إطار الصفحة', stroke: '#1e293b', strokeWidthMm: 0.3 });
    addBilingualHeader(b, {
      arabicLines: ['جمهورية العراق', 'مجلس محافظة ميسان', 'قسم مداولة المجلس'],
      englishLines: ['Republic of Iraq', 'Maysan Provincial Council'],
      logoId: 'iraq-eagle-bw',
      logoBox: { x: 0.43, y: 0.045, w: 0.14, h: 0.095 },
      fontSizeAr: 10.5, fontSizeEn: 10.5, y: 0.048, rightX: 0.66, leftX: 0.09,
    });
    b.imageN('maysan-hr-logo', { x: 0.14, y: 0.12, w: 0.11, h: 0.07 }, { role: 'logo', bindKey: 'logo.secondary', name: 'شعار المجلس' });
    b.textN({ x: 0.22, y: 0.155, w: 0.56, h: 0.075 }, 'جدول أعمال اجتماع محافظة ميسان\nبـــــــيوم الثلاثاء الموافق ٢٠٢٥/٤/٢٢\nجلسة المجلس الاعتيادية رقم (١٣) لسنة ٢٠٢٥', {
      name: 'عنوان جدول الأعمال', bindKey: 'header.title', align: 'center', lineHeight: 1.25,
      defaultStyle: b.style({ fontSizePt: 12, bold: true }),
    });
    b.textN({ x: 0.68, y: 0.175, w: 0.24, h: 0.07 }, 'الدورة الانتخابية الرابعة\nالسنة التشريعية الثانية\nالفصل التشريعي الأول', {
      name: 'بيانات الدورة', bindKey: 'header.section', align: 'center', lineHeight: 1.3,
      defaultStyle: b.style({ fontSizePt: 9.5, bold: true, underline: true }),
    });
    b.textN({ x: 0.2, y: 0.245, w: 0.6, h: 0.022 }, 'افتتح الجلسة رئيس المجلس ..........', {
      name: 'افتتاح الجلسة', bindKey: 'doc.salutation', align: 'center', defaultStyle: b.style({ fontSizePt: 10.5 }),
    });

    const agendaItems = [
      ['١.', 'الفقرة القانونية... (٩:١٠هـ)\nر/ ممارسة المستشار القانوني'],
      ['٢.', 'استضافة مدير بلدية العمارة ومدير بلديات ميسان وقائمقام قضاء الكحلاء ومدير بلدية الكحلاء ... (٩:٢٠هـ)'],
      ['٣.', 'موضوع استثناء المهندسين في الاستملاك الكحلاء وناحية بني هاشم لغرض شمولهم بين تاسع التدريب الخاص بشركة بتروجاينا ( استثناء شرط العمر ، نسبة الخريجي اقتصاديات النفط والغاز ، نسبة الاناث ، (٩:٣٠هـ) )'],
      ['٤.', 'موضوع اعلان مشاريع المناطق السابقة ( تجهيز سيارات اطفاء ، وتجهيز آليات الى بلدية العمارة ... ) (١٠:٠٠هـ)'],
      ['٥.', 'مناقشة موضوع قانون تعظيم الايرادات العامة المرسل للمجلس من قبل ديوان محافظة ميسان ... (١٠:١٠هـ)'],
      ['٦.', 'مناقشة موضوع تقرير استعمال قطعة الاراض المرقمة (١٣٦٨/١٠) مقاطعة (٥) العوفية العائد ملكيتها الى الشركة العامة لتجارة المواد الغذائية في ميسان ... (١٠:٢٠هـ)'],
      ['٧.', 'مناقشة عامة ... (١٠:٣٠هـ)'],
    ];
    const colWidths = [0.07, 0.93].map((f) => f * b.nx(0.85));
    const rowHeights = [0.055, 0.09, 0.11, 0.19, 0.13, 0.12, 0.19, 0.115].map((f) => f * b.ny(0.345));
    const cells = [
      [createEmptyCell('ت'), createEmptyCell('مواضيع جدول الأعمال\n(محاور الاجتماع)')],
      ...agendaItems.map(([num, text]) => [createEmptyCell(num), { ...createEmptyCell(text), align: 'right' as const }]),
    ];
    b.table({ x: 0.078, y: 0.301, w: 0.85, h: 0.345 }, 8, 2, {
      name: 'جدول مواضيع الجلسة',
      bindKey: 'agenda.table',
      colWidthsMm: colWidths,
      rowHeightsMm: rowHeights,
      cells,
      defaultStyle: b.style({ fontSizePt: 9, bold: true }),
      borderColor: '#1e293b',
      borderWidthMm: 0.25,
      cellPaddingMm: 1.2,
    });
    b.textN({ x: 0.25, y: 0.67, w: 0.5, h: 0.03 }, 'يبدأ الاجتماع الساعة عشر صباحاً', {
      name: 'موعد الاجتماع', bindKey: 'doc.footer', align: 'center', defaultStyle: b.style({ fontSizePt: 13, bold: true }),
    });
    return b.build();
  },
};

export const anbarEduHours: TemplateDefinition = {
  id: 'anbar-edu-hours',
  name: 'تربية الأنبار — أمر إداري (زخارف خضراء)',
  entity: 'وزارة التربية / تربية الأنبار',
  category: 'education',
  description: 'هوية حديثة ملونة بأشرطة خضراء وزخارف هندسية في الزوايا، شعار تربية الأنبار، وختم بيضاوي أزرق مزدوج.',
  tags: ['الأنبار', 'أمر إداري', 'أوقات الدوام', 'تربية'],
  originalFile: 'IMG_20261204_141850_956.jpg',
  primaryFont: 'Amiri',
  build(options) {
    const b = new TemplateBuilder(this.id, 'أمر إداري — تربية الأنبار', this.category, this.originalFile, options);
    // Authentic extracted mosaic corners & bands
    b.imageN('anbar-corner-tl', { x: 0, y: 0, w: 0.136, h: 0.06 }, { role: 'pattern', name: 'زخرفة الزاوية العلوية اليسرى', fit: 'fill', locked: true });
    b.imageN('anbar-corner-tr', { x: 0.864, y: 0, w: 0.136, h: 0.06 }, { role: 'pattern', name: 'زخرفة الزاوية العلوية اليمنى', fit: 'fill', locked: true });
    b.imageN('anbar-top-pattern', { x: 0.295, y: 0, w: 0.569, h: 0.038 }, { role: 'pattern', name: 'الشريط العلوي الأيمن', fit: 'fill', locked: true });
    b.imageN('anbar-top-pattern-left', { x: 0.136, y: 0, w: 0.159, h: 0.038 }, { role: 'pattern', name: 'الشريط العلوي الأيسر', fit: 'fill', locked: true });
    b.imageN('anbar-corner-bl', { x: 0, y: 0.895, w: 0.165, h: 0.105 }, { role: 'pattern', name: 'زخرفة الزاوية السفلية اليسرى', fit: 'fill', locked: true });
    b.imageN('anbar-corner-br', { x: 0.835, y: 0.895, w: 0.165, h: 0.105 }, { role: 'pattern', name: 'زخرفة الزاوية السفلية اليمنى', fit: 'fill', locked: true });
    // Bottom green sweep line connecting corners
    b.shapeN('rect', { x: 0.16, y: 0.982, w: 0.68, h: 0.018 }, { name: 'الشريط الأخضر السفلي', fill: '#15803d', stroke: undefined });

    b.imageN('anbar-edu-logo', { x: 0.14, y: 0.038, w: 0.146, h: 0.096 }, { role: 'logo', bindKey: 'logo.center', name: 'شعار تربية الأنبار العلوي' });
    b.imageN('anbar-edu-logo', { x: 0.715, y: 0.855, w: 0.11, h: 0.062 }, { role: 'logo', bindKey: 'logo.secondary', name: 'شعار تربية الأنبار السفلي' });

    b.textN({ x: 0.50, y: 0.048, w: 0.44, h: 0.125 }, 'جمهورية العراق\nوزارة التربية\nالمديرية العامة للتربية في محافظة الانبار\nقسم الادارة والتجهيزات', {
      name: 'الترويسة العربية', bindKey: 'header.right', align: 'center', lineHeight: 1.4,
      defaultStyle: b.style({ fontSizePt: 13.5, bold: true }),
    });
    addNumberDate(b, { number: '١٢٤٨٧', date: '٢٠٢٦/٤/١', side: 'left', x: 0.08, y: 0.14, w: 0.3, fontSizePt: 11 });
    b.shapeN('line', { x: 0.07, y: 0.18, w: 0.86, h: 0.001 }, { name: 'الفاصل الأخضر', stroke: '#15803d', strokeWidthMm: 0.5 });

    b.textN({ x: 0.3, y: 0.22, w: 0.4, h: 0.03 }, 'امر اداري', {
      name: 'عنوان الأمر', bindKey: 'header.title', align: 'center', defaultStyle: b.style({ fontSizePt: 14.5, bold: true }),
    });
    b.textN({ x: 0.25, y: 0.258, w: 0.5, h: 0.03 }, 'م /اوقات الدوام الرسمي', {
      name: 'الموضوع', bindKey: 'doc.subject', align: 'center', defaultStyle: b.style({ fontSizePt: 14, bold: true }),
    });
    addBody(b, {
      paragraphs: [
        'اشارة الى كتاب محافظة الانبار / قسم الموارد البشرية المرقم (٧١٥٨) في ٢٠٢٦/٣/١٧ والمتضمن اوقات الدوام الرسمي لعام ٢٠٢٦ تقرر:-',
        'ان يكون وقت الدوام الرسمي لكافة ملاكات ديوان المديرية واقسامها كافة ابتداءً من الساعة الثامنة صباحاً ولغاية الساعة الثانية ظهراً واعتباراً من تاريخ صدور امرنا اعلاه.',
      ],
      y: 0.315, h: 0.2, x: 0.09, w: 0.82, fontSizePt: 13, lineHeight: 1.5, align: 'justify',
    });
    // Blue oval stamp inside double blue rectangle (right of signature)
    b.shapeN('rect', { x: 0.56, y: 0.585, w: 0.30, h: 0.095 }, { name: 'إطار الختم الخارجي', stroke: '#1d4ed8', strokeWidthMm: 0.45 });
    b.shapeN('rect', { x: 0.565, y: 0.59, w: 0.29, h: 0.085 }, { name: 'إطار الختم الداخلي', stroke: '#1d4ed8', strokeWidthMm: 0.25 });
    b.shapeN('ellipse', { x: 0.585, y: 0.60, w: 0.25, h: 0.065 }, { name: 'الختم البيضاوي', stroke: '#1d4ed8', strokeWidthMm: 0.35 });
    b.textN({ x: 0.58, y: 0.615, w: 0.26, h: 0.04 }, 'جمهورية العراق — وزارة التربية\nتربية الانبار — قسم الادارة والتجهيزات', {
      name: 'نص الختم', bindKey: 'stamp.text', align: 'center', lineHeight: 1.15,
      defaultStyle: b.style({ fontSizePt: 7.5, bold: true, color: '#1d4ed8' }),
    });
    addSignatureBlock(b, {
      name: 'د. نافع حسين علي الدليمي', title: 'المدير العام', date: '٢٠٢٦/٤/١',
      x: 0.08, y: 0.635, w: 0.38, fontSizePt: 12.5,
      signatureStroke: { x: 0.14, y: 0.63, w: 0.32, color: '#15803d', rotation: -20 },
    });
    addCcBlock(b, 'نسخة منه:', ['قسم الادارة والتجهيزات... مع الاجابات', 'الملفات العامة', 'الدوائر'], { x: 0.68, y: 0.77, w: 0.26, h: 0.08 }, 8.5);
    b.textN({ x: 0.03, y: 0.945, w: 0.45, h: 0.04 }, 'email:alanbar_edu@yahoo.com\nWebsite:www.anbaredu.org', {
      name: 'التذييل', bindKey: 'doc.footer', align: 'left', direction: 'ltr', defaultStyle: b.style({ fontSizePt: 8, bold: true }),
    });
    return b.build();
  },
};

export const LOCAL_TEMPLATES: TemplateDefinition[] = [
  basraGovernorColor,
  basraGovernorBw,
  maysanGovernor,
  maysanHrAnnouncement,
  maysanCouncilAgenda,
  anbarEduHours,
];
