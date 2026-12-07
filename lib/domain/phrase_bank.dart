import '../core/arabic_text.dart';
import 'smart_fields.dart';

/// Category of ready-made official correspondence phrases.
enum PhraseCategory {
  greetings,
  references,
  requests,
  approvals,
  gratitude,
  urgency,
  closings,
  addressee,
  cc,
  custom,
}

extension PhraseCategoryInfo on PhraseCategory {
  String get labelAr {
    switch (this) {
      case PhraseCategory.greetings:
        return 'التحيات';
      case PhraseCategory.references:
        return 'الإشارة والتأييد';
      case PhraseCategory.requests:
        return 'الطلبات والإجراءات';
      case PhraseCategory.approvals:
        return 'الموافقات والتوجيهات';
      case PhraseCategory.gratitude:
        return 'الشكر والتقدير';
      case PhraseCategory.urgency:
        return 'الاستعجال والمتابعة';
      case PhraseCategory.closings:
        return 'الخواتيم';
      case PhraseCategory.addressee:
        return 'المخاطبات والألقاب';
      case PhraseCategory.cc:
        return 'النسخ';
      case PhraseCategory.custom:
        return 'عباراتي المحفوظة';
    }
  }

  SmartFieldId? get suggestedField {
    switch (this) {
      case PhraseCategory.greetings:
        return SmartFieldId.greeting;
      case PhraseCategory.references:
      case PhraseCategory.requests:
      case PhraseCategory.approvals:
      case PhraseCategory.gratitude:
      case PhraseCategory.urgency:
        return SmartFieldId.body;
      case PhraseCategory.closings:
        return SmartFieldId.closing;
      case PhraseCategory.addressee:
        return SmartFieldId.addressee;
      case PhraseCategory.cc:
        return SmartFieldId.cc;
      case PhraseCategory.custom:
        return null;
    }
  }
}

class PhraseItem {
  final String id;
  final PhraseCategory category;
  final String title;
  final String text;
  final bool isCustom;
  final SmartFieldId? targetField;

  const PhraseItem({
    required this.id,
    required this.category,
    required this.title,
    required this.text,
    this.isCustom = false,
    this.targetField,
  });

  SmartFieldId? get effectiveTargetField => targetField ?? category.suggestedField;

  PhraseItem copyWith({
    String? id,
    PhraseCategory? category,
    String? title,
    String? text,
    bool? isCustom,
    SmartFieldId? targetField,
    bool clearTargetField = false,
  }) {
    return PhraseItem(
      id: id ?? this.id,
      category: category ?? this.category,
      title: title ?? this.title,
      text: text ?? this.text,
      isCustom: isCustom ?? this.isCustom,
      targetField:
          clearTargetField ? null : (targetField ?? this.targetField),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.name,
        'title': title,
        'text': text,
        'targetField': targetField?.name,
      };

  factory PhraseItem.fromJson(Map<String, dynamic> json) {
    return PhraseItem(
      id: json['id'] as String,
      category: PhraseCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => PhraseCategory.custom,
      ),
      title: json['title'] as String? ?? 'عبارة محفوظة',
      text: json['text'] as String? ?? '',
      isCustom: true,
      targetField: SmartFieldId.values.cast<SmartFieldId?>().firstWhere(
            (f) => f?.name == json['targetField'],
            orElse: () => null,
          ),
    );
  }
}

/// Curated catalog of Iraqi official correspondence phrases plus user phrases.
class PhraseBank {
  PhraseBank._();

