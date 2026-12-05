/// Cross-platform file name sanitisation shared by every exporter.
///
/// Kept in its own file so the "forbidden characters" rule is written exactly
/// once (DRY) and cannot drift between the desktop save dialog and the
/// Downloads subfolder exporter.
class FileNameSanitizer {
  FileNameSanitizer._();

  /// Characters forbidden on Windows and/or reserved by Android SAF titles.
  static final RegExp invalidCharacters = RegExp('[\\/:*?"<>|]');

  /// Collapses runs of whitespace into a single underscore.
  static final RegExp whitespaceRun = RegExp(r'\s+');

  static String sanitize(String rawName, {String fallback = 'official_document'}) {
    final cleaned = rawName
        .trim()
        .replaceAll(invalidCharacters, '_')
        .replaceAll(whitespaceRun, '_');
    if (cleaned.isEmpty) return fallback;
    if (cleaned.length > 80) return cleaned.substring(0, 80);
    return cleaned;
  }

  /// Removes a leading dot from an extension and lowercases it.
  static String normalizeExtension(String extension) =>
      extension.replaceFirst(RegExp(r'^\.'), '').toLowerCase();
}
