import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'services/kids_orbit_api.dart';
import 'services/child_command_worker.dart';
import 'permission_setup.dart';

const navy = Color(0xFF081426);
const panel = Color(0xFF12243D);
const blue = Color(0xFF4D7CFE);
const mint = Color(0xFF36D6B0);

void main() => runApp(const KidsOrbitApp());

class KidsOrbitApp extends StatelessWidget {
  const KidsOrbitApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Kids Orbit',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: navy,
          colorScheme: ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.dark),
        ),
        home: const RoleScreen(),
      );
}

class RoleScreen extends StatelessWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF142D50), navy, Color(0xFF090F20)],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 94,
                    height: 94,
                    decoration: BoxDecoration(
                      color: blue.withOpacity(.16),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: blue.withOpacity(.5)),
                    ),
                    child: const Icon(Icons.shield_moon_rounded, size: 54, color: Color(0xFF80A4FF)),
                  ),
                  const SizedBox(height: 22),
                  const Text('KIDS ORBIT', style: TextStyle(fontSize: 30, letterSpacing: 4, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  const Text('Your family. Connected. Protected.', style: TextStyle(color: Colors.white60)),
                  const SizedBox(height: 42),
                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: blue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                      icon: const Icon(Icons.dashboard_rounded),
                      label: const Text('Parent Dashboard', style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ParentSignInScreen())),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.white24), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                      icon: const Icon(Icons.phone_android_rounded),
                      label: const Text('Set up Child Phone'),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChildSetup())),
                    ),
                  ),
                  const SizedBox(height: 30),
                  const Text('A transparent family safety experience', style: TextStyle(color: Colors.white38, fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      );
}


class ParentSignInScreen extends StatefulWidget {
  const ParentSignInScreen({super.key});
  @override
  State<ParentSignInScreen> createState() => _ParentSignInScreenState();
}

class _ParentSignInScreenState extends State<ParentSignInScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool loading = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> signIn() async {
    setState(() { loading = true; error = null; });
    try {
      await KidsOrbitApi.parentSignIn(email: email.text, password: password.text);
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ParentShell()));
    } catch (e) {
      if (!mounted) return;
      setState(() { loading = false; error = e.toString().replaceFirst('HttpException: ', ''); });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Parent sign in')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const Icon(Icons.shield_moon_rounded, color: Color(0xFF8EAEFF), size: 62),
      const SizedBox(height: 18),
      const Text('Parent account', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text('Sign in to securely create child pairing codes and view devices linked to your family.', style: TextStyle(color: Colors.white60, height: 1.5)),
      const SizedBox(height: 24),
      TextField(controller: email, onChanged: (_) => setState(() {}), keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.username], decoration: const InputDecoration(labelText: 'Email address')),
      const SizedBox(height: 14),
      TextField(controller: password, onChanged: (_) => setState(() {}), obscureText: true, autofillHints: const [AutofillHints.password], decoration: const InputDecoration(labelText: 'Password')),
      if (error != null) ...[
        const SizedBox(height: 14),
        Text(error!, style: const TextStyle(color: Color(0xFFFF8B8B))),
      ],
      const SizedBox(height: 22),
      FilledButton(
        onPressed: loading || email.text.trim().isEmpty || password.text.isEmpty ? null : signIn,
        child: loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Sign in securely'),
      ),
      const SizedBox(height: 12),
      TextButton(
        onPressed: loading
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ParentRegisterScreen()),
                ),
        child: const Text('Create a parent account'),
      ),
      const Text('Registration is in early testing. Email verification and account recovery are not yet available.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.4)),
    ]),
  );
}


class ParentRegisterScreen extends StatefulWidget {
  const ParentRegisterScreen({super.key});

  @override
  State<ParentRegisterScreen> createState() => _ParentRegisterScreenState();
}

class _ParentRegisterScreenState extends State<ParentRegisterScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  bool loading = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> register() async {
    if (password.text.length < 12) {
      setState(() => error = 'Password must be at least 12 characters.');
      return;
    }
    if (password.text != confirmPassword.text) {
      setState(() => error = 'Passwords do not match.');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await KidsOrbitApi.parentRegister(
        email: email.text,
        password: password.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account created. Please sign in.')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString().replaceFirst('HttpException: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Create parent account')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(Icons.person_add_alt_1_rounded,
                color: Color(0xFF8EAEFF), size: 58),
            const SizedBox(height: 16),
            const Text('Create your family account',
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text(
              'Use an email address you control and create a strong password. Each account can only access devices paired to that family.',
              style: TextStyle(color: Colors.white60, height: 1.5),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: email,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.newUsername],
              decoration: const InputDecoration(labelText: 'Email address'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: password,
              onChanged: (_) => setState(() {}),
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(
                labelText: 'Password (at least 12 characters)',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: confirmPassword,
              onChanged: (_) => setState(() {}),
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm password'),
            ),
            if (error != null) ...[
              const SizedBox(height: 14),
              Text(error!,
                  style: const TextStyle(color: Color(0xFFFF8B8B))),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: loading ||
                      email.text.trim().isEmpty ||
                      password.text.isEmpty ||
                      confirmPassword.text.isEmpty
                  ? null
                  : register,
              child: loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Create account'),
            ),
            const SizedBox(height: 14),
            const Text(
              'Early testing only: email verification and password recovery are not implemented. Do not use this registration flow as a public production service yet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.4),
            ),
          ],
        ),
      );
}

class ParentShell extends StatefulWidget {
  const ParentShell({super.key});
  @override
  State<ParentShell> createState() => _ParentShellState();
}

