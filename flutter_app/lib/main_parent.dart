import 'package:flutter/material.dart';
import 'main.dart' show ParentSignInScreen, blue, navy;

void main() {
  runApp(const KidsOrbitParentApp());
}

class KidsOrbitParentApp extends StatelessWidget {
  const KidsOrbitParentApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Kids Orbit Parent',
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
        home: const ParentSignInScreen(),
      );
}
