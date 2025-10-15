import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:haulingcars/Authentication/unboarding.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Import your screens
import '../pages/homepage/admin/homepage.dart';
import '../pages/homepage/driver/landing.dart';
import '../pages/homepage/passenger/homepage.dart';
import 'login.dart';

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage>
    with SingleTickerProviderStateMixin {
  final Future<FirebaseApp> _initialization = Firebase.initializeApp();
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    // ✅ Initialize fade-in animation
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeIn);

    // Start the animation when widget builds
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<bool> hasSeenOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('onboarding_seen') ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: Future.wait([
        _initialization,
        hasSeenOnboarding(),
      ]),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(child: Text('Error: ${snapshot.error}')),
          );
        }

        if (snapshot.connectionState == ConnectionState.done) {
          final onboardingSeen = snapshot.data![1] as bool;

          // ✅ If onboarding not seen, fade it in
          if (!onboardingSeen) {
            return FadeTransition(
              opacity: _fadeAnimation,
              child: const OnboardingScreen(),
            );
          }

          // ✅ Otherwise, go to Firebase auth logic
          return StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, streamSnapshot) {
              if (streamSnapshot.hasError) {
                return Center(child: Text('Error: ${streamSnapshot.error}'));
              }

              if (streamSnapshot.connectionState == ConnectionState.active) {
                User? _user = streamSnapshot.data;

                if (_user == null) {
                  return LoginPage();
                } else {
                  if (_user.email == "admin@gmail.com") {
                    return const HomepageAdmin();
                  }

                  return FutureBuilder<DocumentSnapshot>(
                    future: FirebaseFirestore.instance
                        .collection('users')
                        .doc(_user.uid)
                        .get(),
                    builder: (context, userSnapshot) {
                      if (userSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const Scaffold(
                          body: Center(child: CircularProgressIndicator()),
                        );
                      }

                      if (userSnapshot.hasError ||
                          !userSnapshot.hasData ||
                          !userSnapshot.data!.exists) {
                        return const Scaffold(
                          body: Center(child: Text("User data not found")),
                        );
                      }

                      String role =
                          userSnapshot.data!['role'] ?? 'Passenger';

                      if (role == "Driver") {
                        return const DriverLanding();
                      } else {
                        return const HomepagePassenger();
                      }
                    },
                  );
                }
              }

              return const Scaffold(
                body: Center(child: Text('Checking Authentication...')),
              );
            },
          );
        }

        return const Scaffold(
          body: Center(child: Text('Loading Firebase...')),
        );
      },
    );
  }
}
