import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';

/// Opens an external URL; injectable in widget tests.
typedef ExternalUrlOpener = Future<bool> Function(Uri uri);

/// "معلومات المطوّر" section with the developer identity card, paid/stable
/// badge and direct Telegram contact buttons (direct chat + official channel).
class DeveloperInfoSection extends StatelessWidget {
  final ExternalUrlOpener? urlOpener;

  const DeveloperInfoSection({
    super.key,
    this.urlOpener,
  });

  static const Color _coral = Color(0xFFE88B7B);
  static const Color _planeInk = Color(0xFF3B1914);
  static const Color _goldBadge = Color(0xFFE5B865);

  static Future<bool> _defaultOpenUrl(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<void> _openLink(BuildContext context, String url) async {
    final opener = urlOpener ?? _defaultOpenUrl;
    final opened = await opener(Uri.parse(url));
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذّر فتح الرابط: $url'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final colors = context.appColors;
    final primaryText = Theme.of(context).colorScheme.onSurface;

    return Column(
      key: const ValueKey('developer-info-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 6,
              height: 26,
              decoration: BoxDecoration(
                color: _coral,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'معلومات المطوّر',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          key: const ValueKey('developer-info-card'),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isDark ? const Color(0xFF3E3136) : const Color(0xFFEAD8D1),
            ),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark
                  ? const [
                      Color(0xFF3E1E1A),
                      Color(0xFF2B1C1F),
                      Color(0xFF1D1D26),
                    ]
                  : const [
                      Color(0xFFFBEBE6),
                      Color(0xFFFFFAF8),
                      Color(0xFFFFFFFF),
                    ],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'البيانات الشخصية للمطور',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'من يقف خلف التطبيق، وكيف تصل إليه.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: colors.secondaryText,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark
                          ? const Color(0xFF4B221C)
                          : const Color(0xFFF3DCD5),
                    ),
                    child: Icon(
                      Icons.person_outline_rounded,
                      size: 32,
                      color: isDark
                          ? const Color(0xFFF6E9E5)
                          : const Color(0xFF8C4A3E),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppConstants.developerNameAr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                            color: primaryText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppConstants.developerNameEn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 15,
                            color: colors.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  const Icon(
                    Icons.verified_rounded,
                    size: 22,
                    color: _goldBadge,
                  ),
                  Text(
                    'التطبيق مدفوع . نسخة مستقرة',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: primaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'للتواصل لتقديم اي ملاحظة',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: colors.secondaryText,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _ContactCircleButton(
                      key: const ValueKey('contact-developer-telegram'),
                      title: 'مراسلة المطور',
                      subtitle: 'محادثة مباشرة',
                      tooltip: AppConstants.developerTelegramUrl,
                      isDark: isDark,
                      secondaryText: colors.secondaryText,
                      primaryText: primaryText,
                      onTap: () => _openLink(
                        context,
                        AppConstants.developerTelegramUrl,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ContactCircleButton(
                      key: const ValueKey('contact-telegram-channel'),
                      title: 'Telegram',
                      subtitle: 'قناة تيليجرام',
                      tooltip: AppConstants.telegramChannelUrl,
                      isDark: isDark,
                      secondaryText: colors.secondaryText,
                      primaryText: primaryText,
                      onTap: () => _openLink(
                        context,
                        AppConstants.telegramChannelUrl,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ContactCircleButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final String tooltip;
  final bool isDark;
  final Color secondaryText;
  final Color primaryText;
  final VoidCallback onTap;

  const _ContactCircleButton({
    super.key,
    required this.title,
    required this.subtitle,
    required this.tooltip,
    required this.isDark,
    required this.secondaryText,
    required this.primaryText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title — $subtitle ($tooltip)',
      child: Tooltip(
        message: tooltip,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark
                          ? const Color(0xFF4A211B)
                          : const Color(0xFFF5E1DB),
                    ),
                    child: Center(
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: DeveloperInfoSection._coral,
                        ),
                        child: const Center(
                          child: Padding(
                            padding: EdgeInsets.only(left: 2, bottom: 2),
                            child: Icon(
                              Icons.send_rounded,
                              size: 23,
                              color: DeveloperInfoSection._planeInk,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: primaryText,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