class _ParentShellState extends State<ParentShell> {
  int selected = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomePage(),
      const DevicesPage(),
      const ActivityPage(),
      const SettingsPage(),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: selected, children: pages)),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF0D1B2E),
        indicatorColor: blue.withOpacity(.22),
        selectedIndex: selected,
        onDestinationSelected: (value) => setState(() => selected = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.devices_rounded), label: 'Devices'),
          NavigationDestination(icon: Icon(Icons.insights_rounded), label: 'Activity'),
          NavigationDestination(icon: Icon(Icons.settings_rounded), label: 'Settings'),
        ],
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<ParentDevice> devices = const [];
  String? selectedChildId;
  bool devicesLoading = true;
  String? devicesError;

  @override
  void initState() {
    super.initState();
    refreshDevices();
  }

  Future<void> refreshDevices() async {
    try {
      final result = await KidsOrbitApi.getParentDevices();
      if (!mounted) return;
      setState(() {
        devices = result;
        if (selectedChildId == null || !result.any((device) => device.deviceId == selectedChildId)) {
          selectedChildId = result.isEmpty ? null : result.first.deviceId;
        }
        devicesLoading = false;
        devicesError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        devicesLoading = false;
        devicesError = e.toString().replaceFirst('HttpException: ', '');
      });
    }
  }

  ParentDevice? get selectedChild {
    for (final device in devices) {
      if (device.deviceId == selectedChildId) return device;
    }
    return devices.isEmpty ? null : devices.first;
  }

  Future<void> connectDevice() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ParentPairingScreen()));
    await refreshDevices();
  }

  bool _sendingRing = false;

  Future<void> _sendRingToSelected() async {
    final device = selectedChild;
    if (device == null || _sendingRing) return;
    setState(() => _sendingRing = true);
    try {
      final commandId = await KidsOrbitApi.sendCommand(
        deviceId: device.deviceId,
        kind: 'RING',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ring request sent to ${device.deviceLabel}. Keep Kids Orbit open on the child phone.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ring request failed: ${error.toString().replaceFirst('HttpException: ', '')}')),
      );
    } finally {
      if (mounted) setState(() => _sendingRing = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          const BrandHeader(),
          const SizedBox(height: 16),
          if (devices.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.child_care_rounded, color: Color(0xFF8EAEFF)),
                  const SizedBox(width: 10),
                  const Text('Child', style: TextStyle(color: Colors.white60)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: devices.any((device) => device.deviceId == selectedChildId)
                            ? selectedChildId
                            : devices.first.deviceId,
                        dropdownColor: panel,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                        items: devices.map((device) => DropdownMenuItem<String>(
                          value: device.deviceId,
                          child: Text(device.deviceLabel, overflow: TextOverflow.ellipsis),
                        )).toList(),
                        onChanged: (value) => setState(() => selectedChildId = value),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'View selected child',
                    onPressed: () {
                      final selected = devices.firstWhere((d) => d.deviceId == selectedChildId, orElse: () => devices.first);
                      if (selected != null) {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => ChildProfilePage(device: selected)));
                      }
                    },
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          const Text('Good evening 👋', style: TextStyle(color: Colors.white60, fontSize: 14)),
          const SizedBox(height: 4),
          const Text('Your family overview', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          const BackendStatusCard(),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF244D91), Color(0xFF172B50), Color(0xFF13233B)]),
              border: Border.all(color: Colors.white.withOpacity(.10)),
              boxShadow: [BoxShadow(color: blue.withOpacity(.12), blurRadius: 24, offset: const Offset(0, 10))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.phone_iphone_rounded),
                const SizedBox(width: 10),
                const Expanded(child: Text('Child devices', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                if (devicesLoading)
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  _status(devices.isEmpty ? 'NOT PAIRED' : '${devices.length} PAIRED', devices.isEmpty ? const Color(0xFFFFD18A) : mint),
              ]),
              const SizedBox(height: 14),
              Text(devices.isEmpty ? 'Connect your child’s phone' : '${devices.length} child ${devices.length == 1 ? 'device' : 'devices'} connected',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(devicesError ?? (devices.isEmpty ? 'Pair a device to see its available family safety information here.' : devices.map((d) => d.deviceLabel).join(' • ')),
                  style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF17315A), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: connectDevice,
                  icon: const Icon(Icons.add_link_rounded),
                  label: Text(devices.isEmpty ? 'Connect a device' : 'Connect another device', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              if (devicesError != null)
                Align(alignment: Alignment.centerRight, child: TextButton(onPressed: refreshDevices, child: const Text('Retry status check'))),
            ]),
          ),
          const SizedBox(height: 22),
          const SectionLabel('LIVE TOOLS'),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .92,
            children: [
              FeatureTile(deviceLabel: selectedChild?.deviceLabel, icon: Icons.camera_alt_rounded, title: 'Camera', subtitle: 'Permission required', color: Color(0xFF65B5FF), detail: 'Camera access can only begin after the child device grants Android camera permission and the session is clearly shown on that device.'),
              FeatureTile(deviceLabel: selectedChild?.deviceLabel, icon: Icons.mic_rounded, title: 'Microphone', subtitle: 'Permission required', color: Color(0xFF65B5FF), detail: 'Microphone access requires Android permission and a visible, active session on the child device.'),
              FeatureTile(deviceLabel: selectedChild?.deviceLabel, icon: Icons.screen_share_rounded, title: 'Screen Share', subtitle: 'Session approval', color: Color(0xFF9B8CFF), detail: 'Android screen sharing uses the system screen-capture consent prompt. The child can see and stop the session.'),
            ],
          ),
          const SizedBox(height: 22),
          const SectionLabel('QUICK ACCESS'),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.35,
            children: [
              FeatureTile(deviceLabel: selectedChild?.deviceLabel, icon: Icons.location_on_rounded, title: 'Location', subtitle: 'Device not paired', color: Color(0xFF4D9CFF), detail: 'Location sharing will require location permission and clear disclosure on the child device.'),
              FeatureTile(deviceLabel: selectedChild?.deviceLabel, icon: Icons.notifications_active_rounded, title: 'Notifications', subtitle: 'Not connected', color: Color(0xFFFFB45C), detail: 'Notification sharing requires the child to enable Android notification access in system settings.'),
              FeatureTile(deviceLabel: selectedChild?.deviceLabel, icon: Icons.apps_rounded, title: 'App activity', subtitle: 'Not connected', color: mint, detail: 'App activity depends on Android usage-access permission and will be disclosed during setup.'),
              FeatureTile(deviceLabel: selectedChild?.deviceLabel, icon: Icons.volume_up_rounded, title: 'Ring device', subtitle: _sendingRing ? 'Sending…' : (selectedChild == null ? 'Select a child' : 'Send alert'), color: Color(0xFFFF7D91), detail: 'Sends one audible alert request. The Kids Orbit app must be open and visible on the child phone.', onAction: selectedChild == null || _sendingRing ? null : _sendRingToSelected),
              FeatureTile(deviceLabel: selectedChild?.deviceLabel, icon: Icons.folder_rounded, title: 'File sharing', subtitle: 'Not connected', color: Color(0xFF66C8D8), detail: 'File transfer will use an explicit file picker and user-selected files.'),
              FeatureTile(deviceLabel: selectedChild?.deviceLabel, icon: Icons.shield_outlined, title: 'Safety rules', subtitle: 'Not configured', color: Color(0xFFB49BFF), detail: 'Family rules and schedules will be configured with clear notices on the child device.'),
            ],
          ),
          const SizedBox(height: 22),
          const PrivacyCard(),
          const SizedBox(height: 18),
          const Center(child: Text('KIDS ORBIT • FAMILY SAFETY', style: TextStyle(color: Colors.white30, fontSize: 9, letterSpacing: 1.5))),
        ],
      );
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 48, height: 48,
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF6F35E8), Color(0xFF251064)]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x66FFD45A)),
            boxShadow: const [BoxShadow(color: Color(0x333F19A7), blurRadius: 14, offset: Offset(0, 5))],
          ),
          child: const Icon(Icons.shield_rounded, color: Color(0xFFFFD45A), size: 29),
        ),
        const SizedBox(width: 12),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('KIDS ORBIT', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 16, color: Color(0xFFFFE8A0))),
          Text('Family control center', style: TextStyle(color: Colors.white54, fontSize: 11)),
        ])),
        IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ActivityPage())), icon: const Icon(Icons.notifications_none_rounded)),
        const CircleAvatar(backgroundColor: panel, child: Icon(Icons.person_outline_rounded)),
      ]);
}

