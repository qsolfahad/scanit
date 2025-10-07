import 'package:flutter/material.dart';
import 'package:scanit/scanner_screen.dart';
 // Import your scanner screen

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateToScanner();
  }

  void _navigateToScanner() {
    // Navigate to scanner screen after 3 seconds
    Future.delayed(const Duration(seconds: 3), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const QRScannerScreen()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF581BFF), // #581BFF
              const Color(0xFF4602FF), // #4602FF
            ],
          ),
        ),
        child: Column(
          children: [
            // Top time display
            
            const Spacer(),
            
            // Logo in the center
            Center(
              child: Image.asset(
                'assets/logo.png',
                width: 120,
                height: 120,
                fit: BoxFit.contain,
              ),
            ),
            
            const Spacer(),
            
            // Powered by text
           Center(
              child: Image.asset(
                'assets/buslogo.png',
                width: 200,
             
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  String _getCurrentTime() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }
}