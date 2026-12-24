import 'package:flutter/material.dart';

import 'connect_screen.dart';

void main() => runApp(const PreviewApp());

class PreviewApp extends StatelessWidget {
  const PreviewApp({super.key});

  static ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E), brightness: brightness),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Pixavel Preview',
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    home: const ConnectScreen(),
  );
}
