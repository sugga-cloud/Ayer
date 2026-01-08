import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/p2p_service.dart';
import '../widgets/progress_item.dart';
import '../widgets/video_background.dart';
import '../widgets/app_header.dart';
import '../widgets/app_card.dart';
import '../widgets/action_button.dart';

class SendingScreen extends StatefulWidget {
  final String deviceName;
  final String deviceIp;
  final List<PlatformFile> files;

  const SendingScreen({
    super.key,
    required this.deviceName,
    required this.deviceIp,
    required this.files,
  });

  @override
  State<SendingScreen> createState() => _SendingScreenState();
}

class _SendingScreenState extends State<SendingScreen> with SingleTickerProviderStateMixin {
  final Map<String, double> progress = {};
  final Map<String, int> totalSize = {};
  final Map<String, int> sentBytes = {};
  bool sending = false;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
    
    _startSend();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _startSend() async {
    final paths = widget.files.where((f) => f.path != null).map((f) => f.path!).toList();
    if (paths.isEmpty) return;
    
    if (mounted) setState(() => sending = true);
    
    await P2PService.sendFiles(widget.deviceIp, paths, onEvent: (evt, data) {
      if (!mounted) return;
      if (evt == 'start') {
        final fname = data['filename'] as String? ?? 'unknown';
        setState(() {
          totalSize[fname] = (data['filesize'] as int?) ?? 0;
          sentBytes[fname] = 0;
          progress[fname] = 0.0;
        });
      } else if (evt == 'progress') {
        final fname = data['filename'] as String? ?? 'unknown';
        final bytes = (data['bytes'] as int?) ?? 0;
        setState(() {
          sentBytes[fname] = (sentBytes[fname] ?? 0) + bytes;
          final tot = (totalSize[fname] ?? 1).toDouble();
          progress[fname] = ((sentBytes[fname] ?? 0) / tot).clamp(0.0, 1.0);
        });
      } else if (evt == 'end') {
        final fname = data['filename'] as String? ?? 'unknown';
        setState(() => progress[fname] = 1.0);
      }
    });
    
    if (mounted) {
      setState(() => sending = false);
      _pulseController.stop(); 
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
                const AppHeader(showBack: false),
                const SizedBox(height: 10),

                // Status Icon
                Center(
                  child: ScaleTransition(
                    scale: Tween(begin: 0.95, end: 1.05).animate(
                      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
                    ),
                    child: Container(
                      width: 90, height: 90,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: sending 
                            ? [const Color(0xffFF7E5F), const Color(0xffFEB47B)]
                            : [const Color(0xff00b09b), const Color(0xff96c93d)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (sending ? Colors.orange : Colors.green).withOpacity(0.3),
                            blurRadius: 20, spreadRadius: 5
                          )
                        ],
                      ),
                      child: Icon(
                        sending ? Icons.rocket_launch_rounded : Icons.check_circle_rounded,
                        size: 40, color: Colors.white
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                Center(
                  child: Text(
                    sending ? "Sending to ${widget.deviceName}" : "Transfer Complete!",
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                ),
                
                const SizedBox(height: 30),
                const Text("FILE PROGRESS", 
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2)),
                const Divider(),

                Expanded(
                  child: ListView.builder(
                    itemCount: widget.files.length,
                    itemBuilder: (context, index) {
                      final f = widget.files[index];
                      return ProgressItem(
                        fileName: f.name,
                        progress: progress[f.name] ?? 0.0,
                      );
                    },
                  ),
                ),

                const SizedBox(height: 20),

                // SECTION: Dynamic Buttons
                // If sending: Show Cancel (Text) + Sending (ActionButton)
                // If done: Show only Done (ActionButton)
                Row(
                  children: [
                    if (sending) ...[
                      Expanded(
                        child: TextButton(
                          onPressed: () {
                            P2PService.abortCurrentSend();
                            Navigator.pop(context);
                          },
                          child: const Text("Cancel", 
                            style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: ActionButton(
                          text: "Sending...",
                          onTap: () {}, // Disable tap while sending
                        ),
                      ),
                    ] else ...[
                      // When not sending, the ActionButton takes the full width automatically
                      Expanded(
                        child: ActionButton(
                          text: "Done",
                          onTap: () => Navigator.pop(context),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}