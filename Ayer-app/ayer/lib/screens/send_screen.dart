import 'receive_screen.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/file_service.dart';
import '../services/p2p_service.dart';
import '../widgets/device_card.dart';
import '../widgets/app_header.dart';
import '../widgets/video_background.dart';
import '../widgets/app_card.dart';
import '../widgets/action_button.dart';
import 'sending_screen.dart';
import 'qr_scan_screen.dart';

class SendScreen extends StatefulWidget {
  const SendScreen({super.key});

  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  List<PlatformFile> files = [];

  @override
  void initState() {
    super.initState();
    // 1. FLUSH: Clear local file list and discovered peers when screen opens
    _flushState();
    P2PService.startDiscoveryListener();
  }

  void _flushState() {
    setState(() => files = []);
    // Assuming your P2PService has a way to clear current peers list
    P2PService.peers.value = []; 
  }

  void pickFiles() async {
    final picked = await FileService.pickFiles();
    if (picked.isNotEmpty) {
      setState(() => files.addAll(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VideoBackground(
        child: SafeArea(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppHeader(showBack: true),
                const SizedBox(height: 12),

                // SECTION: Header & Actions
                Row(
                  children: [
                    Container(
                      width: 80, height: 80,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xffFF7E5F), Color(0xffFEB47B)]),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))],
                      ),
                      child: const Icon(Icons.send_rounded, size: 36, color: Colors.white),
                    ),
                    const SizedBox(width: 16),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Send Files", style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                        Text("Select files to begin", style: TextStyle(color: Colors.grey)),
                      ],
                    )
                  ],
                ),

                const SizedBox(height: 20),

                // SECTION: Primary Buttons (Uses your custom ActionButton)
                ActionButton(text: "Add Files", onTap: pickFiles),
                ActionButton(text: "Scan Receiver QR", onTap: _handleQRScan),

                const SizedBox(height: 24),

                // SECTION: Selected Files List
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("SELECTED FILES (${files.length})", 
                         style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2)),
                    if (files.isNotEmpty)
                      GestureDetector(
                        onTap: () => setState(() => files.clear()),
                        child: const Text("Clear All", style: TextStyle(color: Colors.red, fontSize: 12)),
                      ),
                  ],
                ),
                const Divider(),

                Expanded(
                  flex: 2,
                  child: files.isEmpty
                      ? _buildEmptyState(Icons.file_present_rounded, "No files selected")
                      : ListView.builder(
                          itemCount: files.length,
                          itemBuilder: (context, index) {
                            final f = files[index];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: ListTile(
                                dense: true,
                                leading: const Icon(Icons.insert_drive_file, color: Colors.orange),
                                title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                subtitle: Text('${(f.size / 1024).toStringAsFixed(1)} KB', style: const TextStyle(fontSize: 11)),
                                trailing: IconButton(
                                  icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent, size: 20),
                                  onPressed: () => setState(() => files.removeAt(index)),
                                ),
                              ),
                            );
                          },
                        ),
                ),

                const SizedBox(height: 16),

                // SECTION: Nearby Devices
                const Text("NEARBY DEVICES", 
                     style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2)),
                const SizedBox(height: 8),

                Expanded(
                  flex: 2,
                  child: ValueListenableBuilder<List<Peer>>(
                    valueListenable: P2PService.peers,
                    builder: (context, list, _) {
                      if (list.isEmpty) return _buildEmptyState(Icons.radar, "Searching for devices...");
                      return ListView.separated(
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemCount: list.length,
                        itemBuilder: (context, index) {
                          final p = list[index];
                          return DeviceCard(
                            name: p.name,
                            onTap: () => _navigateToSending(p.name, p.ip),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(IconData icon, String label) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.grey.shade300, size: 40),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
        ],
      ),
    );
  }

  // --- Helpers ---

  Future<void> _handleQRScan() async {
    final payload = await Navigator.push(context, MaterialPageRoute(builder: (_) => const QRScanScreen()));
    if (payload == null || payload is! Map<String, dynamic>) return;

    final type = payload['type'] as String? ?? '';
    if (type == 'http-share') {
      _showHttpShareSnack();
      return;
    }

    final ip = payload['ip'] as String? ?? '';
    final name = payload['deviceName'] as String? ?? (payload['hostname'] as String? ?? ip);
    _navigateToSending(name, ip);
  }

  void _navigateToSending(String name, String ip) {
    final paths = files.where((f) => f.path != null).map((f) => f.path!).toList();
    if (paths.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select files first!')));
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => SendingScreen(deviceName: name, deviceIp: ip, files: files)));
  }

  void _showHttpShareSnack() {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('Download request detected.'),
      action: SnackBarAction(label: 'Receive', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReceiveScreen()))),
    ));
  }
}