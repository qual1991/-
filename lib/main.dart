import 'package:flutter/material.dart';
import 'package:recordpen_app/pages/home_page.dart';

void main() {
  runApp(const RecordPenApp());
}

class RecordPenApp extends StatelessWidget {
  const RecordPenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI 录音笔',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
        appBarTheme: AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
      ),
      home: const HomePage(),
    );
  }
}
