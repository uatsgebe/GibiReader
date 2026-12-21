import 'package:flutter/material.dart';

import 'home_page.dart';
import 'library_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final library = LibraryService();
  await library.init();
  runApp(GibiReaderApp(library: library));
}

class GibiReaderApp extends StatelessWidget {
  final LibraryService library;
  const GibiReaderApp({super.key, required this.library});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gibi Reader',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.deepOrange,
        useMaterial3: true,
      ),
      home: HomePage(library: library),
    );
  }
}
