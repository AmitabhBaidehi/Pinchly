import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import 'router.dart';

class NoteLoomApp extends StatelessWidget {
  const NoteLoomApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'NoteLoom',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: appRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}
