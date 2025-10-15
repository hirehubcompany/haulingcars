import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // Shared controllers
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();

  // Driver-only controllers
  final TextEditingController _carTypeController = TextEditingController();
  final TextEditingController _driverCarController = TextEditingController();
  final TextEditingController _driverPlateController = TextEditingController();
  final TextEditingController _capacityController = TextEditingController();
  final TextEditingController _pricePerKmController = TextEditingController();

  String _gender = 'Male';
  DateTime? _dob;
  String _defaultPaymentMethod = 'Mobile Money';
  String _role = 'Passenger';
  String _profileImage = '';
  bool _isOnline = true;

  final ImagePicker _picker = ImagePicker();
  File? _newProfilePic;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final doc =
    await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists) {
      final data = doc.data()!;
      setState(() {
        _role = data['role'] ?? 'Passenger';
        _fullNameController.text = data['fullName'] ?? '';
        _emailController.text = data['email'] ?? '';
        _phoneController.text = data['phone'] ?? '';
        _gender = data['gender'] ?? 'Male';
        if (data['dob'] != null && data['dob'] is Timestamp) {
          _dob = (data['dob'] as Timestamp).toDate();
        }
        _addressController.text = data['address'] ?? '';
        _cityController.text = data['city'] ?? '';
        _defaultPaymentMethod =
            data['defaultPaymentMethod'] ?? 'Mobile Money';
        _profileImage = data['profileImage'] ?? '';

        // Driver-only
        _carTypeController.text = data['carType'] ?? '';
        _capacityController.text = data['capacity'] ?? '';
        _driverCarController.text = data['driverCar'] ?? '';
        _driverPlateController.text = data['driverPlate'] ?? '';
        _pricePerKmController.text = data['pricePerKm'] ?? '';
        _isOnline = data['isOnline'] == 'true' || data['isOnline'] == true;
      });
    }
  }

  Future<void> _pickProfileImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _newProfilePic = File(pickedFile.path);
      });
    }
  }

  Future<String?> _uploadProfileImage(File file) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return null;

      final ref =
      FirebaseStorage.instance.ref().child('profilePics').child('$uid.jpg');

      await ref.putFile(file);
      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint("Image upload failed: $e");
      return null;
    }
  }

  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;

      String imageUrl = _profileImage;
      if (_newProfilePic != null) {
        final uploadedUrl = await _uploadProfileImage(_newProfilePic!);
        if (uploadedUrl != null) {
          imageUrl = uploadedUrl;
        }
      }

      final updateData = {
        'fullName': _fullNameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'gender': _gender,
        'dob': _dob,
        'address': _addressController.text.trim(),
        'city': _cityController.text.trim(),
        'defaultPaymentMethod': _defaultPaymentMethod,
        'profileImage': imageUrl,
        'updatedAt': Timestamp.now(),
      };

      if (_role == 'Driver') {
        updateData.addAll({
          'carType': _carTypeController.text.trim(),
          'capacity': _capacityController.text.trim(),
          'driverCar': _driverCarController.text.trim(),
          'driverPlate': _driverPlateController.text.trim(),
          'pricePerKm': _pricePerKmController.text.trim(),
          'isOnline': _isOnline,
        });
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .update(updateData);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully!')),
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Update failed: $e")),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Widget _buildTextField(String label, IconData icon,
      TextEditingController controller,
      {TextInputType inputType = TextInputType.text, bool readOnly = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextFormField(
        controller: controller,
        readOnly: readOnly,
        keyboardType: inputType,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.blueAccent),
          filled: true,
          fillColor: Colors.grey[100],
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
        validator: (value) =>
        value == null || value.isEmpty ? 'Enter $label' : null,
      ),
    );
  }

  Widget _buildDropdown(
      String label, String value, List<String> options, Function(String) onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: DropdownButtonFormField<String>(
        value: value,
        items: options
            .map((opt) => DropdownMenuItem(value: opt, child: Text(opt)))
            .toList(),
        onChanged: (val) => setState(() => onChanged(val!)),
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.arrow_drop_down, color: Colors.blueAccent),
          filled: true,
          fillColor: Colors.grey[100],
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildDatePicker() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: InkWell(
        onTap: () async {
          DateTime? picked = await showDatePicker(
            context: context,
            initialDate: _dob ?? DateTime(2000),
            firstDate: DateTime(1950),
            lastDate: DateTime.now(),
          );
          if (picked != null) {
            setState(() {
              _dob = picked;
            });
          }
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: 'Date of Birth',
            prefixIcon: const Icon(Icons.calendar_today, color: Colors.blueAccent),
            filled: true,
            fillColor: Colors.grey[100],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
          child: Text(
            _dob == null
                ? "Select date"
                : "${_dob!.day}/${_dob!.month}/${_dob!.year}",
            style: TextStyle(color: _dob == null ? Colors.grey : Colors.black),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.blueAccent,
        title: const Text(
          'Edit Profile',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  // Profile picture
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundImage: _newProfilePic != null
                            ? FileImage(_newProfilePic!)
                            : (_profileImage.isNotEmpty
                            ? NetworkImage(_profileImage)
                            : const AssetImage("assets/default_avatar.png"))
                        as ImageProvider,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: InkWell(
                          onTap: _pickProfileImage,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.blueAccent,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.camera_alt,
                                size: 20, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  Text(
                    "Update Your ${_role} Profile",
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),

                  // Shared fields
                  _buildTextField('Full Name', Icons.person, _fullNameController),
                  _buildTextField('Email', Icons.email, _emailController,
                      readOnly: true, inputType: TextInputType.emailAddress),
                  _buildTextField('Phone Number', Icons.phone, _phoneController,
                      inputType: TextInputType.phone),
                  _buildDropdown('Gender', _gender, ['Male', 'Female'],
                          (val) => _gender = val),
                  _buildDatePicker(),
                  _buildTextField('Address', Icons.home, _addressController),
                  _buildTextField('City', Icons.location_city, _cityController),
                  _buildDropdown('Payment Method', _defaultPaymentMethod,
                      ['Mobile Money', 'Card', 'Cash'],
                          (val) => _defaultPaymentMethod = val),

                  if (_role == 'Driver') ...[
                    const Divider(height: 30),
                    const Text(
                      "Driver Details",
                      style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    _buildTextField('Car Type', Icons.directions_car,
                        _carTypeController),
                    _buildTextField(
                        'Car Model', Icons.car_rental, _driverCarController),
                    _buildTextField('Plate Number', Icons.confirmation_num,
                        _driverPlateController),
                    _buildTextField('Capacity', Icons.people,
                        _capacityController,
                        inputType: TextInputType.number),
                    _buildTextField('Price Per Km (GHS)',
                        Icons.monetization_on, _pricePerKmController,
                        inputType: TextInputType.number),
                    SwitchListTile(
                      title: const Text("Online Status"),
                      value: _isOnline,
                      activeColor: Colors.blueAccent,
                      onChanged: (val) {
                        setState(() {
                          _isOnline = val;
                        });
                      },
                    ),
                  ],

                  const SizedBox(height: 16),
                  _isLoading
                      ? const CircularProgressIndicator()
                      : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.save, size: 18),
                      label: const Text('Save Changes',
                          style: TextStyle(fontSize: 16)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                        padding:
                        const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _updateProfile,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
