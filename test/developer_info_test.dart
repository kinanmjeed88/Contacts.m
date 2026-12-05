import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kutub_studio/core/constants.dart';
import 'package:kutub_studio/core/theme.dart';
import 'package:kutub_studio/core/theme_controller.dart';
import 'package:kutub_studio/engine/persistence/project_repository.dart';
import 'package:kutub_studio/main.dart';
import 'package:kutub_studio/presentation/widgets/developer_info_card.dart';

Widget _wrap({
  required bool dark,
  required List<Uri> opened,
  bool failLaunch = false,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme(),
    darkTheme: AppTheme.darkTheme(),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: DeveloperInfoSection(
                urlOpener: (uri) async {
                  opened.add(uri);
                  return !failLaunch;
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Developer info card & Telegram links', () {
    testWidgets(
        'renders without overflow on narrow phone (dark) and opens both links',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final opened = <Uri>[];
      await tester.pumpWidget(_wrap(dark: true, opened: opened));
      await tester.pump();

      expect(find.text('معلومات المطوّر'), findsOneWidget);
      expect(find.text('البيانات الشخصية للمطور'), findsOneWidget);
      expect(find.text('من يقف خلف التطبيق، وكيف تصل إليه.'), findsOneWidget);
      expect(find.text('كنان الصائغ'), findsOneWidget);
      expect(find.text('Kinan Al-Sayegh'), findsOneWidget);
      expect(find.text('التطبيق مدفوع . نسخة مستقرة'), findsOneWidget);
      expect(find.text('للتواصل لتقديم اي ملاحظة'), findsOneWidget);
      expect(find.text('مراسلة المطور'), findsOneWidget);
      expect(find.text('محادثة مباشرة'), findsOneWidget);
      expect(find.text('Telegram'), findsOneWidget);
      expect(find.text('قناة تيليجرام'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('contact-developer-telegram')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('contact-telegram-channel')));
      await tester.pump();

      expect(
        opened.map((u) => u.toString()).toList(),
        [
          'https://t.me/kinanmjeed',
          'https://t.me/techtouch7',
        ],
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders cleanly on wide desktop in light theme',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final opened = <Uri>[];
      await tester.pumpWidget(_wrap(dark: false, opened: opened));
      await tester.pump();

      expect(find.byKey(const ValueKey('developer-info-card')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows Arabic snackbar when external launch fails',
        (tester) async {
      tester.view.physicalSize = const Size(420, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final opened = <Uri>[];
      await tester.pumpWidget(
        _wrap(dark: true, opened: opened, failLaunch: true),
      );
      await tester.tap(find.byKey(const ValueKey('contact-telegram-channel')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('تعذّر فتح الرابط: ${AppConstants.telegramChannelUrl}'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('is reachable from HomeScreen settings section',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      ThemeController.instance.debugReset(mode: ThemeMode.dark);

      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('kutub_dev_info_'),
      );
      final repo = ProjectRepository(overrideRootDir: tempDir);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        KutubStudioApp(
          repository: repo,
          themeController: ThemeController.instance,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('الإعدادات'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final settingsList = find.byKey(const ValueKey('settings-scroll-view'));
      expect(settingsList, findsOneWidget);
      final sectionFinder =
          find.byKey(const ValueKey('developer-info-section'));
      await tester.scrollUntilVisible(
        sectionFinder,
        250,
        scrollable: find.descendant(
          of: settingsList,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pump();

      expect(sectionFinder, findsOneWidget);
      expect(find.text('كنان الصائغ'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.runAsync(() => tempDir!.delete(recursive: true));
    });
  });
}
