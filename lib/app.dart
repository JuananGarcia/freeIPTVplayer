import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme/app_theme.dart';
import 'presentation/shell/app_shell.dart';

/// Root widget.
///
/// There is intentionally no router: the app is a four-section shell with a
/// layered player, and modal flows (search, series detail, add playlist) are
/// dialogs. A router would add indirection without buying deep links that a
/// local media player cannot serve anyway.
class FreeIptvPlayerApp extends StatelessWidget {
  const FreeIptvPlayerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Free IPTV Player',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.dark(),
    darkTheme: AppTheme.dark(),
    themeMode: ThemeMode.dark,
    locale: const Locale('es', 'ES'),
    supportedLocales: const [Locale('es', 'ES'), Locale('en', 'US')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    // Media apps are read at arm's length on TVs and up close on phones;
    // honour the user's text scale but cap it so the dense channel table
    // does not overflow.
    builder: (context, child) => MediaQuery.withClampedTextScaling(
      minScaleFactor: 0.9,
      maxScaleFactor: 1.3,
      child: child ?? const SizedBox.shrink(),
    ),
    home: const AppShell(),
  );
}
