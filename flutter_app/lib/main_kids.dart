import 'package:flutter/material.dart';
import 'main.dart' show ChildSetup, blue, navy;

void main() {
  runApp(const KidsOrbitKidsApp());
}

class KidsOrbitKidsApp extends StatelessWidget {
  const KidsOrbitKidsApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Kids Orbit Kids',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: navy,
          colorScheme: ColorScheme.fromSeed(
            seedColor: blue,
            brightness: Brightness.dark,
          ),
        ),
        home: const ChildSetup(),
      );
}
