import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:scanit/appTheme.dart';

class ScanResultScreen extends StatelessWidget {
  final String result;
  final File? image; // file can be null if no image passed

  const ScanResultScreen({
    super.key,
    required this.result,
    this.image,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Provider.of<AppTheme>(context, listen: false).themeData;
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    final primaryColor = Provider.of<AppTheme>(context, listen: false).primaryColor;
    final backgroundColor = theme.scaffoldBackgroundColor;

    return Scaffold(
      appBar: AppBar(
        title: Text("Scan Result", style: GoogleFonts.roboto(color: textColor)),
        backgroundColor: backgroundColor,
        iconTheme: IconThemeData(color: textColor),
      ),
      backgroundColor: backgroundColor,
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // 🔹 Always show image section (file if available, else placeholder)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: image != null
                  ? Image.file(image!, height: 200, fit: BoxFit.cover)
                  : Container(
                      height: 200,
                      width: double.infinity,
                      color: Colors.grey.withOpacity(0.2),
                      child: Icon(Icons.qr_code, size: 80, color: primaryColor),
                    ),
            ),
            const SizedBox(height: 20),

            // 🔹 Result text
            SelectableText(
              result,
              textAlign: TextAlign.center,
              style: GoogleFonts.roboto(
                color: textColor,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),

            const Spacer(),

            // 🔹 OK button
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.check, color: Colors.white),
              label: const Text("OK", style: TextStyle(color: Colors.white)),
            )
          ],
        ),
      ),
    );
  }
}
