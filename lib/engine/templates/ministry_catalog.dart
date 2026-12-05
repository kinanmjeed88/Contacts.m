/// Official catalog of Iraqi ministries, federal bodies and their affiliated
/// directorates/departments used by the template generator and logo library.
///
/// Minister / director names are intentionally kept as editable placeholders
/// (`السيد الوزير المحترم` / `الاسم الكامل`) so official letters never embed
/// outdated office-holder names.
library;

class IraqiDirectorateSpec {
  final String id;
  final String nameAr;
  final String nameEn;
  final String headTitleAr;

  const IraqiDirectorateSpec({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    this.headTitleAr = 'المدير العام',
  });
}

class IraqiMinistrySpec {
  final String id;
  final String nameAr;
  final String nameEn;
  final String logoAsset;
  final bool hasDistinctLogo;
  final int primaryColorValue;
  final int accentColorValue;
  final String headTitleAr;
  final String domain;
  final String website;
  final bool isMinistry;
  final List<IraqiDirectorateSpec> directorates;

  const IraqiMinistrySpec({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.logoAsset,
    required this.hasDistinctLogo,
    required this.primaryColorValue,
    required this.accentColorValue,
    required this.headTitleAr,
    required this.domain,
    required this.website,
    required this.directorates,
    this.isMinistry = true,
  });

  String get categoryAr => isMinistry ? nameAr : 'الرئاسات والهيئات المستقلة';
}

class OfficialLogoEntry {
  final String id;
  final String nameAr;
  final String assetPath;
  final int colorValue;
  final String? ministryId;

  const OfficialLogoEntry({
    required this.id,
    required this.nameAr,
    required this.assetPath,
    required this.colorValue,
    this.ministryId,
  });
}

class IraqiMinistryCatalog {
  IraqiMinistryCatalog._();

  static const String nationalEagleAsset = 'assets/logos/iraq_eagle.png';

  static String logoPath(String slug) => 'assets/logos/$slug.png';

