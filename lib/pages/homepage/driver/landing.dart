import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:haulingcars/pages/homepage/driver/tabs.dart';
import 'package:haulingcars/pages/homepage/driver/verification/homepage.dart';


class DriverLanding extends StatefulWidget {
  const DriverLanding({super.key});

  @override
  State<DriverLanding> createState() => _DriverLandingState();
}

class _DriverLandingState extends State<DriverLanding> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _loading = true;
  bool? _isVerified; // null = not loaded yet

  @override
  void initState() {
    super.initState();
    _checkVerification();
  }

  Future<void> _checkVerification() async {
    User? user = _auth.currentUser;
    if (user != null) {
      try {
        DocumentSnapshot userDoc =
        await _firestore.collection('users').doc(user.uid).get();

        if (userDoc.exists) {
          final data = userDoc.data() as Map<String, dynamic>;

          if (data['role'] == "Driver") {
            // Only check verification if they are a driver
            setState(() {
              _isVerified = data['verificationStatus'] == "yes";
              _loading = false;
            });
          } else {
            // If not a driver → you can redirect them elsewhere if needed
            setState(() {
              _isVerified = false;
              _loading = false;
            });
          }
        } else {
          // No user record found
          setState(() {
            _isVerified = false;
            _loading = false;
          });
        }
      } catch (e) {
        debugPrint("Error checking verification: $e");
        setState(() {
          _isVerified = false;
          _loading = false;
        });
      }
    } else {
      // No logged-in user → you might redirect to login page
      setState(() {
        _isVerified = false;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_isVerified == true) {
      return const DriverHomeTabs();
    } else {
      return const DriverVerification();
    }
  }
}
