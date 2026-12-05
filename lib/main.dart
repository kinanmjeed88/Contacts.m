import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/constants.dart';
import 'core/theme.dart';
import 'core/theme_controller.dart';
import 'engine/persistence/project_repository.dart';
import 'presentation/screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeController = ThemeController.instance;
  // Never let a slow/failed preferences backend delay the first frame.
  unawaited(themeController.load());
  runApp(
    KutubStudioApp(
      repository: ProjectRepository(),
      themeController: themeController,
    ),
  );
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
