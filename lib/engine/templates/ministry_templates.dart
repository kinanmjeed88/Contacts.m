import '../../domain/document_models.dart';
import 'ministry_catalog.dart';

class _MmRect {
  final double left;
  final double top;
  final double right;
  final double bottom;
  const _MmRect(this.left, this.top, this.right, this.bottom);

  bool overlaps(_MmRect other) =>
      left < other.right &&
      right > other.left &&
      top < other.bottom &&
      bottom > other.top;
}

/// Generates authentic, fully editable official letter sets for every Iraqi
/// ministry, federal body and affiliated directorate in [IraqiMinistryCatalog].
///
/// Every template is composed of real [DocElement]s (official logo, national
/// eagle, watermark, bilingual header, number/date, addressee, subject, body,
/// signature, vector seal, CC list and contact footer) — never flat images.
class MinistryOfficialTemplates {
  MinistryOfficialTemplates._();

  static List<OfficialTemplate> all() {
    final result = <OfficialTemplate>[];
    for (final m in IraqiMinistryCatalog.entities) {
      result.addAll(forMinistry(m));
    }
    return result;
  }

  static List<OfficialTemplate> forMinistry(IraqiMinistrySpec m) {
    final list = <OfficialTemplate>[
      _buildOutgoing(m, framed: false),
      _buildOutgoing(m, framed: true),
      _buildAdministrativeOrder(m),
      _buildCircular(m),
    ];
    for (final dir in m.directorates) {
      list.add(_buildDirectorateLetter(m, dir, order: false));
      list.add(_buildDirectorateLetter(m, dir, order: true));
    }
    return list;
  }

  // ------------------------------------------------------------- topic bank

  static String _code(IraqiMinistrySpec m) =>
      m.id.substring(0, m.id.length < 3 ? m.id.length : 3).toUpperCase();

