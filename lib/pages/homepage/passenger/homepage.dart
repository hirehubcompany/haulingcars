import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:haulingcars/pages/homepage/passenger/services/homepage.dart';

import 'accounts/homepage.dart';
import 'homepage/hometab.dart';


class HomepagePassenger extends StatefulWidget {
  const HomepagePassenger({super.key});

  @override
  State<HomepagePassenger> createState() => _HomepagePassengerState();
}

class _HomepagePassengerState extends State<HomepagePassenger> {
  int _selectedIndex = 0;

  // Pages for navigation
  final List<Widget> _pages = [

    PassengerHomeTab(),
    PassengerServices(),

    PassengerAccounts(),





  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.blueAccent,
        title: Text(
          ["DRUVA", "Services", "Activity", "Account"][_selectedIndex],
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _pages[_selectedIndex],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          boxShadow: [
            BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, -2)),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          child: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: _onItemTapped,
            backgroundColor: Colors.white,
            selectedItemColor: Colors.blueAccent,
            unselectedItemColor: Colors.grey,
            showUnselectedLabels: true,
            type: BottomNavigationBarType.fixed,
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: "Home"),
              BottomNavigationBarItem(icon: Icon(Icons.miscellaneous_services_rounded), label: "Services"),

              BottomNavigationBarItem(icon: Icon(Icons.person_rounded), label: "Account"),
            ],
          ),
        ),
      ),
    );
  }
}
