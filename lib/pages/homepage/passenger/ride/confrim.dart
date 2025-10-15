import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../triptrackingpassenger.dart';

const kGoogleApiKey = "AIzaSyBp8kR1ZvCBAiGkMxo6wW8-hA3zN7xdexU"; // replace with your key

class ConfirmDestinationPassenger extends StatefulWidget {
  final LatLng destination;

  const ConfirmDestinationPassenger({super.key, required this.destination});

  @override
  State<ConfirmDestinationPassenger> createState() =>
      _ConfirmDestinationPassengerState();
}

class _ConfirmDestinationPassengerState
    extends State<ConfirmDestinationPassenger> {
  bool _loading = true;
  Map<String, dynamic>? _tripData;

  LatLng? _currentLocation;
  Set<Polyline> _polylines = {};
  Set<Marker> _markers = {};

  double? _distanceKm;
  int? _durationMin;

  String? _pickupAddress;
  String? _destinationAddress;

  @override
  void initState() {
    super.initState();
    _initPage();
  }

  Future<void> _initPage() async {
    await _getCurrentLocation();
    await _fetchRoute();
    await _fetchAvailableDrivers();

    if (_currentLocation != null) {
      _pickupAddress = await _getAddressFromLatLng(_currentLocation!);
    }
    _destinationAddress = await _getAddressFromLatLng(widget.destination);

    setState(() {});
  }

  Future<void> _getCurrentLocation() async {
    LocationPermission permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    final pos =
    await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    setState(() {
      _currentLocation = LatLng(pos.latitude, pos.longitude);
      _markers.add(Marker(
        markerId: const MarkerId("current"),
        position: _currentLocation!,
        infoWindow: const InfoWindow(title: "You are here"),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
      ));
      _markers.add(Marker(
        markerId: const MarkerId("destination"),
        position: widget.destination,
        infoWindow: const InfoWindow(title: "Destination"),
      ));
    });
  }

  Future<void> _fetchRoute() async {
    if (_currentLocation == null) return;

    final url =
        "https://maps.googleapis.com/maps/api/directions/json?origin=${_currentLocation!.latitude},${_currentLocation!.longitude}&destination=${widget.destination.latitude},${widget.destination.longitude}&key=$kGoogleApiKey";

    final response = await http.get(Uri.parse(url));
    final data = jsonDecode(response.body);

    if (data["routes"].isNotEmpty) {
      final route = data["routes"][0];
      final points = route["overview_polyline"]["points"];
      final polylineCoords = _decodePolyline(points);

      final leg = route["legs"][0];
      _distanceKm = (leg["distance"]["value"] / 1000);
      _durationMin = (leg["duration"]["value"] / 60).round();

      setState(() {
        _polylines.add(Polyline(
          polylineId: const PolylineId("route"),
          points: polylineCoords,
          color: Colors.blue.shade700,
          width: 5,
        ));
      });
    }
  }

  List<LatLng> _decodePolyline(String polyline) {
    List<LatLng> points = [];
    int index = 0, len = polyline.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = polyline.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = polyline.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      points.add(LatLng(lat / 1E5, lng / 1E5));
    }
    return points;
  }

  Future<void> _fetchAvailableDrivers() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection("users")
          .where("role", isEqualTo: "Driver")
          .where("isOnline", isEqualTo: true)
          .get();

      if (snapshot.docs.isEmpty) {
        setState(() {
          _tripData = {
            "carType": "No drivers available",
            "price": 0.0,
            "currency": "GHS",
            "capacity": 0,
            "eta": "--",
            "pickupIn": "--",
            "arrivalTime": "--",
            "driverId": null,
            "driverName": null,
          };
          _loading = false;
        });
        return;
      }

      final driver = snapshot.docs.first.data();

      double price = 0.0;
      if (_distanceKm != null && driver["pricePerKm"] != null) {
        price = _distanceKm! * driver["pricePerKm"];
      }

      int pickupIn = 3;
      int eta = (_durationMin ?? 0) + pickupIn;

      setState(() {
        _tripData = {
          "carType": driver["carType"] ?? "Unknown",
          "price": price > 0 ? price : 50.0,
          "currency": "GHS",
          "capacity": driver["capacity"] ?? 4,
          "eta": eta,
          "pickupIn": pickupIn,
          "arrivalTime": "${eta} min",
          "driverId": driver["uid"],
          "driverName": driver["fullName"],
        };
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _tripData = {
          "carType": "Error loading drivers",
          "price": 0.0,
          "currency": "GHS",
          "capacity": 0,
          "eta": "--",
          "pickupIn": "--",
          "arrivalTime": "--",
          "driverId": null,
          "driverName": null,
        };
        _loading = false;
      });
    }
  }

  Future<String> _getAddressFromLatLng(LatLng latLng) async {
    final url =
        "https://maps.googleapis.com/maps/api/geocode/json?latlng=${latLng.latitude},${latLng.longitude}&key=$kGoogleApiKey";

    final response = await http.get(Uri.parse(url));
    final data = jsonDecode(response.body);

    if (data["status"] == "OK" && data["results"].isNotEmpty) {
      return data["results"][0]["formatted_address"];
    }
    return "${latLng.latitude},${latLng.longitude}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue.shade50,
      appBar: AppBar(
        title: const Text("Confirm Ride"),
        backgroundColor: Colors.blue.shade800,
        elevation: 0,
      ),
      body: _loading || _currentLocation == null || _tripData == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          /// Pickup & Destination Card
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 3))
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.my_location,
                        color: Colors.blue, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _pickupAddress ?? "Fetching pickup...",
                        style: const TextStyle(
                            fontSize: 14, color: Colors.black87),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
                Row(
                  children: [
                    const Icon(Icons.location_on,
                        color: Colors.red, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _destinationAddress ?? "Fetching destination...",
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.black),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          /// Map
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: _currentLocation!,
                  zoom: 13,
                ),
                markers: _markers,
                polylines: _polylines,
                myLocationEnabled: true,
                myLocationButtonEnabled: true,
              ),
            ),
          ),

          /// Trip details card
          Card(
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            elevation: 6,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.local_taxi,
                      size: 40, color: Colors.blue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_tripData!["carType"],
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade800)),
                        Text(
                            "Capacity • ${_tripData!["capacity"]} passengers",
                            style: const TextStyle(fontSize: 13)),
                        Text("Pickup in ${_tripData!["pickupIn"]} min",
                            style: const TextStyle(fontSize: 13)),
                        Text(
                            "ETA: ${_tripData!["eta"]} min ",
                            style: const TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
                  Text(
                    "${_tripData!["currency"]} ${_tripData!["price"].toStringAsFixed(2)}",
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade700),
                  ),
                ],
              ),
            ),
          ),

          /// Confirm Button
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade800,
                padding: const EdgeInsets.symmetric(
                    horizontal: 60, vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 6,
              ),
              onPressed: _confirmTrip,
              child: const Text(
                "Confirm Ride",
                style: TextStyle(fontSize: 16, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmTrip() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("⚠️ Please login first")),
      );
      return;
    }

    try {
      final passengerDoc =
      await FirebaseFirestore.instance.collection("users").doc(user.uid).get();
      final passengerData = passengerDoc.data() ?? {};

      String? driverId = _tripData!["driverId"];
      Map<String, dynamic>? driverData;

      if (driverId != null) {
        final driverDoc = await FirebaseFirestore.instance
            .collection("users")
            .doc(driverId)
            .get();
        driverData = driverDoc.data();
      }

      final tripDoc =
      await FirebaseFirestore.instance.collection("trips").add({
        "passengerId": user.uid,
        "passengerName": passengerData["fullName"] ?? "Passenger",
        "passengerPhone": passengerData["phone"],
        "passengerPhoto": passengerData["profileImage"],

        "pickup": _pickupAddress,
        "pickupLat": _currentLocation!.latitude,
        "pickupLng": _currentLocation!.longitude,
        "destination": _destinationAddress,
        "destinationLat": widget.destination.latitude,
        "destinationLng": widget.destination.longitude,

        "price": _tripData!["price"],
        "currency": _tripData!["currency"],
        "carType": _tripData!["carType"],
        "capacity": _tripData!["capacity"],
        "eta": _tripData!["eta"],
        "pickupIn": _tripData!["pickupIn"],
        "arrivalTime": _tripData!["arrivalTime"],

        "status": "pending",

        "driverId": driverId,
        "driverName": driverData?["fullName"],
        "driverPhone": driverData?["phone"],
        "driverPhoto": driverData?["profileImage"],

        "createdAt": FieldValue.serverTimestamp(),
      });

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => TripTrackingPassenger(tripId: tripDoc.id),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❌ Failed to confirm trip: $e")),
      );
    }
  }
}