class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 1.8));
}

Widget _status(String text, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.white.withOpacity(.12), borderRadius: BorderRadius.circular(30)),
      child: Text(text, style: TextStyle(fontSize: 9, letterSpacing: 1, fontWeight: FontWeight.bold, color: color)),
    );

class FeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String detail;
  final String? deviceLabel;
  final VoidCallback? onAction;
  const FeatureTile({super.key, required this.icon, required this.title, required this.subtitle, required this.color, required this.detail, this.deviceLabel, this.onAction});

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: onAction ?? () => showModalBottomSheet(
          context: context,
          backgroundColor: panel,
          showDragHandle: true,
          builder: (_) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Icon(icon, color: color, size: 28), const SizedBox(width: 12), Expanded(child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))), _status('NOT CONNECTED', Colors.orangeAccent)]),
                const SizedBox(height: 16),
                Text(detail, style: const TextStyle(color: Colors.white70, height: 1.5)),
                const SizedBox(height: 14),
                Text(deviceLabel == null ? 'No child selected. Pair a child phone first.' : 'Selected child: $deviceLabel', style: const TextStyle(color: Colors.white54, fontSize: 11, height: 1.4)),
                const SizedBox(height: 6),
                const Text('Status: control service is not connected yet. This button does not start monitoring.', style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.4)),
              ]),
            ),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF24145A), Color(0xFF121D3B)]),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: const Color(0x22FFD45A)),
            boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 14, offset: Offset(0, 6))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Container(width: 38, height: 38, decoration: BoxDecoration(color: color.withOpacity(.14), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 21)),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 3),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 9)),
            ]),
          ]),
        ),
      );
}

class ChildProfilePage extends StatefulWidget {
  final ParentDevice device;
  const ChildProfilePage({super.key, required this.device});

  @override
  State<ChildProfilePage> createState() => _ChildProfilePageState();
}

class _ChildProfilePageState extends State<ChildProfilePage> {
  bool _sendingSync = false;
  String? _commandMessage;

