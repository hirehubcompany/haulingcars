import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../unavailable page.dart';
import 'editprofile.dart';

class DriverAccounts extends StatefulWidget {
  const DriverAccounts({super.key});

  @override
  State<DriverAccounts> createState() => _DriverAccountsState();
}

class _DriverAccountsState extends State<DriverAccounts> {
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  Map<String, dynamic>? _driverData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDriverData();
  }

  Future<void> _loadDriverData() async {
    if (_currentUser == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection("users")
          .doc(_currentUser!.uid)
          .get();

      if (doc.exists) {
        setState(() {
          _driverData = doc.data();
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Error loading driver data: $e");
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.indigo, Colors.blueAccent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        title: const Text("My Account"),
        centerTitle: true,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _driverData == null
          ? const Center(child: Text("No driver data found"))
          : ListView(
        padding: const EdgeInsets.all(20.0),
        children: [
          // Profile header
          Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundImage: _driverData!['profileImage'] !=
                        null &&
                        _driverData!['profileImage']
                            .toString()
                            .isNotEmpty
                        ? NetworkImage(_driverData!['profileImage'])
                        : const AssetImage(
                        "assets/default_avatar.png")
                    as ImageProvider,
                  ),
                  Positioned(
                    bottom: 4,
                    right: 4,
                    child: Container(
                      height: 14,
                      width: 14,
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                            color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _driverData!['fullName'] ?? "Driver",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _driverData!['role'] ?? "Driver",
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => DriverEditProfilePage()),
                  ).then((_) => _loadDriverData());
                },
                icon: const Icon(Icons.edit, color: Colors.white),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  shape: const CircleBorder(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 25),

          // Quick actions
          const Text(
            "Quick Actions",
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 15,
            runSpacing: 15,
            children: [
              _quickAction(Icons.account_balance_wallet, "Earnings",
                  const UnavailablePage(), Colors.green),
              _quickAction(Icons.star, "Ratings",
                  const UnavailablePage(), Colors.orange),
              _quickAction(Icons.assignment, "Documents",
                  const UnavailablePage(), Colors.blue),
              _quickAction(Icons.support_agent, "Support",
                  const UnavailablePage(), Colors.purple),
            ],
          ),
          const SizedBox(height: 30),

          // Settings header
          const Text(
            "App Settings",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          _settingsTile(Icons.notifications, "Notifications",
              "Trip alerts & updates", const UnavailablePage()),
          _settingsTile(Icons.security, "Privacy & Security",
              "Password, 2FA, etc.", const UnavailablePage()),
          _settingsTile(Icons.language, "Language",
              "Change app language", const UnavailablePage()),

          const SizedBox(height: 25),
          const Text(
            "Support",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          _settingsTile(Icons.help_outline, "Help Center",
              "FAQs & support", const UnavailablePage()),

          const SizedBox(height: 30),

          // Logout button
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              padding: const EdgeInsets.symmetric(
                  horizontal: 30, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 3,
            ),
            icon: const Icon(Icons.logout, color: Colors.white),
            label: const Text(
              "Logout",
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (context.mounted) {
                Navigator.of(context)
                    .pushReplacementNamed('/login');
              }
            },
          )
        ],
      ),
    );
  }

  Widget _quickAction(
      IconData icon, String label, Widget page, Color color) {
    return GestureDetector(
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 95,
        width: 95,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.15),
              blurRadius: 6,
              offset: const Offset(0, 3),
            )
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(color: color, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _settingsTile(
      IconData icon, String title, String subtitle, Widget page) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: Icon(icon, color: Colors.indigo),
        title:
        Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.grey)),
        trailing:
        const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
        onTap: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => page));
        },
      ),
    );
  }
}
