import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class HomepageDriver extends StatefulWidget {
  const HomepageDriver({super.key});

  @override
  State<HomepageDriver> createState() => _HomepageDriverState();
}

class _HomepageDriverState extends State<HomepageDriver> {
  final Completer<GoogleMapController> _controller = Completer();
  LatLng _currentLocation = const LatLng(6.6745, -1.5717);

  bool _isOnline = false;
  String? _driverId;

  Set<Marker> _markers = {};
  Set<Circle> _circles = {};

  @override
  void initState() {
    super.initState();
    _setCurrentLocation();
    _loadDriverStatus();
  }

  /// Get driver ID and listen for online/offline updates
  Future<void> _loadDriverStatus() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() {
      _driverId = uid;
    });

    FirebaseFirestore.instance
        .collection("users")
        .doc(uid)
        .snapshots()
        .listen((doc) {
      if (doc.exists) {
        final data = doc.data()!;
        if (mounted) {
          setState(() {
            _isOnline = data["isOnline"] ?? false;
          });
        }
      }
    });
  }

  /// Update Firestore when toggling online/offline
  Future<void> _toggleOnline(bool val) async {
    if (_driverId == null) return;

    setState(() {
      _isOnline = val;
    });

    await FirebaseFirestore.instance
        .collection("users")
        .doc(_driverId)
        .update({"isOnline": val});
  }

  /// Get driver’s live location + show big circle marker
  Future<void> _setCurrentLocation() async {
    LocationPermission permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    final pos = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    final current = LatLng(pos.latitude, pos.longitude);

    setState(() {
      _currentLocation = current;

      // Custom marker (invisible, we use circle instead)
      _markers = {
        Marker(
          markerId: const MarkerId("driver"),
          position: current,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        ),
      };

      // Big Circle around driver
      _circles = {
        Circle(
          circleId: const CircleId("driver_circle"),
          center: current,
          radius: 60, // adjust size here (in meters)
          fillColor: Colors.blue.withOpacity(0.3),
          strokeColor: Colors.blueAccent,
          strokeWidth: 3,
        ),
      };
    });

    final controller = await _controller.future;
    controller.animateCamera(CameraUpdate.newLatLngZoom(current, 16));
  }

  /// Accept trip → update Firestore
  Future<void> _acceptTrip(String tripId) async {
    await FirebaseFirestore.instance.collection("trips").doc(tripId).update({
      "status": "accepted",
      "driverId": _driverId,
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("✅ Trip accepted")),
    );
  }

  /// Reject trip → mark rejected
  Future<void> _rejectTrip(String tripId) async {
    await FirebaseFirestore.instance.collection("trips").doc(tripId).update({
      "status": "rejected",
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("❌ Trip rejected")),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          /// Google Map
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _currentLocation,
              zoom: 14,
            ),
            onMapCreated: (GoogleMapController controller) {
              _controller.complete(controller);
            },
            myLocationEnabled: false, // ❌ disable default blue dot
            myLocationButtonEnabled: true,
            markers: _markers,
            circles: _circles,
          ),

          /// Online/Offline switch
          Positioned(
            top: 50,
            right: 20,
            child: Column(
              children: [
                Switch(
                  value: _isOnline,
                  activeColor: Colors.green,
                  onChanged: (val) => _toggleOnline(val),
                ),
                Text(
                  _isOnline ? "Online" : "Offline",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _isOnline ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
          ),

          /// Stream Trip Requests
          if (_isOnline)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection("trips")
                    .where("status", isEqualTo: "pending")
                    .where("driverId", isNull: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const SizedBox();
                  }

                  final trips = snapshot.data!.docs;

                  if (trips.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(16),
                      color: Colors.white,
                      child: const Text("🚗 Waiting for trip requests..."),
                    );
                  }

                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                      BorderRadius.vertical(top: Radius.circular(16)),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black26,
                            blurRadius: 6,
                            offset: Offset(0, -2)),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: trips.map((doc) {
                        final trip = doc.data() as Map<String, dynamic>;
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          child: ListTile(
                            title: Text(
                                "${trip['pickup']} → ${trip['destination']}"),
                            subtitle: Text(
                                "Passenger: ${trip['passengerName']} • GHS ${trip['price']}"),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.close,
                                      color: Colors.red),
                                  onPressed: () => _rejectTrip(doc.id),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.check,
                                      color: Colors.green),
                                  onPressed: () => _acceptTrip(doc.id),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