  Future<void> _sendRing() async {
    setState(() { _sendingSync = true; _commandMessage = null; });
    try {
      final id = await KidsOrbitApi.sendCommand(
        deviceId: widget.device.deviceId,
        kind: 'RING',
      );
      if (!mounted) return;
      setState(() => _commandMessage = 'Ring request queued ($id). Kids Orbit must be open on the child phone.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _commandMessage = error.toString().replaceFirst('HttpException: ', ''));
    } finally {
      if (mounted) setState(() => _sendingSync = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Child device')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 12),
            const CircleAvatar(
              radius: 42,
              backgroundColor: Color(0x2236D6B0),
              child: Icon(Icons.phone_android_rounded, color: mint, size: 42),
            ),
            const SizedBox(height: 16),
            Text(widget.device.deviceLabel,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('Paired to this parent account',
                textAlign: TextAlign.center,
                style: TextStyle(color: mint)),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Device information', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  SelectableText('Device ID: ${widget.device.deviceId}',
                      style: const TextStyle(color: Colors.white60, fontSize: 11)),
                  const SizedBox(height: 8),
                  Text('Paired at: ${widget.device.pairedAt ?? 'Not supplied by server'}',
                      style: const TextStyle(color: Colors.white60, fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text('Available controls', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            const Text(
              'Ring plays one system alert when Kids Orbit is open on the child phone. Camera, microphone, location, app activity and screen sharing remain unavailable until their visible, user-approved Android handlers are implemented.',
              style: TextStyle(color: Colors.white60, height: 1.5),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _sendingSync ? null : _sendRing,
              icon: _sendingSync
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.sync_rounded),
              label: Text(_sendingSync ? 'Sending…' : 'Ring child phone'),
            ),
            if (_commandMessage != null) ...[
              const SizedBox(height: 8),
              Text(_commandMessage!, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Unlink device'),
                  content: const Text(
                    'The current gateway API does not yet provide a device-unlink endpoint. The device remains linked; no changes have been made.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
              icon: const Icon(Icons.link_off_rounded),
              label: const Text('Unlink device'),
            ),
          ],
        ),
      );
}
class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key});
  @override
  State<DevicesPage> createState() => _DevicesPageState();
}
class _DevicesPageState extends State<DevicesPage> {
  List<ParentDevice> devices = const [];
  bool loading = true;
  String? error;
  @override
  void initState() { super.initState(); refresh(); }
  Future<void> refresh() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final result = await KidsOrbitApi.getParentDevices();
      if (!mounted) return;
      setState(() { devices = result; loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { loading = false; error = e.toString().replaceFirst('HttpException: ', ''); });
    }
  }
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
    const BrandHeader(), const SizedBox(height: 28),
    Row(children: [
      const Expanded(child: Text('Devices', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
      IconButton(onPressed: loading ? null : refresh, icon: const Icon(Icons.refresh_rounded)),
    ]),
    const SizedBox(height: 8),
    const Text('Devices linked to your family account.', style: TextStyle(color: Colors.white60)),
    const SizedBox(height: 22),
    if (loading)
      const Center(child: Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator()))
    else if (error != null)
      Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)), child: Column(children: [
        const Icon(Icons.cloud_off_rounded, color: Colors.orangeAccent, size: 36), const SizedBox(height: 10),
        Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
        TextButton(onPressed: refresh, child: const Text('Try again')),
      ]))
    else if (devices.isEmpty)
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white10)), child: const Column(children: [
        Icon(Icons.phonelink_off_rounded, size: 48, color: Colors.white38), SizedBox(height: 12),
        Text('No child device connected', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)), SizedBox(height: 6),
        Text('When a child phone completes pairing, it will appear here.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, height: 1.4)),
      ]))
    else
      ...devices.map((device) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18), border: Border.all(color: mint.withOpacity(.25))),
        child: ListTile(
          leading: const CircleAvatar(backgroundColor: Color(0x2236D6B0), child: Icon(Icons.phone_android_rounded, color: mint)),
          title: Text(device.deviceLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: const Text('Linked', style: TextStyle(color: mint, fontSize: 12)),
          trailing: const Icon(Icons.check_circle_rounded, color: mint),
        ),
      )),
    const SizedBox(height: 16),
    FilledButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ParentPairingScreen())).then((_) => refresh()), icon: const Icon(Icons.add), label: const Text('Connect a child device')),
  ]);
}

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  List<ParentDevice> _devices = const [];
  List<ParentActivityEvent> _events = const [];
  String? _selectedDeviceId;
  Map<String, dynamic>? _heartbeat;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String? _loadMoreError;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final devices = await KidsOrbitApi.getParentDevices();
      if (!mounted) return;
      final selected = devices.any((d) => d.deviceId == _selectedDeviceId)
          ? _selectedDeviceId
          : (devices.isEmpty ? null : devices.first.deviceId);
      if (selected == null) {
        setState(() {
          _devices = devices;
          _events = const [];
          _heartbeat = null;
          _selectedDeviceId = null;
          _hasMore = false;
          _loading = false;
        });
        return;
      }
      final activity = await KidsOrbitApi.getParentActivity(deviceId: selected);
      if (!mounted) return;
      setState(() {
        _devices = devices;
        _selectedDeviceId = selected;
        _events = activity['events'] as List<ParentActivityEvent>;
        _heartbeat = activity['heartbeat'] as Map<String, dynamic>?;
        _hasMore = _events.length >= 50;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('HttpException: ', '');
      });
    }
  }

  Future<void> _loadMore() async {
    final deviceId = _selectedDeviceId;
    if (_loading || _loadingMore || !_hasMore || deviceId == null || _events.isEmpty) return;
    final beforeTs = _events.last.timestampMs;
    if (beforeTs <= 0) {
      setState(() => _hasMore = false);
      return;
    }
    setState(() { _loadingMore = true; _loadMoreError = null; });
    try {
      final page = await KidsOrbitApi.getParentActivity(
        deviceId: deviceId,
        limit: 50,
        beforeTs: beforeTs,
      );
      if (!mounted || deviceId != _selectedDeviceId) return;
      final older = page['events'] as List<ParentActivityEvent>;
      setState(() {
        final existing = _events.map((e) => '${e.type}:${e.timestampMs}:${e.receivedAtMs}').toSet();
        _events = [
          ..._events,
          ...older.where((e) => !existing.contains('${e.type}:${e.timestampMs}:${e.receivedAtMs}')),
        ];
        _hasMore = older.length >= 50;
        _loadingMore = false;
        _loadMoreError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _loadMoreError = e.toString().replaceFirst('HttpException: ', '');
      });
    }
  }

  Future<void> _selectDevice(String? value) async {
    if (value == null) return;
    setState(() => _selectedDeviceId = value);
    await _load();
  }

  String _time(int milliseconds) {
    if (milliseconds <= 0) return 'Time not supplied';
    final d = DateTime.fromMillisecondsSinceEpoch(milliseconds).toLocal();
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    final hour = d.hour.toString().padLeft(2, '0');
    final minute = d.minute.toString().padLeft(2, '0');
    return '$y-$m-$day  $hour:$minute';
  }

  String _safeDetails(ParentActivityEvent event) {
    if (event.type == 'NOTIFICATION') {
      final packageName = event.payload['packageName']?.toString() ?? 'Unknown app';
      return 'Notification posted by $packageName (content not shared)';
    }
    if (event.type == 'APP_USAGE') {
      final apps = event.payload['apps'];
      if (apps is! List || apps.isEmpty) return 'No app usage entries in this period';
      return apps.whereType<Map>().take(3).map((app) {
        final packageName = app['packageName']?.toString() ?? 'Unknown app';
        final millis = (app['foregroundMs'] as num?)?.toInt() ?? 0;
        final minutes = (millis / 60000).round();
        final hours = minutes ~/ 60;
        final remainder = minutes % 60;
        final duration = hours > 0 ? '${hours}h ${remainder}m' : '${minutes}m';
        return '$packageName: $duration';
      }).join(' • ');
    }
    const privateKeys = {'message', 'text', 'body', 'content', 'sms', 'notificationtext'};
    final entries = event.payload.entries.where((entry) =>
        !privateKeys.contains(entry.key.toLowerCase().replaceAll('_', ''))).take(4);
    if (entries.isEmpty) return 'No additional details';
    return entries.map((e) => '${e.key}: ${e.value}').join(' • ');
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const BrandHeader(),
          const SizedBox(height: 28),
          Row(children: [
            const Expanded(child: Text('Activity', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
            IconButton(
              tooltip: 'Refresh activity',
              onPressed: _loading || _loadingMore ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ]),
          const SizedBox(height: 8),
          const Text('Timestamped events reported by paired child devices.', style: TextStyle(color: Colors.white60)),
          if (_devices.isNotEmpty) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _devices.any((d) => d.deviceId == _selectedDeviceId) ? _selectedDeviceId : _devices.first.deviceId,
                  dropdownColor: panel,
                  items: _devices.map((d) => DropdownMenuItem(value: d.deviceId, child: Text(d.deviceLabel))).toList(),
                  onChanged: _loading || _loadingMore ? null : _selectDevice,
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator()))
          else if (_error != null)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)),
              child: Column(children: [
                const Icon(Icons.cloud_off_rounded, color: Colors.orangeAccent, size: 36),
                const SizedBox(height: 10),
                Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                TextButton(onPressed: _load, child: const Text('Try again')),
              ]),
            )
          else if (_devices.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(20)),
              child: const Column(children: [
                Icon(Icons.phonelink_off_rounded, size: 42, color: Colors.white38),
                SizedBox(height: 10),
                Text('No child device connected', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                SizedBox(height: 6),
                Text('Pair a child phone to view its authorized activity events.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)),
              ]),
            )
          else ...[
            if (_heartbeat != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  const Icon(Icons.monitor_heart_outlined, color: mint),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Latest device heartbeat', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Received: ${_time((_heartbeat!['receivedAt'] as num?)?.toInt() ?? 0)}', style: const TextStyle(color: Colors.white60, fontSize: 11)),
                  ])),
                ]),
              ),
            if (_events.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(20)),
                child: const Column(children: [
                  Icon(Icons.history_rounded, size: 42, color: Colors.white38),
                  SizedBox(height: 10),
                  Text('No activity events yet', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                  SizedBox(height: 6),
                  Text('Events will appear when the child app reports activity with the required permissions enabled.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, height: 1.4)),
                ]),
              )
            else
              ..._events.map((event) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: blue.withOpacity(.18),
                    child: Icon(
                      event.type == 'LOCATION' ? Icons.location_on_outlined
                          : event.type == 'APP_USAGE' ? Icons.apps_rounded
                          : event.type == 'DEVICE_STATUS' ? Icons.phone_android_rounded
                          : event.type == 'NOTIFICATION' ? Icons.notifications_outlined
                          : Icons.history_rounded,
                      color: const Color(0xFF8EAEFF),
                    ),
                  ),
                  title: Text(event.type.replaceAll('_', ' '), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${_time(event.timestampMs)}\n${_safeDetails(event)}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 11, height: 1.4)),
                  isThreeLine: true,
                ),
              )),
            if (_hasMore || _loadingMore)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 18),
                child: Center(
                  child: OutlinedButton.icon(
                    onPressed: _loadingMore ? null : _loadMore,
                    icon: _loadingMore
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.history_rounded),
                    label: Text(_loadingMore ? 'Loading older activity…' : 'Load older activity'),
                  ),
                ),
              ),
            if (_loadMoreError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_loadMoreError!, textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.orangeAccent, fontSize: 11)),
              ),
            if (!_hasMore && _events.isNotEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8, bottom: 18),
                child: Text('You are viewing all available activity events.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
              ),
          ],
        ],
      );
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
        const BrandHeader(),
        const SizedBox(height: 28),
        const Text('Settings', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 18),
        _setting(Icons.person_outline, 'Parent account', 'Signed-in family account'),
        _setting(Icons.lock_outline, 'Privacy & permissions', 'Review how device permissions are used'),
        _setting(Icons.notifications_none, 'Alerts', 'Notification preferences integration pending'),
        _setting(Icons.help_outline, 'Help & support', 'Kids Orbit setup and support'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            await KidsOrbitApi.parentSignOut();
            if (!context.mounted) return;
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const ParentSignInScreen()),
              (route) => false,
            );
          },
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Sign out of parent account'),
        ),
        const SizedBox(height: 18),
        const PrivacyCard(),
        const SizedBox(height: 20),
        const Center(child: Text('Version 0.1.0 • Preview build', style: TextStyle(color: Colors.white38, fontSize: 11))),
      ]);
}

