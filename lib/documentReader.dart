import 'dart:developer';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gallery_saver_plus/gallery_saver.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_painter/image_painter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:scanit/appTheme.dart';
import 'package:scanit/cropper_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DocumentReaderScreen extends StatefulWidget {
  const DocumentReaderScreen({Key? key}) : super(key: key);

  @override
  State<DocumentReaderScreen> createState() => _DocumentReaderScreenState();
}

class _DocumentReaderScreenState extends State<DocumentReaderScreen> {
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickAndEditImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;
    await _openEditor(File(image.path));
  }

  Future<void> _captureAndEditImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.camera);
    if (image == null) return;
    await _openEditor(File(image.path));
  }

  Future<void> _openEditor(File file) async {
    final croppedBytes = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CustomCropperScreen(imageFile: file),
      ),
    );

    if (croppedBytes == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditImageScreen(imageBytes: croppedBytes as Uint8List),
      ),
    );
  }

  Color _getPrimaryColor(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context, listen: true);
    return appTheme.primaryColor;
  }

  Color _getBackgroundColor(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context, listen: true);
    return appTheme.themeData.scaffoldBackgroundColor;
  }

  Color _getTextColor(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context, listen: true);
    return appTheme.themeData.textTheme.bodyLarge?.color ?? Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = _getBackgroundColor(context);
    final textColor = _getTextColor(context);
    final primaryColor = _getPrimaryColor(context);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: const Text("Image Editor"),
        backgroundColor: backgroundColor,
        foregroundColor: textColor,
        iconTheme: IconThemeData(color: textColor),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 40),
            Center(
              child: Text(
                "Pick or capture an image to edit",
                style: TextStyle(color: textColor, fontSize: 16),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: "gallery",
            backgroundColor: primaryColor,
            onPressed: _pickAndEditImage,
            child: Icon(Icons.photo, color: Colors.white),
          ),
          const SizedBox(height: 12),
          FloatingActionButton(
            heroTag: "camera",
            backgroundColor: primaryColor,
            onPressed: _captureAndEditImage,
            child: Icon(Icons.camera_alt, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class EditImageScreen extends StatefulWidget {
  final Uint8List imageBytes;
  const EditImageScreen({Key? key, required this.imageBytes}) : super(key: key);

  @override
  State<EditImageScreen> createState() => _EditImageScreenState();
}

class _EditImageScreenState extends State<EditImageScreen> {
  final controller = ImagePainterController();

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

  Color _getIconColor(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context, listen: false);
    return appTheme.themeData.iconTheme.color ?? Colors.white;
  }

  Future<void> saveEditedImage(Uint8List imageBytes) async {
    try {
      final dir = await getTemporaryDirectory();
      final filePath = '${dir.path}/edited_image_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final file = File(filePath);
      await file.writeAsBytes(imageBytes);

      final result = await GallerySaver.saveImage(
        file.path,
        albumName: "ScanIt",
      );

      if (result == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Image saved to gallery!"),
            backgroundColor: _getPrimaryColor(context),
          ),
        );
      }
    } catch (e) {
      log("Error saving image: $e");
      // ScaffoldMessenger.of(context).showSnackBar(
      //   SnackBar(
      //     content: Text("Error saving image: $e"),
      //     backgroundColor: Colors.red,
      //   ),
      // );
    }
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = _getBackgroundColor(context);
    final textColor = _getTextColor(context);
    final primaryColor = _getPrimaryColor(context);
    final iconColor = _getIconColor(context);

    return Scaffold(
      appBar: AppBar(
        title: Text("Paint & Edit", style: TextStyle(color: textColor)),
        backgroundColor: backgroundColor,
        foregroundColor: textColor,
        iconTheme: IconThemeData(color: textColor),
        actions: [
          IconButton(
            icon: Icon(Icons.check, color: textColor),
            onPressed: () async {
              final result = await controller.exportImage();
              if (result != null) {
                await saveEditedImage(result);
                Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: ImagePainter.memory(
          widget.imageBytes,
          controller: controller,
          scalable: true,
          showControls: true,
          controlsAtTop: true,
          controlsBackgroundColor: backgroundColor.withOpacity(0.8),
          
          // Theme-aware toolbar icons
          brushIcon: Icon(Icons.brush, color: iconColor),
          undoIcon: Icon(Icons.undo, color: iconColor),
          clearAllIcon: Icon(Icons.delete, color: Colors.red),
          colorIcon: Icon(Icons.color_lens, color: iconColor),
          textDelegate: TextDelegate(),
          
          // Color options - using theme primary color as one option
          colors: [
            primaryColor,
            Colors.red,
            Colors.green,
            Colors.blue,
            Colors.yellow,
            Colors.white,
            Colors.black,
          ],
          
          // Theme-aware text styles
       
          
          // Events
          onUndo: () => debugPrint("Undo pressed"),
          onClear: () => debugPrint("Cleared all"),
          onPaintModeChanged: (mode) => debugPrint("Mode: $mode"),
          onColorChanged: (color) => debugPrint("Color: $color"),
          onStrokeWidthChanged: (width) => debugPrint("Stroke: $width"),
        ),
      ),
    );
  }
}

// AppTheme class (should be in a separate file, but included here for completeness)
