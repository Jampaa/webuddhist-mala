import 'dart:async';

import 'package:flutter/material.dart';

import 'core/l10n/l10n.dart';
import 'core/theme/app_theme.dart';
import 'features/mala/data/datasources/mala_local_datasource.dart';
import 'features/mala/presentation/screens/mala_screen.dart';

class MalaApp extends StatefulWidget {
  const MalaApp({super.key, this.theme, this.darkTheme});

  /// Overridable so tests can run without fetching the Inter font.
  final ThemeData? theme;
  final ThemeData? darkTheme;

  @override
  State<MalaApp> createState() => _MalaAppState();
}

class _MalaAppState extends State<MalaApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Counts are saved at every bead; make sure the last ones reach the disk
    // before iOS may suspend or end the app.
    _lifecycle = AppLifecycleListener(
      onPause: () => unawaited(MalaLocalDataSource.flush()),
      onDetach: () => unawaited(MalaLocalDataSource.flush()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: const AppLocalizations().mala_app_title,
      debugShowCheckedModeBanner: false,
      theme: widget.theme ?? AppTheme.light(),
      darkTheme: widget.darkTheme ?? AppTheme.dark(),
      home: const MalaScreen(),
    );
  }
}