Widget _setting(IconData icon, String title, String subtitle) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
      child: ListTile(leading: Icon(icon, color: const Color(0xFF8EAEFF)), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 11)), trailing: const Icon(Icons.chevron_right_rounded)),
    );

class PrivacyCard extends StatelessWidget {
  const PrivacyCard({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withOpacity(.06))),
        child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lock_outline_rounded, color: mint),
          SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Privacy & safety first', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 4),
            Text('Sensitive features use clear Android permissions and visible session approval on the child device. No hidden monitoring or permission bypass.', style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4)),
          ])),
        ]),
      );
}


class ParentPairingScreen extends StatefulWidget {
  const ParentPairingScreen({super.key});
  @override
  State<ParentPairingScreen> createState() => _ParentPairingScreenState();
}

class _ParentPairingScreenState extends State<ParentPairingScreen> {
  final code = TextEditingController();
  bool loading = false;
  ParentDevice? linkedDevice;
  String? error;

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> connect() async {
    setState(() { loading = true; error = null; });
    try {
      final device = await KidsOrbitApi.claimChildPairingCode(code: code.text);
      if (!mounted) return;
      setState(() { linkedDevice = device; loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString().replaceFirst('HttpException: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final device = linkedDevice;
    if (device != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Device connected')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.check_circle_rounded, color: mint, size: 82),
              const SizedBox(height: 18),
              const Text('Child device linked successfully!', textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Text('${device.deviceLabel} is now connected to this parent account.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, height: 1.5)),
              const SizedBox(height: 24),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(Icons.check_rounded), label: const Text('Done'))),
            ]),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Connect a child device')),
      body: ListView(padding: const EdgeInsets.all(22), children: [
        const Icon(Icons.phonelink_lock_rounded, size: 66, color: Color(0xFF8EAEFF)),
        const SizedBox(height: 16),
        const Text('Enter child phone code', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('On the child phone, open Kids Orbit Kids and generate its one-time 6-digit code. Enter that code here to link the phone to your parent account.',
            style: TextStyle(color: Colors.white60, height: 1.5)),
        const SizedBox(height: 22),
        TextField(
          controller: code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, letterSpacing: 8, fontWeight: FontWeight.w800),
          decoration: const InputDecoration(labelText: 'Child pairing code', hintText: '000000', counterText: ''),
          onChanged: (_) => setState(() {}),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!, style: const TextStyle(color: Color(0xFFFF8B8B))),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: loading || code.text.trim().length != 6 ? null : connect,
          icon: loading
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.link_rounded),
          label: Text(loading ? 'Connecting…' : 'Connect child phone'),
        ),
      ]),
    );
  }
}

