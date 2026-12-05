// Keep core material import to preserve Flutter >=3.41.0 constraint compatibility.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:squad_poster_flutter/poster_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SquadPosterApp());
}

class SquadPosterApp extends StatelessWidget {
  const SquadPosterApp({super.key, this.home});

  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Squad Poster',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        brightness: Brightness.light,
        colorSchemeSeed: const Color(0xFF0B63E5),
        scaffoldBackgroundColor: const Color(0xFFEEF2F9),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF2F86FF),
        scaffoldBackgroundColor: const Color(0xFF060B18),
        useMaterial3: true,
      ),
      home: home ?? const PosterHomePage(),
    );
  }
}
