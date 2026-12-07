import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/constants.dart';
import 'core/diagnostics_service.dart';
import 'core/theme.dart';
import 'core/theme_controller.dart';
import 'engine/persistence/project_repository.dart';
import 'presentation/screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = ProjectRepository();
  final themeController = ThemeController.instance;
  // Never let a slow/failed storage backend delay the first frame.
  unawaited(_initializeServices(repository, themeController));
  runApp(
    KutubStudioApp(
      repository: repository,
      themeController: themeController,
    ),
  );
}

Future<void> _initializeServices(
  ProjectRepository repository,
  ThemeController themeController,
) async {
  try {
    final root = await repository.rootDirectory();
    DiagnosticsService.instance.bindFileStore(root);
    DiagnosticsService.instance.installGlobalHandlers();
    DiagnosticsService.instance.info(
      'app.start',
      'بدء تشغيل ${AppConstants.appNameAr} — الإصدار ${AppConstants.version}',
    );
    await themeController.load();
    final prefs = await repository.loadWorkspacePreferences();
    final workspaceTheme = prefs['themeMode'] as String?;
    if (workspaceTheme != null) {
      final sp = await SharedPreferences.getInstance();
      if (!sp.containsKey(ThemeController.preferenceKey)) {
        for (final mode in ThemeMode.values) {
          if (mode.name == workspaceTheme) {
            await themeController.setMode(mode);
          }
        }
      }
    }
    themeController.addListener(() {
      unawaited(
        repository.updateWorkspacePreference(
          'themeMode',
          themeController.mode.name,
        ),
      );
    });
  } catch (error, stack) {
    DiagnosticsService.instance.captureError('app.init', error, stack);
  }
}

class KutubStudioApp extends StatelessWidget {
  final ProjectRepository repository;
  final ThemeController? themeController;

  const KutubStudioApp({
    super.key,
    required this.repository,
    this.themeController,
  });

  @override
  Widget build(BuildContext context) {
    final controller = themeController ?? ThemeController.instance;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return MaterialApp(
          title: AppConstants.appNameAr,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme(),
          darkTheme: AppTheme.darkTheme(),
          themeMode: controller.mode,
          locale: const Locale('ar', 'IQ'),
          supportedLocales: const [
            Locale('ar', 'IQ'),
            Locale('ar'),
            Locale('en'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: HomeScreen(
            repository: repository,
            themeController: controller,
          ),
        );
      },
    );
  }
}