class ChildSetup extends StatefulWidget {
  const ChildSetup({super.key});
  @override
  State<ChildSetup> createState() => _ChildSetupState();
}

class _ChildSetupState extends State<ChildSetup> {
  final labelController = TextEditingController(text: 'Child phone');
  bool understood = false;
  bool creating = false;
  bool waiting = false;
  bool paired = false;
  bool permissionSetupComplete = false;
  bool checking = false;
  String? error;
  ChildPairingCode? pairingCode;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _restoreExistingPairing();
  }

  Future<void> _restoreExistingPairing() async {
    final savedPairing = await KidsOrbitPairing.isPaired();
    if (!mounted) return;
    if (savedPairing) {
      final setupComplete = await KidsOrbitPairing.isPermissionSetupComplete();
      if (!mounted) return;
      setState(() {
        paired = true;
        permissionSetupComplete = setupComplete;
      });
      return;
    }
    final pending = await KidsOrbitPairing.loadPendingCode();
    if (!mounted || pending == null) return;
    setState(() {
      pairingCode = pending;
      waiting = true;
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => checkApproval());
    checkApproval();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    labelController.dispose();
    super.dispose();
  }

  Future<void> generateCode() async {
    setState(() { creating = true; error = null; pairingCode = null; });
    _pollTimer?.cancel();
    try {
      final result = await KidsOrbitPairing.createCode(deviceLabel: labelController.text);
      await KidsOrbitPairing.savePendingCode(result);
      if (!mounted) return;
      setState(() { pairingCode = result; creating = false; waiting = true; });
      _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => checkApproval());
      checkApproval();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        creating = false;
        error = e.toString().replaceFirst('HttpException: ', '');
      });
    }
  }

  Future<void> checkApproval() async {
    final current = pairingCode;
    if (!mounted || !waiting || current == null || checking) return;
    checking = true;
    try {
      final approved = await KidsOrbitPairing.checkPairingStatus(current.code);
      if (approved && mounted) {
        _pollTimer?.cancel();
        setState(() { paired = true; waiting = false; });
      }
    } catch (e) {
      final message = e.toString().replaceFirst('HttpException: ', '');
      if (message.contains('expired_code')) {
        await KidsOrbitPairing.clearPendingCode();
        if (mounted) {
          _pollTimer?.cancel();
          setState(() { waiting = false; error = 'Pairing code expired. Generate a new code.'; });
        }
      }
    } finally {
      checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (paired) {
      if (permissionSetupComplete) return const ChildHomePage();
      return PermissionSetupPage(onComplete: () async {
        await KidsOrbitPairing.markPermissionSetupComplete();
        if (mounted) setState(() => permissionSetupComplete = true);
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Child Device Setup')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        Container(height: 110, decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(24)),
            child: const Icon(Icons.phonelink_setup_rounded, size: 58, color: Color(0xFF8EAEFF))),
        const SizedBox(height: 24),
        const Text('Set up this child phone', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        const Text('This phone will generate its own one-time code. Enter that code in the separate Parent App. The code expires after 10 minutes.',
            style: TextStyle(color: Colors.white60, height: 1.5)),
        const SizedBox(height: 22),
        const SectionLabel('DEVICE DETAILS'),
        const SizedBox(height: 10),
        TextField(controller: labelController, enabled: !waiting,
            decoration: const InputDecoration(labelText: 'Device name', hintText: 'Child phone')),
        const SizedBox(height: 18),
        const SectionLabel('PERMISSIONS & PRIVACY'),
        const SizedBox(height: 10),
        _permission(Icons.location_on_outlined, 'Location', 'Location is shared only after Android permission is granted.'),
        _permission(Icons.notifications_active_outlined, 'Notifications', 'Notification access must be enabled by the device user in Android settings.'),
        _permission(Icons.camera_alt_outlined, 'Camera & microphone', 'Each session requires Android permission and a visible user-approved session.'),
        _permission(Icons.screen_share_outlined, 'Screen sharing', 'Android displays its own screen-capture approval prompt each session.'),
        _permission(Icons.query_stats_outlined, 'App activity', 'Requires Android usage access and clear explanation before enabling.'),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: understood,
          onChanged: waiting || creating ? null : (value) => setState(() => understood = value ?? false),
          title: const Text('I understand and agree to connect this device for the disclosed family safety features.'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(error!, style: const TextStyle(color: Color(0xFFFF8B8B))),
        ],
        if (pairingCode != null) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(22),
                border: Border.all(color: mint.withOpacity(.4))),
            child: Column(children: [
              const Text('YOUR ONE-TIME PAIRING CODE',
                  style: TextStyle(color: Colors.white60, letterSpacing: 1.2, fontSize: 10)),
              const SizedBox(height: 12),
              SelectableText(pairingCode!.code,
                  style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w900, letterSpacing: 9, color: mint)),
              const SizedBox(height: 10),
              Text(waiting ? 'Enter this code in the Parent App. Waiting for parent approval…' : 'Generate a new code to try again.',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 11)),
              const SizedBox(height: 6),
              const Text('Valid for 10 minutes', style: TextStyle(color: Colors.white38, fontSize: 10)),
            ]),
          ),
        ],
        const SizedBox(height: 14),
        FilledButton(
          onPressed: understood && !creating && !waiting ? generateCode : null,
          child: creating
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(waiting ? 'Waiting for parent…' : 'Generate pairing code'),
        ),
      ]),
    );
  }
}


