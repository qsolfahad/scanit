import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class CustomCropperScreen extends StatefulWidget {
  final File imageFile;

  const CustomCropperScreen({super.key, required this.imageFile});

  @override
  State<CustomCropperScreen> createState() => _CustomCropperScreenState();
}

class _CustomCropperScreenState extends State<CustomCropperScreen> {
  final GlobalKey _imageKey = GlobalKey();
  final TransformationController _controller = TransformationController();
  int _quarterTurns = 0;
  double? _aspect;
  Size _overlaySize = const Size(250, 250);
  ui.Image? _decoded;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    final bytes = await widget.imageFile.readAsBytes();
    final comp = await decodeImageFromList(bytes);
    setState(() {
      _decoded = comp;
    });
  }

  void _rotateLeft() {
    setState(() {
      _quarterTurns = (_quarterTurns + 3) % 4;
    });
  }

  void _rotateRight() {
    setState(() {
      _quarterTurns = (_quarterTurns + 1) % 4;
    });
  }

  void _setAspect(double? aspect) {
    setState(() {
      _aspect = aspect;
    });
  }

  Size _computeOverlaySize(Size viewport) {
    const double padFactor = 0.85;
    final double maxW = viewport.width * padFactor;
    final double maxH = viewport.height * padFactor;

    final double aspect = _aspect ??
        (() {
          if (_decoded == null) return 1.0;
          final w = _decoded!.width.toDouble();
          final h = _decoded!.height.toDouble();
          final rotated = (_quarterTurns % 2) != 0;
          return rotated ? h / w : w / h;
        }());

    double overlayW = maxW;
    double overlayH = overlayW / aspect;
    if (overlayH > maxH) {
      overlayH = maxH;
      overlayW = overlayH * aspect;
    }

    return Size(overlayW, overlayH);
  }

  /// FIXED: Capture only the image without the overlay
  Future<void> _onDone(Size viewport) async {
    try {
      // Get the render object of the image (not the overlay)
      final RenderBox imageRenderBox = _imageKey.currentContext!.findRenderObject() as RenderBox;
      
      // Get the position of the image relative to the screen
      final Offset imagePosition = imageRenderBox.localToGlobal(Offset.zero);
      
      // Get the size of the image
      final Size imageSize = imageRenderBox.size;
      
      // Calculate the crop area in image coordinates
      final overlayLeft = (viewport.width - _overlaySize.width) / 2;
      final overlayTop = (viewport.height - _overlaySize.height) / 2;
      
      // Convert overlay coordinates to image coordinates
      final imageLeft = overlayLeft - imagePosition.dx;
      final imageTop = overlayTop - imagePosition.dy;
      
      // Ensure the crop area is within the image bounds
      final cropLeft = imageLeft.clamp(0.0, imageSize.width - _overlaySize.width);
      final cropTop = imageTop.clamp(0.0, imageSize.height - _overlaySize.height);
      final cropWidth = _overlaySize.width.clamp(0.0, imageSize.width - cropLeft);
      final cropHeight = _overlaySize.height.clamp(0.0, imageSize.height - cropTop);

      // Capture the image at high quality
      final RenderRepaintBoundary boundary = imageRenderBox as RenderRepaintBoundary;
      final devicePR = MediaQuery.of(context).devicePixelRatio;
      final pr = (devicePR * 2).clamp(2.0, 4.0);
      
      final ui.Image fullImage = await boundary.toImage(pixelRatio: pr);

      // Crop the specific region
      final srcRect = Rect.fromLTWH(
        cropLeft * pr, 
        cropTop * pr, 
        cropWidth * pr, 
        cropHeight * pr
      );
      
      final dstW = (cropWidth * pr).round();
      final dstH = (cropHeight * pr).round();

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final dstRect = Rect.fromLTWH(0, 0, dstW.toDouble(), dstH.toDouble());
      final paint = Paint();

      canvas.drawImageRect(fullImage, srcRect, dstRect, paint);
      final picture = recorder.endRecording();
      final ui.Image cropped = await picture.toImage(dstW, dstH);

      final byteData = await cropped.toByteData(format: ui.ImageByteFormat.png);
      final resultBytes = byteData!.buffer.asUint8List();

      if (!mounted) return;
      Navigator.pop(context, resultBytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cropping failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Crop Image', style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: 'Rotate Left',
            icon: const Icon(Icons.rotate_left, color: Colors.blue),
            onPressed: _rotateLeft,
          ),
          IconButton(
            tooltip: 'Rotate Right',
            icon: const Icon(Icons.rotate_right, color: Colors.blue),
            onPressed: _rotateRight,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.aspect_ratio, color: Colors.blue),
            color: Colors.grey[900],
            onSelected: (v) {
              if (v == 'square') _setAspect(1.0);
              else if (v == '43') _setAspect(4 / 3);
              else if (v == '169') _setAspect(16 / 9);
              else if (v == 'original') _setAspect(null);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'square', child: Text('1 : 1', style: TextStyle(color: Colors.white))),
              PopupMenuItem(value: '43', child: Text('4 : 3', style: TextStyle(color: Colors.white))),
              PopupMenuItem(value: '169', child: Text('16 : 9', style: TextStyle(color: Colors.white))),
              PopupMenuItem(value: 'original', child: Text('Original', style: TextStyle(color: Colors.white))),
            ],
          ),
          IconButton(
            tooltip: 'Done',
            icon: const Icon(Icons.check, color: Colors.blue),
            onPressed: () {
              final renderBox = context.findRenderObject() as RenderBox;
              final size = renderBox.size;
              _onDone(size);
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = Size(constraints.maxWidth, constraints.maxHeight);
          _overlaySize = _computeOverlaySize(viewport);

          return Stack(
            children: [
              // Interactive image with its own RepaintBoundary
              Positioned.fill(
                child: RepaintBoundary(
                  key: _imageKey,
                  child: InteractiveViewer(
                    transformationController: _controller,
                    minScale: 1.0,
                    maxScale: 6.0,
                    boundaryMargin: const EdgeInsets.all(1000),
                    child: Center(
                      child: RotatedBox(
                        quarterTurns: _quarterTurns,
                        child: Image.file(widget.imageFile),
                      ),
                    ),
                  ),
                ),
              ),

              // Overlay (separate from the image)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _CropOverlayPainter(
                      holeSize: _overlaySize,
                      borderColor: Colors.blue,
                      overlayColor: Colors.black.withOpacity(0.6),
                      showGrid: true,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  final Size holeSize;
  final Color overlayColor;
  final Color borderColor;
  final bool showGrid;

  _CropOverlayPainter({
    required this.holeSize,
    required this.overlayColor,
    required this.borderColor,
    this.showGrid = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final holeLeft = (size.width - holeSize.width) / 2;
    final holeTop = (size.height - holeSize.height) / 2;
    final holeRect = Rect.fromLTWH(holeLeft, holeTop, holeSize.width, holeSize.height);

    // Dark overlay
    final overlayPaint = Paint()..color = overlayColor;
    canvas.drawRect(Offset.zero & size, overlayPaint);

    // Clear the hole
    final clearPaint = Paint()..blendMode = BlendMode.clear;
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawRect(holeRect, clearPaint);
    
    // Draw border
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(holeRect, borderPaint);

    // Grid
    if (showGrid) {
      final gridPaint = Paint()
        ..color = borderColor.withOpacity(0.6)
        ..strokeWidth = 1;
      final dx = holeRect.width / 3;
      final dy = holeRect.height / 3;

      canvas.drawLine(
        Offset(holeRect.left + dx, holeRect.top),
        Offset(holeRect.left + dx, holeRect.bottom),
        gridPaint
      );
      canvas.drawLine(
        Offset(holeRect.left + 2 * dx, holeRect.top),
        Offset(holeRect.left + 2 * dx, holeRect.bottom),
        gridPaint
      );
      canvas.drawLine(
        Offset(holeRect.left, holeRect.top + dy),
        Offset(holeRect.right, holeRect.top + dy),
        gridPaint
      );
      canvas.drawLine(
        Offset(holeRect.left, holeRect.top + 2 * dy),
        Offset(holeRect.right, holeRect.top + 2 * dy),
        gridPaint
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) {
    return oldDelegate.holeSize != holeSize ||
        oldDelegate.overlayColor != overlayColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.showGrid != showGrid;
  }
}