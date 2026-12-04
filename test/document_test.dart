import 'package:flutter_test/flutter_test.dart';
import 'package:official_letters/model/document.dart';

void main() {
  test('round trip preserves pages, Arabic text and layers', () {
    final doc = LetterDocument(pages: [
      LetterPage(background: 'original.jpg', elements: [
        LetterElement(id: '1', text: 'إلى / الجهة المحترمة', x: 42, bold: true),
        LetterElement(id: '2')
      ]),
      LetterPage()
    ]);
    final copy = LetterDocument.decode(doc.encode());
    expect(copy.pages.length, 2);
    expect(copy.pages.first.background, 'original.jpg');
    expect(copy.pages.first.elements.first.text, 'إلى / الجهة المحترمة');
    expect(copy.pages.first.elements.first.x, 42);
    expect(copy.pages.first.elements.first.bold, true);
    expect(copy.pages.first.elements.last.id, '2');
  });
  test(
      'rejects unsupported version',
      () => expect(
          () => LetterDocument.decode('{"version":2}'), throwsFormatException));
}
