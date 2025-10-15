import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:location/location.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class DriverTrackingPage extends StatefulWidget {
  final String tripId;
  final String passengerName;
  final String pickup;
  final String destination;

  const DriverTrackingPage({
    super.key,
    required this.tripId,
    required this.passengerName,
    required this.pickup,
    required this.destination,
  });

  @override
  State<DriverTrackingPage> createState() => _DriverTrackingPageState();
}

class _DriverTrackingPageState extends State<DriverTrackingPage> {
  GoogleMapController? _mapController;
  Location _location = Location();
  LatLng? _driverPosition;
  LatLng? _destinationPosition;

  final user = FirebaseAuth.instance.currentUser;

  Set<Polyline> _polylines = {};

  @override
  void initState() {
    super.initState();
    _initLocation();
    _getDestinationFromFirestore();
  }

  Future<void> _initLocation() async {
    bool serviceEnabled = await _location.serviceEnabled();
    if (!serviceEnabled) {
      serviceEnabled = await _location.requestService();
      if (!serviceEnabled) return;
    }

    PermissionStatus permissionGranted = await _location.hasPermission();
    if (permissionGranted == PermissionStatus.denied) {
      permissionGranted = await _location.requestPermission();
      if (permissionGranted != PermissionStatus.granted) return;
    }

    // Get current location
    LocationData currentLocation = await _location.getLocation();
    setState(() {
      _driverPosition =
          LatLng(currentLocation.latitude!, currentLocation.longitude!);
    });

    // Save initial location in Firestore
    await _updateDriverLocation(_driverPosition!);

    // Listen for live updates
    _location.onLocationChanged.listen((newLoc) async {
      final newPosition = LatLng(newLoc.latitude!, newLoc.longitude!);
      setState(() {
        _driverPosition = newPosition;
      });

      // Update Firestore
      await _updateDriverLocation(newPosition);

      // Update route if destination is known
      if (_destinationPosition != null) {
        await _getPolylineRoute(newPosition, _destinationPosition!);
      }

      _mapController?.animateCamera(
        CameraUpdate.newLatLng(newPosition),
      );
    });
  }

  Future<void> _getDestinationFromFirestore() async {
    final tripDoc = await FirebaseFirestore.instance
        .collection("trips")
        .doc(widget.tripId)
        .get();

    if (tripDoc.exists) {
      final data = tripDoc.data()!;
      if (data.containsKey("destinationLat") &&
          data.containsKey("destinationLng")) {
        setState(() {
          _destinationPosition =
              LatLng(data["destinationLat"], data["destinationLng"]);
        });

        if (_driverPosition != null) {
          await _getPolylineRoute(_driverPosition!, _destinationPosition!);
        }
      }
    }
  }

  Future<void> _getPolylineRoute(LatLng origin, LatLng destination) async {
    const apiKey = "AIzaSyBWiHHfSEj-JutDZ2T5MzFQZIkHQyzbjsc"; // Replace with your API key
    final url =
        "https://maps.googleapis.com/maps/api/directions/json?origin=${origin.latitude},${origin.longitude}&destination=${destination.latitude},${destination.longitude}&key=$apiKey";

    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final points = data["routes"][0]["overview_polyline"]["points"];
      final polylineCoordinates = _decodePolyline(points);

      setState(() {
        _polylines = {
          Polyline(
            polylineId: const PolylineId("route"),
            color: Colors.blue,
            width: 5,
            points: polylineCoordinates,
          ),
        };
      });
    }
  }

  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> polyline = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1F) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1F) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      polyline.add(LatLng(lat / 1E5, lng / 1E5));
    }
    return polyline;
  }

  Future<void> _updateDriverLocation(LatLng position) async {
    await FirebaseFirestore.instance
        .collection("trips")
        .doc(widget.tripId)
        .update({
      "driverLat": position.latitude,
      "driverLng": position.longitude,
      "status": "accepted",
    });
  }

  Future<void> _completeTrip() async {
    final tripRef =
    FirebaseFirestore.instance.collection("trips").doc(widget.tripId);
    final userRef =
    FirebaseFirestore.instance.collection("users").doc(user!.uid);

    // Get trip price
    final tripSnap = await tripRef.get();
    if (tripSnap.exists) {
      final tripData = tripSnap.data()!;
      final fare = (tripData["price"] ?? 0).toDouble();

      // Complete trip
      await tripRef.update({
        "status": "completed",
        "completedAt": Timestamp.now(),
      });

      // Update driver's earnings
      await FirebaseFirestore.instance.runTransaction((txn) async {
        final driverSnap = await txn.get(userRef);
        if (driverSnap.exists) {
          final currentEarnings =
          (driverSnap["earnings"] ?? 0).toDouble();
          txn.update(userRef, {"earnings": currentEarnings + fare});
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Tracking ${widget.passengerName}"),
        backgroundColor: Colors.blue,
      ),
      body: _driverPosition == null
          ? const Center(child: CircularProgressIndicator())
          : GoogleMap(
        initialCameraPosition: CameraPosition(
          target: _driverPosition!,
          zoom: 15,
        ),
        markers: {
          Marker(
            markerId: const MarkerId("driver"),
            position: _driverPosition!,
            infoWindow: const InfoWindow(title: "You (Driver)"),
            icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueBlue),
          ),
          if (_destinationPosition != null)
            Marker(
              markerId: const MarkerId("destination"),
              position: _destinationPosition!,
              infoWindow: InfoWindow(title: widget.destination),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueRed),
            ),
        },
        polylines: _polylines,
        onMapCreated: (controller) {
          _mapController = controller;
        },
        myLocationEnabled: true,
        myLocationButtonEnabled: true,
        compassEnabled: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.green,
        icon: const Icon(Icons.flag),
        label: const Text("Complete Trip"),
        onPressed: () async {
          await _completeTrip();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Trip Completed ✅ Earnings Updated")),
          );
          Navigator.pop(context);
        },
      ),
    );
  }
}
