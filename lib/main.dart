import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'database/database_helper.dart';
import 'providers/settings_provider.dart';
import 'providers/topic_provider.dart';
import 'providers/review_provider.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.syncVocabAssets();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
        ChangeNotifierProvider(create: (_) => TopicProvider()..loadTopics()),
        ChangeNotifierProvider(create: (_) => ReviewProvider()..load()),
      ],
      child: const LexiSpyApp(),
    ),
  );
}

class LexiSpyApp extends StatelessWidget {
  const LexiSpyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LexiSpy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4F7FFA),
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
