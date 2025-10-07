import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:gallery_saver_plus/gallery_saver.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:scanit/appTheme.dart';
import 'package:screenshot/screenshot.dart';
import 'package:provider/provider.dart';

class QrGeneratorPage extends StatefulWidget {
  const QrGeneratorPage({Key? key}) : super(key: key);

  @override
  State<QrGeneratorPage> createState() => _QrGeneratorPageState();
}

class _QrGeneratorPageState extends State<QrGeneratorPage> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  final ScreenshotController _screenshotController = ScreenshotController();
  final _formKey = GlobalKey<FormState>();

  String? _selectedType;
  String? _qrData;

  // Controllers for fields
  final _textController = TextEditingController();
  final _ssidController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailController = TextEditingController();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  final _phoneController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  // Helper methods to get theme colors
  Color _getPrimaryColor(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context, listen: false);
    return appTheme.primaryColor;
  }

  Color _getBackgroundColor(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context, listen: false);
    return appTheme.themeData.scaffoldBackgroundColor;
  }

  Color _getTextColor(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context, listen: false);
    return appTheme.themeData.textTheme.bodyLarge?.color ?? Colors.white;
  }

  Color _getSurfaceColor(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context, listen: false);
    return appTheme.themeData.colorScheme.surface;
  }

  Color _getHintColor(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context, listen: false);
    return appTheme.isDarkMode ? Colors.grey : Colors.grey[600]!;
  }

  Future<String?> _getUserId() async {
    final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user;
    return user?.uid;
  }

  Future<void> _saveToGallery() async {
    if (_qrData == null) return;

    final Uint8List? image = await _screenshotController.capture();
    if (image != null) {
      final directory = await getTemporaryDirectory();
      final filePath =
          "${directory.path}/qr_${DateTime.now().millisecondsSinceEpoch}.png";
      final file = File(filePath);
      await file.writeAsBytes(image);

      await GallerySaver.saveImage(file.path, albumName: "QR Codes");

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Saved to Gallery"),
            backgroundColor: _getPrimaryColor(context),
          ),
        );
      }
    }
  }

  Future<void> _saveToFirestore() async {
    if (_qrData == null || _selectedType == null) return;

    final userId = await _getUserId();
    if (userId == null) return;

    await _firestore
        .collection("users")
        .doc(userId)
        .collection("generated_qrcodes")
        .add({
      "value": _qrData,
      "type": _selectedType,
      "timestamp": FieldValue.serverTimestamp(),
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Saved to App"),
        backgroundColor: _getPrimaryColor(context),
      ),
    );
  }

  String _buildQrData() {
    switch (_selectedType) {
      case "URL":
        return _textController.text.trim();
      case "Text":
        return _textController.text.trim();
      case "WiFi":
        return "WIFI:S:${_ssidController.text.trim()};T:WPA;P:${_passwordController.text.trim()};;";
      case "Email":
        return "mailto:${_emailController.text.trim()}?subject=${_subjectController.text.trim()}&body=${_messageController.text.trim()}";
      case "Phone":
        return "tel:${_phoneController.text.trim()}";
      case "SMS":
        return "sms:${_phoneController.text.trim()}?body=${_messageController.text.trim()}";
      case "Location":
        return "geo:${_latController.text.trim()},${_lngController.text.trim()}";
      default:
        return _textController.text.trim();
    }
  }

  Widget _buildFields() {
    switch (_selectedType) {
      case "URL":
        return _buildInput("Enter URL", _textController);
      case "Text":
        return _buildInput("Enter Text", _textController);
      case "WiFi":
        return Column(
          children: [
            _buildInput("WiFi SSID", _ssidController),
            const SizedBox(height: 10),
            _buildInput("Password", _passwordController, obscure: true),
          ],
        );
      case "Email":
        return Column(
          children: [
            _buildInput("Recipient Email", _emailController),
            const SizedBox(height: 10),
            _buildInput("Subject", _subjectController),
            const SizedBox(height: 10),
            _buildInput("Message", _messageController),
          ],
        );
      case "Phone":
        return _buildInput("Enter Phone Number", _phoneController);
      case "SMS":
        return Column(
          children: [
            _buildInput("Phone Number", _phoneController),
            const SizedBox(height: 10),
            _buildInput("Message", _messageController),
          ],
        );
      case "Location":
        return Column(
          children: [
            _buildInput("Latitude", _latController),
            const SizedBox(height: 10),
            _buildInput("Longitude", _lngController),
          ],
        );
      default:
        return Container();
    }
  }

  Widget _buildInput(String hint, TextEditingController controller,
      {bool obscure = false}) {
    final textColor = _getTextColor(context);
    final primaryColor = _getPrimaryColor(context);
    final hintColor = _getHintColor(context);

    return TextFormField(
      controller: controller,
      obscureText: obscure,
      style: TextStyle(color: textColor),
      validator: (val) => val == null || val.isEmpty ? "Required" : null,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: hintColor),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: primaryColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: primaryColor, width: 2),
        ),
        border: OutlineInputBorder(
          borderSide: BorderSide(color: primaryColor),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = _getBackgroundColor(context);
    final textColor = _getTextColor(context);
    final primaryColor = _getPrimaryColor(context);
    final surfaceColor = _getSurfaceColor(context);
    final hintColor = _getHintColor(context);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        title: Text("QR Code Generator", style: TextStyle(color: textColor)),
        iconTheme: IconThemeData(color: textColor),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              DropdownButtonFormField<String>(
                value: _selectedType,
                dropdownColor: surfaceColor,
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  labelText: "Select QR Type",
                  labelStyle: TextStyle(color: textColor),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: primaryColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: primaryColor, width: 2),
                  ),
                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: primaryColor),
                  ),
                ),
                items: [
                  "URL",
                  "Text",
                  "WiFi",
                  "Email",
                  "Phone",
                  "SMS",
                  "Location"
                ]
                    .map((e) => DropdownMenuItem(
                          value: e,
                          child: Text(e, style: TextStyle(color: textColor)),
                        ))
                    .toList(),
                onChanged: (val) => setState(() => _selectedType = val),
                validator: (val) => val == null ? "Please select type" : null,
              ),
              const SizedBox(height: 16),

              if (_selectedType != null) _buildFields(),
              const SizedBox(height: 20),

              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: () {
                  if (_formKey.currentState!.validate()) {
                    setState(() {
                      _qrData = _buildQrData();
                    });
                  }
                },
                child: Text("Generate QR Code",
                    style: TextStyle(color: Colors.white, fontSize: 16)),
              ),

              const SizedBox(height: 20),

              if (_qrData != null)
                Center(
                  child: Screenshot(
                    controller: _screenshotController,
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(16),
                      child: QrImageView(
                        data: _qrData!,
                        size: 200,
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 20),

              if (_qrData != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                      onPressed: _saveToGallery,
                      icon: Icon(Icons.save, color: Colors.white),
                      label: Text("Save to Gallery",
                          style: TextStyle(color: Colors.white)),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                      onPressed: _saveToFirestore,
                      icon: Icon(Icons.cloud, color: Colors.white),
                      label: Text("Save to App",
                          style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}