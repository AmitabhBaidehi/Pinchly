import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/app_theme.dart';
import 'router.dart';

class PinchlyApp extends StatelessWidget {
  final GoRouter? router;

  const PinchlyApp({super.key, this.router});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Pinchly',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: router ?? appRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}
