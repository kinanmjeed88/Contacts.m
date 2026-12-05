import 'package:flutter/material.dart';
import '../core/constants.dart';

enum ElementType {
  text,
  image,
  shape,
  line,
  table,
  frame,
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

/// The ten decorative official frames available from the frame gallery.
///
/// Frames are stored as [ElementType.frame] elements so that their stroke
/// thickness, inner gap and colours survive arbitrary free-form resizing.
enum FrameKind {
  doubleLine,
  ornateCorners,
  roundedSoft,
  goldDouble,
  georgian,
  dhaka,
  scallops,
  ribbonCorners,
  guilloche,
  minimalThin,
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

/// Soft drop shadow levels used by decorative frames.
enum FrameShadow {
  none,
  soft,
  raised,
}

/// How an export should be delivered to the user.
///
/// * [saveAs] uses the native operating-system save dialog (Android SAF /
///   Windows / Linux), which is the only flow the user explicitly perceives
///   as "saving a file".
/// * [downloads] writes silently inside `<Downloads>/KutubOfficialStudio`.
enum ExportPlacement {
  saveAs,
  downloads,
}

class DocTextStyle {
  final String fontFamily;
  final double fontSizeMm;
  final bool bold;
  final bool italic;
  final bool underline;
  final int colorValue;
  /// ARGB fill drawn behind the text within the element bounds (0 = none).
  final int backgroundColorValue;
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
    this.backgroundColorValue = 0x00000000,
    this.align = DocTextAlign.right,
    this.isRtl = true,
    this.lineHeight = 1.45,
    this.letterSpacing = 0.0,
  });

  Color get color => Color(colorValue);
  Color get backgroundColor => Color(backgroundColorValue);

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
    int? backgroundColorValue,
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
      backgroundColorValue: backgroundColorValue ?? this.backgroundColorValue,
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
        'backgroundColorValue': backgroundColorValue,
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
      backgroundColorValue: json['backgroundColorValue'] as int? ?? 0x00000000,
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

