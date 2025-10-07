// settings_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:scanit/appTheme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _vibrationEnabled = true;
  bool _soundEnabled = true;
  bool _autoSaveHistory = true;
  bool _autoOpenLinks = true;
  String _appVersion = '1.0.0';

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _getAppVersion();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _vibrationEnabled = prefs.getBool('vibration_enabled') ?? true;
      _soundEnabled = prefs.getBool('sound_enabled') ?? true;
      _autoSaveHistory = prefs.getBool('auto_save_history') ?? true;
      _autoOpenLinks = prefs.getBool('auto_open_links') ?? true;
    });
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    }
  }

  Future<void> _getAppVersion() async {
    final packageInfo = await PackageInfo.fromPlatform();
    setState(() {
      _appVersion = '${packageInfo.version} (${packageInfo.buildNumber})';
    });
  }

 Future<void> _clearAllHistory() async {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => const Center(
      child: CircularProgressIndicator(),
    ),
  );

  try {
    // Clear local
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('scans');
    
    // Clear cloud
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final scansRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('scans');
      
      final querySnapshot = await scansRef.get();
      final batch = FirebaseFirestore.instance.batch();
      
      for (final doc in querySnapshot.docs) {
        batch.delete(doc.reference);
      }
      
      await batch.commit();
    }
    
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All history cleared successfully')),
    );
  } catch (e) {
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error clearing history: ${e.toString()}'),
        backgroundColor: Colors.red,
      ),
    );
  }
}


  Future<void> _requestCameraPermission() async {
    final status = await Permission.camera.request();
    if (status.isGranted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Camera permission granted')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Camera permission denied')),
      );
    }
  }

  Future<void> _contactSupport() async {
    final email = 'support@scanit.com';
    final subject = 'Scan IT App Support';
    final body = 'Hello Scan IT team,\n\n';

    final url = Uri.parse('mailto:$email?subject=$subject&body=$body');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not launch email app')),
      );
    }
  }

  Future<void> _rateApp() async {
    const appStoreUrl = 'https://play.google.com/store/apps/details?id=com.scanit.app';
    final url = Uri.parse(appStoreUrl);
    
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not launch app store')),
      );
    }
  }

  Widget _buildHeader(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context);
    final primaryColor = appTheme.primaryColor;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: primaryColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.settings, color: Colors.white, size: 32),
          const SizedBox(width: 16),
          Text(
            'Settings',
            style: GoogleFonts.roboto(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget trailing,
    required BuildContext context,
  }) {
    final appTheme = Provider.of<AppTheme>(context);
    final textColor = appTheme.themeData.textTheme.bodyLarge?.color ?? Colors.white;
    final subtitleColor = appTheme.isDarkMode ? Colors.grey : Colors.grey[600]!;

    return ListTile(
      leading: Icon(icon, color: appTheme.primaryColor),
      title: Text(title, style: GoogleFonts.roboto(
        fontWeight: FontWeight.w500,
        color: textColor,
      )),
      subtitle: Text(subtitle, style: GoogleFonts.roboto(color: subtitleColor)),
      trailing: trailing,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    );
  }

  Widget _buildSectionTitle(String title, BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context);
    
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: GoogleFonts.roboto(
          fontWeight: FontWeight.bold,
          fontSize: 18,
          color: appTheme.primaryColor,
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String text,
    required VoidCallback onPressed,
    Color? color,
    required BuildContext context,
  }) {
    final appTheme = Provider.of<AppTheme>(context);
    final textColor = appTheme.themeData.textTheme.bodyLarge?.color ?? Colors.white;

    return ListTile(
      leading: Icon(icon, color: color ?? appTheme.primaryColor),
      title: Text(text, style: GoogleFonts.roboto(
        fontWeight: FontWeight.w500,
        color: textColor,
      )),
      onTap: onPressed,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    );
  }

  Widget _buildColorOption(int index, BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context);
    final lightColors = [
      const Color(0xFF581BFF), Colors.blue, Colors.green, Colors.orange, Colors.pink,
    ];
    final darkColors = [
      const Color(0xFF581BFF), Colors.blue, Colors.green, Colors.orange, Colors.pink,
    ];
    
    final color = appTheme.isDarkMode ? darkColors[index] : lightColors[index];
    
    return GestureDetector(
      onTap: () {
        final appTheme = Provider.of<AppTheme>(context, listen: false);
        appTheme.updateTheme(appTheme.isDarkMode, index);
      },
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: appTheme.colorIndex == index
              ? Border.all(color: Colors.white, width: 3)
              : null,
        ),
        child: appTheme.colorIndex == index
            ? const Icon(Icons.check, color: Colors.white, size: 20)
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = Provider.of<AppTheme>(context);
    final backgroundColor = appTheme.themeData.scaffoldBackgroundColor;
    final textColor = appTheme.themeData.textTheme.bodyLarge?.color ?? Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: Text('Settings', style: GoogleFonts.roboto(color: textColor)),
        backgroundColor: backgroundColor,
        foregroundColor: textColor,
        iconTheme: IconThemeData(color: textColor),
      ),
      backgroundColor: backgroundColor,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            
            _buildSectionTitle('Appearance', context),
            _buildSettingItem(
              icon: Icons.dark_mode,
              title: 'Dark Mode',
              subtitle: 'Switch between dark and light theme',
              trailing: Switch(
                value: appTheme.isDarkMode,
                onChanged: (value) {
                  final appTheme = Provider.of<AppTheme>(context, listen: false);
                  appTheme.updateTheme(value, appTheme.colorIndex);
                },
                activeColor: appTheme.primaryColor,
              ),
              context: context,
            ),
            
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Color Scheme',
                style: GoogleFonts.roboto(
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(5, (index) => _buildColorOption(index, context)),
              ),
            ),
            
            _buildSectionTitle('Scan Preferences', context),
            _buildSettingItem(
              icon: Icons.vibration,
              title: 'Vibration',
              subtitle: 'Enable vibration feedback on scan',
              trailing: Switch(
                value: _vibrationEnabled,
                onChanged: (value) {
                  setState(() => _vibrationEnabled = value);
                  _saveSetting('vibration_enabled', value);
                },
                activeColor: appTheme.primaryColor,
              ),
              context: context,
            ),
            _buildSettingItem(
              icon: Icons.volume_up,
              title: 'Sound',
              subtitle: 'Enable sound feedback on scan',
              trailing: Switch(
                value: _soundEnabled,
                onChanged: (value) {
                  setState(() => _soundEnabled = value);
                  _saveSetting('sound_enabled', value);
                },
                activeColor: appTheme.primaryColor,
              ),
              context: context,
            ),
            _buildSettingItem(
              icon: Icons.history,
              title: 'Auto-save History',
              subtitle: 'Automatically save scans to history',
              trailing: Switch(
                value: _autoSaveHistory,
                onChanged: (value) {
                  setState(() => _autoSaveHistory = value);
                  _saveSetting('auto_save_history', value);
                },
                activeColor: appTheme.primaryColor,
              ),
              context: context,
            ),
            _buildSettingItem(
              icon: Icons.open_in_browser,
              title: 'Auto-open Links',
              subtitle: 'Automatically open URLs after scanning',
              trailing: Switch(
                value: _autoOpenLinks,
                onChanged: (value) {
                  setState(() => _autoOpenLinks = value);
                  _saveSetting('auto_open_links', value);
                },
                activeColor: appTheme.primaryColor,
              ),
              context: context,
            ),

            _buildSectionTitle('Permissions', context),
            _buildActionButton(
              icon: Icons.camera_alt,
              text: 'Camera Permissions',
              onPressed: _requestCameraPermission,
              context: context,
            ),

            _buildSectionTitle('Data Management', context),
            _buildActionButton(
              icon: Icons.delete,
              text: 'Clear Scan History',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Clear History'),
                    content: const Text('Are you sure you want to clear all scan history? This action cannot be undone.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () {
                          _clearAllHistory();
                          Navigator.pop(context);
                        },
                        child: const Text('Clear', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                );
              },
              color: Colors.red,
              context: context,
            ),

            _buildSectionTitle('Support', context),
            _buildActionButton(
              icon: Icons.support_agent,
              text: 'Contact Support',
              onPressed: _contactSupport,
              context: context,
            ),
            _buildActionButton(
              icon: Icons.star,
              text: 'Rate the App',
              onPressed: _rateApp,
              context: context,
            ),
            _buildActionButton(
              icon: Icons.share,
              text: 'Share App',
              onPressed: () {
                final shareText = 'Check out Scan IT - The ultimate QR code scanner app!';
              },
              context: context,
            ),

            _buildSectionTitle('About', context),
            ListTile(
              leading: Icon(Icons.info, color: appTheme.primaryColor),
              title: Text('Version', style: GoogleFonts.roboto(
                fontWeight: FontWeight.w500,
                color: textColor,
              )),
              subtitle: Text(_appVersion, style: GoogleFonts.roboto(
                color: appTheme.isDarkMode ? Colors.grey : Colors.grey[600]!,
              )),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            _buildActionButton(
              icon: Icons.privacy_tip,
              text: 'Privacy Policy',
              onPressed: () {
                final url = Uri.parse('https://scanit.com/privacy');
                launchUrl(url, mode: LaunchMode.externalApplication);
              },
              context: context,
            ),
            _buildActionButton(
              icon: Icons.description,
              text: 'Terms of Service',
              onPressed: () {
                final url = Uri.parse('https://scanit.com/terms');
                launchUrl(url, mode: LaunchMode.externalApplication);
              },
              context: context,
            ),
          ],
        ),
      ),
    );
  }
}