import 'package:flutter/material.dart';

class AppConstants {
  AppConstants._();

  static const String appNameAr = 'استوديو الكتب الرسمية';
  static const String appNameEn = 'Kutub Official Studio';
  static const String applicationId = 'iq.official.kutub_studio';
  static const String version = '1.1.0';

  // Developer identity & official contact links
  static const String developerNameAr = 'كنان الصائغ';
  static const String developerNameEn = 'Kinan Al-Sayegh';
  static const String developerTelegramUrl = 'https://t.me/kinanmjeed';
  static const String telegramChannelUrl = 'https://t.me/techtouch7';

  // Standard A4 in logical millimeters
  static const double a4WidthMm = 210.0;
  static const double a4HeightMm = 297.0;

  // Default screen logical pixels per mm (at 100% zoom)
  static const double basePxPerMm = 3.2;

  // Export DPI conversion: 1 inch = 25.4 mm
  static double mmToPxAtDpi(double mm, int dpi) => (mm / 25.4) * dpi;
  static double pxToMmAtDpi(double px, int dpi) => (px * 25.4) / dpi;

  // Interface (UI chrome) typeface. Simplified Arabic ships with the app and is
  // applied through [ThemeData] only — document text keeps the fonts picked in
  // the editor (see [availableFonts]).
  static const String uiFontFamily = 'SimplifiedArabic';
  static const String uiFontFallback = 'IBMPlexSansArabic';

  static const List<String> availableFonts = [
    'IBMPlexSansArabic',
    'Amiri',
    'Cairo',
    'Tajawal',
    'Almarai',
    'NotoKufiArabic',
  ];

  static const Map<String, String> fontLabels = {
    'IBMPlexSansArabic': 'IBM Plex Sans Arabic (واضح وحديث)',
    'Amiri': 'Amiri (نسخ مطبعي كلاسيكي)',
    'Cairo': 'Cairo (عصري متوازن)',
    'Tajawal': 'Tajawal (مريح للقراءة)',
    'Almarai': 'Almarai (مختصر أنيق)',
    'NotoKufiArabic': 'Noto Kufi Arabic (كوفي هندسي)',
  };

  static const List<Color> officialPalette = [
    Color(0xFF000000), // أسود رسمي
    Color(0xFF1A237E), // أزرق وزاري
    Color(0xFF0D47A1), // أزرق برلماني
    Color(0xFF1B5E20), // أخضر رسمي
    Color(0xFF8B6914), // ذهبي رسمي
    Color(0xFFB71C1C), // أحمر أختام
    Color(0xFF37474F), // رمادي داكن
    Color(0xFF5D4037), // بني كلاسيكي
    Color(0xFFFFFFFF), // أبيض
    Color(0xFFF5F5F0), // ورق كريمي
  ];
}
