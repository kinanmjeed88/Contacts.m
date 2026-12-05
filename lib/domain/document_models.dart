import 'package:flutter/material.dart';
import '../core/constants.dart';

enum ElementType {
  text,
  image,
  shape,
  line,
  table,
  group,
  background,
}

enum ShapeKind {
  rectangle,
  roundedRect,
  oval,
  doubleFrame,
  ornateFrame,
  curvedBanner,
  emblemSeal,
}

enum DocTextAlign {
  right,
  center,
  left,
  justify,
}

enum TemplateMode {
  editable,
  referenceOverlay,
}

class DocTextStyle {
  final String fontFamily;
  final double fontSizeMm;
  final bool bold;
  final bool italic;
  final bool underline;
  final int colorValue;
  final DocTextAlign align;
  final bool isRtl;
  final double lineHeight;
  final double letterSpacing;

  const DocTextStyle({
    this.fontFamily = 'IBMPlexSansArabic',
    this.fontSizeMm = 4.5,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.colorValue = 0xFF000000,
    this.align = DocTextAlign.right,
    this.isRtl = true,
    this.lineHeight = 1.45,
    this.letterSpacing = 0.0,
  });

  Color get color => Color(colorValue);

  TextAlign get flutterTextAlign {
    switch (align) {
      case DocTextAlign.right:
        return TextAlign.right;
      case DocTextAlign.center:
        return TextAlign.center;
      case DocTextAlign.left:
        return TextAlign.left;
      case DocTextAlign.justify:
        return TextAlign.justify;
    }
  }

  DocTextStyle copyWith({
    String? fontFamily,
    double? fontSizeMm,
    bool? bold,
    bool? italic,
    bool? underline,
    int? colorValue,
    DocTextAlign? align,
    bool? isRtl,
    double? lineHeight,
    double? letterSpacing,
  }) {
    return DocTextStyle(
      fontFamily: fontFamily ?? this.fontFamily,
      fontSizeMm: fontSizeMm ?? this.fontSizeMm,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      colorValue: colorValue ?? this.colorValue,
      align: align ?? this.align,
      isRtl: isRtl ?? this.isRtl,
      lineHeight: lineHeight ?? this.lineHeight,
      letterSpacing: letterSpacing ?? this.letterSpacing,
    );
  }

  Map<String, dynamic> toJson() => {
        'fontFamily': fontFamily,
        'fontSizeMm': fontSizeMm,
        'bold': bold,
        'italic': italic,
        'underline': underline,
        'colorValue': colorValue,
        'align': align.name,
        'isRtl': isRtl,
        'lineHeight': lineHeight,
        'letterSpacing': letterSpacing,
      };

