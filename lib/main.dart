// main.dart
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:scanit/appTheme.dart';
import 'package:scanit/scanner_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase first
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: "AIzaSyCNcCDrElxBEAoxSm7hpQIxOwa31GeiI0c",
      appId: "1:888634645162:android:524f7a46370d0149708ed3",
      messagingSenderId: "888634645162",
      projectId: "scanit-7b6d3",
      storageBucket: "scanit-7b6d3.firebasestorage.app",
    ),
  );

  runApp(
    ChangeNotifierProvider(
      create: (context) => AppTheme(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context);
    
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Scan IT',
      theme: appTheme.themeData,
      home: const QRScannerScreen(),
    );
  }
}