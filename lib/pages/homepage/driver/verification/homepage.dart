import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';

class DriverVerification extends StatefulWidget {
  const DriverVerification({super.key});

  @override
  State<DriverVerification> createState() => _DriverVerificationState();
}

class _DriverVerificationState extends State<DriverVerification> {
  String _selectedCity = "Kumasi · Rides · 🚗";
  final List<String> _cities = [
    "Kumasi · Rides · 🚗",
    "Accra · Rides · 🚗",
    "Tamale · Rides · 🚗",
  ];

  String? _fullName;
  bool _loading = true;

  // Upload status map
  final Map<String, String?> _uploadedFiles = {
    "Ghana Card": null,
    "Profile Picture": null,
    "Driver’s License": null,
    "Roadworthiness Sticker from DVLA": null,
    "Insurance Sticker": null,
  };

  @override
  void initState() {
    super.initState();
    _fetchDriverName();
  }

  Future<void> _fetchDriverName() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        final doc = await FirebaseFirestore.instance
            .collection("users")
            .doc(uid)
            .get();

        setState(() {
          _fullName = doc["fullName"];
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _fullName = "Driver";
        _loading = false;
      });
    }
  }

  Future<void> _pickAndUploadFile(String title) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;

      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'png'],
      );

      if (result != null && result.files.single.path != null) {
        final filePath = result.files.single.path!;
        final fileName = "${title.replaceAll(" ", "_")}_${DateTime.now().millisecondsSinceEpoch}.pdf";

        final ref = FirebaseStorage.instance
            .ref()
            .child("driver_verifications/$uid/$fileName");

        await ref.putFile(
          File(filePath),
        );

        final downloadUrl = await ref.getDownloadURL();

        setState(() {
          _uploadedFiles[title] = downloadUrl;
        });

        // Save in Firestore
        await FirebaseFirestore.instance
            .collection("driver_verifications")
            .doc(uid)
            .set({
          title: downloadUrl,
        }, SetOptions(merge: true));

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("$title uploaded successfully ✅")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error uploading $title: $e")),
      );
    }
  }

  bool get _allUploaded =>
      !_uploadedFiles.values.contains(null); // all 5 must be uploaded

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Driver Verification"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// Dropdown - Signing up for
            Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.amber, width: 1.5),
                borderRadius: BorderRadius.circular(6),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCity,
                  isExpanded: true,
                  items: _cities
                      .map((city) => DropdownMenuItem(
                      value: city, child: Text(city)))
                      .toList(),
                  onChanged: (val) {
                    setState(() => _selectedCity = val!);
                  },
                ),
              ),
            ),
            const SizedBox(height: 24),

            /// Welcome message
            Text(
              "Welcome, $_fullName",
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),

            /// Verification Steps
            Expanded(
              child: ListView(
                children: _uploadedFiles.keys.map((title) {
                  final uploaded = _uploadedFiles[title] != null;
                  return Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(title),
                        subtitle: uploaded
                            ? const Text("Uploaded ✅",
                            style: TextStyle(color: Colors.green))
                            : const Text("Pending upload",
                            style: TextStyle(color: Colors.red)),
                        trailing: Icon(
                          uploaded
                              ? Icons.check_circle
                              : Icons.upload_file,
                          color: uploaded ? Colors.green : Colors.grey,
                        ),
                        onTap: () => _pickAndUploadFile(title),
                      ),
                      const Divider(height: 1),
                    ],
                  );
                }).toList(),
              ),
            ),

            /// Submit Button (only visible if all uploaded)
            if (_allUploaded)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content:
                        Text("All documents submitted successfully ✅"),
                      ),
                    );
                  },
                  child: const Text(
                    "Submit Verification",
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
              )
          ],
        ),
      ),
    );
  }
}