  static (String subject, String body) _sampleTopic(IraqiMinistrySpec m) {
    switch (m.id) {
      case 'education':
        return (
          'الاستعداد للامتحانات النهائية وتنظيم اللجان الامتحانية',
          'إشارةً إلى متطلبات العام الدراسي الحالي والحرص على انسيابية أداء '
              'الامتحانات النهائية، يرجى التفضل بتوجيه المديريات والمدارس التابعة '
              'لكم لإكمال جميع الاستعدادات اللوجستية والإدارية، وتثبيت أسماء أعضاء '
              'اللجان الامتحانية وموافاة الدائرة المختصة بجدول زمني مفصل.'
        );
      case 'higher_education':
        return (
          'ضوابط القبول والدراسات العليا والتصديق على الوثائق الجامعية',
          'حرصاً على توحيد الإجراءات الأكاديمية في الجامعات والكليات كافة، '
              'يرجى التقيد التام بالتعليمات الوزارية النافذة الخاصة بالقبول '
              'والترقين العلمي وتدقيق الوثائق الدراسية، وموافاة دائرة الدراسات '
              'والتخطيط بالبيانات الإحصائية المحدثة.'
        );
      case 'health':
        return (
          'توفير المستلزمات الطبية وتنظيم الدوام في المؤسسات الصحية',
          'ضماناً لاستمرار تقديم الخدمات الصحية والعلاجية للمواطنين على مدار '
              'الساعة، يرجى التفضل بمراجعة المخازن الدوائية وتأمين المستلزمات '
              'الطبية الضرورية، وتنظيم جداول المناوبات والخفر في المستشفيات '
              'والمراكز الصحية التابعة لكم.'
        );
      case 'electricity':
        return (
          'رفع كفاءة منظومة التغذية الكهربائية ومعالجة التجاوزات',
          'في إطار الجهود المبذولة لتحسين استقرار المنظومة الكهربائية وزيادة '
              'ساعات التجهيز، يرجى التفضل بتكثيف أعمال الصيانة الدورية للمحطات '
              'والشبكات، وحملات رفع التجاوزات، وتقديم تقرير فني أسبوعي بمعدلات '
              'الإنتاج والأحمال.'
        );
      case 'finance':
        return (
          'تنفيذ الموازنة العامة الاتحادية وضبط إجراءات الصرف',
          'استناداً إلى أحكام قانون الموازنة العامة الاتحادية وتعليمات التنفيذ '
              'المالي، يرجى التفضل بتدقيق طلبات الصرف والتخصيصات المالية بما '
              'يضمن الالتزام بالسقوف المقررة، وإنجاز الحسابات الختامية وفق '
              'الضوابط المحاسبية المعتمدة.'
        );
      case 'oil':
        return (
          'متابعة خطط الإنتاج والتصدير وصيانة الحقول والمنشآت النفطية',
          'لغرض تحقيق المستهدفات المقررة في الخطة الوزارية، يرجى التفضل '
              'بمتابعة معدلات الإنتاج والتصدير اليومية، وإنجاز برامج الصيانة '
              'الوقائية للحقول والأنابيب الناقلة، مع الالتزام التام بضوابط '
              'السلامة المهنية والبيئية.'
        );
      case 'interior':
        return (
          'تعزيز الإجراءات الأمنية وتنظيم العمل الإداري في التشكيلات',
          'تنفيذاً لتوجيهات القيادة في تعزيز الأمن وتقديم أفضل الخدمات للمواطنين، '
              'يرجى التفضل بمتابعة انضباط الملاكات، وتبسيط إجراءات إنجاز المعاملات '
              'في الدوائر التابعة، وموافاة المركز بتقارير الإنجاز الدورية.'
        );
      case 'defense':
        return (
          'التدريب والجاهزية وتنظيم الشؤون الإدارية للملاكات',
          'حرصاً على رفع الكفاءة والجاهزية وتنظيم العمل المؤسسي، يرجى التفضل '
              'بتنفيذ البرامج التدريبية المقررة، واستكمال متطلبات التدقيق الإداري '
              'للملاكات وفق الضوابط والتعليمات النافذة.'
        );
      case 'foreign_affairs':
        return (
          'التنسيق مع البعثات الدبلوماسية ومتابعة شؤون العراقيين في الخارج',
          'في إطار تعزيز العلاقات الثنائية ومتابعة مصالح جمهورية العراق، يرجى '
              'التفضل بالتنسيق مع بعثاتنا الدبلوماسية والقنصلية لاستكمال الوثائق '
              'المطلوبة، وتسهيل الإجراءات الخاصة بشؤون الجالية العراقية.'
        );
      case 'justice':
        return (
          'تسريع إنجاز المعاملات القانونية والتسجيل العقاري والتنفيذ',
          'لغرض اختصار الإجراءات وضمان سرعة إنجاز معاملات المواطنين، يرجى '
              'التفضل بمتابعة حركة المعاملات في الدوائر التابعة لكم، واعتماد '
              'الأرشفة الإلكترونية والتدقيق القانوني الدقيق وفق المدد المحددة.'
        );
      case 'communications':
        return (
          'توسيع خدمات الاتصالات والبنى التحتية للإنترنت والبريد',
          'ضمن خطة تطوير قطاع الاتصالات وتقنية المعلومات، يرجى التفضل بمتابعة '
              'مشاريع توسعة الشبكات الوطنية وتحسين جودة الخدمات المقدمة للمواطنين '
              'والمؤسسات الحكومية، ومعالجة الشكاوى الفنية ضمن التوقيتات المحددة.'
        );
      case 'transport':
        return (
          'تطوير منظومة النقل البري والبحري والجوي والسككي',
          'لغرض رفع كفاءة الخدمات اللوجستية وحركة المسافرين والبضائع، يرجى '
              'التفضل بمتابعة جاهزية الأسطول والمنشآت التابعة لكم، والالتزام '
              'بمعايير السلامة والمواعيد التشغيلية المعتمدة.'
        );
      case 'construction':
        return (
          'متابعة نسب إنجاز مشاريع البنى التحتية والإسكان والماء والمجاري',
          'يرجى التفضل بتقديم تقرير مفصل عن نسب الإنجاز الفعلية للمشاريع قيد '
              'التنفيذ، والمعوقات الفنية والإدارية إن وجدت، مع مقترحات المعالجة '
              'لضمان الإنجاز ضمن المدد التعاقدية والمواصفات الفنية المعتمدة.'
        );
      case 'water_resources':
        return (
          'إدارة الخزين المائي وصيانة مشاريع الري والبزل',
          'في إطار الاستعداد للموسم الزراعي وضمان العدالة في توزيع الحصص '
              'المائية، يرجى التفضل بمتابعة معدلات الخزين في السدود، وتكثيف '
              'أعمال تطهير وصيانة المبازل والأنهر، ومنع التجاوزات على الإسالة.'
        );
      case 'agriculture':
        return (
          'دعم الخطة الزراعية وتوفير المستلزمات ومكافحة الآفات',
          'لغرض تحقيق الأمن الغذائي ودعم الفلاحين والمزارعين، يرجى التفضل '
              'بمتابعة تنفيذ الخطة الزراعية الموسمية، وتجهيز البذور والأسمدة '
              'والمبيدات المعتمدة، وتنظيم حملات الإرشاد والوقاية في المحافظات.'
        );
      case 'industry':
        return (
          'رفع الطاقات الإنتاجية للمعامل والشركات وضبط الجودة',
          'انسجاماً مع برنامج دعم المنتج الوطني، يرجى التفضل بمتابعة خطوط '
              'الإنتاج في الشركات التابعة لكم، وإجراء الصيانة اللازمة للمعامل، '
              'والتقيد بمواصفات الجودة والتقييس العراقي في جميع المنتجات.'
        );
      case 'trade':
        return (
          'تأمين مفردات البطاقة التموينية ومراقبة الأسواق والتسجيل التجاري',
          'يرجى التفضل بمتابعة عقود التجهيز ومخازن المواد الغذائية لضمان توزيع '
              'مفردات البطاقة التموينية بانسيابية، وتكثيف الرقابة التجارية على '
              'الأسواق، وتبسيط إجراءات تسجيل الشركات والوكالات.'
        );
      case 'labor':
        return (
          'متابعة شبكة الحماية الاجتماعية والضمان والتدريب المهني',
          'لغرض تعزيز منظومة الضمان والحماية الاجتماعية، يرجى التفضل بتدقيق '
              'طلبات المشمولين بالإعانات والرواتب التقاعدية للعمال، ومتابعة '
              'برامج التدريب المهني والتفتيش على بيئة العمل.'
        );
      case 'youth':
        return (
          'تنظيم الأنشطة الشبابية والرياضية وصيانة المنشآت',
          'دعماً للطاقات الشبابية وتطوير الواقع الرياضي، يرجى التفضل بإعداد '
              'جدول الفعاليات والبطولات المقررة، ومتابعة صيانة المنتديات '
              'والملاعب، والتنسيق مع الاتحادات الرياضية بشأن المشاركات الرسمية.'
        );
      case 'culture':
        return (
          'دعم الفعاليات الثقافية والفنية وحفظ المخطوطات والوثائق الوطنية',
          'يرجى التفضل بمتابعة البرنامج الثقافي السنوي، ودعم الأنشطة الأدبية '
              'والفنية، واستكمال إجراءات فهرسة وحفظ الوثائق والمخطوطات الوطنية '
              'بالتنسيق مع الدوائر المختصة.'
        );
      case 'tourism':
        return (
          'تطوير المواقع الأثرية والسياحية وتنظيم عمل المنشآت الفندقية',
          'لغرض النهوض بالقطاع السياحي وحماية الإرث الحضاري، يرجى التفضل '
              'بمتابعة أعمال التأهيل والصيانة في المواقع الأثرية والمتاحف، '
              'وتدقيق التزام المنشآت السياحية والفندقية بالضوابط النافذة.'
        );
      case 'planning':
        return (
          'متابعة تنفيذ خطة التنمية الوطنية وتحديث قواعد البيانات الإحصائية',
          'يرجى التفضل بتزويد الدائرة المختصة بمؤشرات الإنجاز للمشاريع المدرجة '
              'ضمن خطة التنمية الوطنية، واستكمال المسوحات الإحصائية الميدانية '
              'وفق المعايير الفنية والتوقيتات المعتمدة.'
        );
      case 'migration':
        return (
          'متابعة ملف العودة الطوعية وتقديم المساعدات الإغاثية للأسر',
          'يرجى التفضل بمتابعة إجراءات تسجيل الأسر العائدة والنازحة، وتأمين '
              'المساعدات الإغاثية والمنح المقررة، والتنسيق مع الجهات ذات العلاقة '
              'لتذليل العقبات أمام الاستقرار في مناطق السكن الأصلية.'
        );
      case 'environment':
        return (
          'الرصد البيئي وتقييم الأثر البيئي للمشاريع ومكافحة التلوث',
          'حرصاً على حماية البيئة والصحة العامة، يرجى التفضل بمتابعة نتائج '
              'الرصد الميداني لجودة الهواء والمياه، واستكمال تقارير التقييم '
              'البيئي للمشاريع، واتخاذ الإجراءات القانونية بحق الملوثين.'
        );
      case 'digital_economy':
        return (
          'تطبيق منظومات الحوكمة الإلكترونية والتحول الرقمي للخدمات',
          'في إطار برنامج التحول الرقمي الحكومي، يرجى التفضل بمتابعة ربط '
              'قواعد البيانات المؤسسية، وأتمتة الخدمات المقدمة للمواطنين، '
              'والالتزام بمعايير أمن المعلومات وحماية البيانات.'
        );
      case 'cabinet':
        return (
          'متابعة تنفيذ قرارات مجلس الوزراء والمنهاج الحكومي',
          'استناداً إلى قرارات مجلس الوزراء الموقر ومحاور المنهاج الحكومي، '
              'يرجى التفضل بموافاة دائرة المتابعة والتنسيق الحكومي بتقرير مفصل '
              'عن إجراءات التنفيذ ونسب الإنجاز والمعوقات إن وجدت.'
        );
      case 'central_bank':
        return (
          'تنظيم عمليات الدفع الإلكتروني والرقابة على القطاع المصرفي',
          'استناداً إلى قانون البنك المركزي العراقي والتعليمات الرقابية النافذة، '
              'يرجى التفضل بالتقيد بضوابط الامتثال وإدارة المخاطر، وموافاة '
              'الدائرة المختصة بالبيانات المالية والتقارير الدورية المطلوبة.'
        );
      case 'integrity':
        return (
          'الوقاية من الفساد واستكمال إجراءات التحقيق والكشف عن الذمة المالية',
          'استناداً إلى قانون هيئة النزاهة الاتحادية النافذ، يرجى التفضل '
              'باستكمال الوثائق والمستمسكات المطلوبة، وحث المشمولين على تقديم '
              'استمارات الكشف عن الذمة المالية ضمن المدد القانونية.'
        );
      case 'audit':
        return (
          'تدقيق الحسابات الختامية وتقييم الأداء المالي والإداري',
          'استناداً إلى قانون ديوان الرقابة المالية الاتحادي، يرجى التفضل '
              'بتزويد فرق التدقيق بالقيود المحاسبية والمستندات المؤيدة للصرف '
              'والحسابات الختامية، والإجابة عن الملاحظات الرقابية ضمن المدة المحددة.'
        );
      default:
        return (
          'تنظيم العمل الإداري ومتابعة تنفيذ الخطط الوزارية',
          'يرجى التفضل بالاطلاع واتخاذ ما يلزم بصدد الموضوع أعلاه وفق الضوابط '
              'والتعليمات النافذة، وموافاة المركز بإجراءات التنفيذ.'
        );
    }
  }

