import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:scanit/appTheme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wifi_iot/wifi_iot.dart';
import 'package:provider/provider.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({Key? key}) : super(key: key);

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;

  // Settings variables
  bool _autoOpenLinks = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadLogs();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _autoOpenLinks = prefs.getBool('auto_open_links') ?? true;
    });
  }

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
    final prefs = await SharedPreferences.getInstance();
    String? userId = prefs.getString('userId');

    if (userId == null) {
      final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user;
      userId = user?.uid;
      if (userId != null) {
        await prefs.setString('userId', userId);
      }
    }
    return userId;
  }

  Future<List<Map<String, dynamic>>> _getLocalScans() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> existingScans = prefs.getStringList('scans') ?? [];
    return existingScans.map((e) => jsonDecode(e) as Map<String, dynamic>).toList();
  }

  Future<List<Map<String, dynamic>>> _getFirestoreScans(String userId) async {
    final query = await _firestore
        .collection('users')
        .doc(userId)
        .collection('scans')
        .orderBy('timestamp', descending: true)
        .get();

    return query.docs.map((doc) {
      final data = doc.data();
      return {
        'value': data['value'],
        'type': data['type'],
        'timestamp': (data['timestamp'] != null)
            ? (data['timestamp'] as Timestamp).toDate().toIso8601String()
            : DateTime.now().toIso8601String(),
      };
    }).toList();
  }

  Future<void> _loadLogs() async {
    setState(() => _loading = true);

    final userId = await _getUserId();
    if (userId == null) {
      setState(() {
        _logs = [];
        _loading = false;
      });
      return;
    }

    final localLogs = await _getLocalScans();
    final cloudLogs = await _getFirestoreScans(userId);

    // ✅ Combine all logs
    final allLogs = [...localLogs, ...cloudLogs];

    // ✅ Remove duplicates (value + exact second of timestamp)
    final seen = <String>{};
    final uniqueLogs = <Map<String, dynamic>>[];

    for (var log in allLogs) {
      final ts = log['timestamp'];
      if (ts == null) continue;

      final parsed = DateTime.tryParse(ts);
      if (parsed == null) continue;

      // Key = value + yyyy-MM-dd HH:mm:ss
      final tsKey = "${parsed.toLocal().toIso8601String().split('.').first}";
      final key = "${log['value']}_$tsKey";

      if (!seen.contains(key)) {
        seen.add(key);
        uniqueLogs.add(log);
      }
    }

    // ✅ Sort latest first
    uniqueLogs.sort((a, b) =>
        DateTime.parse(b['timestamp']).compareTo(DateTime.parse(a['timestamp'])));

    setState(() {
      _logs = uniqueLogs;
      _loading = false;
    });
  }

  Future<void> _handleBarcode(String value) async {
    if (value.isEmpty) {
      _showResultDialog("No data found");
      return;
    }

    String type = "text"; // default type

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

        _showResultDialog(
            connected ? "✅ Connected to $ssid" : "❌ Failed to connect $ssid");
        return;
      }
    } else if (Uri.tryParse(value)?.isAbsolute == true) {
      type = "url";
      if (_autoOpenLinks) {
        await launchUrl(Uri.parse(value), mode: LaunchMode.externalApplication);
      } else {
        _showResultDialog("URL detected: $value");
      }
      return;
    } else if (value.startsWith("tel:")) {
      type = "phone";
      if (_autoOpenLinks) {
        await launchUrl(Uri.parse(value));
      } else {
        _showResultDialog("Phone number detected: ${value.replaceFirst('tel:', '')}");
      }
      return;
    } else if (value.startsWith("mailto:")) {
      type = "email";
      if (_autoOpenLinks) {
        await launchUrl(Uri.parse(value));
      } else {
        _showResultDialog("Email detected: ${value.replaceFirst('mailto:', '')}");
      }
      return;
    }

    // default text
    _showResultDialog(value);
  }

  void _showResultDialog(String result) {
    final textColor = _getTextColor(context);
    final primaryColor = _getPrimaryColor(context);
    final backgroundColor = _getBackgroundColor(context);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: backgroundColor,
        title: Text('Scan Result', style: TextStyle(color: textColor)),
        content: SelectableText(result, style: TextStyle(color: textColor)),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: Text('OK', style: TextStyle(color: primaryColor)),
          ),
        ],
      ),
    );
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
        foregroundColor: textColor,
        title: const Text("Scan History"),
        iconTheme: IconThemeData(color: textColor),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: textColor),
            onPressed: _loadLogs,
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: primaryColor))
          : _logs.isEmpty
              ? Center(
                  child: Text("No logs found", style: TextStyle(color: textColor.withOpacity(0.7))),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _logs.length,
                  itemBuilder: (context, index) {
                    final log = _logs[index];
                    final t = DateTime.tryParse(log['timestamp'] ?? "");

                    return Card(
                      color: surfaceColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      child: ListTile(
                        leading: Icon(Icons.qr_code_scanner, color: primaryColor),
                        title: Text(
                          log['value'] ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: primaryColor, fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          "Type: ${log['type'] ?? '-'}",
                          style: TextStyle(color: textColor.withOpacity(0.7)),
                        ),
                        onTap: () => _handleBarcode(log['value'] ?? ''),
                        trailing: Text(
                          t != null ? t.toLocal().toString().split('.').first : '',
                          style: TextStyle(color: textColor.withOpacity(0.7), fontSize: 12),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}