  static const List<PhraseItem> builtIn = [
    // Greetings
    PhraseItem(
      id: 'g_1',
      category: PhraseCategory.greetings,
      title: 'تحية رسمية معيارية',
      text: 'تحية طيبة وبعد،',
    ),
    PhraseItem(
      id: 'g_2',
      category: PhraseCategory.greetings,
      title: 'تحية رسمية موسعة',
      text: 'تحية طيبة وأطيب الأماني،',
    ),
    PhraseItem(
      id: 'g_3',
      category: PhraseCategory.greetings,
      title: 'تحية إسلامية رسمية',
      text: 'السلام عليكم ورحمة الله وبركاته ... تحية طيبة وبعد،',
    ),
    // References
    PhraseItem(
      id: 'r_1',
      category: PhraseCategory.references,
      title: 'إشارة إلى كتاب وارد',
      text:
          'إشارةً إلى كتابكم ذي العدد ({{number}}) والمؤرخ في ({{date}}) بشأن الموضوع أعلاه، ',
    ),
    PhraseItem(
      id: 'r_2',
      category: PhraseCategory.references,
      title: 'تأييداً لكتاب سابق',
      text: 'تأييداً لكتابنا ذي العدد ({{number}}) والمؤرخ في ({{date}})، ',
    ),
    PhraseItem(
      id: 'r_3',
      category: PhraseCategory.references,
      title: 'استناداً إلى ضوابط وتعليمات',
      text:
          'استناداً إلى أحكام القوانين والتعليمات النافذة وضوابط العمل الإداري، ',
    ),
    PhraseItem(
      id: 'r_4',
      category: PhraseCategory.references,
      title: 'إلحاقاً بكتاب سابق',
      text: 'إلحاقاً بكتابنا المرقم أعلاه، نرفق لكم طياً ما يلي: ',
    ),
    PhraseItem(
      id: 'r_5',
      category: PhraseCategory.references,
      title: 'عملاً بمبدأ التعاون المشترك',
      text: 'عملاً بمبدأ التعاون المشترك وتنسيق الجهود بين دوائر الدولة، ',
    ),
    // Requests
    PhraseItem(
      id: 'q_1',
      category: PhraseCategory.requests,
      title: 'طلب اطلاع وإنجاز',
      text:
          'يرجى التفضل بالاطلاع وإنجاز ما يلزم وفق الضوابط والتعليمات النافذة، وموافاتنا بإجراءاتكم ضمن المدة المحددة ... مع التقدير.',
      targetField: SmartFieldId.bodyOutro,
    ),
    PhraseItem(
      id: 'q_2',
      category: PhraseCategory.requests,
      title: 'إرفاق مستندات للتدقيق',
      text:
          'نرفق لكم طياً المستمسكات والوثائق المؤيدة للموضوع أعلاه، للتفضل بالتدقيق وإبداء الرأي وفق الأصول الإدارية ... مع التقدير.',
    ),
    PhraseItem(
      id: 'q_3',
      category: PhraseCategory.requests,
      title: 'طلب موافاة بالإجراءات',
      text:
          'نرجو التفضل بموافاتنا بالإجراءات المتخذة والبيانات المطلوبة في موعد أقصاه خمسة عشر يوماً من تاريخ تسلم الكتاب، لغرض استكمال اللازم ... مع التقدير.',
      targetField: SmartFieldId.bodyOutro,
    ),
    PhraseItem(
      id: 'q_4',
      category: PhraseCategory.requests,
      title: 'إحالة إلى جهة مختصة',
      text:
          'نحيل إليكم الموضوع أعلاه مع كتاب الجهة ذات العلاقة، للتفضل باتخاذ ما يلزم أصولياً بما يقع ضمن صلاحياتكم واختصاصكم ... مع التقدير.',
    ),
    PhraseItem(
      id: 'q_5',
      category: PhraseCategory.requests,
      title: 'طلب تزويد بيانات',
      text:
          'يرجى التفضل بتزويدنا بالبيانات والإحصائيات المحدثة وفق الجدول المرفق طياً، معتمدةً ومصدقةً من قبل الجهة المختصة لديكم ... مع التقدير.',
    ),
    PhraseItem(
      id: 'q_6',
      category: PhraseCategory.requests,
      title: 'طلب تسمية ممثل',
      text:
          'يرجى التفضل بتسمية ممثل عن تشكيلكم لا تقل درجته الوظيفية عن مدير قسم لحضور الاجتماع المقرر عقده بهذا الشأن، معززاً بالمعلومات والمستمسكات ذات الصلة ... مع التقدير.',
    ),
    PhraseItem(
      id: 'q_7',
      category: PhraseCategory.requests,
      title: 'طلب تدقيق قانوني',
      text:
          'يرجى التفضل بتدقيق الصيغة من الناحية القانونية والإدارية وبيان الرأي قبل المباشرة بالإجراءات اللاحقة ... مع التقدير.',
    ),
    // Approvals
    PhraseItem(
      id: 'a_1',
      category: PhraseCategory.approvals,
      title: 'منح الموافقة الأصولية',
      text:
          'حصلت الموافقة على الموضوع المشار إليه أعلاه وفق الضوابط والتعليمات النافذة، على أن تتحمل جهتكم المسؤولية القانونية والإدارية المترتبة على التنفيذ ... مع التقدير.',
    ),
    PhraseItem(
      id: 'a_2',
      category: PhraseCategory.approvals,
      title: 'الموافقة المبدئية',
      text:
          'لا مانع لدينا من المباشرة بالإجراءات الأولية للموضوع أعلاه من الناحية الفنية، شريطة استيفاء كافة الموافقات الأصولية من الجهات ذات العلاقة ... مع التقدير.',
    ),
    PhraseItem(
      id: 'a_3',
      category: PhraseCategory.approvals,
      title: 'توجيه إداري للتنفيذ',
      text:
          'تقرر ما يلي: المباشرة الفورية بالإجراءات اللازمة لتنفيذ ما جاء في الموضوع أعلاه، وعلى الجهات المعنية متابعة التنفيذ ورفع تقرير دوري بالنتائج إلى هذه الدائرة.',
    ),
    PhraseItem(
      id: 'a_4',
      category: PhraseCategory.approvals,
      title: 'عدم ممانعة مشروطة',
      text:
          'بعد التدقيق والاطلاع، نبدي عدم الممانعة من المضي بالموضوع وفق الضوابط المبيّنة في الكتاب المرفق، مع الالتزام التام بالتعليمات المالية والإدارية النافذة ... مع التقدير.',
    ),
    PhraseItem(
      id: 'a_5',
      category: PhraseCategory.approvals,
      title: 'أمر إداري بالتكليف',
      text: 'تقرر تكليف المذكور أدناه بالمهام المبينة تفصيلاً أدناه، اعتباراً من تاريخ صدور هذا الأمر، ويذكر هذا الأمر إلى المعنيين لتنفيذ أحكامه كلٌّ فيما يخصه.',
    ),
    // Gratitude
    PhraseItem(
      id: 't_1',
      category: PhraseCategory.gratitude,
      title: 'شكر وتثمين الجهود',
      text:
          'نشكر لكم جهودكم المخلصة وتعاونكم المستمر في إنجاز الأعمال الموكلة إليكم، مثمنين حرصكم على دقة الأداء وسرعة الإنجاز ... مع التقدير.',
    ),
    PhraseItem(
      id: 't_2',
      category: PhraseCategory.gratitude,
      title: 'كتاب شكر وتقدير',
      text:
          'يسرنا أن نتقدم إليكم بجزيل الشكر وعظيم الامتنان على الجهود الاستثنائية التي بذلتموها في إنجاح الفعالية أعلاه، متمنين لكم دوام الموفقية والنجاح خدمةً لمسيرة العمل.',
    ),
    // Urgency
    PhraseItem(
      id: 'u_1',
      category: PhraseCategory.urgency,
      title: 'عاجل جداً',
      text:
          'نظراً للأهمية القصوى واستعجال الموضوع، يرجى إدامة السرعة في الإنجاز وموافاتنا بالنتيجة خلال مدة لا تتجاوز ثلاثة أيام عمل من تاريخه ... مع التقدير.',
      targetField: SmartFieldId.bodyOutro,
    ),
    PhraseItem(
      id: 'u_2',
      category: PhraseCategory.urgency,
      title: 'متابعة وتذكير',
      text:
          'على الرغم من مرور المدة المحددة على كتابنا السابق دون ورود الإجابة، نؤكد عليكم ضرورة الإسراع بموافاتنا بالمطلوب تفادياً لأي تأخير في الإجراءات ... مع التقدير.',
    ),
    PhraseItem(
      id: 'u_3',
      category: PhraseCategory.urgency,
      title: 'تأكيد الالتزام بالسقوف الزمنية',
      text:
          'نؤكد ضرورة الالتزام التام بالسقوف الزمنية المحددة وعدم تجاوزها، وتحميل الجهة المقصرة المسؤولية الإدارية عن أي تأخير ... مع التقدير.',
      targetField: SmartFieldId.bodyOutro,
    ),
    // Closings
    PhraseItem(
      id: 'c_1',
      category: PhraseCategory.closings,
      title: 'خاتمة رسمية معيارية',
      text: 'وتفضلوا بقبول فائق الاحترام والتقدير ...',
    ),
    PhraseItem(
      id: 'c_2',
      category: PhraseCategory.closings,
      title: 'مع الشكر والتقدير',
      text: 'مع فائق التقدير والاحترام ...',
    ),
    PhraseItem(
      id: 'c_3',
      category: PhraseCategory.closings,
      title: 'شاكرين تعاونكم',
      text: 'شاكرين تعاونكم معنا ... وتفضلوا بقبول فائق الاحترام والتقدير.',
    ),
    PhraseItem(
      id: 'c_4',
      category: PhraseCategory.closings,
      title: 'وتفضلوا بالقبول',
      text: 'هذا وللتفضل بالاطلاع ... مع فائق الاحترام والتقدير.',
    ),
    // Addressee
    PhraseItem(
      id: 'd_1',
      category: PhraseCategory.addressee,
      title: 'الوزارات والجهات غير المرتبطة',
      text: 'الوزارات والجهات غير المرتبطة بوزارة كافة / المحترمون',
    ),
    PhraseItem(
      id: 'd_2',
      category: PhraseCategory.addressee,
      title: 'المحافظات كافة',
      text: 'المحافظون / المحافظات كافة / المحترمون',
    ),
    PhraseItem(
      id: 'd_3',
      category: PhraseCategory.addressee,
      title: 'مخاطبة وزير',
      text: 'السيد وزير {{directorate}} / المحترم',
    ),
    PhraseItem(
      id: 'd_4',
      category: PhraseCategory.addressee,
      title: 'مديريات التربية',
      text: 'المديريات العامة للتربية في المحافظات كافة / المحترمون',
    ),
    // CC
    PhraseItem(
      id: 'cc_1',
      category: PhraseCategory.cc,
      title: 'مكتب الوزير',
      text: 'مكتب الوزير / للتفضل بالاطلاع ... مع التقدير.',
    ),
    PhraseItem(
      id: 'cc_2',
      category: PhraseCategory.cc,
      title: 'الدائرة القانونية',
      text: 'الدائرة القانونية / للتفضل بالتدقيق ... مع التقدير.',
    ),
    PhraseItem(
      id: 'cc_3',
      category: PhraseCategory.cc,
      title: 'الأضبارة العامة',
      text: 'قسم الأرشيف / الأضبارة العامة / للحفظ.',
    ),
    PhraseItem(
      id: 'cc_4',
      category: PhraseCategory.cc,
      title: 'دائرة التدقيق الداخلي',
      text: 'دائرة التدقيق الداخلي / للعلم والمتابعة ... مع التقدير.',
    ),
  ];

  /// Normalizes Arabic text for search (strips diacritics/tatweel and unifies
  /// alef/ta marbuta/ya forms so searching finds phrases reliably).
  static String normalizeForSearch(String input) =>
      ArabicTextNormalizer.normalize(input).trim();

  static List<PhraseItem> filter({
    required List<PhraseItem> customPhrases,
    String query = '',
    PhraseCategory? category,
    Iterable<String> favoriteIds = const [],
    bool favoritesOnly = false,
  }) {
    final favorites = favoriteIds.toSet();
    final all = [...customPhrases, ...builtIn];
    final q = normalizeForSearch(query);
    return all.where((item) {
      if (favoritesOnly && !favorites.contains(item.id)) return false;
      if (category != null &&
          item.category != category &&
          !(item.isCustom && category == PhraseCategory.custom)) {
        return false;
      }
      if (q.isEmpty) return true;
      return normalizeForSearch(item.title).contains(q) ||
          normalizeForSearch(item.text).contains(q);
    }).toList();
  }
}
