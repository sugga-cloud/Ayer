import 'package:flutter/material.dart';
import 'package:ayer/widgets/video_background.dart';
import 'package:ayer/widgets/app_header.dart';
import 'package:ayer/widgets/action_button.dart';
import 'package:ayer/widgets/app_card.dart';
import 'package:ayer/screens/send_screen.dart';
import 'package:ayer/screens/receive_screen.dart';

class ModeScreen extends StatelessWidget {
  const ModeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VideoBackground(
        child: SafeArea(
          child: AppCard(
            child: Column(
              children: [
                const AppHeader(),

                const SizedBox(height: 20),

                // Mode Icon
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xffFF7E5F), Color(0xffFEB47B)],
                    ),
                    borderRadius: BorderRadius.circular(40),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x55FF7E5F),
                        blurRadius: 25,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child:
                      const Icon(Icons.send, size: 60, color: Colors.white),
                ),

                const SizedBox(height: 18),

                const Text(
                  "Ayer Connect",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 4),

                const Text(
                  "Peer-to-Peer Sharing",
                  style: TextStyle(color: Colors.grey),
                ),

                const Spacer(),

                ActionButton(
                  text: "Send Files",
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SendScreen()),
                  ),
                ),

                ActionButton(
                  text: "Receive Files",
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ReceiveScreen()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
