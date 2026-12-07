/// Normalized text paired with a per-code-unit map back to source offsets,
/// so search highlights land on exact original characters even when Arabic
/// diacritics or tatweel were removed during normalization.
class NormalizedText {
  final String text;
  final List<int> sourceOffsets;

  const NormalizedText(this.text, this.sourceOffsets);

  /// Maps a match `[start, end)` in [text] back to `[sourceStart, sourceEnd)`.
  (int, int) mapRange(int start, int end) {
    if (sourceOffsets.isEmpty || start < 0 || end <= start) return (0, 0);
    final safeStart = start.clamp(0, sourceOffsets.length - 1);
    final safeEnd = end.clamp(safeStart + 1, sourceOffsets.length);
    return (sourceOffsets[safeStart], sourceOffsets[safeEnd - 1] + 1);
  }
}

class ArabicTextNormalizer {
  ArabicTextNormalizer._();

  static final RegExp _diacritics = RegExp(r'[\u064B-\u065F\u0670\u0640]');

  static String normalize(String input) =>
      normalizeWithMap(input.toLowerCase()).text;

  static NormalizedText normalizeWithMap(String input) {
    final lower = input.toLowerCase();
    final buffer = StringBuffer();
    final offsets = <int>[];

    for (var i = 0; i < lower.length; i++) {
      final unit = lower.codeUnitAt(i);
      // Skip harakat, superscript alef and tatweel.
      if ((unit >= 0x064B && unit <= 0x065F) || unit == 0x0670 || unit == 0x0640) {
        continue;
      }
      final ch = lower[i];
      String mapped;
      switch (ch) {
        case 'أ':
        case 'إ':
        case 'آ':
        case 'ٱ':
          mapped = 'ا';
        case 'ى':
        case 'ئ':
          mapped = 'ي';
        case 'ة':
          mapped = 'ه';
        case 'ؤ':
          mapped = 'و';
        default:
          mapped = ch;
      }
      for (var k = 0; k < mapped.length; k++) {
        buffer.write(mapped[k]);
        offsets.add(i);
      }
    }
    return NormalizedText(buffer.toString(), offsets);
  }

  static List<String> tokenize(String normalized) => normalized
      .split(RegExp(r'\s+'))
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList();
}