  static String _directorateFocus(IraqiMinistrySpec m, IraqiDirectorateSpec d) {
    final (subject, _) = _sampleTopic(m);
    if (d.id.contains('admin_fin') || d.id.contains('accounting')) {
      return 'تدقيق القيود المالية والسندات الإدارية واستكمال متطلبات الموازنة التشغيلية الخاصة بـ${d.nameAr}';
    }
    if (d.id.contains('hr') || d.id.contains('personnel')) {
      return 'استكمال الأضابير الوظيفية وتدقيق العلاوات والترفيعات وملاك ${d.nameAr}';
    }
    if (d.id.contains('legal')) {
      return 'إبداء الرأي القانوني وتدقيق العقود والمخاطبات الرسمية المحالة إلى ${d.nameAr}';
    }
    if (d.id.contains('planning') || d.id.contains('followup')) {
      return 'إعداد التقارير الدورية ومتابعة مؤشرات الإنجاز في $subject';
    }
    return '$subject — ضمن اختصاص ${d.nameAr}';
  }

  // ------------------------------------------------------------- primitives

  static DocElement _txt({
    required String id,
    required String name,
    required double x,
    required double y,
    required double w,
    required double h,
    required int z,
    required String text,
    String? fieldKey,
    String font = 'IBMPlexSansArabic',
    double size = 4.3,
    bool bold = false,
    bool underline = false,
    int color = 0xFF111111,
    DocTextAlign align = DocTextAlign.right,
    bool rtl = true,
    double lineHeight = 1.5,
  }) {
    return DocElement(
      id: id,
      name: name,
      type: ElementType.text,
      x: x,
      y: y,
      width: w,
      height: h,
      zIndex: z,
      fieldKey: fieldKey,
      text: text,
      textStyle: DocTextStyle(
        fontFamily: font,
        fontSizeMm: size,
        bold: bold,
        underline: underline,
        colorValue: color,
        align: align,
        isRtl: rtl,
        lineHeight: lineHeight,
      ),
    );
  }

  static DocElement _img({
    required String id,
    required String name,
    required String asset,
    required double x,
    required double y,
    required double w,
    required double h,
    required int z,
    double opacity = 1.0,
    bool locked = false,
    String? fieldKey,
  }) {
    return DocElement(
      id: id,
      name: name,
      type: ElementType.image,
      x: x,
      y: y,
      width: w,
      height: h,
      zIndex: z,
      opacity: opacity,
      locked: locked,
      imagePath: asset,
      isBundledAsset: true,
      fieldKey: fieldKey,
    );
  }

  static DocElement _line({
    required String id,
    required double x,
    required double y,
    required double w,
    required int z,
    required int color,
    double widthMm = 0.6,
  }) {
    return DocElement(
      id: id,
      name: 'خط فاصل',
      type: ElementType.line,
      x: x,
      y: y,
      width: w,
      height: 0.8,
      zIndex: z,
      strokeColorValue: color,
      strokeWidthMm: widthMm,
    );
  }

  static DocElement _seal({
    required String id,
    required double x,
    required double y,
    required double size,
    required int z,
    required int color,
    required String text,
  }) {
    return DocElement(
      id: id,
      name: 'الختم الرسمي',
      type: ElementType.shape,
      shapeKind: ShapeKind.emblemSeal,
      x: x,
      y: y,
      width: size,
      height: size,
      zIndex: z,
      opacity: 0.82,
      strokeColorValue: color,
      fillColorValue: (color & 0x00FFFFFF) | 0x0D000000,
      strokeWidthMm: 0.45,
      text: text,
    );
  }

  static double _headerFontSize(IraqiMinistrySpec m, IraqiDirectorateSpec? d) {
    final longest = d != null
        ? (d.nameAr.length > m.nameAr.length ? d.nameAr.length : m.nameAr.length)
        : m.nameAr.length;
    if (longest > 42) return 2.9;
    if (longest > 30) return 3.3;
    return 3.8;
  }

  static String _sealLabel(IraqiMinistrySpec m) {
    if (m.nameAr.length <= 16) return m.nameAr;
    final words = m.nameAr.split(' ');
    return words.take(2).join(' ');
  }

  static List<DocElement> _footer(
    IraqiMinistrySpec m, {
    required double y,
    String? directorateAr,
    int zStart = 60,
  }) {
    final place = directorateAr == null
        ? 'بغداد - جمهورية العراق'
        : 'بغداد - $directorateAr';
    return [
      _line(
        id: 'ft_line',
        x: 14,
        y: y,
        w: 182,
        z: zStart,
        color: m.accentColorValue,
        widthMm: 0.4,
      ),
      _txt(
        id: 'ft_text',
        name: 'تذييل معلومات الاتصال',
        fieldKey: 'footer',
        x: 14,
        y: y + 2,
        w: 182,
        h: 10,
        z: zStart + 1,
        text:
            '$place  •  البريد الرسمي: info@${m.domain}  •  ${m.website}',
        size: 2.8,
        color: 0xFF546E7A,
        align: DocTextAlign.center,
      ),
    ];
  }