  // Frame properties
  final FrameKind frameKind;
  /// Gap between the outer stroke and the inner decorative line, in mm.
  final double frameInnerGapMm;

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
  /// Relative column width factors; empty list keeps equal columns.
  final List<double> tableColWidths;
  /// Relative row height factors; empty list keeps equal rows.
  final List<double> tableRowHeights;
  /// Horizontal padding inside each table cell, in millimetres.
  final double cellPaddingMm;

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
    this.frameKind = FrameKind.doubleLine,
    this.frameInnerGapMm = 2.2,
    this.shapeKind = ShapeKind.rectangle,
    this.fillColorValue = 0x00000000,
    this.strokeColorValue = 0xFF000000,
    this.strokeWidthMm = 0.4,
    this.cornerRadiusMm = 0.0,
    this.tableRows = 3,
    this.tableCols = 3,
    this.tableData = const [],
    this.tableColWidths = const [],
    this.tableRowHeights = const [],
    this.cellPaddingMm = 1.4,
    this.groupId,
    this.fieldKey,
    this.metadata = const {},
  });

  Color get fillColor => Color(fillColorValue);
  Color get strokeColor => Color(strokeColorValue);

  Rect get boundsMm => Rect.fromLTWH(x, y, width, height);

  /// Clamped table geometry used by the renderer, the editor overlay and the
  /// table layout maths. Keeping the clamps here guarantees the live canvas and
  /// the exported PDF/PNG stay pixel-identical.
  int get safeTableCols => tableCols.clamp(1, 20);
  int get safeTableRows => tableRows.clamp(1, 60);

  /// Returns the text stored at [row],[col] or an empty string.
  String tableCellText(int row, int col) {
    if (row < 0 || row >= tableData.length) return '';
    final r = tableData[row];
    if (col < 0 || col >= r.length) return '';
    return r[col];
  }

  /// Effective column widths in mm (fills missing factors with 1.0 and scales
  /// the factors so that they always sum to [width]).
  List<double> effectiveTableColWidthsMm() {
    final cols = safeTableCols;
    final factors = List<double>.generate(
      cols,
      (c) => c < tableColWidths.length && tableColWidths[c] > 0
          ? tableColWidths[c]
          : 1.0,
    );
    final sum = factors.fold<double>(0, (a, b) => a + b);
    return [for (final f in factors) width * f / sum];
  }

  /// Effective row heights in mm (scaled so they always sum to [height]).
  List<double> effectiveTableRowHeightsMm() {
    final rows = safeTableRows;
    final factors = List<double>.generate(
      rows,
      (r) => r < tableRowHeights.length && tableRowHeights[r] > 0
          ? tableRowHeights[r]
          : 1.0,
    );
    final sum = factors.fold<double>(0, (a, b) => a + b);
    return [for (final f in factors) height * f / sum];
  }

  /// Geometry of a table cell in page millimetres.
  Rect tableCellRectMm(int row, int col) {
    final widths = effectiveTableColWidthsMm();
    final heights = effectiveTableRowHeightsMm();
    final r = row.clamp(0, effectiveTableRowHeightsMm().length - 1);
    final c = col.clamp(0, effectiveTableColWidthsMm().length - 1);
    var dx = 0.0;
    for (var i = 0; i < c; i++) {
      dx += widths[i];
    }
    var dy = 0.0;
    for (var i = 0; i < r; i++) {
      dy += heights[i];
    }
    return Rect.fromLTWH(x + dx, y + dy, widths[c], heights[r]);
  }

  /// Number of wrapped text lines a table cell needs at its current width.
  int tableCellLineCount(int row, int col, {double? pxPerMmOverride}) {
    final pxPerMm = pxPerMmOverride ?? 3.2;
    final rect = tableCellRectMm(row, col);
    final availWidthPx =
        (rect.width * pxPerMm) - 2 * cellPaddingMm * pxPerMm;
    final painter = TextPainter(
      text: TextSpan(
        text: tableCellText(row, col).isEmpty ? ' ' : tableCellText(row, col),
        style: TextStyle(
          fontFamily: textStyle.fontFamily,
          fontSize: tableFontSizeMm * pxPerMm,
          fontWeight: row == 0 ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    );
    painter.layout(maxWidth: availWidthPx.clamp(8.0, 4000.0));
    final lineHeightPx = tableFontSizeMm * pxPerMm * 1.35;
    final lines =
        lineHeightPx < 1 ? 1 : (painter.height / lineHeightPx).ceil().clamp(1, 40);
    return lines;
  }

  /// Font size used for table cells (mm).
  double get tableFontSizeMm =>
      textStyle.fontSizeMm > 0 ? textStyle.fontSizeMm : 3.4;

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
    FrameKind? frameKind,
    double? frameInnerGapMm,
    ShapeKind? shapeKind,
    int? fillColorValue,
    int? strokeColorValue,
    double? strokeWidthMm,
    double? cornerRadiusMm,
    int? tableRows,
    int? tableCols,
    List<List<String>>? tableData,
    List<double>? tableColWidths,
    List<double>? tableRowHeights,
    double? cellPaddingMm,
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
      frameKind: frameKind ?? this.frameKind,
      frameInnerGapMm: frameInnerGapMm ?? this.frameInnerGapMm,
      shapeKind: shapeKind ?? this.shapeKind,
      fillColorValue: fillColorValue ?? this.fillColorValue,
      strokeColorValue: strokeColorValue ?? this.strokeColorValue,
      strokeWidthMm: strokeWidthMm ?? this.strokeWidthMm,
      cornerRadiusMm: cornerRadiusMm ?? this.cornerRadiusMm,
      tableRows: tableRows ?? this.tableRows,
      tableCols: tableCols ?? this.tableCols,
      tableData: tableData ?? this.tableData,
      tableColWidths: tableColWidths ?? this.tableColWidths,
      tableRowHeights: tableRowHeights ?? this.tableRowHeights,
      cellPaddingMm: cellPaddingMm ?? this.cellPaddingMm,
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
        'frameKind': frameKind.name,
        'frameInnerGapMm': frameInnerGapMm,
        'shapeKind': shapeKind.name,
        'fillColorValue': fillColorValue,
        'strokeColorValue': strokeColorValue,
        'strokeWidthMm': strokeWidthMm,
        'cornerRadiusMm': cornerRadiusMm,
        'tableRows': tableRows,
        'tableCols': tableCols,
        'tableData': tableData,
        'tableColWidths': tableColWidths,
        'tableRowHeights': tableRowHeights,
        'cellPaddingMm': cellPaddingMm,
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
      frameKind: FrameKind.values.firstWhere(
        (e) => e.name == json['frameKind'],
        orElse: () => FrameKind.doubleLine,
      ),
      frameInnerGapMm: (json['frameInnerGapMm'] as num?)?.toDouble() ?? 2.2,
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
      tableColWidths: (json['tableColWidths'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          const [],
      tableRowHeights: (json['tableRowHeights'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          const [],
      cellPaddingMm:
          (json['cellPaddingMm'] as num?)?.toDouble() ?? 1.4,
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
  /// Delivery mode preselected inside the export dialog.
  final ExportPlacement exportPlacement;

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
    this.exportPlacement = ExportPlacement.saveAs,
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
    ExportPlacement? exportPlacement,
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
      exportPlacement: exportPlacement ?? this.exportPlacement,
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
        'exportPlacement': exportPlacement.name,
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
      exportPlacement: ExportPlacement.values.firstWhere(
        (e) => e.name == json['exportPlacement'],
        orElse: () => ExportPlacement.saveAs,
      ),
    );
  }
}

/// Official letter families used to classify templates across ministries.
enum OfficialLetterKind {
  outgoing,
  administrativeOrder,
  circular,
  internalMemo,
  directorateOutgoing,
  directorateOrder,
  tabularForm,
  general,
}

extension OfficialLetterKindLabel on OfficialLetterKind {
  String get labelAr {
    switch (this) {
      case OfficialLetterKind.outgoing:
        return 'كتاب رسمي صادر';
      case OfficialLetterKind.administrativeOrder:
        return 'أمر إداري';
      case OfficialLetterKind.circular:
        return 'إعمام رسمي';
      case OfficialLetterKind.internalMemo:
        return 'مخاطبة داخلية';
      case OfficialLetterKind.directorateOutgoing:
        return 'كتاب دائرة تابعة';
      case OfficialLetterKind.directorateOrder:
        return 'أمر / مخاطبة دائرة';
      case OfficialLetterKind.tabularForm:
        return 'نموذج جدولي';
      case OfficialLetterKind.general:
        return 'نموذج رسمي';
    }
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

  /// Optional ministry/entity classification (e.g. `education`, `finance`).
  final String? ministryId;

  /// Display name of the parent ministry/entity used for grouping in the UI.
  final String? ministryNameAr;

  /// Official letter family (outgoing, administrative order, circular, ...).
  final OfficialLetterKind letterKind;

  /// Affiliated directorate/department name when this is a directorate letter.
  final String? directorateName;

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
    this.ministryId,
    this.ministryNameAr,
    this.letterKind = OfficialLetterKind.general,
    this.directorateName,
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
    String? ministryId,
    String? ministryNameAr,
    OfficialLetterKind? letterKind,
    String? directorateName,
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
      ministryId: ministryId ?? this.ministryId,
      ministryNameAr: ministryNameAr ?? this.ministryNameAr,
      letterKind: letterKind ?? this.letterKind,
      directorateName: directorateName ?? this.directorateName,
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
        'ministryId': ministryId,
        'ministryNameAr': ministryNameAr,
        'letterKind': letterKind.name,
        'directorateName': directorateName,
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
      ministryId: json['ministryId'] as String?,
      ministryNameAr: json['ministryNameAr'] as String?,
      letterKind: OfficialLetterKind.values.firstWhere(
        (k) => k.name == json['letterKind'],
        orElse: () => OfficialLetterKind.general,
      ),
      directorateName: json['directorateName'] as String?,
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
