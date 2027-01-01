import 'package:material_ui/material_ui.dart';

import 'config.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const TraceballApp());
}

class TraceballApp extends StatelessWidget {
  const TraceballApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6D5DFB),
      brightness: Brightness.dark,
      surface: const Color(0xFF111827),
    );

    return MaterialApp(
      title: 'Traceball Arena',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFF0B1020),
        cardTheme: const CardThemeData(
          color: Color(0xFF151D31),
          margin: EdgeInsets.zero,
        ),
      ),
      home: const HomeScreen(baseUrl: TraceballConfig.baseUrl),
    );
  }
}
