import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:haulingcars/pages/homepage/admin/verificationofdriversdocument.dart';

class HomepageAdmin extends StatefulWidget {
  const HomepageAdmin({super.key});

  @override
  State<HomepageAdmin> createState() => _HomepageAdminState();
}

class _HomepageAdminState extends State<HomepageAdmin> {
  int totalUsers = 0;
  int totalDrivers = 0;
  int pendingDrivers = 0;

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    final usersSnap =
    await FirebaseFirestore.instance.collection("users").get();
    final driversSnap = await FirebaseFirestore.instance
        .collection("users")
        .where("role", isEqualTo: "Driver")
        .get();
    final pendingSnap = await FirebaseFirestore.instance
        .collection("users")
        .where("role", isEqualTo: "Driver")
        .where("verificationStatus", isEqualTo: "no")
        .get();

    setState(() {
      totalUsers = usersSnap.size;
      totalDrivers = driversSnap.size;
      pendingDrivers = pendingSnap.size;
    });
  }

  Widget _buildStatCard(String title, int count, IconData icon, Color color) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 4,
      child: Container(
        padding: const EdgeInsets.all(20),
        width: 150,
        child: Column(
          children: [
            CircleAvatar(
              backgroundColor: color.withOpacity(0.2),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 10),
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 6),
            Text("$count",
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 22)),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuButton(String label, IconData icon, VoidCallback onTap) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: Icon(icon, color: Colors.indigo),
        title: Text(label,
            style:
            const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text("Admin Dashboard"),
        backgroundColor: Colors.indigo,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Stats Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatCard("Users", totalUsers, Icons.people, Colors.blue),
                _buildStatCard(
                    "Drivers", totalDrivers, Icons.drive_eta, Colors.green),
              ],
            ),
            const SizedBox(height: 20),
            _buildStatCard("Pending Drivers", pendingDrivers,
                Icons.pending_actions, Colors.orange),

            const SizedBox(height: 30),

            // Menu Options
            _buildMenuButton("Manage Users", Icons.person, () {
              Navigator.push(context, MaterialPageRoute(builder: (context){
                return Container();
              }));
              // TODO: Navigate to ManageUsersPage
            }),
            _buildMenuButton("Verify Drivers", Icons.verified_user, () {
              Navigator.push(context, MaterialPageRoute(builder: (context){
                return DriversVerification();
              }));
              // TODO: Navigate to VerifyDriversPage
            }),
            _buildMenuButton("Reports & Complaints", Icons.report, () {
              Navigator.push(context, MaterialPageRoute(builder: (context){
                return Container();
              }));
              // TODO: Navigate to ReportsPage
            }),
            _buildMenuButton("Send Notification", Icons.notifications_active,
                    () {
                      Navigator.push(context, MaterialPageRoute(builder: (context){
                        return Container();
                      }));
                  // TODO: Navigate to SendNotificationPage
                }),
            _buildMenuButton("Platform Settings", Icons.settings, () {
              Navigator.push(context, MaterialPageRoute(builder: (context){
                return Container();
              }));
              // TODO: Navigate to SettingsPage
            }),
          ],
        ),
      ),
    );
  }
}
