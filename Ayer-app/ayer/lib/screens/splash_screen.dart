import 'package:flutter/material.dart';
import 'package:ayer/screens/mode_screen.dart';
import '../widgets/video_background.dart';
import '../widgets/app_card.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const ModeScreen()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VideoBackground(
        child: SafeArea(
          child: AppCard(
            child: Center(
              child: Text(
                "Ayer",
                style: TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.w900,
                  color: Colors.orange.shade700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
