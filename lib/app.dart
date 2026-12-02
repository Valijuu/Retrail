import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/status_bar_style.dart';
import 'features/settings/settings_providers.dart';
import 'features/shell/app_router.dart';
import 'features/shell/theme_mode_provider.dart';
import 'navigation/navigation_providers.dart';
import 'l10n/app_localizations.dart';

/// Root widget for Retrail: Material 3 theming (mode from the user's preference),
/// localization (English default + German), and `go_router` navigation.
class RetrailApp extends ConsumerWidget {
  const RetrailApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    final themeMode =
        ref.watch(themeModeProvider).asData?.value ?? ThemeMode.system;
    final locale = ref.watch(localeProvider);
    // Keeps the navigation announcements alive for the whole process.
    ref.listen(navigationControllerProvider, (_, _) {});

    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: themeMode,
      locale: locale,
      routerConfig: router,
      builder: (context, child) => ThemeStatusBar(child: child!),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
    );
  }
}
