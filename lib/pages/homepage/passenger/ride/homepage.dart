import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_google_places_sdk/flutter_google_places_sdk.dart' hide LatLng;
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'confrim.dart';

const kGoogleApiKey = "AIzaSyBp8kR1ZvCBAiGkMxo6wW8-hA3zN7xdexU";

class RidePage extends StatefulWidget {
  const RidePage({super.key});

  @override
  State<RidePage> createState() => _RidePageState();
}

class _RidePageState extends State<RidePage> with TickerProviderStateMixin {
  final Completer<GoogleMapController> _controller = Completer();
  final TextEditingController _searchController = TextEditingController();

  late FlutterGooglePlacesSdk _places;
  LatLng _pickedLocation = const LatLng(6.6745, -1.5717);
  List<AutocompletePrediction> _predictions = [];
  Set<Marker> _markers = {};

  String? profileImageUrl;

  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _places = FlutterGooglePlacesSdk(kGoogleApiKey);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _loadUserProfile();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  /// Load profile image from Firestore
  Future<void> _loadUserProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final doc =
    await FirebaseFirestore.instance.collection('users').doc(user.uid).get();

    if (doc.exists && doc.data() != null) {
      setState(() => profileImageUrl = doc.data()!['profileImage']);
    }

    _setCurrentLocation();
  }

  /// Create custom circular marker with image + small green online dot
  Future<BitmapDescriptor> _createProfileMarker(String? imageUrl) async {
    if (imageUrl == null || imageUrl.isEmpty) {
      return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
    }

    final response = await http.get(Uri.parse(imageUrl));
    final bytes = response.bodyBytes;

    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 120);
    final frame = await codec.getNextFrame();
    final image = frame.image;

    const double size = 100;
    const double border = 6;
    const double dotSize = 30; // size of the green dot

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final center = Offset(size / 2, size / 2);
    final paint = Paint()..isAntiAlias = true;

    // Draw white border
    paint.color = Colors.white;
    canvas.drawCircle(center, size / 2, paint);

    // Draw circular clipped profile image
    final path =
    Path()..addOval(Rect.fromCircle(center: center, radius: size / 2 - border));
    canvas.clipPath(path);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(0, 0, size, size),
      paint,
    );

    // Draw small green online dot at bottom-right
    final dotPaint = Paint()..color = const Color(0xFF00C853);
    final dotOffset = Offset(size - dotSize, size - dotSize);
    canvas.drawCircle(dotOffset, dotSize / 2, dotPaint);

    // Optional white ring around the green dot for better visibility
    final ringPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(dotOffset, dotSize / 2 + 2, ringPaint);

    final picture = recorder.endRecording();
    final img = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    final uint8List = byteData!.buffer.asUint8List();

    return BitmapDescriptor.fromBytes(uint8List);
  }


  /// Get user location
  Future<void> _setCurrentLocation() async {
    LocationPermission permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) return;

    final pos =
    await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    final current = LatLng(pos.latitude, pos.longitude);

    final markerIcon = await _createProfileMarker(profileImageUrl);

    setState(() {
      _pickedLocation = current;
      _markers = {
        Marker(
          markerId: const MarkerId('me'),
          position: current,
          icon: markerIcon,
        ),
      };
    });

    final controller = await _controller.future;
    controller.animateCamera(CameraUpdate.newLatLngZoom(current, 16));
  }

  /// Handle place search
  Future<void> _onSearchChanged(String query) async {
    if (query.isEmpty) {
      setState(() => _predictions = []);
      return;
    }

    try {
      final result =
      await _places.findAutocompletePredictions(query, countries: ["gh"]);
      setState(() => _predictions = result.predictions);
    } catch (e) {
      debugPrint("Places API error: $e");
      setState(() => _predictions = []);
    }
  }

  Future<void> _selectPrediction(AutocompletePrediction prediction) async {
    final details = await _places.fetchPlace(prediction.placeId,
        fields: [PlaceField.Location]);
    final location = details.place?.latLng;
    if (location == null) return;

    final controller = await _controller.future;
    controller.animateCamera(
        CameraUpdate.newLatLngZoom(LatLng(location.lat, location.lng), 16));

    setState(() {
      _pickedLocation = LatLng(location.lat, location.lng);
      _searchController.text = prediction.fullText;
      _predictions = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        alignment: Alignment.center,
        children: [
          GoogleMap(
            initialCameraPosition:
            CameraPosition(target: _pickedLocation, zoom: 14),
            onMapCreated: (controller) => _controller.complete(controller),
            markers: _markers,
            myLocationButtonEnabled: true,
            onCameraMove: (pos) => _pickedLocation = pos.target,
          ),

          // Green animated pulse
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              double scale = 1 + _pulseController.value * 0.5;
              double opacity = 1 - _pulseController.value;
              return Opacity(
                opacity: opacity * 0.6,
                child: Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF00C853), // Bolt green
                    ),
                  ),
                ),
              );
            },
          ),

          // Top search UI
          Positioned(
            top: 40,
            left: 15,
            child: CircleAvatar(
              backgroundColor: Colors.black,
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),

          Positioned(
            top: 100,
            left: 15,
            right: 15,
            child: Column(
              children: [
                Material(
                  elevation: 5,
                  borderRadius: BorderRadius.circular(10),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      hintText: "Where to?",
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _predictions = []);
                        },
                      )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 15, vertical: 15),
                    ),
                  ),
                ),
                if (_predictions.isNotEmpty)
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [
                        BoxShadow(color: Colors.black12, blurRadius: 5),
                      ],
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _predictions.length,
                      itemBuilder: (context, index) {
                        final p = _predictions[index];
                        return ListTile(
                          leading: const Icon(Icons.location_on,
                              color: Colors.green),
                          title: Text(p.primaryText),
                          subtitle: Text(p.secondaryText ?? ""),
                          onTap: () => _selectPrediction(p),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),

          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade800,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ConfirmDestinationPassenger(
                        destination: _pickedLocation),
                  ),
                );
              },
              child: const Text(
                "Confirm Destination",
                style: TextStyle(fontSize: 16, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