class ChildHomePage extends StatefulWidget {
  const ChildHomePage({super.key});

  @override
  State<ChildHomePage> createState() => _ChildHomePageState();
}

class _ChildHomePageState extends State<ChildHomePage> with WidgetsBindingObserver {
  late final ChildCommandWorker _worker;
  String _commandStatus = 'Starting secure command connection…';
  bool _sharingLocation = false;
  String? _locationStatus;
  bool _sharingUsage = false;
  String? _usageStatus;
  static const MethodChannel _usageChannel = MethodChannel('kids_orbit/usage_access');
  static const MethodChannel _notificationChannel = MethodChannel('kids_orbit/notification_access');
  Timer? _notificationFlushTimer;
  bool _notificationSharingEnabled = false;
  bool _sharingNotifications = false;
  String? _notificationStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _worker = ChildCommandWorker(
      onStatus: (value) {
        if (mounted) setState(() => _commandStatus = value);
      },
      onSessionRequest: _confirmRemoteSessionRequest,
    );
    _worker.start();
    _refreshNotificationPreference();
    _notificationFlushTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _flushNotificationMetadata(),
    );
  }

  Future<bool> _confirmRemoteSessionRequest(String kind) async {
    if (!mounted) return false;
    final title = switch (kind) {
      'START_CAMERA' => 'Parent requests camera access',
      'SWITCH_CAMERA' => 'Parent requests camera switch',
      'START_AUDIO' => 'Parent requests microphone access',
      'START_SCREEN_SHARE' => 'Parent requests screen sharing',
      _ => 'Parent requests a device session',
    };
    final purpose = switch (kind) {
      'START_CAMERA' => 'Camera access would let you share a live camera session.',
      'SWITCH_CAMERA' => 'This would switch the camera used in an active session.',
      'START_AUDIO' => 'Microphone access would let you share live audio.',
      'START_SCREEN_SHARE' => 'Screen sharing would show your screen after a separate Android system approval.',
      _ => 'A device session was requested.',
    };
    final approved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text('$purpose\n\nYou can decline. Camera and microphone Android permissions are requested only when missing; once granted, Android normally keeps them granted and Kids Orbit will not ask again unless you revoke them or Android resets them. You may still approve or decline each requested session here. Screen sharing always needs a fresh Android system approval for every session. Camera, microphone and screen-sharing capture are not implemented yet, so allowing this request does not start capture.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Decline'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Allow request'),
          ),
        ],
      ),
    );
    return approved == true;
  }

  Future<void> _refreshNotificationPreference() async {
    try {
      final enabled = await _notificationChannel.invokeMethod<bool>('getCollectionEnabled') ?? false;
      if (mounted) setState(() => _notificationSharingEnabled = enabled);
      if (enabled) await _flushNotificationMetadata();
    } catch (_) {
      // The generated Android bridge may be unavailable on non-Android targets.
    }
  }

  Future<void> _toggleNotificationSharing() async {
    if (_sharingNotifications) return;
    if (_notificationSharingEnabled) {
      await _notificationChannel.invokeMethod<bool>('setCollectionEnabled', {'enabled': false});
      // Turning sharing off also discards locally queued metadata.
      await _notificationChannel.invokeMethod<void>('clearPending', {'count': 100});
      if (mounted) setState(() {
        _notificationSharingEnabled = false;
        _notificationStatus = 'Notification metadata sharing is off.';
      });
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enable notification metadata sharing?'),
        content: const Text('If enabled, Kids Orbit records only which app posted a notification and its timestamp. It never reads or sends notification titles, message text, OTPs, images or actions. You can turn this off at any time. Android will ask you to grant Notification Access in Settings.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Agree and continue')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _notificationChannel.invokeMethod<bool>('setCollectionEnabled', {'enabled': true});
      final access = await _notificationChannel.invokeMethod<bool>('isEnabled') ?? false;
      if (!access) {
        await _notificationChannel.invokeMethod<void>('openSettings');
        if (mounted) setState(() {
          _notificationSharingEnabled = true;
          _notificationStatus = 'Collection is opted in but paused until you enable Kids Orbit in Android Notification Access settings.';
        });
      } else {
        if (mounted) setState(() {
          _notificationSharingEnabled = true;
          _notificationStatus = 'Metadata-only sharing is enabled.';
        });
        await _flushNotificationMetadata();
      }
    } on PlatformException catch (error) {
      if (mounted) setState(() => _notificationStatus = 'Could not enable notification access: ${error.message ?? error.code}');
    } on MissingPluginException {
      if (mounted) setState(() => _notificationStatus = 'Notification bridge is not available in this Android build yet.');
    }
  }

  Future<void> _flushNotificationMetadata() async {
    if (!mounted || !_notificationSharingEnabled || _sharingNotifications) return;
    _sharingNotifications = true;
    try {
      final access = await _notificationChannel.invokeMethod<bool>('isEnabled') ?? false;
      if (!access) return;
      final raw = await _notificationChannel.invokeMethod<String>('peekPending') ?? '[]';
      final decoded = jsonDecode(raw);
      if (decoded is! List || decoded.isEmpty) return;
      final items = decoded.whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
      await KidsOrbitPairing.reportNotificationMetadata(items);
      await _notificationChannel.invokeMethod<void>('clearPending', {'count': items.length});
      if (mounted) setState(() => _notificationStatus = 'Sent ${items.length} notification app record(s); content was not collected.');
    } catch (error) {
      if (mounted) setState(() => _notificationStatus = 'Notification metadata sync pending: $error');
    } finally {
      _sharingNotifications = false;
    }
  }

  Future<void> _shareCurrentLocation() async {
    if (_sharingLocation) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Share current location?'),
        content: const Text('Kids Orbit will send one current location fix to the connected Parent App. It will not track continuously. You can cancel now.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Share once')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() { _sharingLocation = true; _locationStatus = 'Checking location permission…'; });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Turn on Location in Android quick settings, then try again.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw Exception('Location permission was denied.');
      }
      if (permission == LocationPermission.deniedForever) {
        throw Exception('Location permission is blocked in Android settings.');
      }
      setState(() => _locationStatus = 'Getting one location fix…');
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      await KidsOrbitPairing.reportLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
      );
      if (mounted) setState(() => _locationStatus = 'One location update sent to the Parent App.');
    } catch (error) {
      if (mounted) setState(() => _locationStatus = 'Location not shared: ${error.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => _sharingLocation = false);
    }
  }

  Future<void> _shareUsageSummary() async {
    if (_sharingUsage) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Share app usage summary?'),
        content: const Text('This sends the names of apps and their total foreground time for the last 24 hours to the connected Parent App. It does not send messages, screenshots, keystrokes or app contents. You can cancel.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continue')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() { _sharingUsage = true; _usageStatus = 'Checking Android Usage Access…'; });
    try {
      final enabled = await _usageChannel.invokeMethod<bool>('hasAccess') ?? false;
      if (!enabled) {
        await _usageChannel.invokeMethod<void>('openSettings');
        if (mounted) {
          setState(() => _usageStatus = 'Enable Kids Orbit under Android Usage Access, then return and tap Share summary again.');
        }
        return;
      }
      setState(() => _usageStatus = 'Preparing the last 24-hour summary…');
      final raw = await _usageChannel.invokeMethod<List<dynamic>>('getSummary') ?? const [];
      final apps = raw.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      await KidsOrbitPairing.reportAppUsageSummary(apps);
      if (mounted) {
        setState(() => _usageStatus = 'App usage summary sent to the Parent App (${apps.length} apps).');
      }
    } on PlatformException catch (error) {
      if (mounted) setState(() => _usageStatus = 'Usage summary not shared: ${error.message ?? error.code}');
    } on MissingPluginException {
      if (mounted) setState(() => _usageStatus = 'Usage Access bridge is not available in this Android build yet.');
    } catch (error) {
      if (mounted) setState(() => _usageStatus = 'Usage summary not shared: $error');
    } finally {
      if (mounted) setState(() => _sharingUsage = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _worker.start();
      _refreshNotificationPreference();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _worker.stop();
      if (mounted) setState(() => _commandStatus = 'Paused while Kids Orbit is not visible.');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _worker.stop();
    _notificationFlushTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Kids Orbit'),
          centerTitle: true,
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      colors: [Color(0xFF0C58D8), Color(0xFF03143C)],
                    ),
                    border: Border.all(color: const Color(0xFFFFD45A), width: 3),
                    boxShadow: const [
                      BoxShadow(color: Color(0x5530A7FF), blurRadius: 26, spreadRadius: 2),
                    ],
                  ),
                  child: const Icon(Icons.shield_rounded,
                      color: Color(0xFFFFD45A), size: 76),
                ),
                const SizedBox(height: 24),
                const Text(
                  'You are protected with Kids Orbit',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Stay safe, be kind, and explore the digital world responsibly. Your family uses Kids Orbit to help keep this device safer.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, height: 1.6, fontSize: 14),
                ),
                const SizedBox(height: 22),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    color: panel,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0x66FFD45A)),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.verified_user_rounded,
                          color: Color(0xFFFFD45A), size: 30),
                      SizedBox(height: 9),
                      Text('Kids Orbit is ready',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      SizedBox(height: 6),
                      Text(
                        'This app stays visible on your phone. Camera, microphone and screen sharing are not running. Any future session must be clearly shown and approved on this device.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white60, height: 1.5, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white12)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('Location sharing', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    const Text('Share one current location with your parent only after confirming below. No continuous tracking is active.', style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4)),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _sharingLocation ? null : _shareCurrentLocation,
                      icon: _sharingLocation ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.location_on_outlined),
                      label: Text(_sharingLocation ? 'Sharing…' : 'Share current location once'),
                    ),
                    if (_locationStatus != null) ...[
                      const SizedBox(height: 6),
                      Text(_locationStatus!, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ]),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white12)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('Notification activity', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    const Text('Optional and off by default. With your consent and Android Notification Access, only the app identifier and notification time are recorded locally; they are sent to the Parent App when Kids Orbit is open. Message contents, OTPs and notification text are never read or sent.', style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4)),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _sharingNotifications ? null : _toggleNotificationSharing,
                      icon: Icon(_notificationSharingEnabled ? Icons.notifications_off_outlined : Icons.notifications_active_outlined),
                      label: Text(_notificationSharingEnabled ? 'Turn notification sharing off' : 'Enable metadata-only sharing'),
                    ),
                    if (_notificationStatus != null) ...[
                      const SizedBox(height: 6),
                      Text(_notificationStatus!, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ]),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white12)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('App usage history', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    const Text('Share a one-time summary of app names and foreground time from the last 24 hours. Android requires you to enable Usage Access in Settings. No app content is collected.', style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4)),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _sharingUsage ? null : _shareUsageSummary,
                      icon: _sharingUsage ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.query_stats_rounded),
                      label: Text(_sharingUsage ? 'Preparing summary…' : 'Share app usage summary once'),
                    ),
                    if (_usageStatus != null) ...[
                      const SizedBox(height: 6),
                      Text(_usageStatus!, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ]),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: panel,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.sync_rounded, color: Color(0xFF8EAEFF), size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_commandStatus,
                        style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4))),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'If you need help, talk to your parent or guardian.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFFFFD45A), fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
}

Widget _permission(IconData icon, String title, String description) => Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: const Color(0xFF8EAEFF)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 3),
          Text(description, style: const TextStyle(color: Colors.white54, fontSize: 11, height: 1.4)),
        ])),
      ]),
    );
