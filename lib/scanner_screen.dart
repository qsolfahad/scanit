import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:scanit/createQRcode.dart';
import 'package:scanit/historyPage.dart';
import 'package:scanit/saveQrCodeList.dart';
import 'package:scanit/setting.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart' as ms;
import 'package:permission_handler/permission_handler.dart';
import 'package:scanit/documentReader.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart'
    as mlkit;
import 'package:wifi_iot/wifi_iot.dart';
import 'package:provider/provider.dart';
import 'package:scanit/appTheme.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';

class QRScannerScreen extends StatefulWidget {
  const QRScannerScreen({super.key});

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> with WidgetsBindingObserver{
  final ms.MobileScannerController cameraController =
      ms.MobileScannerController(
          detectionSpeed: ms.DetectionSpeed.normal,
    returnImage: true, 
      );
  final mlkit.BarcodeScanner _barcodeScanner = mlkit.BarcodeScanner();
  final ImagePicker _picker = ImagePicker();
  final AudioPlayer _audioPlayer = AudioPlayer();

  bool _hasPermission = false;
  bool _isPermissionChecked = false;
  bool _isFlashOn = false;
  bool _isCameraPaused = false;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Settings variables
  bool _vibrationEnabled = true;
  bool _soundEnabled = true;
  bool _autoSaveHistory = true;
  bool _autoOpenLinks = true;
  Uint8List? _lastScannedImage;
  String? _userId;

  // 🔥 custom drawer state
  bool _isDrawerOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkCameraPermission();
    _loadSettings();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      print('resumed');
      _loadSettings(); // reload when screen resumes
    }
  }
  
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    print("Loading settings...");
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _vibrationEnabled = prefs.getBool('vibration_enabled') ?? true;
      _soundEnabled = prefs.getBool('sound_enabled') ?? true;
      _autoSaveHistory = prefs.getBool('auto_save_history') ?? true;
      _autoOpenLinks = prefs.getBool('auto_open_links') ?? true;
    });
  }

  Future<void> _checkCameraPermission() async {
    final status = await Permission.camera.status;
    setState(() {
      _hasPermission = status.isGranted;
      _isPermissionChecked = true;
    });

    if (!_hasPermission) {
      await Permission.camera.request();
      final newStatus = await Permission.camera.status;
      setState(() {
        _hasPermission = newStatus.isGranted;
      });
    }
  }

  Future<void> _playScanSound() async {
    if (_soundEnabled) {
      try {
        await _audioPlayer.play(AssetSource('sounds/scan_sound.mp3'));
      } catch (e) {
        try {
          await _audioPlayer.play(AssetSource('sounds/beep.mp3'));
        } catch (e2) {
          _audioPlayer.play(AssetSource('sounds/click.mp3')).catchError((e3) {
            print('All sound options failed: $e3');
          });
        }
      }
    }
  }

  Future<void> _triggerVibration() async {
    if (_vibrationEnabled) {
      if (await Vibration.hasVibrator() ?? false) {
        await Vibration.vibrate(duration: 100);
      }
    }
  }
