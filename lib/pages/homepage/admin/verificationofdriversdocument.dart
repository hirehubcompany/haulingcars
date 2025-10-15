import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class DriversVerification extends StatefulWidget {
  const DriversVerification({super.key});

  @override
  State<DriversVerification> createState() => _DriversVerificationState();
}

class _DriversVerificationState extends State<DriversVerification> {
  final CollectionReference usersRef =
  FirebaseFirestore.instance.collection("users");

  Future<void> _updateVerification(String uid, String status) async {
    try {
      await usersRef.doc(uid).update({
        "verificationStatus": status,
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Driver verification updated to $status")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Driver Verification"),
        backgroundColor: Colors.indigo,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: usersRef
            .where("role", isEqualTo: "Driver")
            .snapshots(), // ✅ Now fetch all drivers
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text(
                "No drivers found",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
            );
          }

          final drivers = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: drivers.length,
            itemBuilder: (context, index) {
              var driver = drivers[index];
              String uid = driver.id;
              String name = driver["fullName"] ?? "Unknown";
              String email = driver["email"] ?? "";
              String carType = driver["carType"] ?? "";
              String plate = driver["driverPlate"] ?? "";
              String status = driver["verificationStatus"] ?? "no";

              return Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                margin: const EdgeInsets.symmetric(vertical: 8),
                child: ListTile(
                  contentPadding:
                  const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                  leading: CircleAvatar(
                    radius: 25,
                    backgroundColor: Colors.indigo.shade100,
                    child: const Icon(Icons.drive_eta, color: Colors.indigo),
                  ),
                  title: Text(
                    name,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(email, style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 4),
                      Text("Car: $carType", style: const TextStyle(fontSize: 13)),
                      Text("Plate: $plate", style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        "Status: $status",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: status == "yes"
                              ? Colors.green
                              : status == "no"
                              ? Colors.red
                              : Colors.orange,
                        ),
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.check_circle,
                            color: Colors.green, size: 28),
                        onPressed: () => _updateVerification(uid, "yes"),
                      ),
                      IconButton(
                        icon: const Icon(Icons.cancel,
                            color: Colors.red, size: 28),
                        onPressed: () => _updateVerification(uid, "rejected"),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
