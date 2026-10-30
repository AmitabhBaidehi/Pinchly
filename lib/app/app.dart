import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import 'router.dart';

class PinchlyApp extends StatelessWidget {
  const PinchlyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Pinchly',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: appRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}