  /// All 25 federal Iraqi ministries (including the ministries established or
  /// separated in the 2026 cabinet) plus 4 key federal/independent bodies.
  static const List<IraqiMinistrySpec> entities = [
    IraqiMinistrySpec(
      id: 'interior',
      nameAr: 'وزارة الداخلية',
      nameEn: 'Ministry of Interior',
      logoAsset: 'assets/logos/interior.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF0D3B66,
      accentColorValue: 0xFF5BA4CF,
      headTitleAr: 'السيد وزير الداخلية المحترم',
      domain: 'moi.gov.iq',
      website: 'www.moi.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'hr',
          nameAr: 'مديرية شؤون الموظفين',
          nameEn: 'Directorate of Personnel Affairs',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'مديرية الإدارة والمالية',
          nameEn: 'Administration and Finance Directorate',
        ),
        IraqiDirectorateSpec(
          id: 'traffic',
          nameAr: 'مديرية المرور العامة',
          nameEn: 'General Traffic Directorate',
        ),
        IraqiDirectorateSpec(
          id: 'civil',
          nameAr: 'مديرية الأحوال المدنية والجوازات والإقامة',
          nameEn: 'Civil Status, Passports and Residence Directorate',
        ),
        IraqiDirectorateSpec(
          id: 'inspector',
          nameAr: 'مكتب المفتش العام',
          nameEn: 'Office of the Inspector General',
          headTitleAr: 'السيد المفتش العام',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'defense',
      nameAr: 'وزارة الدفاع',
      nameEn: 'Ministry of Defense',
      logoAsset: 'assets/logos/defense.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF4A5320,
      accentColorValue: 0xFFB89146,
      headTitleAr: 'السيد وزير الدفاع المحترم',
      domain: 'mod.mil.iq',
      website: 'www.mod.mil.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'personnel',
          nameAr: 'دائرة شؤون الموظفين',
          nameEn: 'Personnel Affairs Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
        IraqiDirectorateSpec(
          id: 'legal',
          nameAr: 'الدائرة القانونية',
          nameEn: 'Legal Department',
        ),
        IraqiDirectorateSpec(
          id: 'training',
          nameAr: 'دائرة التدريب والتطوير',
          nameEn: 'Training and Development Department',
        ),
        IraqiDirectorateSpec(
          id: 'moral',
          nameAr: 'مديرية التوجيه المعنوي',
          nameEn: 'Moral Guidance Directorate',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'finance',
      nameAr: 'وزارة المالية',
      nameEn: 'Ministry of Finance',
      logoAsset: 'assets/logos/finance.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF37474F,
      accentColorValue: 0xFF8B6914,
      headTitleAr: 'السيد وزير المالية المحترم',
      domain: 'mof.gov.iq',
      website: 'www.mof.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'budget',
          nameAr: 'دائرة الموازنة',
          nameEn: 'Budget Department',
        ),
        IraqiDirectorateSpec(
          id: 'accounting',
          nameAr: 'دائرة المحاسبة',
          nameEn: 'Accounting Department',
        ),
        IraqiDirectorateSpec(
          id: 'tax',
          nameAr: 'الهيئة العامة للضرائب',
          nameEn: 'General Tax Authority',
          headTitleAr: 'رئيس الهيئة',
        ),
        IraqiDirectorateSpec(
          id: 'customs',
          nameAr: 'الهيئة العامة للكمارك',
          nameEn: 'General Customs Authority',
          headTitleAr: 'رئيس الهيئة',
        ),
        IraqiDirectorateSpec(
          id: 'pension',
          nameAr: 'دائرة التقاعد الوطنية',
          nameEn: 'National Pension Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'foreign_affairs',
      nameAr: 'وزارة الخارجية',
      nameEn: 'Ministry of Foreign Affairs',
      logoAsset: 'assets/logos/foreign_affairs.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF4A5568,
      accentColorValue: 0xFFC89B3C,
      headTitleAr: 'السيد وزير الخارجية المحترم',
      domain: 'mofa.gov.iq',
      website: 'www.mofa.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'protocol',
          nameAr: 'دائرة المراسم',
          nameEn: 'Protocol Department',
        ),
        IraqiDirectorateSpec(
          id: 'legal',
          nameAr: 'الدائرة القانونية',
          nameEn: 'Legal Department',
        ),
        IraqiDirectorateSpec(
          id: 'orgs',
          nameAr: 'دائرة المنظمات والمؤتمرات الدولية',
          nameEn: 'International Organizations Department',
        ),
        IraqiDirectorateSpec(
          id: 'iraqis_abroad',
          nameAr: 'دائرة شؤون العراقيين في الخارج',
          nameEn: 'Iraqis Abroad Affairs Department',
        ),
        IraqiDirectorateSpec(
          id: 'institute',
          nameAr: 'معهد الخدمة الخارجية',
          nameEn: 'Foreign Service Institute',
          headTitleAr: 'عميد المعهد',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'oil',
      nameAr: 'وزارة النفط',
      nameEn: 'Ministry of Oil',
      logoAsset: 'assets/logos/oil.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF1B6B3A,
      accentColorValue: 0xFFE87722,
      headTitleAr: 'السيد وزير النفط المحترم',
      domain: 'oil.gov.iq',
      website: 'www.oil.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'licensing',
          nameAr: 'دائرة التراخيص والعقود النفطية',
          nameEn: 'Petroleum Contracts and Licensing Directorate',
        ),
        IraqiDirectorateSpec(
          id: 'planning',
          nameAr: 'دائرة الدراسات والتخطيط والمتابعة',
          nameEn: 'Studies, Planning and Follow-up Department',
        ),
        IraqiDirectorateSpec(
          id: 'legal',
          nameAr: 'الدائرة القانونية',
          nameEn: 'Legal Department',
        ),
        IraqiDirectorateSpec(
          id: 'distribution',
          nameAr: 'شركة توزيع المنتجات النفطية',
          nameEn: 'Oil Products Distribution Company',
          headTitleAr: 'مدير عام الشركة',
        ),
        IraqiDirectorateSpec(
          id: 'gas',
          nameAr: 'شركة تعبئة وخدمات الغاز',
          nameEn: 'Gas Filling and Services Company',
          headTitleAr: 'مدير عام الشركة',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'education',
      nameAr: 'وزارة التربية',
      nameEn: 'Ministry of Education',
      logoAsset: 'assets/logos/education.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF1E6B3B,
      accentColorValue: 0xFFB89146,
      headTitleAr: 'السيد وزير التربية المحترم',
      domain: 'moedu.gov.iq',
      website: 'www.moedu.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'exams',
          nameAr: 'المديرية العامة للتقويم والامتحانات',
          nameEn: 'General Directorate of Assessment and Examinations',
        ),
        IraqiDirectorateSpec(
          id: 'general_edu',
          nameAr: 'المديرية العامة للتعليم العام',
          nameEn: 'General Directorate of General Education',
        ),
        IraqiDirectorateSpec(
          id: 'teacher_training',
          nameAr: 'المديرية العامة لإعداد المعلمين والتدريب',
          nameEn: 'General Directorate of Teacher Preparation and Training',
        ),
        IraqiDirectorateSpec(
          id: 'hr',
          nameAr: 'دائرة الإدارة والموارد البشرية',
          nameEn: 'Administration and Human Resources Department',
        ),
        IraqiDirectorateSpec(
          id: 'planning',
          nameAr: 'دائرة التخطيط والمتابعة',
          nameEn: 'Planning and Follow-up Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'higher_education',
      nameAr: 'وزارة التعليم العالي والبحث العلمي',
      nameEn: 'Ministry of Higher Education and Scientific Research',
      logoAsset: 'assets/logos/higher_education.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF7B1F2B,
      accentColorValue: 0xFFA68A56,
      headTitleAr: 'السيد وزير التعليم العالي والبحث العلمي المحترم',
      domain: 'mohesr.gov.iq',
      website: 'www.mohesr.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'scholarships',
          nameAr: 'دائرة البعثات والعلاقات الثقافية',
          nameEn: 'Scholarships and Cultural Relations Department',
        ),
        IraqiDirectorateSpec(
          id: 'studies',
          nameAr: 'دائرة الدراسات والتخطيط والمتابعة',
          nameEn: 'Studies, Planning and Follow-up Department',
        ),
        IraqiDirectorateSpec(
          id: 'private_edu',
          nameAr: 'دائرة التعليم الجامعي الأهلي',
          nameEn: 'Private Higher Education Department',
        ),
        IraqiDirectorateSpec(
          id: 'research',
          nameAr: 'دائرة البحث والتطوير',
          nameEn: 'Research and Development Department',
        ),
        IraqiDirectorateSpec(
          id: 'dorms',
          nameAr: 'دائرة شؤون الأقسام الداخلية',
          nameEn: 'Student Housing Affairs Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'health',
      nameAr: 'وزارة الصحة',
      nameEn: 'Ministry of Health',
      logoAsset: 'assets/logos/health.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFFB71C1C,
      accentColorValue: 0xFF2E7D32,
      headTitleAr: 'السيد وزير الصحة المحترم',
      domain: 'moh.gov.iq',
      website: 'www.moh.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'public_health',
          nameAr: 'دائرة الصحة العامة',
          nameEn: 'Public Health Department',
        ),
        IraqiDirectorateSpec(
          id: 'medical_ops',
          nameAr: 'دائرة العمليات والخدمات الطبية المتخصصة',
          nameEn: 'Medical Operations and Specialized Services Department',
        ),
        IraqiDirectorateSpec(
          id: 'technical',
          nameAr: 'دائرة الأمور الفنية',
          nameEn: 'Technical Affairs Department',
        ),
        IraqiDirectorateSpec(
          id: 'inspection',
          nameAr: 'دائرة التفتيش والتدقيق',
          nameEn: 'Inspection and Audit Department',
        ),
        IraqiDirectorateSpec(
          id: 'hr',
          nameAr: 'دائرة الإدارة والموارد البشرية',
          nameEn: 'Administration and Human Resources Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'electricity',
      nameAr: 'وزارة الكهرباء',
      nameEn: 'Ministry of Electricity',
      logoAsset: 'assets/logos/electricity.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF455A64,
      accentColorValue: 0xFFD32F2F,
      headTitleAr: 'السيد وزير الكهرباء المحترم',
      domain: 'moelc.gov.iq',
      website: 'www.moelc.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'generation',
          nameAr: 'المديرية العامة لإنتاج الطاقة الكهربائية',
          nameEn: 'General Directorate of Power Generation',
        ),
        IraqiDirectorateSpec(
          id: 'transmission',
          nameAr: 'المديرية العامة لنقل الطاقة الكهربائية',
          nameEn: 'General Directorate of Power Transmission',
        ),
        IraqiDirectorateSpec(
          id: 'distribution',
          nameAr: 'المديرية العامة لتوزيع الكهرباء',
          nameEn: 'General Directorate of Electricity Distribution',
        ),
        IraqiDirectorateSpec(
          id: 'planning',
          nameAr: 'دائرة التخطيط والمتابعة',
          nameEn: 'Planning and Follow-up Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'justice',
      nameAr: 'وزارة العدل',
      nameEn: 'Ministry of Justice',
      logoAsset: 'assets/logos/justice.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF1B5E20,
      accentColorValue: 0xFFB89146,
      headTitleAr: 'السيد وزير العدل المحترم',
      domain: 'moj.gov.iq',
      website: 'www.moj.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'real_estate',
          nameAr: 'دائرة التسجيل العقاري',
          nameEn: 'Real Estate Registration Department',
        ),
        IraqiDirectorateSpec(
          id: 'notary',
          nameAr: 'دائرة الكاتب العدل',
          nameEn: 'Notary Public Department',
        ),
        IraqiDirectorateSpec(
          id: 'execution',
          nameAr: 'دائرة التنفيذ',
          nameEn: 'Execution Department',
        ),
        IraqiDirectorateSpec(
          id: 'minors',
          nameAr: 'دائرة رعاية القاصرين',
          nameEn: 'Minors Care Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'communications',
      nameAr: 'وزارة الاتصالات',
      nameEn: 'Ministry of Communications',
      logoAsset: 'assets/logos/communications.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF1F2348,
      accentColorValue: 0xFFC8102E,
      headTitleAr: 'السيد وزير الاتصالات المحترم',
      domain: 'moc.gov.iq',
      website: 'www.moc.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'itpc',
          nameAr: 'الشركة العامة للاتصالات والمعلوماتية',
          nameEn: 'General Company for Communications and Informatics',
          headTitleAr: 'مدير عام الشركة',
        ),
        IraqiDirectorateSpec(
          id: 'post',
          nameAr: 'الشركة العامة للبريد والتلكس',
          nameEn: 'General Post and Telegraph Company',
          headTitleAr: 'مدير عام الشركة',
        ),
        IraqiDirectorateSpec(
          id: 'planning',
          nameAr: 'دائرة التخطيط والمتابعة',
          nameEn: 'Planning and Follow-up Department',
        ),
        IraqiDirectorateSpec(
          id: 'legal',
          nameAr: 'الدائرة القانونية',
          nameEn: 'Legal Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'transport',
      nameAr: 'وزارة النقل',
      nameEn: 'Ministry of Transport',
      logoAsset: 'assets/logos/transport.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF8B6914,
      accentColorValue: 0xFF1A237E,
      headTitleAr: 'السيد وزير النقل المحترم',
      domain: 'motrans.gov.iq',
      website: 'www.motrans.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'railways',
          nameAr: 'الشركة العامة للسكك الحديد العراقية',
          nameEn: 'Iraqi Republic Railways Company',
          headTitleAr: 'مدير عام الشركة',
        ),
        IraqiDirectorateSpec(
          id: 'airways',
          nameAr: 'الخطوط الجوية العراقية',
          nameEn: 'Iraqi Airways',
          headTitleAr: 'المدير العام',
        ),
        IraqiDirectorateSpec(
          id: 'ports',
          nameAr: 'الشركة العامة لموانئ العراق',
          nameEn: 'General Company for Ports of Iraq',
          headTitleAr: 'مدير عام الشركة',
        ),
        IraqiDirectorateSpec(
          id: 'land_transport',
          nameAr: 'الشركة العامة للنقل البري',
          nameEn: 'General Company for Land Transport',
          headTitleAr: 'مدير عام الشركة',
        ),
        IraqiDirectorateSpec(
          id: 'aviation',
          nameAr: 'سلطة الطيران المدني العراقي',
          nameEn: 'Iraqi Civil Aviation Authority',
          headTitleAr: 'رئيس السلطة',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'construction',
      nameAr: 'وزارة الإعمار والإسكان والبلديات العامة',
      nameEn: 'Ministry of Construction, Housing and Public Municipalities',
      logoAsset: 'assets/logos/construction.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFFA61C1C,
      accentColorValue: 0xFF263238,
      headTitleAr: 'السيد وزير الإعمار والإسكان والبلديات العامة المحترم',
      domain: 'moch.gov.iq',
      website: 'www.moch.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'roads',
          nameAr: 'دائرة الطرق والجسور',
          nameEn: 'Roads and Bridges Department',
        ),
        IraqiDirectorateSpec(
          id: 'housing',
          nameAr: 'دائرة الإسكان',
          nameEn: 'Housing Department',
        ),
        IraqiDirectorateSpec(
          id: 'water',
          nameAr: 'دائرة الماء',
          nameEn: 'Water Department',
        ),
        IraqiDirectorateSpec(
          id: 'sewage',
          nameAr: 'دائرة المجاري',
          nameEn: 'Sewerage Department',
        ),
        IraqiDirectorateSpec(
          id: 'buildings',
          nameAr: 'دائرة الأبنية',
          nameEn: 'Buildings Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'water_resources',
      nameAr: 'وزارة الموارد المائية',
      nameEn: 'Ministry of Water Resources',
      logoAsset: 'assets/logos/water_resources.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF0D47A1,
      accentColorValue: 0xFF00838F,
      headTitleAr: 'السيد وزير الموارد المائية المحترم',
      domain: 'mowr.gov.iq',
      website: 'www.mowr.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'dams',
          nameAr: 'الهيئة العامة للسدود والخزانات',
          nameEn: 'General Authority for Dams and Reservoirs',
          headTitleAr: 'رئيس الهيئة',
        ),
        IraqiDirectorateSpec(
          id: 'irrigation',
          nameAr: 'الهيئة العامة لصيانة مشاريع الري والبزل',
          nameEn: 'General Authority for Irrigation and Drainage Maintenance',
          headTitleAr: 'رئيس الهيئة',
        ),
        IraqiDirectorateSpec(
          id: 'survey',
          nameAr: 'الهيئة العامة للمساحة',
          nameEn: 'General Authority for Survey',
          headTitleAr: 'رئيس الهيئة',
        ),
        IraqiDirectorateSpec(
          id: 'studies',
          nameAr: 'مركز دراسات الموارد المائية',
          nameEn: 'Water Resources Studies Center',
          headTitleAr: 'مدير المركز',
        ),
        IraqiDirectorateSpec(
          id: 'planning',
          nameAr: 'دائرة التخطيط والمتابعة',
          nameEn: 'Planning and Follow-up Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'agriculture',
      nameAr: 'وزارة الزراعة',
      nameEn: 'Ministry of Agriculture',
      logoAsset: 'assets/logos/agriculture.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF2E7D32,
      accentColorValue: 0xFFB89146,
      headTitleAr: 'السيد وزير الزراعة المحترم',
      domain: 'moa.gov.iq',
      website: 'www.moa.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'horticulture',
          nameAr: 'دائرة البستنة والغابات والتشجير',
          nameEn: 'Horticulture, Forests and Afforestation Department',
        ),
        IraqiDirectorateSpec(
          id: 'extension',
          nameAr: 'دائرة الإرشاد والتدريب الزراعي',
          nameEn: 'Agricultural Extension and Training Department',
        ),
        IraqiDirectorateSpec(
          id: 'protection',
          nameAr: 'دائرة وقاية المزروعات',
          nameEn: 'Plant Protection Department',
        ),
        IraqiDirectorateSpec(
          id: 'lands',
          nameAr: 'دائرة الأراضي الزراعية',
          nameEn: 'Agricultural Lands Department',
        ),
        IraqiDirectorateSpec(
          id: 'planning',
          nameAr: 'دائرة التخطيط والمتابعة',
          nameEn: 'Planning and Follow-up Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'industry',
      nameAr: 'وزارة الصناعة والمعادن',
      nameEn: 'Ministry of Industry and Minerals',
      logoAsset: 'assets/logos/industry.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF00695C,
      accentColorValue: 0xFF212121,
      headTitleAr: 'السيد وزير الصناعة والمعادن المحترم',
      domain: 'industry.gov.iq',
      website: 'www.industry.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'dev',
          nameAr: 'دائرة التنمية الصناعية',
          nameEn: 'Industrial Development Department',
        ),
        IraqiDirectorateSpec(
          id: 'projects',
          nameAr: 'دائرة المشاريع',
          nameEn: 'Projects Department',
        ),
        IraqiDirectorateSpec(
          id: 'steel',
          nameAr: 'الشركة العامة للصناعات الحديدية والصلب',
          nameEn: 'General Company for Iron and Steel Industries',
          headTitleAr: 'مدير عام الشركة',
        ),
        IraqiDirectorateSpec(
          id: 'cement',
          nameAr: 'الشركة العامة للصناعات الإسمنتية العراقية',
          nameEn: 'Iraqi Cement State Company',
          headTitleAr: 'مدير عام الشركة',
        ),
        IraqiDirectorateSpec(
          id: 'cosqc',
          nameAr: 'الجهاز المركزي للتقييس والسيطرة النوعية',
          nameEn: 'Central Organization for Standardization and Quality Control',
          headTitleAr: 'رئيس الجهاز',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'trade',
      nameAr: 'وزارة التجارة',
      nameEn: 'Ministry of Trade',
      logoAsset: 'assets/logos/trade.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF1565C0,
      accentColorValue: 0xFF37474F,
      headTitleAr: 'السيد وزير التجارة المحترم',
      domain: 'mot.gov.iq',
      website: 'www.mot.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'grain',
          nameAr: 'الشركة العامة لتجارة الحبوب',
          nameEn: 'Grain Board of Iraq',
          headTitleAr: 'مدير عام الشركة',
        ),
        IraqiDirectorateSpec(
          id: 'foodstuff',
          nameAr: 'الشركة العامة لتجارة المواد الغذائية',
          nameEn: 'General Company for Foodstuff Trading',
          headTitleAr: 'مدير عام الشركة',
        ),
        IraqiDirectorateSpec(
          id: 'registration',
          nameAr: 'دائرة التسجيل التجاري',
          nameEn: 'Commercial Registration Department',
        ),
        IraqiDirectorateSpec(
          id: 'foreign_trade',
          nameAr: 'دائرة تنظيم التجارة الخارجية',
          nameEn: 'Foreign Trade Regulation Department',
        ),
        IraqiDirectorateSpec(
          id: 'control',
          nameAr: 'دائرة الرقابة التجارية والمالية',
          nameEn: 'Commercial and Financial Control Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'labor',
      nameAr: 'وزارة العمل والشؤون الاجتماعية',
      nameEn: 'Ministry of Labour and Social Affairs',
      logoAsset: 'assets/logos/labor.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF2E5E4E,
      accentColorValue: 0xFFB89146,
      headTitleAr: 'السيد وزير العمل والشؤون الاجتماعية المحترم',
      domain: 'molsa.gov.iq',
      website: 'www.molsa.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'vocational',
          nameAr: 'دائرة العمل والتدريب المهني',
          nameEn: 'Labour and Vocational Training Department',
        ),
        IraqiDirectorateSpec(
          id: 'pension',
          nameAr: 'دائرة التقاعد والضمان الاجتماعي للعمال',
          nameEn: 'Workers Pension and Social Security Department',
        ),
        IraqiDirectorateSpec(
          id: 'protection',
          nameAr: 'هيئة الحماية الاجتماعية',
          nameEn: 'Social Protection Authority',
          headTitleAr: 'رئيس الهيئة',
        ),
        IraqiDirectorateSpec(
          id: 'disability',
          nameAr: 'دائرة رعاية ذوي الإعاقة والاحتياجات الخاصة',
          nameEn: 'Persons with Disabilities Care Department',
        ),
        IraqiDirectorateSpec(
          id: 'inspection',
          nameAr: 'دائرة التفتيش والسلامة المهنية',
          nameEn: 'Inspection and Occupational Safety Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'youth',
      nameAr: 'وزارة الشباب والرياضة',
      nameEn: 'Ministry of Youth and Sports',
      logoAsset: 'assets/logos/youth.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF1B5E20,
      accentColorValue: 0xFFC62828,
      headTitleAr: 'السيد وزير الشباب والرياضة المحترم',
      domain: 'moys.gov.iq',
      website: 'www.moys.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'activities',
          nameAr: 'دائرة الأنشطة الشبابية',
          nameEn: 'Youth Activities Department',
        ),
        IraqiDirectorateSpec(
          id: 'sports',
          nameAr: 'دائرة التربية البدنية والرياضة',
          nameEn: 'Physical Education and Sports Department',
        ),
        IraqiDirectorateSpec(
          id: 'facilities',
          nameAr: 'دائرة المنتديات والمنشآت الرياضية',
          nameEn: 'Forums and Sports Facilities Department',
        ),
        IraqiDirectorateSpec(
          id: 'relations',
          nameAr: 'دائرة العلاقات والاتحادات الرياضية',
          nameEn: 'Relations and Sports Federations Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'culture',
      nameAr: 'وزارة الثقافة',
      nameEn: 'Ministry of Culture',
      logoAsset: 'assets/logos/culture.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF6A1B2E,
      accentColorValue: 0xFFD9822B,
      headTitleAr: 'السيد وزير الثقافة المحترم',
      domain: 'mocul.gov.iq',
      website: 'www.mocul.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'cultural_affairs',
          nameAr: 'دار الشؤون الثقافية العامة',
          nameEn: 'General House of Cultural Affairs',
          headTitleAr: 'مدير عام الدار',
        ),
        IraqiDirectorateSpec(
          id: 'books_archives',
          nameAr: 'دار الكتب والوثائق الوطنية',
          nameEn: 'National Library and Archives',
          headTitleAr: 'مدير عام الدار',
        ),
        IraqiDirectorateSpec(
          id: 'cinema_theatre',
          nameAr: 'دائرة السينما والمسرح',
          nameEn: 'Cinema and Theatre Department',
        ),
        IraqiDirectorateSpec(
          id: 'fine_arts',
          nameAr: 'دائرة الفنون التشكيلية',
          nameEn: 'Fine Arts Department',
        ),
        IraqiDirectorateSpec(
          id: 'cultural_relations',
          nameAr: 'دائرة العلاقات الثقافية العامة',
          nameEn: 'General Cultural Relations Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'tourism',
      nameAr: 'وزارة السياحة والآثار',
      nameEn: 'Ministry of Tourism and Antiquities',
      logoAsset: 'assets/logos/iraq_eagle.png',
      hasDistinctLogo: false,
      primaryColorValue: 0xFF8B6914,
      accentColorValue: 0xFF4E342E,
      headTitleAr: 'السيد وزير السياحة والآثار المحترم',
      domain: 'mota.gov.iq',
      website: 'www.mota.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'antiquities',
          nameAr: 'الهيئة العامة للآثار والتراث',
          nameEn: 'State Board of Antiquities and Heritage',
          headTitleAr: 'رئيس الهيئة',
        ),
        IraqiDirectorateSpec(
          id: 'tourism_auth',
          nameAr: 'هيئة السياحة',
          nameEn: 'Tourism Authority',
          headTitleAr: 'رئيس الهيئة',
        ),
        IraqiDirectorateSpec(
          id: 'museums',
          nameAr: 'دائرة المتاحف العراقية',
          nameEn: 'Iraqi Museums Department',
        ),
        IraqiDirectorateSpec(
          id: 'hotels',
          nameAr: 'دائرة الفنادق والرقابة السياحية',
          nameEn: 'Hotels and Tourism Inspection Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'planning',
      nameAr: 'وزارة التخطيط',
      nameEn: 'Ministry of Planning',
      logoAsset: 'assets/logos/planning.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF0D47A1,
      accentColorValue: 0xFF2E7D32,
      headTitleAr: 'السيد وزير التخطيط المحترم',
      domain: 'mop.gov.iq',
      website: 'www.mop.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'statistics',
          nameAr: 'الجهاز المركزي للإحصاء',
          nameEn: 'Central Statistical Organization',
          headTitleAr: 'رئيس الجهاز',
        ),
        IraqiDirectorateSpec(
          id: 'sectoral',
          nameAr: 'دائرة التخطيط القطاعي',
          nameEn: 'Sectoral Planning Department',
        ),
        IraqiDirectorateSpec(
          id: 'regional',
          nameAr: 'دائرة التخطيط الإقليمي والمحلي',
          nameEn: 'Regional and Local Planning Department',
        ),
        IraqiDirectorateSpec(
          id: 'evaluation',
          nameAr: 'دائرة المتابعة وتقييم الأداء',
          nameEn: 'Follow-up and Performance Evaluation Department',
        ),
        IraqiDirectorateSpec(
          id: 'cooperation',
          nameAr: 'دائرة التعاون الدولي',
          nameEn: 'International Cooperation Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'migration',
      nameAr: 'وزارة الهجرة والمهجرين',
      nameEn: 'Ministry of Migration and Displaced',
      logoAsset: 'assets/logos/migration.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF263238,
      accentColorValue: 0xFFC62828,
      headTitleAr: 'السيدة وزيرة الهجرة والمهجرين المحترمة',
      domain: 'momd.gov.iq',
      website: 'www.momd.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'branches',
          nameAr: 'دائرة شؤون الفروع',
          nameEn: 'Branches Affairs Department',
        ),
        IraqiDirectorateSpec(
          id: 'relief',
          nameAr: 'دائرة الإغاثة والمساعدات',
          nameEn: 'Relief and Assistance Department',
        ),
        IraqiDirectorateSpec(
          id: 'return',
          nameAr: 'دائرة العودة وإعادة الاستقرار',
          nameEn: 'Return and Reintegration Department',
        ),
        IraqiDirectorateSpec(
          id: 'info',
          nameAr: 'دائرة المعلومات والبحوث',
          nameEn: 'Information and Research Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'environment',
      nameAr: 'وزارة البيئة',
      nameEn: 'Ministry of Environment',
      logoAsset: 'assets/logos/iraq_eagle.png',
      hasDistinctLogo: false,
      primaryColorValue: 0xFF1B5E20,
      accentColorValue: 0xFF00838F,
      headTitleAr: 'السيدة وزيرة البيئة المحترمة',
      domain: 'moen.gov.iq',
      website: 'www.moen.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'awareness',
          nameAr: 'دائرة التوعية والإعلام البيئي',
          nameEn: 'Environmental Awareness and Media Department',
        ),
        IraqiDirectorateSpec(
          id: 'assessment',
          nameAr: 'دائرة التقييم البيئي للمشاريع',
          nameEn: 'Environmental Impact Assessment Department',
        ),
        IraqiDirectorateSpec(
          id: 'protection',
          nameAr: 'دائرة حماية وتحسين البيئة',
          nameEn: 'Environmental Protection and Improvement Department',
        ),
        IraqiDirectorateSpec(
          id: 'monitoring',
          nameAr: 'المركز الوطني للرصد البيئي',
          nameEn: 'National Environmental Monitoring Center',
          headTitleAr: 'مدير المركز',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'digital_economy',
      nameAr: 'وزارة الاقتصاد الرقمي والحوكمة والعلوم والتكنولوجيا',
      nameEn: 'Ministry of Digital Economy, Governance, Science and Technology',
      logoAsset: 'assets/logos/iraq_eagle.png',
      hasDistinctLogo: false,
      primaryColorValue: 0xFF0F4C81,
      accentColorValue: 0xFF00897B,
      headTitleAr: 'السيد وزير الاقتصاد الرقمي والحوكمة والعلوم والتكنولوجيا المحترم',
      domain: 'mode.gov.iq',
      website: 'www.mode.gov.iq',
      directorates: [
        IraqiDirectorateSpec(
          id: 'egov',
          nameAr: 'دائرة الحوكمة الإلكترونية',
          nameEn: 'E-Governance Department',
        ),
        IraqiDirectorateSpec(
          id: 'science',
          nameAr: 'دائرة العلوم والتكنولوجيا',
          nameEn: 'Science and Technology Department',
        ),
        IraqiDirectorateSpec(
          id: 'transformation',
          nameAr: 'دائرة التحول الرقمي',
          nameEn: 'Digital Transformation Department',
        ),
        IraqiDirectorateSpec(
          id: 'data_ai',
          nameAr: 'دائرة البيانات والذكاء الاصطناعي',
          nameEn: 'Data and Artificial Intelligence Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    // ------------------------------------------------ federal & independent --
    IraqiMinistrySpec(
      id: 'cabinet',
      nameAr: 'الأمانة العامة لمجلس الوزراء',
      nameEn: 'General Secretariat of the Council of Ministers',
      logoAsset: 'assets/logos/iraq_eagle.png',
      hasDistinctLogo: false,
      primaryColorValue: 0xFF0F2744,
      accentColorValue: 0xFFB89146,
      headTitleAr: 'الأمين العام لمجلس الوزراء المحترم',
      domain: 'cabinet.iq',
      website: 'www.cabinet.iq',
      isMinistry: false,
      directorates: [
        IraqiDirectorateSpec(
          id: 'com_affairs',
          nameAr: 'دائرة شؤون مجلس الوزراء',
          nameEn: 'Council of Ministers Affairs Department',
        ),
        IraqiDirectorateSpec(
          id: 'followup',
          nameAr: 'دائرة المتابعة والتنسيق الحكومي',
          nameEn: 'Government Follow-up and Coordination Department',
        ),
        IraqiDirectorateSpec(
          id: 'contracts',
          nameAr: 'دائرة العقود الحكومية',
          nameEn: 'Government Contracts Department',
        ),
        IraqiDirectorateSpec(
          id: 'advisors',
          nameAr: 'هيئة المستشارين',
          nameEn: 'Advisory Commission',
          headTitleAr: 'رئيس هيئة المستشارين',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'central_bank',
      nameAr: 'البنك المركزي العراقي',
      nameEn: 'Central Bank of Iraq',
      logoAsset: 'assets/logos/central_bank.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF9C5A24,
      accentColorValue: 0xFF4E342E,
      headTitleAr: 'السيد محافظ البنك المركزي العراقي المحترم',
      domain: 'cbi.iq',
      website: 'www.cbi.iq',
      isMinistry: false,
      directorates: [
        IraqiDirectorateSpec(
          id: 'banking_control',
          nameAr: 'دائرة الرقابة على المصارف والائتمان',
          nameEn: 'Banking and Credit Supervision Department',
        ),
        IraqiDirectorateSpec(
          id: 'payments',
          nameAr: 'دائرة المدفوعات',
          nameEn: 'Payments Department',
        ),
        IraqiDirectorateSpec(
          id: 'issuance',
          nameAr: 'دائرة الإصدار والخزائن',
          nameEn: 'Issuance and Vaults Department',
        ),
        IraqiDirectorateSpec(
          id: 'legal',
          nameAr: 'الدائرة القانونية',
          nameEn: 'Legal Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'integrity',
      nameAr: 'هيئة النزاهة الاتحادية',
      nameEn: 'Federal Commission of Integrity',
      logoAsset: 'assets/logos/integrity.png',
      hasDistinctLogo: true,
      primaryColorValue: 0xFF212121,
      accentColorValue: 0xFFC62828,
      headTitleAr: 'رئيس هيئة النزاهة الاتحادية المحترم',
      domain: 'nazaha.iq',
      website: 'www.nazaha.iq',
      isMinistry: false,
      directorates: [
        IraqiDirectorateSpec(
          id: 'investigations',
          nameAr: 'دائرة التحقيقات',
          nameEn: 'Investigations Department',
        ),
        IraqiDirectorateSpec(
          id: 'prevention',
          nameAr: 'دائرة الوقاية',
          nameEn: 'Prevention Department',
        ),
        IraqiDirectorateSpec(
          id: 'recovery',
          nameAr: 'دائرة الاسترداد',
          nameEn: 'Asset Recovery Department',
        ),
        IraqiDirectorateSpec(
          id: 'legal',
          nameAr: 'الدائرة القانونية',
          nameEn: 'Legal Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
    IraqiMinistrySpec(
      id: 'audit',
      nameAr: 'ديوان الرقابة المالية الاتحادي',
      nameEn: 'Federal Board of Supreme Audit',
      logoAsset: 'assets/logos/iraq_eagle.png',
      hasDistinctLogo: false,
      primaryColorValue: 0xFF1A237E,
      accentColorValue: 0xFFB89146,
      headTitleAr: 'رئيس ديوان الرقابة المالية الاتحادي المحترم',
      domain: 'fbsa.gov.iq',
      website: 'www.fbsa.gov.iq',
      isMinistry: false,
      directorates: [
        IraqiDirectorateSpec(
          id: 'ministries_audit',
          nameAr: 'دائرة رقابة الوزارات والهيئات',
          nameEn: 'Ministries and Entities Audit Department',
        ),
        IraqiDirectorateSpec(
          id: 'companies_audit',
          nameAr: 'دائرة رقابة الشركات العامة',
          nameEn: 'Public Companies Audit Department',
        ),
        IraqiDirectorateSpec(
          id: 'governorates_audit',
          nameAr: 'دائرة رقابة المحافظات',
          nameEn: 'Governorates Audit Department',
        ),
        IraqiDirectorateSpec(
          id: 'technical',
          nameAr: 'الدائرة الفنية والتدقيق',
          nameEn: 'Technical and Auditing Department',
        ),
        IraqiDirectorateSpec(
          id: 'admin_fin',
          nameAr: 'دائرة الإدارة والمالية',
          nameEn: 'Administration and Finance Department',
        ),
      ],
    ),
  ];

  static IraqiMinistrySpec? byId(String? id) {
    if (id == null) return null;
    for (final e in entities) {
      if (e.id == id) return e;
    }
    return null;
  }

  static List<IraqiMinistrySpec> get ministries =>
      entities.where((e) => e.isMinistry).toList(growable: false);

  /// Every bundled official logo, starting with the national coat of arms.
  static List<OfficialLogoEntry> officialLogos() {
    final list = <OfficialLogoEntry>[
      const OfficialLogoEntry(
        id: 'iraq_eagle',
        nameAr: 'شعار جمهورية العراق (النسر الجمهوري)',
        assetPath: nationalEagleAsset,
        colorValue: 0xFFB89146,
      ),
    ];
    for (final m in entities) {
      if (!m.hasDistinctLogo) continue;
      list.add(
        OfficialLogoEntry(
          id: m.id,
          nameAr: 'شعار ${m.nameAr}',
          assetPath: m.logoAsset,
          colorValue: m.primaryColorValue,
          ministryId: m.id,
        ),
      );
    }
    return list;
  }
}
