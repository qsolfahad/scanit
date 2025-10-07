import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:scanit/appTheme.dart';
import 'package:scanit/detailPage.dart';
import 'package:provider/provider.dart';
class SavedQrCodesPage extends StatefulWidget {
  const SavedQrCodesPage({Key? key}) : super(key: key);

  @override
  State<SavedQrCodesPage> createState() => _SavedQrCodesPageState();
}

class _SavedQrCodesPageState extends State<SavedQrCodesPage> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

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

  Future<String?> _getUserId() async {
    final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user;
    return user?.uid;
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
        title: Text("My QR Codes", style: TextStyle(color: textColor)),
        iconTheme: IconThemeData(color: textColor),
      ),
      body: FutureBuilder<String?>(
        future: _getUserId(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Center(child: CircularProgressIndicator(color: primaryColor));
          }
          final userId = snapshot.data!;

          return StreamBuilder<QuerySnapshot>(
            stream: _firestore
                .collection("users")
                .doc(userId)
                .collection("generated_qrcodes")
                .orderBy("timestamp", descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Center(child: CircularProgressIndicator(color: primaryColor));
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Text(
                    "No QR Codes Saved",
                    style: TextStyle(color: textColor, fontSize: 16),
                  ),
                );
              }

              final qrDocs = snapshot.data!.docs;

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: qrDocs.length,
                itemBuilder: (context, index) {
                  final data = qrDocs[index].data() as Map<String, dynamic>;
                  final value = data["value"] ?? "";
                  final type = data["type"] ?? "Unknown";
                  final timestamp = data["timestamp"] != null
                      ? (data["timestamp"] as Timestamp).toDate()
                      : null;

                  return Card(
                    color: surfaceColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    
                    child: ListTile(
                      leading: QrImageView(
                        data: value,
                        size: 50,
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                      ),
                      title: Text(
                        type,
                        style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: textColor.withOpacity(0.7)),
                      ),
                      onTap: (){
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => QrDetailPage(
                              value: value,
                              type: type,
                              timestamp: timestamp,
                            ),
                          ),
                        );
                      },
                      trailing: timestamp != null
                          ? Text(
                              "${timestamp.day}/${timestamp.month}/${timestamp.year}",
                              style: TextStyle(color: textColor.withOpacity(0.6), fontSize: 12),
                            )
                          : null,
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}