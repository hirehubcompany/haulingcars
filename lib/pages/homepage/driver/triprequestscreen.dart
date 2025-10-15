import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'drivertracking.dart';

class TripRequestDriver extends StatefulWidget {
  const TripRequestDriver({super.key});

  @override
  State<TripRequestDriver> createState() => _TripRequestDriverState();
}

class _TripRequestDriverState extends State<TripRequestDriver> {
  final user = FirebaseAuth.instance.currentUser;

  @override
  Widget build(BuildContext context) {
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text("⚠️ Driver not logged in")),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Driver Dashboard"),
          backgroundColor: Colors.blue,
          centerTitle: true,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            tabs: [
              Tab(icon: Icon(Icons.request_page), text: "Trip Requests"),
              Tab(icon: Icon(Icons.directions_car), text: "Tracking Trips"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // --- Trip Requests Tab ---
            _buildTripList("pending"),

            // --- Tracking Trips Tab ---
            _buildTripList("accepted"),
          ],
        ),
      ),
    );
  }

  /// Reusable method to build list based on status
  Widget _buildTripList(String status) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("trips")
          .where("driverId", isEqualTo: user!.uid)
          .where("status", isEqualTo: status)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Text(
              status == "pending"
                  ? "No new trip requests 🚖"
                  : "No trips to track 📍",
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
          );
        }

        final trips = snapshot.data!.docs;

        return ListView.builder(
          itemCount: trips.length,
          itemBuilder: (context, index) {
            final trip = trips[index].data() as Map<String, dynamic>;
            final tripId = trips[index].id;

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 5,
              shadowColor: Colors.blue.withOpacity(0.2),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Passenger Avatar
                    CircleAvatar(
                      radius: 28,
                      backgroundImage: NetworkImage(
                        trip["passengerPhoto"] ?? "https://via.placeholder.com/150",
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Trip Info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trip["passengerName"] ?? "Passenger",
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.location_on, size: 16, color: Colors.blue),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  "Pickup: ${trip["pickup"] ?? ""}",
                                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              const Icon(Icons.flag, size: 16, color: Colors.red),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  "Destination: ${trip["destination"] ?? ""}",
                                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            "Fare: ${trip["currency"]} ${trip["price"]}",
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Actions
                    status == "pending"
                        ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.red),
                          tooltip: "Decline Trip",
                          onPressed: () async {
                            await FirebaseFirestore.instance
                                .collection("trips")
                                .doc(tripId)
                                .update({"status": "cancelled"});
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.check_circle, color: Colors.green),
                          tooltip: "Accept Trip",
                          onPressed: () async {
                            await FirebaseFirestore.instance
                                .collection("trips")
                                .doc(tripId)
                                .update({
                              "status": "accepted",
                              "driverName": user!.displayName ?? "Driver",
                              "driverPhone": "0550001111", // replace with real
                              "driverPhoto": trip["driverPhoto"] ??
                                  "https://via.placeholder.com/150",
                            });
                          },
                        ),
                      ],
                    )
                        : ElevatedButton.icon(
                      icon: const Icon(Icons.navigation, color: Colors.white),
                      label: const Text("Start Trip"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        elevation: 3,
                      ),
                      onPressed: () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) {
                          return DriverTrackingPage(
                            tripId: tripId,
                            passengerName: trip["passengerName"] ?? "Passenger",
                            pickup: trip["pickup"] ?? "Unknown Pickup",
                            destination: trip["destination"] ?? "Unknown Destination",
                          );
                        }));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text("Opening tracking map... 🚗📍")),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );

          },
        );
      },
    );
  }
}