  factory DocTextStyle.fromJson(Map<String, dynamic> json) {
    return DocTextStyle(
      fontFamily: json['fontFamily'] as String? ?? 'ArabicSans',
      fontSizeMm: (json['fontSizeMm'] as num?)?.toDouble() ?? 4.5,
      bold: json['bold'] as bool? ?? false,
      italic: json['italic'] as bool? ?? false,
      underline: json['underline'] as bool? ?? false,
      colorValue: json['colorValue'] as int? ?? 0xFF000000,
      align: DocTextAlign.values.firstWhere(
        (e) => e.name == json['align'],
        orElse: () => DocTextAlign.right,
      ),
      isRtl: json['isRtl'] as bool? ?? true,
      lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.45,
      letterSpacing: (json['letterSpacing'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class DocElement {
  final String id;
  final String name;
  final ElementType type;
  final double x;
  final double y;
  final double width;
  final double height;
  final double rotation; // degrees
  final double opacity;
  final int zIndex;
  final bool visible;
  final bool locked;

  // Text properties
  final String text;
  final DocTextStyle textStyle;

  // Image / Asset properties
  final String? assetId;
  final String? imagePath;
  final bool isBundledAsset;

  // Shape / Line properties
  final ShapeKind shapeKind;
  final int fillColorValue;
  final int strokeColorValue;
  final double strokeWidthMm;
  final double cornerRadiusMm;

  // Table properties
  final int tableRows;
  final int tableCols;
  final List<List<String>> tableData;

  // Grouping & Semantic Official Field key
  final String? groupId;
  final String? fieldKey;
  final Map<String, dynamic> metadata;

  const DocElement({
    required this.id,
    required this.name,
    required this.type,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0.0,
    this.opacity = 1.0,
    this.zIndex = 0,
    this.visible = true,
    this.locked = false,
    this.text = '',
    this.textStyle = const DocTextStyle(),
    this.assetId,
    this.imagePath,
    this.isBundledAsset = false,
    this.shapeKind = ShapeKind.rectangle,
    this.fillColorValue = 0x00000000,
    this.strokeColorValue = 0xFF000000,
    this.strokeWidthMm = 0.4,
    this.cornerRadiusMm = 0.0,
    this.tableRows = 3,
    this.tableCols = 3,
    this.tableData = const [],
    this.groupId,
    this.fieldKey,
    this.metadata = const {},
  });

  Color get fillColor => Color(fillColorValue);
  Color get strokeColor => Color(strokeColorValue);

  Rect get boundsMm => Rect.fromLTWH(x, y, width, height);

  DocElement copyWith({
    String? id,
    String? name,
    ElementType? type,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    double? opacity,
    int? zIndex,
    bool? visible,
    bool? locked,
    String? text,
    DocTextStyle? textStyle,
    String? assetId,
    String? imagePath,
    bool? isBundledAsset,
    ShapeKind? shapeKind,
    int? fillColorValue,
    int? strokeColorValue,
    double? strokeWidthMm,
    double? cornerRadiusMm,
    int? tableRows,
    int? tableCols,
    List<List<String>>? tableData,
    String? groupId,
    bool clearGroupId = false,
    String? fieldKey,
    Map<String, dynamic>? metadata,
  }) {
    return DocElement(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      rotation: rotation ?? this.rotation,
      opacity: opacity ?? this.opacity,
      zIndex: zIndex ?? this.zIndex,
      visible: visible ?? this.visible,
      locked: locked ?? this.locked,
      text: text ?? this.text,
      textStyle: textStyle ?? this.textStyle,
      assetId: assetId ?? this.assetId,
      imagePath: imagePath ?? this.imagePath,
      isBundledAsset: isBundledAsset ?? this.isBundledAsset,
      shapeKind: shapeKind ?? this.shapeKind,
      fillColorValue: fillColorValue ?? this.fillColorValue,
      strokeColorValue: strokeColorValue ?? this.strokeColorValue,
      strokeWidthMm: strokeWidthMm ?? this.strokeWidthMm,
      cornerRadiusMm: cornerRadiusMm ?? this.cornerRadiusMm,
      tableRows: tableRows ?? this.tableRows,
      tableCols: tableCols ?? this.tableCols,
      tableData: tableData ?? this.tableData,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
      fieldKey: fieldKey ?? this.fieldKey,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'rotation': rotation,
        'opacity': opacity,
        'zIndex': zIndex,
        'visible': visible,
        'locked': locked,
        'text': text,
        'textStyle': textStyle.toJson(),
        'assetId': assetId,
        'imagePath': imagePath,
        'isBundledAsset': isBundledAsset,
        'shapeKind': shapeKind.name,
        'fillColorValue': fillColorValue,
        'strokeColorValue': strokeColorValue,
        'strokeWidthMm': strokeWidthMm,
        'cornerRadiusMm': cornerRadiusMm,
        'tableRows': tableRows,
        'tableCols': tableCols,
        'tableData': tableData,
        'groupId': groupId,
        'fieldKey': fieldKey,
        'metadata': metadata,
      };

  factory DocElement.fromJson(Map<String, dynamic> json) {
    final rawTable = json['tableData'] as List<dynamic>? ?? const [];
    final parsedTable = rawTable
        .map((row) =>
            (row as List<dynamic>).map((cell) => cell.toString()).toList())
        .toList();

    return DocElement(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'عنصر',
      type: ElementType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => ElementType.text,
      ),
      x: (json['x'] as num?)?.toDouble() ?? 0.0,
      y: (json['y'] as num?)?.toDouble() ?? 0.0,
      width: (json['width'] as num?)?.toDouble() ?? 40.0,
      height: (json['height'] as num?)?.toDouble() ?? 10.0,
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      zIndex: json['zIndex'] as int? ?? 0,
      visible: json['visible'] as bool? ?? true,
      locked: json['locked'] as bool? ?? false,
      text: json['text'] as String? ?? '',
      textStyle: json['textStyle'] != null
          ? DocTextStyle.fromJson(json['textStyle'] as Map<String, dynamic>)
          : const DocTextStyle(),
      assetId: json['assetId'] as String?,
      imagePath: json['imagePath'] as String?,
      isBundledAsset: json['isBundledAsset'] as bool? ?? false,
      shapeKind: ShapeKind.values.firstWhere(
        (e) => e.name == json['shapeKind'],
        orElse: () => ShapeKind.rectangle,
      ),
      fillColorValue: json['fillColorValue'] as int? ?? 0x00000000,
      strokeColorValue: json['strokeColorValue'] as int? ?? 0xFF000000,
      strokeWidthMm: (json['strokeWidthMm'] as num?)?.toDouble() ?? 0.4,
      cornerRadiusMm: (json['cornerRadiusMm'] as num?)?.toDouble() ?? 0.0,
      tableRows: json['tableRows'] as int? ?? 3,
      tableCols: json['tableCols'] as int? ?? 3,
      tableData: parsedTable,
      groupId: json['groupId'] as String?,
      fieldKey: json['fieldKey'] as String?,
      metadata: (json['metadata'] as Map<String, dynamic>?) ?? const {},
    );
  }
}

class DocPage {
  final String id;
  final String name;
  final double widthMm;
  final double heightMm;
  final int backgroundColorValue;
  final String? referenceImagePath;
  final bool referenceIsBundled;
  final double referenceOpacity;
  final bool showReferenceOverlay;
  final double marginTopMm;
  final double marginBottomMm;
  final double marginLeftMm;
  final double marginRightMm;
  final List<DocElement> elements;

  const DocPage({
    required this.id,
    this.name = 'صفحة 1',
    this.widthMm = AppConstants.a4WidthMm,
    this.heightMm = AppConstants.a4HeightMm,
    this.backgroundColorValue = 0xFFFFFFFF,
    this.referenceImagePath,
    this.referenceIsBundled = false,
    this.referenceOpacity = 0.35,
    this.showReferenceOverlay = false,
    this.marginTopMm = 12.0,
    this.marginBottomMm = 12.0,
    this.marginLeftMm = 12.0,
    this.marginRightMm = 12.0,
    this.elements = const [],
  });

  Color get backgroundColor => Color(backgroundColorValue);
  bool get isLandscape => widthMm > heightMm;

  List<DocElement> get sortedElements {
    final copy = List<DocElement>.from(elements);
    copy.sort((a, b) => a.zIndex.compareTo(b.zIndex));
    return copy;
  }

  DocPage copyWith({
    String? id,
    String? name,
    double? widthMm,
    double? heightMm,
    int? backgroundColorValue,
    String? referenceImagePath,
    bool clearReferenceImage = false,
    bool? referenceIsBundled,
    double? referenceOpacity,
    bool? showReferenceOverlay,
    double? marginTopMm,
    double? marginBottomMm,
    double? marginLeftMm,
    double? marginRightMm,
    List<DocElement>? elements,
  }) {
    return DocPage(
      id: id ?? this.id,
      name: name ?? this.name,
      widthMm: widthMm ?? this.widthMm,
      heightMm: heightMm ?? this.heightMm,
      backgroundColorValue: backgroundColorValue ?? this.backgroundColorValue,
      referenceImagePath: clearReferenceImage
          ? null
          : (referenceImagePath ?? this.referenceImagePath),
      referenceIsBundled: referenceIsBundled ?? this.referenceIsBundled,
      referenceOpacity: referenceOpacity ?? this.referenceOpacity,
      showReferenceOverlay: showReferenceOverlay ?? this.showReferenceOverlay,
      marginTopMm: marginTopMm ?? this.marginTopMm,
      marginBottomMm: marginBottomMm ?? this.marginBottomMm,
      marginLeftMm: marginLeftMm ?? this.marginLeftMm,
      marginRightMm: marginRightMm ?? this.marginRightMm,
      elements: elements ?? this.elements,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'widthMm': widthMm,
        'heightMm': heightMm,
        'backgroundColorValue': backgroundColorValue,
        'referenceImagePath': referenceImagePath,
        'referenceIsBundled': referenceIsBundled,
        'referenceOpacity': referenceOpacity,
        'showReferenceOverlay': showReferenceOverlay,
        'marginTopMm': marginTopMm,
        'marginBottomMm': marginBottomMm,
        'marginLeftMm': marginLeftMm,
        'marginRightMm': marginRightMm,
        'elements': elements.map((e) => e.toJson()).toList(),
      };

  factory DocPage.fromJson(Map<String, dynamic> json) {
    final rawElements = json['elements'] as List<dynamic>? ?? const [];
    return DocPage(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'صفحة',
      widthMm: (json['widthMm'] as num?)?.toDouble() ?? AppConstants.a4WidthMm,
      heightMm:
          (json['heightMm'] as num?)?.toDouble() ?? AppConstants.a4HeightMm,
      backgroundColorValue: json['backgroundColorValue'] as int? ?? 0xFFFFFFFF,
      referenceImagePath: json['referenceImagePath'] as String?,
      referenceIsBundled: json['referenceIsBundled'] as bool? ?? false,
      referenceOpacity: (json['referenceOpacity'] as num?)?.toDouble() ?? 0.35,
      showReferenceOverlay: json['showReferenceOverlay'] as bool? ?? false,
      marginTopMm: (json['marginTopMm'] as num?)?.toDouble() ?? 12.0,
      marginBottomMm: (json['marginBottomMm'] as num?)?.toDouble() ?? 12.0,
      marginLeftMm: (json['marginLeftMm'] as num?)?.toDouble() ?? 12.0,
      marginRightMm: (json['marginRightMm'] as num?)?.toDouble() ?? 12.0,
      elements: rawElements
          .map((e) => DocElement.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class OfficialDocument {
  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String documentType;
  final String? templateId;
  final List<DocPage> pages;
  final int exportDpi;
  final int jpegQuality;
  final Map<String, dynamic> metadata;

  const OfficialDocument({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.documentType = 'كتاب رسمي',
    this.templateId,
    required this.pages,
    this.exportDpi = 200,
    this.jpegQuality = 92,
    this.metadata = const {},
  });

  OfficialDocument copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? documentType,
    String? templateId,
    List<DocPage>? pages,
    int? exportDpi,
    int? jpegQuality,
    Map<String, dynamic>? metadata,
  }) {
    return OfficialDocument(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      documentType: documentType ?? this.documentType,
      templateId: templateId ?? this.templateId,
      pages: pages ?? this.pages,
      exportDpi: exportDpi ?? this.exportDpi,
      jpegQuality: jpegQuality ?? this.jpegQuality,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': 1,
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'documentType': documentType,
        'templateId': templateId,
        'pages': pages.map((p) => p.toJson()).toList(),
        'exportDpi': exportDpi,
        'jpegQuality': jpegQuality,
        'metadata': metadata,
      };

  factory OfficialDocument.fromJson(Map<String, dynamic> json) {
    final rawPages = json['pages'] as List<dynamic>? ?? const [];
    return OfficialDocument(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'كتاب رسمي بدون عنوان',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      documentType: json['documentType'] as String? ?? 'كتاب رسمي',
      templateId: json['templateId'] as String?,
      pages: rawPages
          .map((p) => DocPage.fromJson(p as Map<String, dynamic>))
          .toList(),
      exportDpi: json['exportDpi'] as int? ?? 200,
      jpegQuality: json['jpegQuality'] as int? ?? 92,
      metadata: (json['metadata'] as Map<String, dynamic>?) ?? const {},
    );
  }
}

class OfficialTemplate {
  final String id;
  final String name;
  final String category;
  final String description;
  final String? referenceImageAsset;
  final bool isBuiltIn;
  final bool isDefault;
  final TemplateMode mode;
  final OfficialDocument document;

  const OfficialTemplate({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    this.referenceImageAsset,
    this.isBuiltIn = false,
    this.isDefault = false,
    this.mode = TemplateMode.editable,
    required this.document,
  });

  OfficialTemplate copyWith({
    String? id,
    String? name,
    String? category,
    String? description,
    String? referenceImageAsset,
    bool? isBuiltIn,
    bool? isDefault,
    TemplateMode? mode,
    OfficialDocument? document,
  }) {
    return OfficialTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
      referenceImageAsset: referenceImageAsset ?? this.referenceImageAsset,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      isDefault: isDefault ?? this.isDefault,
      mode: mode ?? this.mode,
      document: document ?? this.document,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'description': description,
        'referenceImageAsset': referenceImageAsset,
        'isBuiltIn': isBuiltIn,
        'isDefault': isDefault,
        'mode': mode.name,
        'document': document.toJson(),
      };

  factory OfficialTemplate.fromJson(Map<String, dynamic> json) {
    return OfficialTemplate(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String? ?? 'عام',
      description: json['description'] as String? ?? '',
      referenceImageAsset: json['referenceImageAsset'] as String?,
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
      isDefault: json['isDefault'] as bool? ?? false,
      mode: TemplateMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => TemplateMode.editable,
      ),
      document:
          OfficialDocument.fromJson(json['document'] as Map<String, dynamic>),
    );
  }
}

class AssetItem {
  final String id;
  final String name;
  final String category; // شعارات، أختام، تواقيع، صور، ترويسات
  final String filePath;
  final bool isBundled;
  final DateTime createdAt;

  const AssetItem({
    required this.id,
    required this.name,
    required this.category,
    required this.filePath,
    this.isBundled = false,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'filePath': filePath,
        'isBundled': isBundled,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AssetItem.fromJson(Map<String, dynamic> json) {
    return AssetItem(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String? ?? 'صور',
      filePath: json['filePath'] as String,
      isBundled: json['isBundled'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