Future<void> _pickImageAndScan() async {
  final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
  if (image == null) return;

  final inputImage = mlkit.InputImage.fromFile(File(image.path));
  final List<mlkit.Barcode> barcodes =
      await _barcodeScanner.processImage(inputImage);

  // Convert picked file into Uint8List for _showResultScreen
  final Uint8List imageBytes = await File(image.path).readAsBytes();

  if (barcodes.isNotEmpty) {
    _showResultScreen(barcodes.first.rawValue ?? "", imageBytes);
  } else {
    _showResultScreen("No QR code found in this image.", imageBytes);
  }
}

  

  Future<String?> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('userId');
  }

  Future<void> _setUserId(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('userId', userId);
  }

  Future<void> _saveScanLocally(Map<String, dynamic> scanEntry) async {
    if (!_autoSaveHistory) return;

    final prefs = await SharedPreferences.getInstance();
    List<String> existingScans = prefs.getStringList('scans') ?? [];
    existingScans.add(jsonEncode(scanEntry));
    await prefs.setStringList('scans', existingScans);
  }

  Future<void> _saveScanLog(String value, String type) async {
    if (!_autoSaveHistory) return;

    String? userId = await _getUserId();

    if (userId == null) {
      final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user;
      userId = user?.uid;
      if (userId != null) {
        await _setUserId(userId);
      }
    }

    if (userId == null) return;

    final scanEntry = {
      'value': value,
      'type': type,
      'timestamp': DateTime.now().toIso8601String(),
    };

    await _firestore
        .collection('users')
        .doc(userId)
        .collection('scans')
        .add({
      'value': value,
      'type': type,
      'timestamp': FieldValue.serverTimestamp(),
    });

    await _saveScanLocally(scanEntry);
  }

  Future<void> _handleBarcode(String value, Uint8List? image) async {
    if (value.isEmpty) {
      _showResultScreen("No data found", image);
      return;
    }

    await _playScanSound();
    await _triggerVibration();

    String type = "text";

    if (value.startsWith("WIFI:")) {
      type = "wifi";
      final ssidMatch = RegExp(r"S:([^;]+);").firstMatch(value);
      final passMatch = RegExp(r"P:([^;]+);").firstMatch(value);
      final typeMatch = RegExp(r"T:([^;]+);").firstMatch(value);

      final ssid = ssidMatch?.group(1) ?? "";
      final password = passMatch?.group(1) ?? "";
      final encryption = typeMatch?.group(1) ?? "nopass";

      if (ssid.isNotEmpty) {
        bool connected = await WiFiForIoTPlugin.connect(
          ssid,
          password: password.isNotEmpty ? password : null,
          security: encryption.toLowerCase().contains("wpa")
              ? NetworkSecurity.WPA
              : encryption.toLowerCase().contains("wep")
                  ? NetworkSecurity.WEP
                  : NetworkSecurity.NONE,
        );

        _showResultScreen(
            connected ? "✅ Connected to $ssid" : "❌ Failed to connect $ssid", 
            image);
        await _saveScanLog(value, type);
        return;
      }
    } else if (Uri.tryParse(value)?.isAbsolute == true) {
      type = "url";
      await _saveScanLog(value, type);

      if (_autoOpenLinks) {
        await launchUrl(Uri.parse(value), mode: LaunchMode.externalApplication);
        // Still show the result screen after launching URL
        _showResultScreen("URL detected: $value", image);
      } else {
        _showResultScreen("URL detected: $value", image);
      }
      return;
    }

    await _saveScanLog(value, type);
    _showResultScreen(value, image);
  }

  void _handleMsBarcode(ms.BarcodeCapture capture) {
    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final value = barcodes.first.rawValue ?? "";
    if (value.isEmpty) return;

    // Store the image from capture
    final image = capture.image;
    
    // Then handle the barcode
    _handleBarcode(value, image);
    
    // Stop camera after storing the image
    cameraController.stop();
    setState(() => _isCameraPaused = true);
  }

  void _showResultScreen(String result, Uint8List? image) {
    cameraController.stop();
    setState(() => _isCameraPaused = true);
    
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ScanResultScreen(
          result: result,
          image: image,
          onBack: () {
            Navigator.pop(context);
            cameraController.start();
            setState(() => _isCameraPaused = false);
          },
        ),
      ),
    );
  }

  Color _getPrimaryColor(BuildContext context) =>
      Provider.of<AppTheme>(context, listen: false).primaryColor;

  Color _getBackgroundColor(BuildContext context) =>
      Provider.of<AppTheme>(context, listen: false)
          .themeData
          .scaffoldBackgroundColor;

  Color _getTextColor(BuildContext context) =>
      Provider.of<AppTheme>(context, listen: false)
              .themeData
              .textTheme
              .bodyLarge
              ?.color ??
          Colors.white;

  Color _getSurfaceColor(BuildContext context) =>
      Provider.of<AppTheme>(context, listen: false).themeData.colorScheme.surface;

  Widget _buildDrawer(BuildContext context) {
    final backgroundColor = _getBackgroundColor(context);
    final textColor = _getTextColor(context);
    final primaryColor = _getPrimaryColor(context);

    return SafeArea(
      child: Container(
        color: backgroundColor,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: primaryColor),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset('assets/logo.png', height: 40, width: 50),
                  Text(
                    'Scan IT',
                    style: GoogleFonts.saira(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            _buildDrawerItem(Icons.history, 'History', () {
              cameraController.stop();
              setState(() => _isCameraPaused = true);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HistoryPage()),
              );
            }, context),
            _buildDrawerItem(Icons.qr_code, 'MyQR', () {
              cameraController.stop();
              setState(() => _isCameraPaused = true);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SavedQrCodesPage()),
              );
            }, context),
            _buildDrawerItem(Icons.create, 'Create QR', () {
              cameraController.stop();
              setState(() => _isCameraPaused = true);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const QrGeneratorPage()),
              );
            }, context),
            _buildDrawerItem(Icons.settings, 'Settings', () {
              cameraController.stop();
              setState(() => _isCameraPaused = true);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ).then((_) => _loadSettings());
            }, context),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem(
      IconData icon, String title, VoidCallback onTap, BuildContext context) {
    final textColor = _getTextColor(context);
    return ListTile(
      leading: Icon(icon, color: textColor),
      title:
          Text(title, style: GoogleFonts.roboto(color: textColor, fontSize: 16)),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = _getBackgroundColor(context);
    final textColor = _getTextColor(context);

    return 
    WillPopScope(
    onWillPop: () async {
      if (_isDrawerOpen) {
        setState(() => _isDrawerOpen = false);
        return false; // ✅ Prevent app from closing
      }
      return true; // ✅ Allow normal back behavior if drawer is closed
    },
    child: Scaffold(
      body: Stack(
        children: [
          Scaffold(
            appBar: AppBar(
              backgroundColor: backgroundColor,
              elevation: 0,
              leading: IconButton(
                icon: Icon(Icons.menu, color: textColor),
                onPressed: () {
                  setState(() => _isDrawerOpen = true);
                },
              ),
            ),
            backgroundColor: backgroundColor,
            body: _buildBody(context),
            floatingActionButton: _buildFloatingButtons(context),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 300),
            left: _isDrawerOpen ? 0 : -MediaQuery.of(context).size.width,
            top: 0,
            bottom: 0,
            width: MediaQuery.of(context).size.width,
            child: Material(
              child: Stack(
                children: [
                  _buildDrawer(context),
                  Positioned(
                    top: 40,
                    right: 20,
                    child: IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () {
                        setState(() => _isDrawerOpen = false);
                      },
                    ),
                  )
                ],
              ),
            ),
          ),
        ],
      ),
    ));
  }

  Widget _buildFloatingButtons(BuildContext context) {
    final primaryColor = _getPrimaryColor(context);
    final surfaceColor = _getSurfaceColor(context);
    final textColor = _getTextColor(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton(
          heroTag: "flash",
          backgroundColor: surfaceColor,
          onPressed: () {
            setState(() => _isFlashOn = !_isFlashOn);
            cameraController.toggleTorch().catchError((e) {
              setState(() => _isFlashOn = !_isFlashOn);
              print('Error toggling flash: $e');
            });
          },
          child: Icon(
            _isFlashOn ? Icons.flash_on : Icons.flash_off,
            color: textColor,
          ),
        ),
        const SizedBox(height: 12),
        FloatingActionButton(
          heroTag: "doc",
          backgroundColor: primaryColor,
          onPressed: () {
            cameraController.stop();
            setState(() => _isCameraPaused = true);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DocumentReaderScreen()),
            );
          },
          child: const Icon(Icons.description, color: Colors.white),
        ),
        const SizedBox(height: 12),
        FloatingActionButton(
          heroTag: "gallery",
          backgroundColor: surfaceColor,
          onPressed: _pickImageAndScan,
          child: Icon(Icons.photo, color: textColor),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    final textColor = _getTextColor(context);
    final primaryColor = _getPrimaryColor(context);

    if (!_isPermissionChecked) {
      return Center(child: CircularProgressIndicator(color: primaryColor));
    }

    if (!_hasPermission) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Camera permission required',
                style: GoogleFonts.roboto(color: textColor, fontSize: 18)),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _checkCameraPermission,
              style: ElevatedButton.styleFrom(backgroundColor: primaryColor),
              child: const Text('Grant Permission',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        ms.MobileScanner(
          
          controller: cameraController,
          onDetect: (capture) {
           
            _handleMsBarcode(capture);
          },
        ),
        _buildOverlay(context),
        if (_isCameraPaused)
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Text(
                      (_isCameraPaused)
                          ? 'Tap to scan again'
                          : 'Align the QR code within the frame to scan\nor pick from gallery',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.roboto(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FloatingActionButton(
                    heroTag: "scanAgain",
                    backgroundColor: primaryColor,
                    onPressed: () {
                      cameraController.start();
                      _loadSettings(); 
                      setState(() {
                        _isCameraPaused = false;
                      });
                    },
                    child: const Icon(Icons.qr_code, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildOverlay(BuildContext context) {
    final textColor = _getTextColor(context);

    return Column(
      children: [
        const Spacer(),
        Text('Smart Scanner',
            style: GoogleFonts.roboto(
                color: textColor, fontSize: 28, fontWeight: FontWeight.w600)),
        const SizedBox(height: 30),
        Center(
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20)),
            child: Stack(
              children: [
                _buildCorner(Alignment.topLeft, textColor),
                _buildCorner(Alignment.topRight, textColor),
                _buildCorner(Alignment.bottomLeft, textColor),
                _buildCorner(Alignment.bottomRight, textColor),
              ],
            ),
          ),
        ),
        const SizedBox(height: 30),
        const Spacer(flex: 2),
      ],
    );
  }

  Widget _buildCorner(Alignment alignment, Color color) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: (alignment == Alignment.topLeft ||
                      alignment == Alignment.bottomLeft)
                  ? color
                  : Colors.transparent,
              width: 4,
            ),
            top: BorderSide(
              color: (alignment == Alignment.topLeft ||
                      alignment == Alignment.topRight)
                  ? color
                  : Colors.transparent,
              width: 4,
            ),
            right: BorderSide(
              color: (alignment == Alignment.topRight ||
                      alignment == Alignment.bottomRight)
                  ? color
                  : Colors.transparent,
              width: 4,
            ),
            bottom: BorderSide(
              color: (alignment == Alignment.bottomLeft ||
                      alignment == Alignment.bottomRight)
                  ? color
                  : Colors.transparent,
              width: 4,
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    cameraController.dispose();
    _barcodeScanner.close();
    WidgetsBinding.instance.removeObserver(this);
    _audioPlayer.dispose();
    super.dispose();
  }
}

