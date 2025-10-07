import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:scanit/appTheme.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class QrDetailPage extends StatelessWidget {
  final String value;
  final String type;
  final DateTime? timestamp;

  const QrDetailPage({
    Key? key,
    required this.value,
    required this.type,
    this.timestamp,
  }) : super(key: key);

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

  @override
  Widget build(BuildContext context) {
    final backgroundColor = _getBackgroundColor(context);
    final textColor = _getTextColor(context);
    final primaryColor = _getPrimaryColor(context);
    final surfaceColor = _getSurfaceColor(context);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        title: Text(
          "$type QR",
          style: TextStyle(color: primaryColor),
        ),
        iconTheme: IconThemeData(color: primaryColor),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: QrImageView(
                  data: value,
                  size: 250,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                ),
              ),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      "QR Content:",
                      style: TextStyle(
                        color: primaryColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      value,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: textColor, fontSize: 16),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 15),
              if (timestamp != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    "Created: ${timestamp!.day}/${timestamp!.month}/${timestamp!.year} ${timestamp!.hour}:${timestamp!.minute.toString().padLeft(2, '0')}",
                    style: TextStyle(color: textColor.withOpacity(0.7), fontSize: 12),
                  ),
                ),
              const SizedBox(height: 30),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    icon: Icon(Icons.copy, color: Colors.white),
                    label: Text("Copy", style: TextStyle(color: Colors.white)),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: value));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text("Copied to clipboard"),
                          backgroundColor: primaryColor,
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 20),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    icon: Icon(Icons.share, color: Colors.white),
                    label: Text("Share", style: TextStyle(color: Colors.white)),
                    onPressed: () {
                      Share.share(value);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // ElevatedButton.icon(
              //   style: ElevatedButton.styleFrom(
              //     backgroundColor: surfaceColor,
              //     foregroundColor: primaryColor,
              //     padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              //   ),
              //   icon: Icon(Icons.download, color: primaryColor),
              //   label: Text("Save Image", style: TextStyle(color: primaryColor)),
              //   onPressed: () {
              //     // Add functionality to save QR code as image
              //     ScaffoldMessenger.of(context).showSnackBar(
              //       SnackBar(
              //         content: Text("Save image functionality would be implemented here"),
              //         backgroundColor: primaryColor,
              //       ),
              //     );
              //   },
              // ),
            ],
          ),
        ),
      ),
    );
  }
}