  static List<DocElement> _header({
    required IraqiMinistrySpec m,
    IraqiDirectorateSpec? d,
    required double top,
    required bool framed,
    required String font,
    String? officeSubtitleAr,
  }) {
    final arHeader = d != null
        ? 'جمهورية العراق\n${m.nameAr}\n${d.nameAr}'
        : 'جمهورية العراق\n${m.nameAr}${officeSubtitleAr != null ? '\n$officeSubtitleAr' : ''}';
    final enHeader = d != null
        ? 'Republic of Iraq\n${m.nameEn}\n${d.nameEn}'
        : 'Republic of Iraq\n${m.nameEn}';
    final arSize = _headerFontSize(m, d);
    final enSize = (arSize * 0.74).clamp(2.3, 2.9);
    final pad = framed ? 4.0 : 0.0;
    // Eagle occupies 94..116 mm (centred on 105 mm). Arabic block sits to its
    // right (118..170/174) next to the ministry logo; English block sits to
    // its left (16/20..92), leaving a 2 mm gutter on both sides at all times.
    final arWidth = framed ? 52.0 : 56.0;
    final enWidth = framed ? 72.0 : 76.0;

    final elements = <DocElement>[
      // Ministry official logo on the far right (or vector ministerial emblem
      // when the entity officially uses the national eagle on its stationery).
      if (m.hasDistinctLogo)
        _img(
          id: 'hd_min_logo',
          name: 'شعار ${m.nameAr} الرسمي',
          asset: m.logoAsset,
          x: 194 - 18 - pad,
          y: top + 1,
          w: 18,
          h: 22,
          z: 5,
          fieldKey: 'ministry_logo',
        )
      else
        DocElement(
          id: 'hd_min_emblem',
          name: 'الختم الوزاري التعريفي',
          type: ElementType.shape,
          shapeKind: ShapeKind.emblemSeal,
          x: 194 - 18.5 - pad,
          y: top + 2,
          width: 18.5,
          height: 18.5,
          zIndex: 5,
          fieldKey: 'ministry_logo',
          strokeColorValue: m.primaryColorValue,
          fillColorValue: (m.accentColorValue & 0x00FFFFFF) | 0x14000000,
          strokeWidthMm: 0.45,
          text: _sealLabel(m),
        ),
      _txt(
        id: 'hd_ar',
        name: 'الترويسة العربية الرسمية',
        x: 118,
        y: top,
        w: arWidth,
        h: 23,
        z: 6,
        fieldKey: d != null ? 'directorate' : 'ministry',
        text: arHeader,
        font: font,
        size: arSize,
        bold: true,
        color: m.primaryColorValue,
        align: DocTextAlign.right,
        lineHeight: 1.35,
      ),
      _img(
        id: 'hd_eagle',
        name: 'شعار جمهورية العراق (النسر)',
        asset: IraqiMinistryCatalog.nationalEagleAsset,
        x: 94,
        y: top + 0.5,
        w: 22,
        h: 23,
        z: 7,
        fieldKey: 'national_emblem',
      ),
      _txt(
        id: 'hd_en',
        name: 'الترويسة الإنجليزية الرسمية',
        x: 16 + pad,
        y: top + 1,
        w: enWidth,
        h: 23,
        z: 8,
        fieldKey: 'ministry_en',
        text: enHeader,
        font: 'IBMPlexSansArabic',
        size: enSize.toDouble(),
        bold: true,
        color: m.primaryColorValue,
        align: DocTextAlign.left,
        rtl: false,
        lineHeight: 1.35,
      ),
      _line(
        id: 'hd_rule_1',
        x: 16 + pad,
        y: top + 25.5,
        w: 178 - pad * 2,
        z: 9,
        color: m.primaryColorValue,
        widthMm: 0.75,
      ),
      _line(
        id: 'hd_rule_2',
        x: 16 + pad,
        y: top + 27.2,
        w: 178 - pad * 2,
        z: 9,
        color: m.accentColorValue,
        widthMm: 0.3,
      ),
    ];
    return elements;
  }

  // ------------------------------------------------------------- 1 & 2: outgoing

