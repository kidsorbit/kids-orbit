import 'dart:async';
import 'package:flutter/material.dart';
import 'main.dart' show ParentSignInScreen, ParentShell, blue, navy;
import 'services/kids_orbit_api.dart';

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
            seedColor: const Color(0xFF6D35E8),
            brightness: Brightness.dark,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF24105E),
            foregroundColor: Colors.white,
            centerTitle: false,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xFF171B3B),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        home: const ParentLaunchScreen(),
      );
}

class ParentLaunchScreen extends StatefulWidget {
  const ParentLaunchScreen({super.key});

  @override
  State<ParentLaunchScreen> createState() => _ParentLaunchScreenState();
}

class _ParentLaunchScreenState extends State<ParentLaunchScreen> {
  @override
  void initState() {
    super.initState();
    _openParentApp();
  }

  Future<void> _openParentApp() async {
    await Future.wait([
      Future<void>.delayed(const Duration(milliseconds: 1700)),
      KidsOrbitApi.hasParentSession(),
    ]).then((values) async {
      if (!mounted) return;
      final signedIn = values[1] as bool;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 350),
          pageBuilder: (_, animation, __) => FadeTransition(
            opacity: animation,
            child: signedIn ? const ParentShell() : const ParentSignInScreen(),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.35),
              radius: 1.1,
              colors: [Color(0xFF5720C7), Color(0xFF1A0B4D), Color(0xFF070D24)],
            ),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 142,
                  height: 142,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF155FEA), Color(0xFF04163E)],
                    ),
                    border: Border.all(color: const Color(0xFFFFD45A), width: 3),
                    boxShadow: const [
                      BoxShadow(color: Color(0x886A37FF), blurRadius: 36, spreadRadius: 5),
                    ],
                  ),
                  child: const Icon(Icons.shield_rounded,
                      size: 82, color: Color(0xFFFFD45A)),
                ),
                const SizedBox(height: 26),
                const Text('KIDS ORBIT',
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900,
                        letterSpacing: 4, color: Colors.white)),
                const SizedBox(height: 8),
                const Text('PARENT CONTROL CENTER',
                    style: TextStyle(fontSize: 11, letterSpacing: 2.2,
                        color: Color(0xFFFFD45A), fontWeight: FontWeight.w700)),
                const SizedBox(height: 38),
                const SizedBox(
                  width: 34,
                  height: 34,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: AlwaysStoppedAnimation(Color(0xFFFFD45A)),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Preparing your family dashboard…',
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
        ),
      );
}
