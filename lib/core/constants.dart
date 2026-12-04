import 'package:flutter/material.dart';

class AppConstants {
  AppConstants._();

  static const String appNameAr = 'استوديو الكتب الرسمية';
  static const String appNameEn = 'Kutub Official Studio';
  static const String applicationId = 'iq.official.kutub_studio';
  static const String version = '1.0.0';

  // Standard A4 in logical millimeters
  static const double a4WidthMm = 210.0;
  static const double a4HeightMm = 297.0;

  // Default screen logical pixels per mm (at 100% zoom)
  static const double basePxPerMm = 3.2;

  // Export DPI conversion: 1 inch = 25.4 mm
  static double mmToPxAtDpi(double mm, int dpi) => (mm / 25.4) * dpi;
  static double pxToMmAtDpi(double px, int dpi) => (px * 25.4) / dpi;

  static const List<String> availableFonts = [
    'ArabicSans',
    'ArabicSerif',
  ];

  static const Map<String, String> fontLabels = {
    'ArabicSans': 'الخط العربي الرسمي (Sans)',
    'ArabicSerif': 'الخط العربي الكلاسيكي (Serif)',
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

  static const List<String> referenceImages = [
    'IMG_20261204_141835_912.jpg',
    'IMG_20261204_141836_194.jpg',
    'IMG_20261204_141836_299.jpg',
    'IMG_20261204_141836_414.jpg',
    'IMG_20261204_141850_150.jpg',
    'IMG_20261204_141850_271.jpg',
    'IMG_20261204_141850_311.jpg',
    'IMG_20261204_141850_428.jpg',
    'IMG_20261204_141850_471.jpg',
    'IMG_20261204_141850_497.jpg',
    'IMG_20261204_141850_739.jpg',
    'IMG_20261204_141850_930.jpg',
    'IMG_20261204_141850_956.jpg',
    'IMG_20261204_141851_060.jpg',
    'IMG_20261204_141855_628.jpg',
    'IMG_20261204_141856_128.jpg',
    'IMG_20261204_141856_186.jpg',
    'IMG_20261204_141856_226.jpg',
    'IMG_20261204_141856_245.jpg',
    'IMG_20261204_141856_355.jpg',
  ];
}
