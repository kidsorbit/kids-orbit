import 'package:flutter/material.dart';

void main() => runApp(const KidsOrbitApp());

class KidsOrbitApp extends StatelessWidget {
  const KidsOrbitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kids Orbit',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF365CF5)),
        useMaterial3: true,
      ),
      home: const RoleScreen(),
    );
  }
}

class RoleScreen extends StatelessWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.shield_rounded, size: 76, color: Color(0xFF365CF5)),
                const SizedBox(height: 16),
                const Text('Kids Orbit', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Safer family device connections', textAlign: TextAlign.center),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.family_restroom),
                    label: const Text('Parent App'),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ParentDashboard())),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.child_care),
                    label: const Text('Child App Setup'),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChildSetup())),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Prototype only. Monitoring features require clear notice, consent and Android permissions.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ParentDashboard extends StatelessWidget {
  const ParentDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Parent Dashboard')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Card(child: ListTile(leading: Icon(Icons.link), title: Text('Connect a child device'), subtitle: Text('Secure pairing will be added in a future version.'))),
          Card(child: ListTile(leading: Icon(Icons.location_on), title: Text('Location'), subtitle: Text('Not connected'))),
          Card(child: ListTile(leading: Icon(Icons.notifications), title: Text('Notifications'), subtitle: Text('Not connected'))),
          Card(child: ListTile(leading: Icon(Icons.screen_share), title: Text('Screen sharing'), subtitle: Text('Requires visible session approval on the child device.'))),
          Card(child: ListTile(leading: Icon(Icons.camera_alt), title: Text('Camera and microphone'), subtitle: Text('No remote access is implemented in this prototype.'))),
        ],
      ),
    );
  }
}

class ChildSetup extends StatelessWidget {
  const ChildSetup({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Child Device Setup')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: const [
            Icon(Icons.phone_android, size: 64, color: Color(0xFF365CF5)),
            SizedBox(height: 16),
            Text('Set up this device', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            SizedBox(height: 12),
            Text('Pairing and device permissions are not implemented yet. When added, each permission and monitoring session will be clearly disclosed and controlled on this device.'),
          ],
        ),
      ),
    );
  }
}
