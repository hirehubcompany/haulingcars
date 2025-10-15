import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../driver/driver details/details.dart';

const kGoogleApiKey = "AIzaSyBWiHHfSEj-JutDZ2T5MzFQZIkHQyzbjsc"; // <-- put your key

class TripTrackingPassenger extends StatefulWidget {
  final String tripId;
  const TripTrackingPassenger({super.key, required this.tripId});

  @override
  State<TripTrackingPassenger> createState() => _TripTrackingPassengerState();
}

class _TripTrackingPassengerState extends State<TripTrackingPassenger> {
  GoogleMapController? _mapController;
  final Set<Marker> _markers = {};
  final Set<Polyline> _polylines = {};

  LatLng? _driverLocation;
  LatLng? _pickupLocation;
  LatLng? _destinationLocation;

  String _statusText = "⏳ Waiting for driver...";
  int _eta = 0;

  StreamSubscription<DocumentSnapshot>? _tripSubscription;

  // store last status to detect transitions
  String? _lastStatus;

  @override
  void initState() {
    super.initState();
    _listenToTrip();
  }

  @override
  void dispose() {
    _tripSubscription?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  void _listenToTrip() {
    _tripSubscription = FirebaseFirestore.instance
        .collection('trips')
        .doc(widget.tripId)
        .snapshots()
        .listen((snapshot) async {
      if (!snapshot.exists) return;
      final data = snapshot.data()! as Map<String, dynamic>;

      final status = (data['status'] ?? 'pending').toString();
      // update status banner text
      setState(() {
        _statusText = _mapStatus(status);
      });

      // Load pickup and destination (constant)
      if (data['pickupLat'] != null && data['pickupLng'] != null) {
        _pickupLocation = LatLng(
            (data['pickupLat'] as num).toDouble(), (data['pickupLng'] as num).toDouble());
      }
      if (data['destinationLat'] != null && data['destinationLng'] != null) {
        _destinationLocation = LatLng(
            (data['destinationLat'] as num).toDouble(),
            (data['destinationLng'] as num).toDouble());
      }

      // Driver location updated in realtime by the driver app
      if (data['driverLocation'] != null &&
          data['driverLocation']['lat'] != null &&
          data['driverLocation']['lng'] != null) {
        final lat = (data['driverLocation']['lat'] as num).toDouble();
        final lng = (data['driverLocation']['lng'] as num).toDouble();
        _driverLocation = LatLng(lat, lng);
      }

      // Update markers on map
      _updateMarkers(data);

      // Recalculate ETA when driver or pickup changes
      if (_driverLocation != null) {
        LatLng destinationForEta;
        // Before pickup — ETA is driver -> pickup; In progress — driver -> destination
        if (status == 'inProgress') {
          if (_destinationLocation != null) {
            destinationForEta = _destinationLocation!;
          } else {
            destinationForEta = _pickupLocation ?? _driverLocation!;
          }
        } else {
          destinationForEta = _pickupLocation ?? _driverLocation!;
        }

        final eta = await _getETA(_driverLocation!, destinationForEta);
        setState(() => _eta = eta);

        // Draw route polyline depending on status
        if (status == 'inProgress') {
          // driver -> destination
          if (_driverLocation != null && _destinationLocation != null) {
            await _drawRoute(_driverLocation!, _destinationLocation!, polylineId: 'route');
          }
        } else {
          // driver -> pickup
          if (_driverLocation != null && _pickupLocation != null) {
            await _drawRoute(_driverLocation!, _pickupLocation!, polylineId: 'route');
          }
        }

        // animate camera to driver so passenger can follow
        _animateTo(_driverLocation!);
      }

      // status transition handling
      if (_lastStatus != status) {
        _lastStatus = status;
        // if completed show rate driver prompt (handled in UI below)
      }
    });
  }

  String _mapStatus(String status) {
    switch (status) {
      case "pending":
        return "⏳ Waiting for driver to accept";
      case "accepted":
        return "🚖 Driver accepted. Coming to you!";
      case "onTheWay":
        return "📍 Driver is on the way";
      case "inProgress":
        return "🛣️ Ride in progress";
      case "completed":
        return "✅ Trip completed";
      case "cancelled":
        return "❌ Trip cancelled";
      default:
        return "⏳ Waiting...";
    }
  }

  void _updateMarkers(Map<String, dynamic> tripData) {
    final Set<Marker> newMarkers = {};

    if (_driverLocation != null) {
      final driverMarker = Marker(
        markerId: const MarkerId('driver'),
        position: _driverLocation!,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: InfoWindow(title: tripData['driverName'] ?? 'Driver'),
      );
      newMarkers.add(driverMarker);
    }

    if (_pickupLocation != null) {
      final pickupMarker = Marker(
        markerId: const MarkerId('pickup'),
        position: _pickupLocation!,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        infoWindow: const InfoWindow(title: 'Pickup'),
      );
      newMarkers.add(pickupMarker);
    }

    if (_destinationLocation != null) {
      final destMarker = Marker(
        markerId: const MarkerId('destination'),
        position: _destinationLocation!,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        infoWindow: const InfoWindow(title: 'Destination'),
      );
      newMarkers.add(destMarker);
    }

    setState(() {
      _markers
        ..clear()
        ..addAll(newMarkers);
    });
  }

  Future<void> _animateTo(LatLng latLng) async {
    if (_mapController == null) return;
    try {
      await _mapController!.animateCamera(CameraUpdate.newLatLngZoom(latLng, 15));
    } catch (_) {}
  }

  /// Get ETA in minutes using Directions API (origin -> destination)
  Future<int> _getETA(LatLng origin, LatLng dest) async {
    try {
      final url =
          "https://maps.googleapis.com/maps/api/directions/json?origin=${origin.latitude},${origin.longitude}&destination=${dest.latitude},${dest.longitude}&key=$kGoogleApiKey";
      final response = await http.get(Uri.parse(url));
      final data = jsonDecode(response.body);
      if (data['routes'] != null && data['routes'].isNotEmpty) {
        final durationSec = data['routes'][0]['legs'][0]['duration']['value'] as num;
        return (durationSec / 60).round();
      }
    } catch (e) {
      // ignore
    }
    return 0;
  }

  /// Draw route polyline (replaces existing polyline with same id)
  Future<void> _drawRoute(LatLng origin, LatLng dest, {required String polylineId}) async {
    try {
      final url =
          "https://maps.googleapis.com/maps/api/directions/json?origin=${origin.latitude},${origin.longitude}&destination=${dest.latitude},${dest.longitude}&key=$kGoogleApiKey";
      final response = await http.get(Uri.parse(url));
      final data = jsonDecode(response.body);

      if (data['routes'] != null && data['routes'].isNotEmpty) {
        final pointsEncoded = data['routes'][0]['overview_polyline']['points'] as String;
        final coords = _decodePolyline(pointsEncoded);

        final poly = Polyline(
          polylineId: PolylineId(polylineId),
          points: coords,
          color: Colors.blue,
          width: 5,
        );

        setState(() {
          // remove previous same-id polyline then add
          _polylines.removeWhere((p) => p.polylineId.value == polylineId);
          _polylines.add(poly);
        });

        // Optionally adjust camera bounds to show both origin and dest
        _fitMapToBounds([origin, dest]);
      }
    } catch (e) {
      // ignore drawing errors
    }
  }

  /// Fit camera to include all supplied points
  Future<void> _fitMapToBounds(List<LatLng> points) async {
    if (_mapController == null || points.isEmpty) return;
    try {
      double minLat = points.first.latitude, maxLat = points.first.latitude;
      double minLng = points.first.longitude, maxLng = points.first.longitude;

      for (var p in points) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLng) minLng = p.longitude;
        if (p.longitude > maxLng) maxLng = p.longitude;
      }

      final southWest = LatLng(minLat, minLng);
      final northEast = LatLng(maxLat, maxLng);
      final bounds = LatLngBounds(southwest: southWest, northeast: northEast);

      final cameraUpdate = CameraUpdate.newLatLngBounds(bounds, 60);
      await _mapController!.animateCamera(cameraUpdate);
    } catch (_) {
      // ignoring errors (sometimes map not ready)
    }
  }

  // standard polyline decode (Google polyline encoding)
  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> points = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0) ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0) ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      final point = LatLng(lat / 1E5, lng / 1E5);
      points.add(point);
    }
    return points;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your Ride')),
      body: Column(
        children: [
          // Map
          Expanded(
            child: GoogleMap(
              initialCameraPosition:
              const CameraPosition(target: LatLng(5.6037, -0.1870), zoom: 13),
              onMapCreated: (ctrl) => _mapController = ctrl,
              markers: _markers,
              polylines: _polylines,
              myLocationEnabled: true,
              myLocationButtonEnabled: true,
            ),
          ),

          // Status + Driver Info
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('trips')
                .doc(widget.tripId)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Loading trip...'),
                );
              }

              final data = snapshot.data!.data() as Map<String, dynamic>;
              final status = (data['status'] ?? 'pending').toString();

              // Driver info (fall back if missing)
              final driverPhoto =
                  (data['driverPhoto'] as String?) ?? (data['driverProfile'] as String?) ?? '';
              final driverName = (data['driverName'] as String?) ?? '';
              final carType = (data['carType'] as String?) ?? '';
              final driverPlate = (data['driverPlate'] as String?) ?? '';
              final driverPhone = (data['driverPhone'] as String?) ?? '';

              return Column(
                children: [
                  Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 4,
                    shadowColor: Colors.blue.withOpacity(0.2),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: ListTile(
                        leading: CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.blue.shade50,
                          backgroundImage: driverPhoto.isNotEmpty ? NetworkImage(driverPhoto) : null,
                          child: driverPhoto.isEmpty
                              ? const Icon(Icons.person, size: 32, color: Colors.blue)
                              : null,
                        ),
                        title: Text(
                          driverName.isNotEmpty ? driverName : 'Driver',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                carType,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.black54,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _statusText,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: status == 'completed'
                                      ? Colors.green
                                      : Colors.blue.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [

                            if (status == 'completed')
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue.shade700,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  textStyle: const TextStyle(fontSize: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: const Text('Rate'),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RateDriverPage(
                                        tripId: widget.tripId,
                                        driverName: driverName,
                                        driverPhoto: driverPhoto,
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DriverDetails(
                                driverId: data['driverId'],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  )


                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// simple Rate driver page placeholder


class RateDriverPage extends StatefulWidget {
  final String tripId;
  final String driverName;
  final String driverPhoto;

  const RateDriverPage({
    super.key,
    required this.tripId,
    required this.driverName,
    required this.driverPhoto,
  });

  @override
  State<RateDriverPage> createState() => _RateDriverPageState();
}

class _RateDriverPageState extends State<RateDriverPage> {
  double _rating = 5.0;
  final TextEditingController _commentController = TextEditingController();
  bool _sending = false;

  Future<void> _submitRating() async {
    setState(() => _sending = true);
    try {
      await FirebaseFirestore.instance.collection('ratings').add({
        'tripId': widget.tripId,
        'driverName': widget.driverName,
        'rating': _rating,
        'comment': _commentController.text,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await FirebaseFirestore.instance
          .collection('trips')
          .doc(widget.tripId)
          .update({'rated': true, 'rating': _rating});

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thank you for your feedback!')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send rating: $e')),
      );
    } finally {
      setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.indigo,
        title: const Text(
          'Rate Your Driver',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 10),
            CircleAvatar(
              radius: 45,
              backgroundImage: widget.driverPhoto.isNotEmpty
                  ? NetworkImage(widget.driverPhoto)
                  : null,
              child: widget.driverPhoto.isEmpty
                  ? const Icon(Icons.person, size: 50)
                  : null,
            ),
            const SizedBox(height: 12),
            Text(
              widget.driverName,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.indigo,
              ),
            ),
            const SizedBox(height: 25),

            // Rating card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              shadowColor: Colors.black26,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Rate your trip',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Slider with stars above it
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        return Icon(
                          index < _rating.round()
                              ? Icons.star
                              : Icons.star_border,
                          color: Colors.amber,
                          size: 32,
                        );
                      }),
                    ),
                    Slider(
                      value: _rating,
                      min: 1,
                      max: 5,
                      divisions: 4,
                      activeColor: Colors.indigo,
                      label: _rating.toString(),
                      onChanged: (v) => setState(() => _rating = v),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Comment box
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: TextField(
                  controller: _commentController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Leave a comment (optional)',
                    border: InputBorder.none,
                    prefixIcon: Icon(Icons.comment, color: Colors.indigo),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),

            // Submit button
            _sending
                ? const CircularProgressIndicator()
                : SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  padding: const EdgeInsets.symmetric(
                      vertical: 15, horizontal: 20),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _submitRating,
                child: const Text(
                  'Submit Rating',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

