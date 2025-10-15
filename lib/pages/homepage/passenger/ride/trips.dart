import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class PassengerTrips extends StatefulWidget {
  const PassengerTrips({super.key});

  @override
  State<PassengerTrips> createState() => _PassengerTripsState();
}

class _PassengerTripsState extends State<PassengerTrips>
    with SingleTickerProviderStateMixin {
  final user = FirebaseAuth.instance.currentUser;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Stream<QuerySnapshot> _getTrips(String type) {
    if (user == null) {
      return const Stream.empty();
    }

    Query query = FirebaseFirestore.instance
        .collection("trips")
        .where("passengerId", isEqualTo: user!.uid);

    if (type == "ongoing") {
      query = query.where("status", whereIn: [
        "accepted",
        "onTheWay",
        "inProgress"
      ]);
    } else if (type == "completed") {
      query = query.where("status", whereIn: [
        "completed",
        "cancelled"
      ]);
    }

    // Always order by createdAt DESC, but ignore nulls
    return query

        .snapshots();
  }


  Widget _buildTripCard(Map<String, dynamic> trip) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 3,
      child: ListTile(
        leading: CircleAvatar(
          backgroundImage: NetworkImage(trip["driverPhoto"] ?? ""),
        ),
        title: Text(trip["driverName"] ?? "Driver"),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Car: ${trip["carType"] ?? ""}"),
            Text("Pickup: ${trip["pickup"] ?? ""}"),
            Text("Destination: ${trip["destination"] ?? ""}"),
            Text("Status: ${trip["status"] ?? ""}"),
            Text("Fare: ${trip["currency"] ?? ""} ${trip["price"] ?? 0}"),
          ],
        ),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: () {
          // TODO: Navigate to trip details or tracking page
        },
      ),
    );
  }

  Widget _buildTripsList(String type) {
    return StreamBuilder<QuerySnapshot>(
      stream: _getTrips(type),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text("No trips found."));
        }

        final trips = snapshot.data!.docs;

        // Skip docs without proper fields
        final validTrips = trips.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return data.containsKey("createdAt");
        }).toList();

        if (validTrips.isEmpty) {
          return const Center(child: Text("No trips found."));
        }

        return ListView.builder(
          itemCount: validTrips.length,
          itemBuilder: (context, index) {
            final data = validTrips[index].data() as Map<String, dynamic>;
            return _buildTripCard(data);
          },
        );
      },
    );
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Rides"),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: "Ongoing"),
            Tab(text: "Completed"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTripsList("ongoing"),
          _buildTripsList("completed"),
        ],
      ),
    );
  }
}
