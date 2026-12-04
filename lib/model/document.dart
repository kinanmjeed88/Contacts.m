import 'dart:convert';

class LetterElement {
  String id, text;
  double x, y, width, height, fontSize;
  bool bold;
  LetterElement(
      {required this.id,
      this.text = 'نص جديد',
      this.x = 80,
      this.y = 80,
      this.width = 300,
      this.height = 90,
      this.fontSize = 20,
      this.bold = false});
  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'fontSize': fontSize,
        'bold': bold
      };
  factory LetterElement.fromJson(Map<String, dynamic> m) => LetterElement(
      id: m['id'] as String,
      text: m['text'] as String,
      x: (m['x'] as num).toDouble(),
      y: (m['y'] as num).toDouble(),
      width: (m['width'] as num).toDouble(),
      height: (m['height'] as num).toDouble(),
      fontSize: (m['fontSize'] as num).toDouble(),
      bold: m['bold'] as bool);
}

class LetterPage {
  double width, height;
  String? background;
  List<LetterElement> elements;
  LetterPage(
      {this.width = 595,
      this.height = 842,
      this.background,
      List<LetterElement>? elements})
      : elements = elements ?? [];
  Map<String, dynamic> toJson() => {
        'width': width,
        'height': height,
        'background': background,
        'elements': elements.map((e) => e.toJson()).toList()
      };
  factory LetterPage.fromJson(Map<String, dynamic> m) => LetterPage(
      width: (m['width'] as num).toDouble(),
      height: (m['height'] as num).toDouble(),
      background: m['background'] as String?,
      elements: (m['elements'] as List)
          .map((e) => LetterElement.fromJson(e as Map<String, dynamic>))
          .toList());
}

class LetterDocument {
  String name;
  List<LetterPage> pages;
  LetterDocument({this.name = 'كتاب بلا عنوان', List<LetterPage>? pages})
      : pages = pages ?? [LetterPage()];
  String encode() => jsonEncode({
        'version': 1,
        'name': name,
        'pages': pages.map((p) => p.toJson()).toList()
      });
  factory LetterDocument.decode(String source) {
    final m = jsonDecode(source) as Map<String, dynamic>;
    if (m['version'] != 1)
      throw const FormatException('Unsupported project version');
    final pages = (m['pages'] as List)
        .map((p) => LetterPage.fromJson(p as Map<String, dynamic>))
        .toList();
    if (pages.isEmpty) throw const FormatException('Empty document');
    return LetterDocument(name: m['name'] as String, pages: pages);
  }
}