  static OfficialTemplate _buildOutgoing(
    IraqiMinistrySpec m, {
    required bool framed,
  }) {
    final now = DateTime.now();
    final (subject, body) = _sampleTopic(m);
    final suffix = framed ? 'classic' : 'bilingual';
    final id = 'tpl_min_${m.id}_out_$suffix';
    final title = framed
        ? 'كتاب رسمي مؤطر كلاسيكي — ${m.nameAr}'
        : 'كتاب رسمي صادر ثنائي اللغة — ${m.nameAr}';
    final font = framed ? 'Amiri' : 'IBMPlexSansArabic';
    final top = framed ? 24.0 : 16.0;
    final frameKinds = [
      FrameKind.ornateCorners,
      FrameKind.georgian,
      FrameKind.goldDouble,
      FrameKind.dhaka,
      FrameKind.doubleLine,
    ];
    final frameKind =
        frameKinds[IraqiMinistryCatalog.entities.indexOf(m) % frameKinds.length];

    final elements = <DocElement>[
      if (framed)
        DocElement(
          id: 'pg_frame',
          name: 'الإطار الرسمي',
          type: ElementType.frame,
          frameKind: frameKind,
          x: 10,
          y: 10,
          width: 190,
          height: 277,
          zIndex: 0,
          strokeColorValue: m.primaryColorValue,
          strokeWidthMm: 0.8,
        ),
      _img(
        id: 'wm_logo',
        name: 'العلامة المائية الرسمية',
        asset: m.logoAsset,
        x: 60,
        y: 104,
        w: 90,
        h: 92,
        z: 1,
        opacity: 0.075,
        locked: true,
        fieldKey: 'watermark',
      ),
      _txt(
        id: 'basmalah',
        name: 'البسملة',
        x: 65,
        y: framed ? 14 : 8,
        w: 80,
        h: 8,
        z: 2,
        fieldKey: 'basmalah',
        text: 'بسم الله الرحمن الرحيم',
        font: 'Amiri',
        size: 4.4,
        bold: true,
        align: DocTextAlign.center,
      ),
      ..._header(
        m: m,
        top: top,
        framed: framed,
        font: font,
        officeSubtitleAr: framed ? null : 'مكتب ${m.isMinistry ? 'الوزير' : 'الرئيس'}',
      ),
      _txt(
        id: 'meta_num_date',
        name: 'العدد والتاريخ',
        x: framed ? 118 : 116,
        y: top + 30,
        w: framed ? 72 : 78,
        h: 13,
        z: 10,
        fieldKey: 'number_date',
        text: 'العدد: ${_code(m)}/......\nالتاريخ:    /    / ٢٠٢٦',
        font: font,
        size: 3.9,
        bold: true,
        lineHeight: 1.5,
      ),
      _txt(
        id: 'meta_attach',
        name: 'المرفقات',
        x: framed ? 20 : 16,
        y: top + 30,
        w: 64,
        h: 10,
        z: 11,
        fieldKey: 'attachments',
        text: 'المرفقات: لا يوجد',
        font: font,
        size: 3.8,
      ),
      _txt(
        id: 'to',
        name: 'الجهة المخاطبة',
        x: framed ? 22 : 20,
        y: top + 47,
        w: framed ? 166 : 170,
        h: 11,
        z: 12,
        fieldKey: 'addressee',
        text: 'إلى / ${m.isMinistry ? 'الجهة ذات العلاقة / المحترمون' : 'الوزارات والجهات غير المرتبطة بوزارة / المحترمون'}',
        font: font,
        size: 4.8,
        bold: true,
      ),
      _txt(
        id: 'subject',
        name: 'موضوع الكتاب',
        x: framed ? 26 : 22,
        y: top + 61,
        w: framed ? 158 : 166,
        h: 13,
        z: 13,
        fieldKey: 'subject',
        text: 'م / $subject',
        font: font,
        size: subject.length > 48 ? 4.1 : 4.6,
        bold: true,
        underline: true,
        align: DocTextAlign.center,
      ),
      _txt(
        id: 'body',
        name: 'متن الكتاب الرسمي',
        x: framed ? 22 : 20,
        y: top + 77,
        w: framed ? 166 : 170,
        h: framed ? 94 : 102,
        z: 14,
        fieldKey: 'body',
        text: 'تحية طيبة ...\n\n$body\n\nيرجى التفضل بالاطلاع وإنجاز ما يلزم وفق الضوابط والتعليمات النافذة، وموافاتنا بإجراءاتكم ضمن المدة المحددة ... مع التقدير.',
        font: font,
        size: 4.4,
        align: DocTextAlign.justify,
        lineHeight: 1.85,
      ),
      _txt(
        id: 'closing',
        name: 'العبارة الختامية',
        x: 40,
        y: framed ? 200 : 199,
        w: 130,
        h: 10,
        z: 15,
        fieldKey: 'closing',
        text: 'وتفضلوا بقبول فائق الاحترام والتقدير ...',
        font: font,
        size: 4.2,
        bold: true,
        align: DocTextAlign.center,
      ),
      _txt(
        id: 'signature',
        name: 'كتلة التوقيع',
        x: framed ? 20 : 18,
        y: 213,
        w: 82,
        h: 34,
        z: 16,
        fieldKey: 'signature',
        text: '${m.headTitleAr}\nالاسم الكامل\n    /    / ٢٠٢٦',
        font: font,
        size: 4.1,
        bold: true,
        align: DocTextAlign.center,
        lineHeight: 1.6,
      ),
      _seal(
        id: 'stamp',
        x: 93,
        y: 218,
        size: 27,
        z: 17,
        color: m.id == 'central_bank' || m.id == 'integrity'
            ? m.primaryColorValue
            : 0xFFB71C1C,
        text: 'جمهورية العراق\n${_sealLabel(m)}',
      ),
      _txt(
        id: 'cc',
        name: 'نسخة منه إلى',
        x: framed ? 114 : 118,
        y: 213,
        w: framed ? 76 : 76,
        h: 50,
        z: 18,
        fieldKey: 'cc',
        text:
            'نسخة منه إلى:\n• ${m.directorates.first.nameAr} / للتفضل بالمتابعة.\n• ${m.directorates.last.nameAr} / للتفضل بالتدقيق.\n• قسم الأرشيف / للحفظ.',
        font: font,
        size: 3.3,
        lineHeight: 1.5,
      ),
      ..._footer(m, y: framed ? 272 : 273, zStart: 70),
    ];

    return OfficialTemplate(
      id: id,
      name: title,
      category: m.categoryAr,
      description: framed
          ? 'كتاب رسمي بإطار ${m.nameAr} مع البسملة، النسر الجمهوري، الشعار الرسمي، العلامة المائية، التوقيع ونسخة منه إلى.'
          : 'ترويسة رسمية ثنائية اللغة (عربي / إنجليزي) بالشعار المعتمد لـ${m.nameAr} ونسر الجمهورية وتذييل الاتصال الرسمي.',
      isBuiltIn: true,
      ministryId: m.id,
      ministryNameAr: m.nameAr,
      letterKind: OfficialLetterKind.outgoing,
      document: OfficialDocument(
        id: 'doc_$id',
        name: title,
        createdAt: now,
        updatedAt: now,
        documentType: 'كتاب رسمي صادر',
        templateId: id,
        metadata: {'ministryId': m.id},
        pages: [
          DocPage(
            id: 'page_1',
            name: 'صفحة 1',
            elements: elements,
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- 3: order

  static OfficialTemplate _buildAdministrativeOrder(IraqiMinistrySpec m) {
    final now = DateTime.now();
    final (subject, _) = _sampleTopic(m);
    final id = 'tpl_min_${m.id}_order';
    final title = 'أمر إداري رسمي — ${m.nameAr}';
    const top = 22.0;

    final elements = <DocElement>[
      DocElement(
        id: 'pg_frame',
        name: 'الإطار الرسمي للأمر الإداري',
        type: ElementType.frame,
        frameKind: FrameKind.doubleLine,
        x: 11,
        y: 11,
        width: 188,
        height: 275,
        zIndex: 0,
        strokeColorValue: m.primaryColorValue,
        strokeWidthMm: 0.9,
      ),
      _img(
        id: 'wm_logo',
        name: 'العلامة المائية الرسمية',
        asset: m.logoAsset,
        x: 65,
        y: 108,
        w: 80,
        h: 84,
        z: 1,
        opacity: 0.06,
        locked: true,
      ),
      _txt(
        id: 'basmalah',
        name: 'البسملة',
        x: 65,
        y: 13,
        w: 80,
        h: 8,
        z: 2,
        text: 'بسم الله الرحمن الرحيم',
        font: 'Amiri',
        size: 4.4,
        bold: true,
        align: DocTextAlign.center,
      ),
      ..._header(
        m: m,
        top: top,
        framed: true,
        font: 'Amiri',
      ),
      _txt(
        id: 'order_title',
        name: 'عنوان الأمر الإداري',
        x: 55,
        y: top + 32,
        w: 100,
        h: 14,
        z: 12,
        fieldKey: 'order_title',
        text: 'أمر إداري',
        font: 'NotoKufiArabic',
        size: 7.4,
        bold: true,
        color: m.primaryColorValue,
        align: DocTextAlign.center,
      ),
      _line(
        id: 'order_underline',
        x: 82,
        y: top + 46,
        w: 46,
        z: 12,
        color: m.accentColorValue,
        widthMm: 0.8,
      ),
      _txt(
        id: 'order_num',
        name: 'رقم الأمر والتاريخ',
        x: 20,
        y: top + 33,
        w: 60,
        h: 12,
        z: 13,
        fieldKey: 'number_date',
        text: 'الرقم: ${_code(m)}/......\nالتاريخ:   /   / ٢٠٢٦',
        font: 'Amiri',
        size: 3.7,
        bold: true,
      ),
      _txt(
        id: 'body',
        name: 'فقرات الأمر الإداري',
        x: 22,
        y: top + 52,
        w: 166,
        h: 122,
        z: 14,
        fieldKey: 'body',
        text:
            'استناداً إلى الصلاحيات المخولة لنا بموجب القوانين والتعليمات النافذة، ولما تقتضيه المصلحة العامة.\nقررنا ما يأتي:\n\n'
            'أولاً: $subject، وتتولى التشكيلات المعنية تنفيذ ما يلزم بصدده.\n'
            'ثانياً: يتولى المعنيون في ${m.directorates.first.nameAr} متابعة التنفيذ وتقديم تقارير دورية بالإنجاز.\n'
            'ثالثاً: تتولى ${m.directorates.last.nameAr} توفير المتطلبات الإدارية والمالية وفق الضوابط النافذة.\n'
            'رابعاً: يُنفَّذ هذا الأمر من تاريخ صدوره ويُبلَّغ إلى الجهات المعنية كافة.',
        font: 'Amiri',
        size: 4.4,
        align: DocTextAlign.justify,
        lineHeight: 1.75,
      ),
      _seal(
        id: 'stamp',
        x: 90,
        y: 217,
        size: 28,
        z: 16,
        color: 0xFFB71C1C,
        text: 'جمهورية العراق\n${_sealLabel(m)}',
      ),
      _txt(
        id: 'signature',
        name: 'توقيع صاحب الصلاحية',
        x: 112,
        y: 212,
        w: 80,
        h: 36,
        z: 15,
        fieldKey: 'signature',
        text: '${m.headTitleAr}\nالاسم الكامل\n    /    / ٢٠٢٦',
        font: 'Amiri',
        size: 4.2,
        bold: true,
        align: DocTextAlign.center,
        lineHeight: 1.6,
      ),
      _txt(
        id: 'cc',
        name: 'نسخة منه إلى',
        x: 18,
        y: 212,
        w: 72,
        h: 48,
        z: 17,
        fieldKey: 'cc',
        text:
            'نسخة منه إلى:\n• جميع التشكيلات والدوائر التابعة / للتقيد.\n• الدائرة القانونية / للتفضل بالتدقيق.\n• الأرشيف / للحفظ.',
        size: 3.3,
        lineHeight: 1.5,
      ),
      ..._footer(m, y: 272, zStart: 70),
    ];

    return OfficialTemplate(
      id: id,
      name: title,
      category: m.categoryAr,
      description:
          'أمر إداري رسمي مؤطر بهوية ${m.nameAr} وشعارها، بفقرات (أولاً / ثانياً / ثالثاً) قابلة للتحرير، وتوقيع وختم رسمي.',
      isBuiltIn: true,
      ministryId: m.id,
      ministryNameAr: m.nameAr,
      letterKind: OfficialLetterKind.administrativeOrder,
      document: OfficialDocument(
        id: 'doc_$id',
        name: title,
        createdAt: now,
        updatedAt: now,
        documentType: 'أمر إداري',
        templateId: id,
        metadata: {'ministryId': m.id},
        pages: [DocPage(id: 'page_1', name: 'صفحة 1', elements: elements)],
      ),
    );
  }

  // ------------------------------------------------------------- 4: circular

  static OfficialTemplate _buildCircular(IraqiMinistrySpec m) {
    final now = DateTime.now();
    final (subject, body) = _sampleTopic(m);
    final id = 'tpl_min_${m.id}_circular';
    final title = 'إعمام رسمي للتشكيلات — ${m.nameAr}';
    const top = 18.0;

    final elements = <DocElement>[
      DocElement(
        id: 'pg_frame',
        name: 'إطار خفيف',
        type: ElementType.frame,
        frameKind: FrameKind.minimalThin,
        x: 10,
        y: 10,
        width: 190,
        height: 277,
        zIndex: 0,
        strokeColorValue: m.accentColorValue,
        strokeWidthMm: 0.5,
      ),
      _img(
        id: 'wm_logo',
        name: 'العلامة المائية الرسمية',
        asset: m.logoAsset,
        x: 62,
        y: 105,
        w: 86,
        h: 88,
        z: 1,
        opacity: 0.07,
        locked: true,
      ),
      _txt(
        id: 'basmalah',
        name: 'البسملة',
        x: 65,
        y: 8,
        w: 80,
        h: 8,
        z: 2,
        text: 'بسم الله الرحمن الرحيم',
        font: 'Amiri',
        size: 4.3,
        bold: true,
        align: DocTextAlign.center,
      ),
      ..._header(m: m, top: top, framed: true, font: 'Tajawal'),
      _txt(
        id: 'circ_title',
        name: 'رقم الإعمام',
        x: 55,
        y: top + 32,
        w: 100,
        h: 12,
        z: 12,
        fieldKey: 'circular_number',
        text: 'إعمام رقم ( ...... )',
        font: 'NotoKufiArabic',
        size: 6.0,
        bold: true,
        color: m.primaryColorValue,
        align: DocTextAlign.center,
      ),
      _txt(
        id: 'circ_date',
        name: 'التاريخ',
        x: 18,
        y: top + 33,
        w: 55,
        h: 10,
        z: 12,
        fieldKey: 'number_date',
        text: 'التاريخ:   /   / ٢٠٢٦',
        size: 3.8,
        bold: true,
      ),
      _txt(
        id: 'to',
        name: 'الجهات المشمولة بالإعمام',
        x: 20,
        y: top + 48,
        w: 170,
        h: 11,
        z: 13,
        fieldKey: 'addressee',
        text: 'إلى / جميع التشكيلات والمديريات العامة والدوائر التابعة',
        font: 'Tajawal',
        size: 4.6,
        bold: true,
      ),
      _txt(
        id: 'subject',
        name: 'موضوع الإعمام',
        x: 22,
        y: top + 61,
        w: 166,
        h: 13,
        z: 14,
        fieldKey: 'subject',
        text: 'م / $subject',
        font: 'Tajawal',
        size: subject.length > 48 ? 4.0 : 4.5,
        bold: true,
        underline: true,
        align: DocTextAlign.center,
      ),
      _txt(
        id: 'body',
        name: 'نقاط الإعمام',
        x: 20,
        y: top + 76,
        w: 170,
        h: 100,
        z: 15,
        fieldKey: 'body',
        text:
            'تحية طيبة ...\n$body\n\n'
            '١. تعميم مضمون هذا الإعمام على جميع الأقسام والشعب المرتبطة بكم.\n'
            '٢. تشكيل فريق متابعة برئاسة مدير الدائرة المختصة لرفع تقارير الإنجاز.\n'
            '٣. الالتزام بالتوقيتات الزمنية المحددة والضوابط القانونية النافذة.',
        font: 'Tajawal',
        size: 4.2,
        align: DocTextAlign.justify,
        lineHeight: 1.8,
      ),
      _txt(
        id: 'closing',
        name: 'العبارة الختامية',
        x: 35,
        y: 199,
        w: 140,
        h: 10,
        z: 16,
        text: 'للتفضل بالاطلاع والعمل بموجبه ... مع التقدير.',
        font: 'Tajawal',
        size: 4.2,
        bold: true,
        align: DocTextAlign.center,
      ),
      _txt(
        id: 'signature',
        name: 'التوقيع',
        x: 18,
        y: 213,
        w: 84,
        h: 34,
        z: 17,
        fieldKey: 'signature',
        text: '${m.headTitleAr}\nالاسم الكامل\n    /    / ٢٠٢٦',
        font: 'Tajawal',
        size: 4.1,
        bold: true,
        align: DocTextAlign.center,
        lineHeight: 1.6,
      ),
      _seal(
        id: 'stamp',
        x: 94,
        y: 218,
        size: 27,
        z: 18,
        color: 0xFFB71C1C,
        text: 'جمهورية العراق\n${_sealLabel(m)}',
      ),
      _txt(
        id: 'cc',
        name: 'نسخة منه إلى',
        x: 120,
        y: 213,
        w: 72,
        h: 46,
        z: 19,
        fieldKey: 'cc',
        text:
            'نسخة منه إلى:\n• مكتب ${m.isMinistry ? 'الوزير' : 'الرئيس'} / للتفضل بالاطلاع.\n• المفتش العام / للمتابعة.\n• الأرشيف / للحفظ.',
        font: 'Tajawal',
        size: 3.3,
        lineHeight: 1.5,
      ),
      ..._footer(m, y: 272, zStart: 70),
    ];

    return OfficialTemplate(
      id: id,
      name: title,
      category: m.categoryAr,
      description:
          'إعمام رسمي مرقم موجه إلى جميع تشكيلات ودوائر ${m.nameAr} بنقاط تنفيذية وتوقيع وختم.',
      isBuiltIn: true,
      ministryId: m.id,
      ministryNameAr: m.nameAr,
      letterKind: OfficialLetterKind.circular,
      document: OfficialDocument(
        id: 'doc_$id',
        name: title,
        createdAt: now,
        updatedAt: now,
        documentType: 'إعمام رسمي',
        templateId: id,
        metadata: {'ministryId': m.id},
        pages: [DocPage(id: 'page_1', name: 'صفحة 1', elements: elements)],
      ),
    );
  }

  // ------------------------------------------------------------- directorates

  static OfficialTemplate _buildDirectorateLetter(
    IraqiMinistrySpec m,
    IraqiDirectorateSpec d, {
    required bool order,
  }) {
    final now = DateTime.now();
    final focus = _directorateFocus(m, d);
    final kindSuffix = order ? 'order' : 'out';
    final id = 'tpl_min_${m.id}_dir_${d.id}_$kindSuffix';
    final shortDir = d.nameAr.length > 34
        ? '${d.nameAr.substring(0, 33)}…'
        : d.nameAr;
    final title = order
        ? 'أمر / مخاطبة — $shortDir'
        : 'كتاب رسمي — $shortDir';
    const top = 18.0;
    final code = '${_code(m)}/${d.id.toUpperCase().replaceAll('_', '')}';

    final elements = <DocElement>[
      if (order)
        DocElement(
          id: 'pg_frame',
          name: 'الإطار الرسمي',
          type: ElementType.frame,
          frameKind: FrameKind.ribbonCorners,
          x: 10,
          y: 10,
          width: 190,
          height: 277,
          zIndex: 0,
          strokeColorValue: m.primaryColorValue,
          strokeWidthMm: 0.75,
        ),
      _img(
        id: 'wm_logo',
        name: 'العلامة المائية',
        asset: m.logoAsset,
        x: 63,
        y: 106,
        w: 84,
        h: 86,
        z: 1,
        opacity: 0.07,
        locked: true,
      ),
      _txt(
        id: 'basmalah',
        name: 'البسملة',
        x: 65,
        y: order ? 9 : 8,
        w: 80,
        h: 8,
        z: 2,
        text: 'بسم الله الرحمن الرحيم',
        font: 'Amiri',
        size: 4.3,
        bold: true,
        align: DocTextAlign.center,
      ),
      ..._header(m: m, d: d, top: top, framed: order, font: 'IBMPlexSansArabic'),
      _txt(
        id: 'meta_num_date',
        name: 'العدد والتاريخ',
        x: 118,
        y: top + 30,
        w: 74,
        h: 13,
        z: 10,
        fieldKey: 'number_date',
        text: 'العدد: $code/......\nالتاريخ:    /    / ٢٠٢٦',
        size: 3.9,
        bold: true,
      ),
      if (order) ...[
        _txt(
          id: 'order_title',
          name: 'عنوان التوجيه الإداري',
          x: 45,
          y: top + 45,
          w: 120,
          h: 13,
          z: 12,
          fieldKey: 'order_title',
          text: 'توجيه إداري / تكليف',
          font: 'NotoKufiArabic',
          size: 6.2,
          bold: true,
          color: m.primaryColorValue,
          align: DocTextAlign.center,
        ),
        _txt(
          id: 'body',
          name: 'فقرات التوجيه الإداري',
          x: 22,
          y: top + 63,
          w: 166,
          h: 110,
          z: 14,
          fieldKey: 'body',
          text:
              'بناءً على متطلبات العمل في ${d.nameAr} وحرصاً على انسيابية الأداء المؤسسي، تقرر ما يأتي:\n\n'
              'أولاً: تكليف الأقسام والشعب المعنية بمتابعة ($focus).\n'
              'ثانياً: تقديم تقرير إنجاز أسبوعي إلى مكتب ${d.headTitleAr} يتضمن المعوقات والمقترحات.\n'
              'ثالثاً: التنسيق مع التشكيلات الأخرى في ${m.nameAr} لاستكمال المعاملات ضمن السياقات الرسمية.\n'
              'رابعاً: يُعمل بهذا التوجيه اعتباراً من تاريخ صدوره.',
          size: 4.3,
          align: DocTextAlign.justify,
          lineHeight: 1.8,
        ),
      ] else ...[
        _txt(
          id: 'meta_attach',
          name: 'المرفقات',
          x: 18,
          y: top + 30,
          w: 60,
          h: 10,
          z: 11,
          fieldKey: 'attachments',
          text: 'المرفقات: جدول (١)',
          size: 3.8,
        ),
        _txt(
          id: 'to',
          name: 'الجهة المخاطبة',
          x: 20,
          y: top + 47,
          w: 170,
          h: 11,
          z: 12,
          fieldKey: 'addressee',
          text: 'إلى / مكتب ${m.isMinistry ? 'السيد الوزير' : 'الرئيس'} المحترم / عبر القنوات الرسمية',
          size: 4.6,
          bold: true,
        ),
        _txt(
          id: 'subject',
          name: 'موضوع الكتاب',
          x: 22,
          y: top + 61,
          w: 166,
          h: 14,
          z: 13,
          fieldKey: 'subject',
          text: 'م / $focus',
          size: focus.length > 62 ? 3.8 : 4.3,
          bold: true,
          underline: true,
          align: DocTextAlign.center,
        ),
        _txt(
          id: 'body',
          name: 'متن مخاطبة الدائرة',
          x: 20,
          y: top + 78,
          w: 170,
          h: 98,
          z: 14,
          fieldKey: 'body',
          text:
              'تحية طيبة وتقدير ...\n\n'
              'إشارةً إلى الموضوع أعلاه، وضمن الصلاحيات والمهام المناطة بـ${d.nameAr}، '
              'نود إحاطة سيادتكم بأن دائرتنا قد باشرت بالإجراءات الفنية والإدارية '
              'اللازمة واستكملت التدقيق الأولي للبيانات المرفقة في الجدول (١).\n\n'
              'يرجى التفضل بالاطلاع والتوجيه بما ترونه مناسباً لاستكمال بقية الإجراءات '
              'أصولياً ... مع فائق الاحترام والتقدير.',
          size: 4.3,
          align: DocTextAlign.justify,
          lineHeight: 1.8,
        ),
      ],
      _txt(
        id: 'signature',
        name: 'توقيع مسؤول الدائرة',
        x: 18,
        y: 213,
        w: 84,
        h: 34,
        z: 16,
        fieldKey: 'signature',
        text: '${d.headTitleAr}\nالاسم الكامل\n    /    / ٢٠٢٦',
        size: 4.1,
        bold: true,
        align: DocTextAlign.center,
        lineHeight: 1.6,
      ),
      _seal(
        id: 'stamp',
        x: 94,
        y: 218,
        size: 27,
        z: 17,
        color: m.primaryColorValue,
        text: 'جمهورية العراق\n${m.nameAr}',
      ),
      _txt(
        id: 'cc',
        name: 'نسخة منه إلى',
        x: 120,
        y: 213,
        w: 72,
        h: 48,
        z: 18,
        fieldKey: 'cc',
        text:
            'نسخة منه إلى:\n• مكتب ${m.isMinistry ? 'الوزير' : 'الرئيس'} / للتفضل بالاطلاع.\n• ${m.directorates.last.nameAr} / للتنسيق.\n• أرشيف الدائرة / للحفظ.',
        size: 3.3,
        lineHeight: 1.5,
      ),
      ..._footer(m, y: 272, directorateAr: d.nameAr, zStart: 70),
    ];

    return OfficialTemplate(
      id: id,
      name: title,
      category: m.categoryAr,
      description: order
          ? 'توجيه إداري / تكليف داخلي صادر عن ${d.nameAr} التابعة لـ${m.nameAr} بفقرات تنفيذية وختم رسمي.'
          : 'كتاب رسمي صادر عن ${d.nameAr} بترويسة ${m.nameAr} الثنائية والشعار الرسمي، مع إمكانية تبديل الدائرة داخل المحرر.',
      isBuiltIn: true,
      ministryId: m.id,
      ministryNameAr: m.nameAr,
      letterKind: order
          ? OfficialLetterKind.directorateOrder
          : OfficialLetterKind.directorateOutgoing,
      directorateName: d.nameAr,
      document: OfficialDocument(
        id: 'doc_$id',
        name: title,
        createdAt: now,
        updatedAt: now,
        documentType: order ? 'أمر / مخاطبة دائرة' : 'كتاب دائرة تابعة',
        templateId: id,
        metadata: {
          'ministryId': m.id,
          'directorateId': d.id,
          'directorateName': d.nameAr,
        },
        pages: [DocPage(id: 'page_1', name: 'صفحة 1', elements: elements)],
      ),
    );
  }

  // ------------------------------------------------------------- legacy upgrade

  static const Map<String, String> _legacyMinistryMap = {
    'tpl_ministry_classic_framed': 'education',
    'tpl_federal_bilingual': 'cabinet',
    'tpl_modern_admin_order': 'education',
    'tpl_school_status_form': 'education',
    'tpl_ministry_teacher_training': 'education',
    'tpl_ministry_circular_numbered': 'education',
    'tpl_ministry_exams_decision': 'education',
    'tpl_ministry_exams_long_cc': 'education',
    'tpl_ministry_transfer_borderless': 'education',
    'tpl_ministry_finance_budget': 'finance',
    'tpl_ministry_trilingual': 'electricity',
  };

  static OfficialLetterKind _legacyKind(OfficialTemplate tpl) {
    final n = tpl.name;
    if (n.contains('جدول') || n.contains('وثيقة')) {
      return OfficialLetterKind.tabularForm;
    }
    if (n.contains('أمر إداري') || n.contains('قرار')) {
      return OfficialLetterKind.administrativeOrder;
    }
    if (n.contains('إعمام')) return OfficialLetterKind.circular;
    return OfficialLetterKind.outgoing;
  }

  /// Replaces the generic circular `emblemSeal` placeholders in the 19 original
  /// reference templates with real official logos / national eagle images while
  /// keeping their exact layout and reference-image metadata intact.
  static OfficialTemplate upgradeLegacy(OfficialTemplate tpl) {
    final ministryId = _legacyMinistryMap[tpl.id];
    final spec = IraqiMinistryCatalog.byId(ministryId);
    final isParliament = tpl.id.contains('parliamentary');
    final isPresidency = tpl.id.contains('presidency');
    final isGovernorate = tpl.category.contains('محافظات') ||
        tpl.id.contains('governorate') ||
        tpl.id.contains('basra') ||
        tpl.id.contains('maysan') ||
        tpl.id.contains('council');

    final groupLabel = isParliament
        ? 'مجلس النواب العراقي'
        : isPresidency
            ? 'رئاسة الجمهورية'
            : isGovernorate
                ? 'المحافظات ومجالسها'
                : (spec?.nameAr ?? 'نماذج رسمية عامة');
    final groupId = isParliament
        ? 'parliament'
        : isPresidency
            ? 'presidency'
            : isGovernorate
                ? 'governorates'
                : spec?.id;

    String watermarkAsset = spec?.logoAsset ??
        IraqiMinistryCatalog.nationalEagleAsset;

    final pages = tpl.document.pages.map((page) {
      final updated = page.elements.map((el) {
        if (el.type != ElementType.shape ||
            el.shapeKind != ShapeKind.emblemSeal) {
          return el;
        }
        final name = el.name;
        final isWatermark = el.id == 'el_watermark' ||
            el.opacity < 0.3 ||
            name.contains('مائية');
        if (isWatermark) {
          return DocElement(
            id: el.id,
            name: 'العلامة المائية الرسمية',
            type: ElementType.image,
            x: el.x,
            y: el.y,
            width: el.width,
            height: el.height,
            zIndex: el.zIndex,
            opacity: 0.08,
            locked: true,
            imagePath: watermarkAsset,
            isBundledAsset: true,
            fieldKey: 'watermark',
          );
        }
        if (spec != null &&
            spec.hasDistinctLogo &&
            (name.contains('شعار المديرية') || name.contains('شعار الوزارة'))) {
          return DocElement(
            id: el.id,
            name: 'شعار ${spec.nameAr} الرسمي',
            type: ElementType.image,
            x: el.x,
            y: el.y,
            width: el.width,
            height: el.height,
            zIndex: el.zIndex,
            imagePath: spec.logoAsset,
            isBundledAsset: true,
            fieldKey: 'ministry_logo',
          );
        }
        // National and institutional header emblems (Republic, Parliament,
        // Governorates, Presidency) officially use Iraq's coat of arms.
        if (!name.contains('ختم')) {
          return DocElement(
            id: el.id,
            name: 'شعار جمهورية العراق (النسر)',
            type: ElementType.image,
            x: el.x,
            y: el.y,
            width: el.width,
            height: el.height,
            zIndex: el.zIndex,
            imagePath: IraqiMinistryCatalog.nationalEagleAsset,
            isBundledAsset: true,
            fieldKey: 'national_emblem',
          );
        }
        return el;
      }).toList();

      // Add the distinct ministry emblem beside the header only where a slot
      // is completely free of text/lines so reference layouts never overlap.
      final extra = <DocElement>[];
      if (spec != null &&
          spec.hasDistinctLogo &&
          !isParliament &&
          !isGovernorate &&
          !updated.any((e) => e.fieldKey == 'ministry_logo')) {
        const candidates = <List<double>>[
          [176, 7, 17, 14],
          [17, 7, 17, 14],
          [177, 12, 16, 16],
          [17, 12, 16, 16],
        ];
        for (final c in candidates) {
          final rect = _MmRect(c[0], c[1], c[0] + c[2], c[1] + c[3]);
          final collides = updated.any((e) {
            if (!e.visible || e.type == ElementType.frame) return false;
            if (e.locked && e.opacity < 0.3) return false;
            final r = _MmRect(e.x, e.y, e.x + e.width, e.y + e.height);
            return rect.overlaps(r);
          });
          if (!collides) {
            extra.add(
              DocElement(
                id: '${page.id}_min_logo',
                name: 'شعار ${spec.nameAr} الرسمي',
                type: ElementType.image,
                x: c[0],
                y: c[1],
                width: c[2],
                height: c[3],
                zIndex: 90,
                imagePath: spec.logoAsset,
                isBundledAsset: true,
                fieldKey: 'ministry_logo',
              ),
            );
            break;
          }
        }
      }
      return page.copyWith(elements: [...updated, ...extra]);
    }).toList();

    return tpl.copyWith(
      category: groupLabel,
      ministryId: groupId,
      ministryNameAr: groupLabel,
      letterKind: _legacyKind(tpl),
      document: tpl.document.copyWith(pages: pages),
    );
  }
}
