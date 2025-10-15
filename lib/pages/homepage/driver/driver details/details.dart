import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class DriverDetails extends StatefulWidget {
  final String driverId;

  const DriverDetails({super.key, required this.driverId});

  @override
  State<DriverDetails> createState() => _DriverDetailsState();
}

class _DriverDetailsState extends State<DriverDetails> {
  Future<void> _callDriver(String phone) async {
    final Uri uri = Uri.parse("tel:$phone");
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Could not launch phone dialer")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text("Driver Information"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection("users")
            .doc(widget.driverId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text("Driver not found"));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;

          // Make sure this user is a driver
          if (data["role"] != "Driver") {
            return const Center(child: Text("This user is not a driver"));
          }

          return Column(
            children: [
              // Profile Section
              Container(
                padding: const EdgeInsets.all(20),
                color: Colors.white,
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 45,
                      backgroundImage: (data["profileImage"] ?? "").isNotEmpty
                          ? NetworkImage(data["profileImage"])
                          : null,
                      child: (data["profileImage"] ?? "").isEmpty
                          ? const Icon(Icons.person, size: 50)
                          : null,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      data["fullName"] ?? "Driver",
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(data["phone"] ?? "",
                            style: const TextStyle(color: Colors.grey)),
                        const SizedBox(width: 5),
                        const Icon(Icons.copy, size: 16, color: Colors.grey),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 15),

              // Stats Section
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _statItem(Icons.star, Colors.orange,
                        "${data["rating"] ?? 0}", "Rating"),
                    _statItem(Icons.directions_car, Colors.blueAccent,
                        "${data["rideOrders"] ?? 0}", "Ride orders"),
                    _statItem(Icons.access_time, Colors.green,
                        "${data["years"] ?? 0}", "Years"),
                  ],
                ),
              ),

              const SizedBox(height: 15),

              // Car and Membership Info
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _infoRow("Member Since", data["memberSince"] ?? "N/A"),
                    const Divider(),
                    _infoRow("Car Type", data["carType"] ?? "N/A"),
                    const Divider(),
                    _infoRow("Gender", data["gender"] ?? "N/A"),
                    const Divider(),
                    _infoRow("Plate Number", data["driverPlate"] ?? "N/A"),
                    const Divider(),
                    _infoRow("Car Capacity", (data["capacity"] ?? 0).toString()),
                    const Divider(),
                    _infoRow("Phone Number", data["phone"] ?? "N/A"),



                  ],
                ),
              ),

              const Spacer(),

              // Call + Chat Buttons
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.phone),
                        label: const Text("Call"),
                        onPressed: () => _callDriver(data["phone"] ?? ""),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.chat),
                        label: const Text("Chat"),
                        onPressed: () {
                          // TODO: Navigate to chat
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _statItem(IconData icon, Color color, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: color),
        const SizedBox(height: 6),
        Text(value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      ],
    );
  }

  Widget _infoRow(String title, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title,
            style: const TextStyle(fontSize: 14, color: Colors.grey)),
        Text(value,
            style:
            const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