// New Screen for displaying scan results
class ScanResultScreen extends StatelessWidget {
  final String result;
  final Uint8List? image;
  final VoidCallback onBack;

  const ScanResultScreen({
    super.key,
    required this.result,
    required this.image,
    required this.onBack,
  });

  Color _getPrimaryColor(BuildContext context) =>
      Provider.of<AppTheme>(context, listen: false).primaryColor;

  Color _getBackgroundColor(BuildContext context) =>
      Provider.of<AppTheme>(context, listen: false)
          .themeData
          .scaffoldBackgroundColor;

  Color _getTextColor(BuildContext context) =>
      Provider.of<AppTheme>(context, listen: false)
              .themeData
              .textTheme
              .bodyLarge
              ?.color ??
          Colors.white;

  @override
  Widget build(BuildContext context) {
    final backgroundColor = _getBackgroundColor(context);
    final textColor = _getTextColor(context);
    final primaryColor = _getPrimaryColor(context);
print("Building ScanResultScreen with result: $image");
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: textColor),
          onPressed: onBack,
        ),
        title: Text(
          'Scan Result',
          style: GoogleFonts.roboto(color: textColor),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (image != null)
              Container(
                width: double.infinity,
                height: 250,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: primaryColor.withOpacity(0.3)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    image!,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            if (image != null) const SizedBox(height: 20),
            Text(
              'Scanned Content:',
              style: GoogleFonts.roboto(
                color: textColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: primaryColor.withOpacity(0.3)),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    result,
                    style: GoogleFonts.roboto(
                      color: textColor,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onBack,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: Text(
                  'Scan Again',
                  style: GoogleFonts.roboto(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}