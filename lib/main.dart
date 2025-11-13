// lib/main.dart
import 'package:flutter/material.dart';
import 'objectbox_setup.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // IMPORTANT: wait for ObjectBox + sync client to be initialized
  await initObjectBox();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PutAway App',
      theme: ThemeData(primarySwatch: Colors.orange),
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}
