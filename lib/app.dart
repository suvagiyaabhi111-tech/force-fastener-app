import 'package:flutter/material.dart';

import 'data/store.dart';
import 'l10n/app_localizations.dart';
import 'platform/device.dart';
import 'ui/home.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

final _lightTheme = buildTheme(Palette.light);
final _darkTheme = buildTheme(Palette.darkSet);

/// The Force Fastener Rate Book app.
class ForceFastenerApp extends StatelessWidget {
  const ForceFastenerApp({super.key, required this.store, required this.device, this.themeMode = ThemeMode.system});

  final AppStore store;
  final Device device;
  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      store: store,
      device: device,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'Force Fastener',
          debugShowCheckedModeBanner: false,
          locale: Locale(store.ui.lang),
          supportedLocales: L10n.supportedLocales,
          localizationsDelegates: L10n.localizationsDelegates,
          theme: _lightTheme,
          darkTheme: _darkTheme,
          themeMode: themeMode,
          home: const HomeScreen(),
        ),
      ),
    );
  }
}
